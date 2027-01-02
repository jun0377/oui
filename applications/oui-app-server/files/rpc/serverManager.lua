local M = {}
local uci = require 'eco.uci'
local log = require 'log'

-- log
log.level = 'trace'
log.usecolor = true
log.outfile = '/var/log/serverManager.log'

local function exec(command)
    log.info('cmd', command)
    local pp = io.popen(command)
    local data = pp:read("*a")
    pp:close()
    log.info('cmd', command, 'done')
    return data
end

-- 异步执行命令
local function exec_async(command)
    log.info('cmd async', command)
    os.execute(string.format("( %s ) >/dev/null 2>/dev/null &", command))
end

-- 重启 openmptcprouter-vps。
-- 一次保存会连续触发多次重启请求(服务器IP/传输模式等)，并发执行会互相打断，
-- 这里用 flock 串行化: 已有重启在跑时只登记 pending，由持锁的流程结束后补跑一次，
-- 保证最后一次配置一定被应用。
local function restart_vps_async()
    exec_async([[
        if ! command -v flock >/dev/null 2>&1 || ! exec 9>'/tmp/oui_vps_restart.lock'; then
            /etc/init.d/openmptcprouter-vps restart
            exit 0
        fi
        if ! flock -n 9; then
            : > '/tmp/oui_vps_restart.pending'
            exit 0
        fi
        while :; do
            rm -f '/tmp/oui_vps_restart.pending'
            /etc/init.d/openmptcprouter-vps restart
            [ -f '/tmp/oui_vps_restart.pending' ] || break
        done
    ]])
end

local PING_CACHE_DIR = '/tmp/oui_ping_cache'
local PING_CACHE_TTL = 5
local TRACKER_OVPN_FILE = '/tmp/tracker-ovpn/tracker-ovpn.json'
local TRACKER_OVPN_FRESH_SECONDS = 15

local function get_ping_default_state()
    return {reachable = false, rtt_ms = 0, pkt_loss = 0}
end

local function get_ping_cache_file(src, dst)
    local key = string.format('%s__%s', tostring(src or 'default'), tostring(dst or 'unknown'))
    key = key:gsub('[^%w%-_%.]', '_')
    return string.format('%s/%s.state', PING_CACHE_DIR, key)
end

local function read_ping_cache(src, dst)
    local path = get_ping_cache_file(src, dst)
    local file = io.open(path, 'r')
    if not file then
        return nil
    end

    local cache = {}
    for line in file:lines() do
        local key, value = line:match('^([%w_]+)=(.*)$')
        if key then
            cache[key] = value
        end
    end
    file:close()

    local timestamp = tonumber(cache.timestamp)
    if not timestamp then
        return nil
    end

    return {
        timestamp = timestamp,
        reachable = tonumber(cache.reachable) == 1,
        rtt_ms = tonumber(cache.rtt_ms) or 0,
        pkt_loss = tonumber(cache.pkt_loss) or 0
    }
end

local function trigger_ping_refresh(src, dst)
    -- dst may be a table (UCI list), convert to string
    if type(dst) == 'table' then
        dst = dst[1]
    end

    local cache_file = get_ping_cache_file(src, dst)
    local cmd = 'ping -W 3 -c 3 -i 0.5'
    if src then
        cmd = cmd .. ' -I ' .. src
    end
    cmd = cmd .. ' ' .. dst

    exec_async(string.format([[
        mkdir -p '%s'
        tmp_file='%s.tmp.'$$
        output="$( %s 2>&1 )"
        pkt_loss="$(printf '%%s\n' "$output" | sed -n 's/.* \([0-9][0-9]*\)%% packet loss.*/\1/p' | tail -n 1)"
        rtt_avg="$(printf '%%s\n' "$output" | sed -n 's/.*min\/avg\/max\/mdev = [0-9.]*\/\([0-9.][0-9.]*\)\/.*/\1/p' | tail -n 1)"
        reachable=0
        if [ -n "$pkt_loss" ] && [ "$pkt_loss" -lt 100 ]; then
            reachable=1
        fi
        {
            echo "timestamp=$(date +%%s)"
            echo "reachable=$reachable"
            echo "rtt_ms=${rtt_avg:-0}"
            echo "pkt_loss=${pkt_loss:-0}"
        } > "$tmp_file"
        mv "$tmp_file" '%s'
    ]], PING_CACHE_DIR, cache_file, cmd, cache_file))
end

local function is_valid_ipv4(ip)
    if not ip then
        return false
    end
    ip = tostring(ip)
    local a, b, c, d = ip:match("^(%d+)%.(%d+)%.(%d+)%.(%d+)$")
    if not a then
        return false
    end
    a, b, c, d = tonumber(a), tonumber(b), tonumber(c), tonumber(d)
    if not a or not b or not c or not d then
        return false
    end
    if a < 0 or a > 255 then
        return false
    end
    if b < 0 or b > 255 then
        return false
    end
    if c < 0 or c > 255 then
        return false
    end
    if d < 0 or d > 255 then
        return false
    end
    return true
end

local function trim(value)
    return tostring(value or ''):match('^%s*(.-)%s*$')
end

-- ping ping -W 3 -c 3 -i 0.5 -I src dst
local function ping(src, dst)
    local state = get_ping_default_state()
    if not dst then
        log.error('Unknown ping dst')
        return state
    end

    local cache = read_ping_cache(src, dst)
    if cache then
        local age = os.time() - cache.timestamp
        if age >= 0 and age <= PING_CACHE_TTL then
            state.reachable = cache.reachable
            state.rtt_ms = cache.rtt_ms
            state.pkt_loss = cache.pkt_loss
        else
            state.rtt_ms = 0
        end
    end

    trigger_ping_refresh(src, dst)
    return state
end

-- shadowsocks
local function setShadowsocksIP(server_ip)
    log.info('set shadowsocks ip: ', server_ip)
    local c = uci.cursor()
    c:set("shadowsocks-libev","sss0","server",server_ip)
    c:commit('shadowsocks-libev')
    c:set("shadowsocks-rust","sss0","server",server_ip)
    c:commit('shadowsocks-rust')
end

-- glorytun
local function setGlorytunIP(server_ip)
    log.info('set glorytun vpn: ', server_ip)
    local c = uci.cursor()
    c:set("glorytun","vpn","host",server_ip)
    c:commit('glorytun')
    c:set("glorytun-udp","vpn","host",server_ip)
    c:commit('glorytun-udp')
end

-- dsvpn
local function setDsvpnIP(server_ip)
    log.info('set DSVPN ip: ', server_ip)
    local c = uci.cursor()
    c:set("dsvpn","vpn","host",server_ip)
    c:commit('dsvpn')
end

-- mlvpn
local function setMLVPNip(server_ip)
    log.info('set MLVPN ip: ', server_ip)
    local c = uci.cursor()
    c:set("mlvpn","general","host",server_ip)
    c:commit('mlvpn')
end

-- openvpn
local function setOpenVpnIP(server_ip)
    log.info('set OpenVPN ip: ', server_ip)
    local cmd = "uci -q del openvpn.omr.remote"
    exec(cmd)

    cmd = "uci -q add_list openvpn.omr.remote=" .. server_ip
    exec(cmd)

    cmd = "uci commit openvpn"
    exec(cmd)
end

-- openmptcprouter vps
local function setVPSip(server_ip)
    log.info('set vps ip: ', server_ip)

    local cmd = "uci del openmptcprouter.vps.ip"
    exec(cmd)

    cmd = "uci add_list openmptcprouter.vps.ip=" .. server_ip
    exec(cmd)

    cmd = "uci commit openmptcprouter"
    exec(cmd)
end

-- selfvpn: 服务器地址由 selfvpn 自己的 remoteAddr 维护
local function setSelfVpnIP(server_ip)
    log.info('set selfvpn ip: ', server_ip)
    local c = uci.cursor()
    if c:get('selfvpn', 'selfvpn') then
        c:set('selfvpn', 'selfvpn', 'remoteAddr', server_ip)
        c:commit('selfvpn')
    end
end

-- uci get openmptcprouter.vps.ip
function M.getServerIP()
    local c = uci.cursor()
    return c:get('openmptcprouter', 'vps', 'ip')
end

-- 读取管理 API 端口: 优先 /etc/config/port, 回退旧配置
local function get_vps_port()
    local port = trim(exec('uci -q get port.vps_api.port 2>/dev/null'))
    if port ~= '' then
        return port
    end
    local c = uci.cursor()
    return c:get('openmptcprouter', 'vps', 'port')
end

function M.getServerPort()
    return get_vps_port()
end

local function to_bool(value, default)
    if value == nil then
        return default
    end
    if value == true or value == 1 or value == '1' or value == 'true' then
        return true
    end
    if value == false or value == 0 or value == '0' or value == 'false' then
        return false
    end
    return default
end

local function mptcp_endpoint_available()
    local bin = io.open('/usr/sbin/mptcp-endpoint', 'r')
    local init = io.open('/etc/init.d/mptcp-endpoint', 'r')
    local ok = (bin ~= nil) and (init ~= nil)
    if bin then bin:close() end
    if init then init:close() end
    return ok
end

-- 获取聚合模式配置: 服务器IP/端口 + 传输模式(仅 mqvpn->udp, 其余默认 tcp)
function M.getAggregateConfig()
    local c = uci.cursor()
    local vpn = c:get('openmptcprouter', 'settings', 'vpn')
    local transport = (vpn == 'mqvpn') and 'udp' or 'tcp'
    local me_enabled = c:get('mptcp-endpoint', 'settings', 'enabled')
    local me_available = mptcp_endpoint_available()
    -- 排除差链路仅 TCP 模式且固件已安装 mptcp-endpoint 时可用；未显式配置时 TCP 默认开启
    local exclude_bad_links = false
    if me_available and transport == 'tcp' then
        exclude_bad_links = (me_enabled ~= '0')
    end

    return {
        ip = c:get('openmptcprouter', 'vps', 'ip') or '',
        port = tonumber(get_vps_port()) or 0,
        -- 默认使用 TCP: 只有 mqvpn 是 UDP, 未配置时也按 TCP(selfvpn) 处理
        transport = transport,
        excludeBadLinks = exclude_bad_links,
        mptcpEndpointAvailable = me_available
    }
end

-- 保存聚合模式配置: 工作模式 + 服务器IP/端口 + 传输模式
-- 合并为一次下发, 只重启一次服务
function M.applyAggregateConfig(params)
    if params == nil or params.ip == nil or params.port == nil or params.transport == nil then
        return -1
    end
    if not is_valid_ipv4(params.ip) then
        log.error('invalid server ip: ', tostring(params.ip))
        return -1
    end

    local server_port = tonumber(params.port)
    if not server_port or server_port < 0 or server_port > 65535 then
        log.error('invalid server port: ', tostring(params.port))
        return -1
    end

    local transport = trim(params.transport):lower()
    local vpn
    if transport == 'tcp' then
        -- TCP 传输使用 selfvpn(替代原 OpenVPN)
        vpn = 'selfvpn'
    elseif transport == 'udp' then
        vpn = 'mqvpn'
    else
        log.error('unknown transport mode: ', transport)
        return -1
    end

    local mode = trim(params.mode)
    if mode == '' then
        mode = 'aggregate'
    end

    -- 排除差链路开关：仅 TCP 模式且固件已安装 mptcp-endpoint 时可用
    local me_available = mptcp_endpoint_available()
    local exclude_bad_links = to_bool(params.excludeBadLinks, transport == 'tcp')
    if transport ~= 'tcp' or not me_available then
        exclude_bad_links = false
    end

    local server_ip = tostring(params.ip)
    log.info('apply aggregate config: mode=', mode, ' ip=', server_ip, ' port=', server_port, ' vpn=', vpn, ' excludeBadLinks=', tostring(exclude_bad_links))

    -- 服务器地址下发到各 VPN 后端(内部各自 commit)
    setVPSip(server_ip)
    setShadowsocksIP(server_ip)
    setGlorytunIP(server_ip)
    setDsvpnIP(server_ip)
    setMLVPNip(server_ip)
    setOpenVpnIP(server_ip)
    setSelfVpnIP(server_ip)

    -- 上面已改动过配置文件, cursor 必须在之后创建, 否则会用旧数据覆盖刚写入的内容
    local c = uci.cursor()
    c:set('global', 'global', 'mode', mode)
    c:set('openmptcprouter', 'vps', 'port', tostring(server_port))
    c:set('openmptcprouter', 'settings', 'vpn', vpn)

    local mode_committed = c:commit('global')
    local vps_committed = c:commit('openmptcprouter')
    if not mode_committed or not vps_committed then
        log.error('commit failed, mode=', tostring(mode_committed), ' vps=', tostring(vps_committed))
        return -1
    end

    -- VPS 管理 API 端口统一保存在 /etc/config/port
    local cur_port_cfg = trim(exec('uci -q get port.vps_api.port 2>/dev/null'))
    if cur_port_cfg ~= tostring(server_port) then
        exec(string.format(
            'uci -q set port.vps_api.port=%s >/dev/null 2>&1; uci -q commit port >/dev/null 2>&1',
            tostring(server_port)))
    end

    -- 同步“排除差链路”开关到 mptcp-endpoint 服务（未安装该包时跳过）
    if me_available then
        local me_enabled = exclude_bad_links and '1' or '0'
        exec("uci -q set mptcp-endpoint.settings.enabled='" .. me_enabled ..
            "' >/dev/null 2>&1; uci -q commit mptcp-endpoint >/dev/null 2>&1")
        if exclude_bad_links then
            exec('/etc/init.d/mptcp-endpoint enable >/dev/null 2>&1; /etc/init.d/mptcp-endpoint start >/dev/null 2>&1')
        else
            exec('/etc/init.d/mptcp-endpoint stop >/dev/null 2>&1')
            -- 关闭接管后恢复正常 mptcp init 对 endpoint 的管理
            if mode == 'aggregate' then
                exec_async('sleep 2; /etc/init.d/mptcp reload')
            end
        end
    end

    -- 配置变化后由 openmptcprouter-vps 重新下发配置并重启相关服务
    restart_vps_async()

    return 0
end

-- 获取服务器主机是否可达，比较耗时，需要在vue中异步获取
function M.getHostRtt()
    
    log.info('getHostRtt...')

    local server = M.getServerIP()
    if not server then
        return nil
    end
    return ping(nil, server)
end

local function get_active_vpn_device()
    local c = uci.cursor()
    local vpn = c:get('openmptcprouter', 'settings', 'vpn')
    if vpn == 'selfvpn' then
        return c:get('selfvpn', 'selfvpn', 'interface') or 'stun'
    elseif vpn == 'mqvpn' then
        return c:get('mqvpn', 'interface', 'tun_name') or 'mqvpn0'
    elseif vpn == 'openvpn' then
        return c:get('openvpn', 'omr', 'dev') or 'tun0'
    end
    return nil
end

local function parse_route_via(output, device)
    for line in tostring(output or ''):gmatch('[^\r\n]+') do
        local via, dev = line:match('via%s+([%d%.]+)%s+dev%s+(%S+)')
        if via and (not dev or dev == device) then
            return via
        end
        if not via then
            via = line:match('via%s+([%d%.]+)')
            if via then
                return via
            end
        end
    end
    return nil
end

local function get_vpn_gateway(device)
    local gateway = parse_route_via(exec('ip -4 route show table 1500 default 2>/dev/null'), device)
    if gateway then
        return gateway
    end
    gateway = parse_route_via(exec('ip -4 route show default dev ' .. device .. ' 2>/dev/null'), device)
    if gateway then
        return gateway
    end
    return parse_route_via(exec('ip -4 route show dev ' .. device .. ' 2>/dev/null'), device)
end

local function probe_vpn_direct()
    local device = get_active_vpn_device()
    if not device or device == '' then
        return nil
    end
    device = tostring(device):gsub('[^%w_%.%-]', '')
    if device == '' then
        return nil
    end

    local state_file = io.open('/sys/class/net/' .. device .. '/operstate', 'r')
    if not state_file then
        return nil
    end
    state_file:close()

    local gateway = get_vpn_gateway(device)
    if not gateway or not gateway:match('^%d+%.%d+%.%d+%.%d+$') then
        return nil
    end

    local output = tostring(exec(string.format('ping -B -I %s -c 1 -w 1 %s 2>&1', device, gateway)) or '')
    local lower = output:lower()
    if lower:find('unrecognized option') or lower:find('invalid option') or lower:find('usage:') then
        output = tostring(exec(string.format('ping -I %s -c 1 -w 1 %s 2>&1', device, gateway)) or '')
    end

    local rtt_text = output:match('time[=<]([%d%.]+)')
    local rtt_ms = rtt_text and tonumber(rtt_text) or nil
    if not rtt_ms then
        local avg_text = output:match('rtt[^=]*=%s*[%d%.]+/([%d%.]+)/')
        rtt_ms = avg_text and tonumber(avg_text) or nil
    end
    if rtt_ms then
        return {
            reachable = true,
            rtt_ms = math.floor(rtt_ms + 0.5),
            pkt_loss = 0,
        }
    end
    return {reachable = false, rtt_ms = 0, pkt_loss = 100}
end

-- 获取VPN隧道的连通性，比较耗时，需要在vue中异步获取
function M.getVPNrtt()
    log.info('getVPNrtt from ' .. TRACKER_OVPN_FILE)

    local state = {reachable = false, rtt_ms = 0, pkt_loss = 0}

    -- 从 omr-tracker 保存的 JSON 文件中读取 omrvpn 探测结果
    local status = tostring(exec("jsonfilter -i " .. TRACKER_OVPN_FILE .. " -e '@.status' 2>/dev/null") or '')
    status = status:gsub("[\r\n]", "")
    local tracker_ok = false
    local tracker_fresh = false

    if status ~= "" then
        local ts_text = tostring(exec("jsonfilter -i " .. TRACKER_OVPN_FILE .. " -e '@.ts' 2>/dev/null") or '')
        ts_text = ts_text:gsub("[\r\n]", "")
        local ts = tonumber(ts_text)
        local now = os.time()
        tracker_fresh = ts ~= nil and (now - ts) >= 0 and (now - ts) <= TRACKER_OVPN_FRESH_SECONDS

        local latency = tostring(exec("jsonfilter -i " .. TRACKER_OVPN_FILE .. " -e '@.latency' 2>/dev/null") or '')
        latency = latency:gsub("[\r\n]", "")
        if latency ~= "" then
            state.rtt_ms = tonumber(latency) or 0
        end

        local loss = tostring(exec("jsonfilter -i " .. TRACKER_OVPN_FILE .. " -e '@.loss' 2>/dev/null") or '')
        loss = loss:gsub("[\r\n]", "")
        if loss ~= "" then
            state.pkt_loss = tonumber(loss) or 0
        end

        tracker_ok = (status == "OK")
    else
        log.warn('tracker-ovpn.json not available')
    end

    if tracker_ok and tracker_fresh then
        state.reachable = true
        log.info('getVPNrtt tracker: reachable = ', state.reachable, ' rtt_ms = ', state.rtt_ms, ' pkt_loss = ', state.pkt_loss)
        return state
    end

    -- tracker 尚未刷新、文件过期或状态为 ERROR 时，直接探测当前隧道网关，避免网页状态滞后
    local direct = probe_vpn_direct()
    if direct and direct.reachable then
        log.info('getVPNrtt direct probe: reachable = true rtt_ms = ', direct.rtt_ms)
        return direct
    end

    state.rtt_ms = 0
    state.pkt_loss = 0
    log.info('reachable = ', state.reachable, ' rtt_ms = ', state.rtt_ms, ' pkt_loss = ', state.pkt_loss)
    return state
end

-- 获取服务器节点信息
function M.getServerNode()

    local isp = exec("jq -r '.isp' /etc/vps_info")
    if not isp then
        log.error('/etc/vps_info json parse failed!')
        return nil
    end

    local regionName = exec("jq -r '.regionName' /etc/vps_info")
    if not regionName then
        log.error('/etc/vps_info json parse failed!')
        return nil
    end

    -- {    
    --      "status":"success",
    --      "country":"China",
    --      "countryCode":"CN",
    --      "region":"SH",
    --      "regionName":"Shanghai",
    --      "city":"Shanghai",
    --      "zip":"",
    --      "lat":31.2222,
    --      "lon":121.4581,
    --      "timezone":"Asia/Shanghai",
    --      "isp":"Hangzhou Alibaba Advertising Co., Ltd.",
    --      "org":"Alibaba.com LLC",
    --      "as":"AS37963 Hangzhou Alibaba Advertising Co.,Ltd.",
    --      "query":"8.153.200.211"
    -- }

    return isp .. ' ' .. regionName
end

-- 获取服务器版本
function M.getServerVersion()
    local file = io.open('/etc/vps_version', 'r')
    if not file then
        log.error('/etc/vps_version not exist!')
        return 'unknown'
    end

    local version = file:read('*a')
    file:close()

    return version
end

return M
