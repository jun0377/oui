local M = {}

local cjson = require 'cjson'

local STATUS_FILE = '/var/run/tcp-probe/status.jsonl'
local DB_DIR = '/opt/db/tcp-probe'

local function exec(command)
    local pp = io.popen(command)
    if not pp then
        return ''
    end
    local data = pp:read('*a') or ''
    pp:close()
    return data
end

local function trim(value)
    return tostring(value or ''):match('^%s*(.-)%s*$')
end

local function uci_enabled()
    local out = trim(exec('uci -q get tcp-probe.config.enable 2>/dev/null'))
    if out == '' then
        return true
    end
    return out ~= '0'
end

local function service_running()
    local out = trim(exec('pidof tcp-probe 2>/dev/null'))
    return out ~= ''
end

local function configured_interfaces()
    local out = trim(exec('uci -q get tcp-probe.config.interfaces 2>/dev/null'))
    local list = {}
    local seen = {}
    for item in out:gmatch('%S+') do
        if item:match('^[%w_%-]+$') and item ~= 'omrvpn' and not seen[item] then
            seen[item] = true
            list[#list + 1] = item
        end
    end
    return list
end

local function network_devices()
    local devices = {}
    local file = io.open('/etc/config/network', 'r')
    if not file then
        return devices
    end
    local iface = nil
    for line in file:lines() do
        local cfg = line:match('^config%s+([%w_%-]+)')
        if cfg then
            if cfg == 'interface' then
                iface = line:match("^config%s+interface%s+['\"]?([%w_%-]+)")
            else
                iface = nil
            end
        elseif iface then
            local dev = line:match("^%s*option%s+device%s+['\"]?([%w_%-/]+)")
                or line:match("^%s*option%s+ifname%s+['\"]?([%w_%-/]+)")
            if dev and not devices[iface] then
                devices[iface] = dev
            end
        end
    end
    file:close()
    return devices
end

-- 当前链路探测实时状态（来自 tcp-probe 守护进程写入的 JSONL）
function M.status(params)
    local enabled = uci_enabled()
    local running = service_running()
    local probes = {}
    local seen = {}
    if enabled then
        local file = io.open(STATUS_FILE, 'r')
        if file then
            for line in file:lines() do
                line = line:match('^%s*(.-)%s*$')
                if line:sub(1, 1) == '{' and line:sub(-1) == '}' then
                    local ok, obj = pcall(cjson.decode, line)
                    if ok and type(obj) == 'table' then
                        if obj.name then
                            seen[obj.name] = true
                        end
                        probes[#probes + 1] = obj
                    end
                end
            end
            file:close()
        end
        -- 已配置但当前未在线/未探测的接口也补齐离线占位，供页面绘制对应链路图表
        local devices = network_devices()
        for _, iface in ipairs(configured_interfaces()) do
            if not seen[iface] then
                seen[iface] = true
                probes[#probes + 1] = {
                    name = iface,
                    iface = iface,
                    device = devices[iface] or '',
                    family = 'ipv4',
                    state = 'down',
                    loss_pct = 0.0,
                    servers = {},
                    ts = 0,
                    configured = true,
                    unprobeable = not running
                }
            end
        end
    end
    return {
        updated = os.time(),
        enabled = enabled,
        running = running,
        probes = probes
    }
end

-- 启用/关闭调试探测：关闭后停止 tcp-probe 进程；开机由 init 脚本 boot() 重置为关闭
function M.control(params)
    local enable = params and params.enable
    local on = (enable == true or enable == 1 or enable == '1' or enable == 'true')
    local val = on and '1' or '0'
    exec("uci -q set tcp-probe.config.enable='" .. val .. "' && uci -q commit tcp-probe")
    if on then
        os.execute('/etc/init.d/tcp-probe enable >/dev/null 2>&1; /etc/init.d/tcp-probe start >/dev/null 2>&1')
    else
        -- 保留 rc.d 链接，确保下次开机仍会执行 boot() 将开关重置为关闭
        os.execute('/etc/init.d/tcp-probe enable >/dev/null 2>&1; /etc/init.d/tcp-probe stop >/dev/null 2>&1')
    end
    return { enabled = on, running = service_running() }
end

-- 单链路历史采样（读取 /opt/db/tcp-probe/<link>.db）
function M.history(params)
    local link = tostring(params and params.link or '')
    if not link:match('^[%w_%-]+$') then
        return { link = link, samples = {} }
    end
    local limit = tonumber(params and params.limit or 1000) or 1000
    if limit < 1 then
        limit = 1
    end
    if limit > 5000 then
        limit = 5000
    end
    -- 增量拉取：传入 since(秒) 时只返回比它更新的采样，降低页面轮询时的 RPC/CPU 开销
    local since = tonumber(params and params.since or 0) or 0
    local where = ''
    if since > 0 then
        where = ' WHERE ts > ' .. string.format('%d', math.floor(since))
    end
    local db = DB_DIR .. '/' .. link .. '.db'
    local db_file = io.open(db, 'r')
    if not db_file then
        return { link = link, samples = {} }
    end
    db_file:close()
    local sql = 'SELECT ts,state,rtt_ms,rtt_ewma_ms,jitter_ms,loss_pct,retrans,unacked,cwnd,mss,pacing_mbps FROM samples' .. where .. ' ORDER BY id DESC LIMIT ' .. string.format('%d', limit) .. ';'
    local out = exec("sqlite3 -json '" .. db:gsub("'", "'\\''") .. "' \"" .. sql .. '" 2>/dev/null')
    local ok, data = pcall(cjson.decode, out)
    if not ok or type(data) ~= 'table' then
        data = {}
    end
    return { link = link, samples = data }
end

return M
