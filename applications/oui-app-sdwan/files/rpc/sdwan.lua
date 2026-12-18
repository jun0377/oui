local M = {}

local uci = require 'eco.uci'
local cjson = require 'cjson'
local log = require 'log'

-- log
log.level = 'trace'
log.usecolor = true
log.outfile = '/var/log/sdwan.log'

function M.echo(params)
    return params
end

local function exec(command)
    local pp = io.popen(command)
    local data = pp:read("*a")
    pp:close()
    return data
end

-- 获取VPN隧道设备名: mqvpn 由 mqvpn.interface.tun_name 决定(默认 mqvpn0), 其它后端用 network.omrvpn.device(默认 tun0)
local function getTunnelDevice()
    local c = uci.cursor()
    if c:get('openmptcprouter', 'settings', 'vpn') == 'mqvpn' then
        local dev = c:get('mqvpn', 'interface', 'tun_name')
        if dev == nil or dev == '' then
            dev = 'mqvpn0'
        end
        return dev
    end

    local dev = c:get('network', 'omrvpn', 'device')
    if dev == nil or dev == '' then
        dev = 'tun0'
    end
    return dev
end

-- 获取指定网口的IP
function getInterfaceIP(interface)
    local cmd = string.format("ip addr show %s | grep 'inet ' | awk '{print $2}' | cut -d'/' -f1  | tr -d '\n'", interface)
    -- log.info(cmd)
    return exec(cmd)
end

-- 获取指定网口的掩码
function getInterfaceMask(interface)
    local cmd = string.format("ifconfig %s | grep 'Mask:' | awk -F 'Mask:' '{print $2}' | tr -d '\n'", interface)
    -- log.info(cmd)
    return exec(cmd)
end

-- 解析 /etc/config/easytier 中配置的第一个中继连接地址(peeradd)
local function first_easytier_peer()
    local out = exec("uci -q get easytier.@easytier[0].peeradd 2>/dev/null")
    for peer in tostring(out or ''):gmatch('%S+') do
        local proto, host, port = peer:match('^(%a+)://%[([^%]]+)%]:(%d+)$')
        if not proto then
            proto, host, port = peer:match('^(%a+)://([^:]+):(%d+)$')
        end
        if proto then
            return peer, proto, host, tonumber(port) or 0
        end
    end
    return nil, nil, nil, 0
end

-- 中继服务器地址: 优先取 /etc/config/easytier 的 peeradd, 未配置时兼容旧 openvpn 配置
function M.getRemoteIP(params)
    local _, _, host = first_easytier_peer()
    if host and host ~= '' then
        return host
    end
    local c = uci.cursor()
    return c:get('openvpn', 'omr', 'remote')
end

-- 中继服务器端口: 优先取 /etc/config/easytier 的 peeradd, 未配置时兼容旧 openvpn 配置
function M.getRemotePort(params)
    local _, _, _, port = first_easytier_peer()
    if port and port > 0 then
        return tostring(port)
    end
    local c = uci.cursor()
    return c:get('openvpn', 'omr', 'port')
end

-- tun0 mask
function M.getVirtualNet(params)
    local interface = getTunnelDevice()
    return getInterfaceMask(interface)
end

-- get interface tun0 ip
function M.getLocalIP(params)
    local interface = getTunnelDevice()
    return getInterfaceIP(interface)
end

-- get interface tun0 port
function M.getLocalPort(params)
    -- -- ss -tnp | grep openvpn | awk '{print $4}' | awk -F':' '{print $2}'
    -- local cmd = string.format("ss -tnp | grep openvpn | awk '{print $4}' | awk -F':' '{print $2}'")
    -- -- log.info(cmd)
    -- return exec(cmd)
    return 0
end

function M.getSubnet(params)
    local c = uci.cursor()
    local ip = c:get('network', 'lan', 'ipaddr')
    local mask = c:get('network', 'lan', 'netmask')
    local addr = string.format("%s / %s", ip, mask)
    return addr     -- "192.168.100.1/255.255.255.0"
end

function M.getTransBytes(params)
    local dev = getTunnelDevice()
    local cmd = string.format("ifconfig %s | grep 'TX bytes' | awk '{print $6}' | cut -d':' -f2", dev)
    local tx = exec(cmd)
    cmd = string.format("ifconfig %s | grep 'TX bytes' | awk '{print $2}' | cut -d':' -f2", dev)
    local rx = exec(cmd)
    return {
            tx_bytes = tx, 
            rx_bytes = rx
        }
end

function M.getStatusConnectStatus()
    
    connectStatus = {
        dead = 'openvpnDead',                           -- openvpnDead  - 进程未启动;
        broken = 'openvpnBroken',                       -- openvpnBroken - 未连接;
        normal = 'openvpnNormal',                       -- openvpnNormal - 正常
        unknown = 'openvpnUnknownStatus',               -- 未知状态,用于调试
    }

    -- 进程是否存在(mqvpn 模式下进程名为 mqvpn)
    local c = uci.cursor()
    local proc = c:get('openmptcprouter', 'settings', 'vpn') == 'mqvpn' and 'mqvpn' or 'openvpn'
    local cmd = "pidof " .. proc
    local pid = exec(cmd)
    if nil == pid or ' ' == pid then
        return connectStatus.dead
    end

    -- 接口是否存在,接口存在说明连接正常
    cmd = string.format("ls /sys/class/net/ | grep %s", getTunnelDevice())
    local exist = exec(cmd)
    if nil == exist or ' ' == exist then
        return connectStatus.broken
    else
        return connectStatus.normal
    end

    return connectStatus.unknown
end

function M.getStatusRTT()

    local local_ip = getInterfaceIP(getTunnelDevice())
    if nil == local_ip or ' ' == local_ip then
        return 0
    end

    local remote_ip = '10.255.252.1'
    local cmd = string.format("ping -W 2 -c 1 -I %s %s | awk -F'/' 'END {print $5}' | tr -d '\n'", local_ip, remote_ip)
    local rtt_ms = exec(cmd)
    log.info('cmd: ', cmd)
    log.info('rtt_ms ', rtt_ms)
    if nil == rtt_ms or ' ' == rtt_ms then
        return 9999
    end

    return tonumber(rtt_ms)
end

-------------------------------------------------------------------------------
-- EasyTier 中继组网状态(客户端视角)
-------------------------------------------------------------------------------
local EASYTIER_SECTION = 'easytier.@easytier[0]'
local RELAY_STATE_FILE = '/etc/easytier/relay_client.json'

local function trim(value)
    if value == nil then
        return ''
    end
    return (tostring(value):gsub('^%s+', ''):gsub('%s+$', ''))
end

local function split_ws(value)
    local list = {}
    for item in tostring(value or ''):gmatch('%S+') do
        list[#list + 1] = item
    end
    return list
end

local function base_ip(value)
    return trim(tostring(value or ''):match('^([^/]+)') or '')
end

local function read_file(path)
    local file = io.open(path, 'r')
    if not file then
        return nil
    end
    local data = file:read('*a')
    file:close()
    return data
end

local function unquote(value)
    local s = trim(value)
    local first = s:sub(1, 1)
    if (first == "'" or first == '"') and s:sub(-1) == first then
        s = s:sub(2, -2)
    end
    return s
end

-- 直接解析 UCI 配置文件, 避免频繁 fork uci 进程阻塞 OUI HTTP 服务
local function parse_uci_sections(path, wanted_type)
    local sections = {}
    local current = nil
    for line in tostring(read_file(path) or ''):gmatch('[^\r\n]+') do
        local kind, rest = line:match('^%s*(%S+)%s*(.*)$')
        if kind == 'config' then
            local stype = rest:match('^(%S+)') or ''
            if stype == wanted_type then
                current = {}
                sections[#sections + 1] = current
            else
                current = nil
            end
        elseif current and (kind == 'option' or kind == 'list') then
            local name, value = rest:match('^(%S+)%s+(.*)$')
            if name then
                if kind == 'option' then
                    current[name] = unquote(value)
                else
                    if type(current[name]) ~= 'table' then
                        current[name] = {}
                    end
                    current[name][#current[name] + 1] = unquote(value)
                end
            end
        end
    end
    return sections
end

local function config_option(path, section_type, name)
    local sections = parse_uci_sections(path, section_type)
    local section = sections[1]
    if not section then
        return ''
    end
    local value = section[name]
    if type(value) == 'table' then
        return value[1] or ''
    end
    return trim(value)
end

local function easytier_section()
    local sections = parse_uci_sections('/etc/config/easytier', 'easytier')
    return sections[1] or {}
end

local function uci_option(name)
    local value = easytier_section()[name]
    if type(value) == 'table' then
        return value[1] or ''
    end
    return trim(value)
end

local function uci_list(name)
    local value = easytier_section()[name]
    if type(value) == 'table' then
        return value
    end
    if value == nil or value == '' then
        return {}
    end
    return split_ws(value)
end

local function split_table_row(line)
    local s = trim(line)
    if s:sub(1, 1) ~= '|' then
        return nil
    end
    s = s:sub(2)
    if s:sub(-1) == '|' then
        s = s:sub(1, -2)
    end
    local cells = {}
    for cell in (s .. '|'):gmatch('([^|]*)|') do
        cells[#cells + 1] = trim(cell)
    end
    return cells
end

local function is_separator_row(cells)
    if not cells or #cells == 0 then
        return true
    end
    for _, cell in ipairs(cells) do
        if cell ~= '' and not cell:match('^%-+$') then
            return false
        end
    end
    return true
end

local function parse_table_rows(out)
    local headers = nil
    local rows = {}
    for line in tostring(out or ''):gmatch('[^\r\n]+') do
        local cells = split_table_row(line)
        if cells and not is_separator_row(cells) then
            if not headers then
                headers = cells
            else
                local row = {}
                for i, header in ipairs(headers) do
                    row[header] = cells[i] or ''
                end
                rows[#rows + 1] = row
            end
        end
    end
    return rows
end

local function parse_number(value)
    local s = trim(tostring(value or ''):gsub('%%', ''):gsub('ms', ''))
    if s == '' or s == '-' then
        return nil
    end
    return tonumber(s)
end

-- 解析 CLI 输出的人类可读字节数(如 1.34 kB), 使用十进制单位
local function parse_size_bytes(value)
    local s = trim(value)
    if s == '' or s == '-' then
        return nil
    end
    local num, unit = s:match('^([%d%.]+)%s*([KkMmGgTt]?i?[Bb]?)$')
    if not num then
        return nil
    end
    num = tonumber(num)
    if not num then
        return nil
    end
    unit = (unit or 'B'):upper():gsub('IB$', 'B')
    local mult = {
        B = 1,
        KB = 1000,
        MB = 1000 ^ 2,
        GB = 1000 ^ 3,
        TB = 1000 ^ 4
    }
    if not mult[unit] then
        return nil
    end
    return math.floor(num * mult[unit] + 0.5)
end

local function easytier_cli(args)
    return exec(string.format("timeout 3 easytier-cli %s 2>/dev/null", args))
end

local function easytier_cli_json(args)
    local out = exec(string.format(
        "timeout 3 easytier-cli -p 127.0.0.1:15888 -o json %s 2>/dev/null", args))
    if not out or not out:match('^%s*[%[{]') then
        return nil
    end
    local ok, data = pcall(cjson.decode, out)
    if not ok or type(data) ~= 'table' then
        return nil
    end
    if type(data.result) == 'table' then
        data = data.result
    end
    return data
end

local function parse_node(out)
    local node = { interface_ipv4s = {}, interface_ipv6s = {} }
    for line in tostring(out or ''):gmatch('[^\r\n]+') do
        local cells = split_table_row(line)
        if cells and #cells == 2 and not is_separator_row(cells) then
            local key, value = cells[1], cells[2]
            if key == 'Virtual IP' then
                node.ipv4 = value
            elseif key == 'Hostname' then
                node.hostname = value
            elseif key == 'Proxy CIDRs' then
                node.proxy_cidrs = value
            elseif key == 'Peer ID' then
                node.peer_id = value
            elseif key == 'Public IPv4' then
                node.public_ip = value
            elseif key == 'UDP Stun Type' then
                node.stun_type = value
            elseif key == 'Interface IPv4' then
                if value ~= '' and value ~= '-' then
                    node.interface_ipv4s[#node.interface_ipv4s + 1] = value
                end
            elseif key == 'Interface IPv6' then
                if value ~= '' and value ~= '-' then
                    node.interface_ipv6s[#node.interface_ipv6s + 1] = value
                end
            end
        end
    end
    node.ip = base_ip(node.ipv4)
    return node
end

local function parse_peers(out)
    local peers = {}
    for _, row in ipairs(parse_table_rows(out)) do
        local ipv4 = trim(row.ipv4)
        if ipv4 ~= '' and ipv4 ~= '-' then
            local loss = trim(row.loss)
            local peer = {
                ipv4 = ipv4,
                ip = base_ip(ipv4),
                hostname = trim(row.hostname),
                cost = trim(row.cost),
                latency_ms = parse_number(row['lat(ms)']),
                loss_rate = parse_number(loss),
                loss = loss,
                rx = trim(row.rx),
                tx = trim(row.tx),
                rx_bytes = parse_size_bytes(row.rx),
                tx_bytes = parse_size_bytes(row.tx),
                tunnel = trim(row.tunnel),
                nat = trim(row.NAT),
                local_node = trim(row.cost) == 'Local'
            }
            peers[#peers + 1] = peer
        end
    end
    return peers
end

local function parse_routes_table(out)
    local routes = {}
    for _, row in ipairs(parse_table_rows(out)) do
        local ipv4 = trim(row.ipv4)
        if ipv4 ~= '' and ipv4 ~= '-' then
            routes[#routes + 1] = {
                ipv4 = ipv4,
                ip = base_ip(ipv4),
                hostname = trim(row.hostname),
                proxy_cidrs = '',
                next_hop_ipv4 = trim(row.next_hop_ipv4),
                next_hop_hostname = trim(row.next_hop_hostname),
                next_hop_latency = parse_number(row.next_hop_lat),
                path_len = tonumber(row.path_len) or 0,
                path_latency = tonumber(row.path_latency) or 0,
                version = ''
            }
        end
    end
    return routes
end

local function parse_routes_json(data)
    if type(data) ~= 'table' then
        return nil
    end
    if #data == 0 and type(data.routes) == 'table' then
        data = data.routes
    end
    local routes = {}
    for _, item in ipairs(data) do
        if type(item) == 'table' and item.ipv4 then
            local proxy = item.proxy_cidrs
            if type(proxy) == 'table' then
                proxy = table.concat(proxy, ' ')
            end
            routes[#routes + 1] = {
                ipv4 = tostring(item.ipv4 or ''),
                ip = base_ip(item.ipv4),
                hostname = tostring(item.hostname or ''),
                proxy_cidrs = trim(proxy),
                next_hop_ipv4 = tostring(item.next_hop_ipv4 or ''),
                next_hop_hostname = tostring(item.next_hop_hostname or ''),
                next_hop_latency = parse_number(item.next_hop_lat),
                path_len = tonumber(item.path_len) or 0,
                path_latency = tonumber(item.path_latency) or 0,
                version = tostring(item.version or '')
            }
        end
    end
    if #routes == 0 then
        return nil
    end
    return routes
end

local function read_apply_state()
    local data = read_file(RELAY_STATE_FILE)
    if not data then
        return { has_state = false }
    end
    local ok, obj = pcall(cjson.decode, data)
    if not ok or type(obj) ~= 'table' then
        return { has_state = false }
    end
    return {
        has_state = true,
        version = obj.version,
        applied_at = obj.applied_at,
        last_error = trim(obj.last_error),
        virtual_ip = trim(obj.virtual_ip),
        enabled = obj.enabled
    }
end

local function read_interface_stats(dev)
    local rx = read_file(string.format('/sys/class/net/%s/statistics/rx_bytes', dev))
    local tx = read_file(string.format('/sys/class/net/%s/statistics/tx_bytes', dev))
    return {
        rx_bytes = tonumber(trim(rx)) or 0,
        tx_bytes = tonumber(trim(tx)) or 0
    }
end

local function tun_device_name()
    local dev = uci_option('tunname')
    if dev == '' then
        dev = 'easytier-tun'
    end
    return dev
end

local cached_core_version = nil
local cached_core_version_at = 0

local function core_version()
    local now = os.time()
    if cached_core_version and now - cached_core_version_at < 300 then
        return cached_core_version
    end
    local out = trim(exec('easytier-core -V 2>/dev/null'))
    cached_core_version = trim(out:match('(%S+)%s*$') or '')
    cached_core_version_at = now
    return cached_core_version
end

-- 本机序列号: 优先 openmptcprouter.settings.serial, 其次 mqtt-client.mqtt.sn
local function local_serial()
    local serial = config_option('/etc/config/openmptcprouter', 'settings', 'serial')
    if serial == '' then
        serial = config_option('/etc/config/mqtt-client', 'mqtt', 'sn')
    end
    return serial
end

-- 本机显示名称: 优先 /etc/config/global 的设备名(alias), 无设备名时回退序列号
local function local_device_name()
    local name = config_option('/etc/config/global', 'global', 'alias')
    if name == '' then
        name = local_serial()
    end
    return name
end

-- 从 /etc/config/easytier 的 peeradd 列表读取中继节点信息
-- 直接使用 peeradd 原值显示, 例: list peeradd 'tcp://192.168.16.45:65010'
local function get_relay_target()
    local relay_hostname = uci_option('relay_hostname')
    if relay_hostname == '' then
        relay_hostname = uci_option('relay_name')
    end

    -- 可选: relay_ip 或 checkip 仅用于匹配 EasyTier 路由表中的中继虚拟 IP
    local relay_virtual_ip = base_ip(uci_option('relay_ip'))
    if relay_virtual_ip == '' then
        local checkip = uci_list('checkip')
        if #checkip > 0 then
            relay_virtual_ip = base_ip(checkip[1])
        end
    end

    local peers = uci_list('peeradd')
    local peeradd = peers[1] or ''

    local prefix = tostring(uci_option('ipaddr')):match('/(%d+)$')

    return {
        ip = peeradd,
        hostname = relay_hostname,
        peeradd = peeradd,
        peers = peers,
        virtual_ip = relay_virtual_ip,
        prefix = prefix or ''
    }
end

-- 获取中继组网概览: 本机节点信息、直连 peer、路由发现节点与拓扑关系
function M.getRelayOverview(params)
    local enabled = uci_option('enabled') ~= '0'
    local node = parse_node(easytier_cli('node'))
    local device_name = local_device_name()
    local device_serial = local_serial()
    local peers = parse_peers(easytier_cli('peer'))
    local routes = parse_routes_table(easytier_cli('route'))

    local running = node.ipv4 ~= nil
    if not running then
        running = trim(exec('pidof easytier-core 2>/dev/null')) ~= ''
    end
    local has_peer = false
    local peer_by_host, peer_by_ip = {}, {}
    for _, peer in ipairs(peers) do
        if peer.hostname ~= '' then
            peer_by_host[peer.hostname] = peer
        end
        if peer.ip ~= '' then
            peer_by_ip[peer.ip] = peer
        end
        if not peer.local_node then
            has_peer = true
        end
    end

    local self_route, remote_routes = nil, {}
    for _, route in ipairs(routes) do
        route.is_self = route.next_hop_hostname == 'Local' or route.next_hop_ipv4 == '-'
            or (node.ip ~= '' and route.ip == node.ip)
        if route.is_self then
            self_route = route
        else
            remote_routes[#remote_routes + 1] = route
        end
    end

    -- 中继节点自身信息来自 /etc/config/easytier 的 peeradd;
    -- 路由表匹配时优先用 relay_ip/checkip 中的中继虚拟 IP, 其次 relay_hostname
    local relay_cfg = get_relay_target()
    local center = nil
    if relay_cfg.virtual_ip ~= '' or relay_cfg.hostname ~= '' then
        for _, route in ipairs(remote_routes) do
            if (relay_cfg.virtual_ip ~= '' and route.ip == relay_cfg.virtual_ip)
                or (relay_cfg.hostname ~= '' and route.hostname == relay_cfg.hostname) then
                center = route
                break
            end
        end
    end
    if not center then
        local usage = {}
        for _, route in ipairs(remote_routes) do
            if route.next_hop_ipv4 ~= '' and route.next_hop_ipv4 ~= 'DIRECT' and route.next_hop_ipv4 ~= '-' then
                local nh = base_ip(route.next_hop_ipv4)
                usage[nh] = (usage[nh] or 0) + 1
            end
        end
        local best_score = -1
        for _, route in ipairs(remote_routes) do
            if route.next_hop_ipv4 == 'DIRECT' then
                local score = usage[route.ip] or 0
                if score > best_score then
                    center = route
                    best_score = score
                end
            end
        end
    end
    if not center then
        local min_len = nil
        for _, route in ipairs(remote_routes) do
            local len = route.path_len or 0
            if not min_len or len < min_len then
                center = route
                min_len = len
            end
        end
    end

    local function build_node(route, role)
        local peer = peer_by_host[route.hostname] or peer_by_ip[route.ip]
        local proxy = trim(route.proxy_cidrs)
        if role == 'self' and (proxy == '' or proxy == '-') then
            proxy = trim(node.proxy_cidrs)
        end
        if proxy == '-' then
            proxy = ''
        end
        local latency = nil
        if peer and peer.latency_ms then
            latency = peer.latency_ms
        elseif route.next_hop_latency then
            latency = route.next_hop_latency
        elseif (route.path_latency or 0) > 0 then
            latency = route.path_latency
        end
        local hostname = route.hostname
        if role == 'self' and device_name ~= '' then
            hostname = device_name
        end
        local serial = ''
        if role == 'self' then
            serial = device_serial ~= '' and device_serial or route.hostname
        elseif role == 'node' then
            -- 客户端节点 EasyTier hostname 即平台下发的序列号
            serial = route.hostname
        end
        return {
            key = role .. ':' .. (route.ip ~= '' and route.ip or route.hostname),
            ipv4 = route.ipv4,
            ip = route.ip,
            hostname = hostname,
            serial = serial,
            proxy_cidrs = proxy,
            role = role,
            online = role == 'self' and running or true,
            direct = route.next_hop_ipv4 == 'DIRECT',
            next_hop_ipv4 = route.next_hop_ipv4,
            next_hop_hostname = route.next_hop_hostname,
            path_len = route.path_len or 0,
            path_latency_ms = route.path_latency or 0,
            latency_ms = latency,
            tunnel = peer and peer.tunnel or '',
            nat = peer and peer.nat or '',
            cost = peer and peer.cost or '',
            peer_tx = peer and peer.tx or '',
            peer_rx = peer and peer.rx or '',
            peer_tx_bytes = peer and peer.tx_bytes or nil,
            peer_rx_bytes = peer and peer.rx_bytes or nil,
            version = route.version or ''
        }
    end

    local nodes = {}
    local have_self = false
    local center_node = nil
    for _, route in ipairs(routes) do
        local role = 'node'
        if route.is_self then
            role = 'self'
            have_self = true
        elseif center and route.ip == center.ip then
            role = 'relay'
        end
        local item = build_node(route, role)
        if role == 'relay' then
            center_node = item
        end
        nodes[#nodes + 1] = item
    end

    if not have_self and node.ipv4 ~= nil and node.ipv4 ~= '' then
        nodes[#nodes + 1] = {
            key = 'self:' .. node.ip,
            ipv4 = node.ipv4,
            ip = node.ip,
            hostname = device_name ~= '' and device_name or (node.hostname or ''),
            serial = device_serial ~= '' and device_serial or (node.hostname or ''),
            proxy_cidrs = (trim(node.proxy_cidrs):gsub('^-$', '')),
            role = 'self',
            online = running,
            direct = true,
            next_hop_ipv4 = '-',
            next_hop_hostname = 'Local',
            path_len = 0,
            path_latency_ms = 0,
            latency_ms = 0,
            tunnel = '',
            nat = node.stun_type or '',
            cost = 'Local',
            version = core_version()
        }
    end

    if not center_node then
        local peer_center = nil
        for _, peer in ipairs(peers) do
            if not peer.local_node then
                if not peer_center then
                    peer_center = peer
                end
                if (relay_cfg.virtual_ip ~= '' and peer.ip == relay_cfg.virtual_ip)
                    or (relay_cfg.hostname ~= '' and peer.hostname == relay_cfg.hostname) then
                    peer_center = peer
                    break
                end
            end
        end
        if peer_center then
            center_node = {
                key = 'relay:' .. (peer_center.ip ~= '' and peer_center.ip or peer_center.hostname),
                ipv4 = peer_center.ipv4,
                ip = peer_center.ip,
                hostname = peer_center.hostname,
                proxy_cidrs = '',
                role = 'relay',
                online = true,
                direct = true,
                next_hop_ipv4 = 'DIRECT',
                next_hop_hostname = 'DIRECT',
                path_len = 1,
                path_latency_ms = peer_center.latency_ms or 0,
                latency_ms = peer_center.latency_ms,
                tunnel = peer_center.tunnel,
                nat = peer_center.nat,
                cost = peer_center.cost,
                peer_tx = peer_center.tx,
                peer_rx = peer_center.rx,
                peer_tx_bytes = peer_center.tx_bytes,
                peer_rx_bytes = peer_center.rx_bytes,
                version = ''
            }
            nodes[#nodes + 1] = center_node
        end
    end

    -- 中继节点未在路由/peer 中出现时, 仍按 /etc/config/easytier 的 peeradd 生成离线占位节点
    if not center_node and (relay_cfg.peeradd ~= '' or relay_cfg.virtual_ip ~= '') then
        local ip = relay_cfg.peeradd ~= '' and relay_cfg.peeradd or relay_cfg.virtual_ip
        local ipv4 = ip
        if relay_cfg.peeradd == '' and relay_cfg.virtual_ip ~= '' and relay_cfg.prefix ~= '' then
            ipv4 = relay_cfg.virtual_ip .. '/' .. relay_cfg.prefix
        end
        center_node = {
            key = 'relay:' .. ip,
            ipv4 = ipv4,
            ip = ip,
            virtual_ip = relay_cfg.virtual_ip,
            hostname = relay_cfg.peeradd,
            proxy_cidrs = '',
            role = 'relay',
            online = false,
            direct = false,
            next_hop_ipv4 = '',
            next_hop_hostname = '',
            path_len = 0,
            path_latency_ms = 0,
            latency_ms = nil,
            tunnel = '',
            nat = '',
            cost = '',
            peer_tx = '',
            peer_rx = '',
            peer_tx_bytes = nil,
            peer_rx_bytes = nil,
            peeradd = relay_cfg.peeradd,
            version = ''
        }
        nodes[#nodes + 1] = center_node
    end

    if center_node then
        center_node.peeradd = relay_cfg.peeradd
        -- 中继节点地址直接显示 /etc/config/easytier 的 peeradd 原值, 不使用路由中的 hostname
        if relay_cfg.peeradd ~= '' then
            center_node.virtual_ip = center_node.virtual_ip or center_node.ipv4 or center_node.ip or ''
            center_node.hostname = relay_cfg.peeradd
            center_node.ip = relay_cfg.peeradd
            center_node.ipv4 = relay_cfg.peeradd
        end
    end

    local role_order = { self = 1, relay = 2, node = 3 }
    table.sort(nodes, function(a, b)
        local ra, rb = role_order[a.role] or 9, role_order[b.role] or 9
        if ra ~= rb then
            return ra < rb
        end
        if a.ip ~= b.ip then
            return a.ip < b.ip
        end
        return a.hostname < b.hostname
    end)

    local status = 'normal'
    if not enabled then
        status = 'disabled'
    elseif not running then
        status = 'stopped'
    elseif not has_peer then
        status = 'disconnected'
    end

    local stats = read_interface_stats(tun_device_name())

    return {
        available = running,
        enabled = enabled,
        running = running,
        connected = has_peer,
        status = status,
        core_version = core_version(),
        device_name = device_name ~= '' and device_name or (node.hostname or ''),
        serial = device_serial ~= '' and device_serial or (node.hostname or ''),
        node = node,
        center = center_node,
        relay = relay_cfg,
        nodes = nodes,
        peers = peers,
        routes = routes,
        traffic = stats,
        apply = read_apply_state(),
        checked_at = os.time()
    }
end

-- 获取本机 EasyTier 组网配置(只读展示, 配置由中继平台下发)
function M.getRelaySettings(params)
    local relay_cfg = get_relay_target()
    local peers = relay_cfg.peers
    local remote_ip, remote_port = '', 0
    local protocols = {}
    for _, peer in ipairs(peers) do
        local proto, host, port = peer:match('^(%a+)://%[([^%]]+)%]:(%d+)$')
        if not proto then
            proto, host, port = peer:match('^(%a+)://([^:]+):(%d+)$')
        end
        if proto then
            protocols[#protocols + 1] = proto
            if remote_ip == '' then
                remote_ip = host or ''
                remote_port = tonumber(port) or 0
            end
        end
    end

    local tun = tun_device_name()
    local stats = read_interface_stats(tun)
    local hostname = uci_option('desvice_name')
    if hostname == '' then
        hostname = local_device_name()
    end

    return {
        enabled = uci_option('enabled') ~= '0',
        network_name = uci_option('network_name'),
        has_secret = uci_option('network_secret') ~= '',
        ipaddr = uci_option('ipaddr'),
        mask = uci_option('interface_netmask'),
        hostname = hostname,
        instance_name = uci_option('instance_name'),
        peers = peers,
        remote_ip = remote_ip,
        remote_port = remote_port,
        protocol = table.concat(protocols, '/'),
        relay_ip = relay_cfg.peeradd,
        relay_hostname = relay_cfg.hostname,
        relay_endpoint = relay_cfg.peeradd,
        relay_port = remote_port,
        relay_peeradd = relay_cfg.peeradd,
        relay_virtual_ip = relay_cfg.virtual_ip,
        default_protocol = uci_option('default_protocol'),
        proxy_networks = uci_list('proxy_network'),
        check = uci_option('check') == '1',
        checkip = uci_list('checkip'),
        listenermode = uci_option('listenermode'),
        rpc_portal = uci_option('rpc_portal'),
        web_enabled = uci_option('web_enabled') == '1',
        tunname = tun,
        apply = read_apply_state(),
        traffic = stats,
        core_version = core_version(),
        checked_at = os.time()
    }
end

return M
