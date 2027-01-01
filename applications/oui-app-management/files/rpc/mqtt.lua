local M = {}

local uci = require 'eco.uci'
local cjson = require 'cjson'

local UCI_PKG = 'mqtt-client'
local UCI_SEC = 'mqtt'
local SERVICE = '/etc/init.d/mqtt-client'

-- 守护进程写入的运行状态(键值对): state/last_ok/last_ts/reporting/broker
local STATE_FILE = '/var/run/mqtt/mqtt-client.state'
-- 客户端日志文件, 由 mqtt-client 脚本写入
local LOG_FILE = '/var/log/mqtt.log'
local LOG_FILE_OLD = '/var/log/mqtt.log.1'
local LOG_LIMIT = 200

-- 服务器控制指令历史数据库, 与 mqtt-client 的 cmd_db 默认值保持一致
local CMD_DB_DEFAULT = '/opt/db/mqtt-commands.db'
local CMD_LIMIT_DEFAULT = 50
local CMD_LIMIT_MAX = 100
local CMD_SCHEMA = [[
CREATE TABLE IF NOT EXISTS commands (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    ts INTEGER NOT NULL,
    cmd_id TEXT NOT NULL UNIQUE,
    action TEXT NOT NULL,
    params TEXT NOT NULL,
    result TEXT NOT NULL,
    error TEXT
);
CREATE INDEX IF NOT EXISTS idx_commands_ts ON commands(ts);
]]

local function trim(value)
    return tostring(value or ''):match('^%s*(.-)%s*$')
end

local function exec(command)
    local pp = io.popen(command)
    if not pp then
        return ''
    end
    local data = pp:read('*a') or ''
    pp:close()
    return data
end

-- 单引号包裹 shell 参数, 内部的单引号按 shell 规则转义
local function shell_quote(value)
    return "'" .. tostring(value or ''):gsub("'", "'\\''") .. "'"
end

-- 读取命令历史数据库路径; 置空或非法时返回空串表示不启用
local function cmd_db_path(c)
    local value = c:get(UCI_PKG, UCI_SEC, 'cmd_db')
    if value == nil then
        value = CMD_DB_DEFAULT
    end
    value = trim(value)
    if value == '' or not value:match('^/[%w%._/%-]+$') then
        return ''
    end
    return value
end

local function parse_kv(path)
    local file = io.open(path, 'r')
    if not file then
        return nil
    end

    local data = file:read('*a') or ''
    file:close()

    local result = {}
    for key, value in data:gmatch('([%w_]+)=([^\n]*)') do
        result[key] = trim(value)
    end
    return result
end

-- 查询 mqtt-client 是否有 procd 实例在运行
local function service_running()
    local out = exec([[ubus call service list '{"name":"mqtt-client"}' 2>/dev/null | jsonfilter -e '@["mqtt-client"].instances[*].running' 2>/dev/null]])
    return out:find('true', 1, true) ~= nil
end

-- 总开关, 兼容旧配置的 enabled 字段
local function enable_value(c)
    local value = c:get(UCI_PKG, UCI_SEC, 'enable')
    if value == nil then
        value = c:get(UCI_PKG, UCI_SEC, 'enabled')
    end
    return value ~= '0'
end

local function valid_addr(addr)
    if addr == '' or #addr > 253 then
        return false
    end
    return addr:match('^[%w%.%-:]+$') ~= nil
end

-- 聚合服务器IP(openmptcprouter.vps.ip)未设置时同步为管理平台地址
local function sync_aggregate_server_ip(server_ip)
    local current = trim(exec('uci -q get openmptcprouter.vps.ip 2>/dev/null'))
    if current ~= '' then
        return
    end
    exec(string.format(
        'uci -q delete openmptcprouter.vps.ip >/dev/null 2>&1; '
        .. 'uci -q add_list openmptcprouter.vps.ip=%s >/dev/null 2>&1; '
        .. 'uci -q commit openmptcprouter >/dev/null 2>&1',
        shell_quote(server_ip)))
end

-- 读取 /etc/config/port 中的端口配置, 缺失或非法时返回默认值
local function port_option(section, default)
    local value = tonumber(trim(exec('uci -q get port.' .. section .. '.port 2>/dev/null')))
    if value and value >= 1 and value <= 65535 then
        return value
    end
    return default
end

-- 组网服务器地址(easytier.@easytier[0].peeradd)未设置时同步为管理平台地址
local function sync_relay_server_ip(server_ip)
    local current = trim(exec('uci -q get easytier.@easytier[0].peeradd 2>/dev/null'))
    if current ~= '' then
        return
    end
    if trim(exec('uci -q get easytier.@easytier[0] 2>/dev/null')) == '' then
        return
    end
    local host = server_ip
    if host:find(':', 1, true) then
        host = '[' .. host .. ']'
    end
    local relay_port = port_option('relay', 65010)
    exec(string.format(
        'uci -q delete easytier.@easytier[0].peeradd >/dev/null 2>&1; '
        .. 'uci -q add_list easytier.@easytier[0].peeradd=%s >/dev/null 2>&1; '
        .. 'uci -q add_list easytier.@easytier[0].peeradd=%s >/dev/null 2>&1; '
        .. 'uci -q commit easytier >/dev/null 2>&1; '
        .. '[ ! -x /etc/hotplug.d/iface/99-easytier-route ] || '
        .. '/etc/hotplug.d/iface/99-easytier-route --sync-relay-routes >/dev/null 2>&1',
        shell_quote('tcp://' .. host .. ':' .. tostring(relay_port)),
        shell_quote('udp://' .. host .. ':' .. tostring(relay_port))))
end

-- eco.uci 的 get 可能返回多个值, 直接 tonumber 会把第二个返回值当成进制参数,
-- 这里先赋值截断为单值再转换
local function get_uint_option(c, name, default)
    local value = c:get(UCI_PKG, UCI_SEC, name)
    return tonumber(value) or default
end

-- 根据状态文件与 procd 状态计算控制通道状态
local function resolve_status(running, interval)
    if not running then
        return 'not_running'
    end

    local state = parse_kv(STATE_FILE)
    if not state or not state.last_ts then
        return 'connecting'
    end

    local code = state.state or ''
    local timestamp = tonumber(state.last_ts) or 0
    -- 超过两个心跳周期未更新视为失效
    local fresh = (os.time() - timestamp) <= (interval * 2 + 30)

    if code == 'no_network' then
        return 'no_network'
    end
    if code == 'starting' or code == 'config_wait' or code == 'connecting' then
        return 'connecting'
    end
    if not fresh then
        return 'failed'
    end
    if code == 'connected' and state.last_ok == '1' then
        return 'connected'
    end
    if code == 'auth_failed' or code == 'cert_error'
        or code == 'unreachable' or code == 'failed' then
        return code
    end
    return 'failed'
end

function M.get_config()
    local c = uci.cursor()
    local sn = trim(c:get(UCI_PKG, UCI_SEC, 'sn'))
    if sn == '' then
        sn = trim(c:get('openmptcprouter', 'settings', 'serial'))
    end

    return {
        -- 管理接口地址, 页面可编辑
        server_ip = trim(c:get(UCI_PKG, UCI_SEC, 'server_ip')),
        server_port = port_option('api', get_uint_option(c, 'server_port', 0)),
        -- MQTT broker 地址, 由服务器下发, 页面只读展示
        host = trim(c:get(UCI_PKG, UCI_SEC, 'host')),
        port = port_option('mqtt', get_uint_option(c, 'port', 65521)),
        interval = get_uint_option(c, 'interval', 30),
        telemetry_interval = get_uint_option(c, 'telemetry_interval', 300),
        sn = sn,
        enable = enable_value(c),
        has_password = trim(c:get(UCI_PKG, UCI_SEC, 'password')) ~= ''
    }
end

function M.save_config(params)
    if type(params) ~= 'table' then
        return -1
    end

    local server_ip = trim(params.server_ip):lower()
    local server_port = tonumber(params.server_port)
    local interval = tonumber(params.interval)
    local enable = params.enable ~= false

    if not valid_addr(server_ip) then
        return -1
    end
    if not server_port or server_port < 1 or server_port > 65535 then
        return -1
    end
    -- 与脚本 normalize_uint(interval, 30, 5, 80) 保持一致
    if not interval or interval < 5 or interval > 80 then
        return -1
    end

    local c = uci.cursor()

    c:set(UCI_PKG, UCI_SEC, 'server_ip', server_ip)
    c:set(UCI_PKG, UCI_SEC, 'interval', tostring(interval))
    c:set(UCI_PKG, UCI_SEC, 'enable', enable and '1' or '0')

    if not c:commit(UCI_PKG) then
        return -1
    end

    -- 管理平台端口统一写入 /etc/config/port, 由端口服务应用并重启相关服务
    local current_port = port_option('api', 0)
    if current_port ~= server_port then
        if trim(exec('uci -q get port.api 2>/dev/null')) == '' then
            exec('uci -q set port.api=client >/dev/null 2>&1')
        end
        exec(string.format(
            'uci -q set port.api.port=%s >/dev/null 2>&1; uci -q commit port >/dev/null 2>&1',
            shell_quote(tostring(server_port))))
    end

    -- 管理平台地址设置后, 聚合服务器IP/组网服务器IP尚未设置时同步为该地址
    sync_aggregate_server_ip(server_ip)
    sync_relay_server_ip(server_ip)

    -- 保存后确保服务处于运行状态: 关闭上报时指令通道仍需常驻
    os.execute(string.format('( %s enable; %s restart ) >/dev/null 2>&1 &', SERVICE, SERVICE))

    return 0
end

function M.get_status()
    local c = uci.cursor()
    local enabled = enable_value(c)
    local interval = get_uint_option(c, 'interval', 30)
    local running = service_running()
    local status = resolve_status(running, interval)

    local state = parse_kv(STATE_FILE) or {}
    local reporting = enabled and status == 'connected' and state.reporting == '1'
    local reason = ''
    if status ~= 'connected' then
        reason = trim(state.reason or '')
        if reason == '' then
            if status == 'no_network' then
                reason = 'no_route'
            elseif status == 'auth_failed' then
                reason = 'auth'
            elseif status == 'cert_error' then
                reason = 'cert'
            elseif status == 'unreachable' then
                reason = 'unreachable'
            elseif status == 'failed' then
                reason = 'failed'
            end
        end
    end

    return {
        enable = enabled,
        running = running,
        status = status,
        connected = status == 'connected',
        reporting = reporting,
        broker = state.broker or '',
        reason = reason
    }
end

-- 只读取文件末尾的一段, 避免每次全量读取(日志单文件上限 1MB)
local TAIL_BYTES = 64 * 1024

local function read_tail(path, max_bytes)
    local file = io.open(path, 'rb')
    if not file then
        return {}
    end

    local size = file:seek('end') or 0
    local start = math.max(0, size - max_bytes)
    file:seek('set', start)
    local data = file:read('*a') or ''
    file:close()

    local lines = {}
    for line in data:gmatch('[^\n]+') do
        lines[#lines + 1] = line
    end
    -- 从中间截断时第一行可能不完整, 丢弃
    if start > 0 and #lines > 0 then
        table.remove(lines, 1)
    end
    return lines
end

-- 日志没有级别字段, 按关键字归类
local function classify_level(message)
    local text = message:lower()
    if text:find('failed', 1, true) or text:find('lost', 1, true)
        or text:find('error', 1, true) or text:find('invalid', 1, true) then
        return 'error'
    end
    if text:find('waiting', 1, true) or text:find('retry', 1, true)
        or text:find('not ready', 1, true) or text:find('refreshed', 1, true) then
        return 'warn'
    end
    return 'info'
end

-- 解析日志行, 返回按时间正序的条目
local function parse_lines(lines)
    local entries = {}
    for _, line in ipairs(lines) do
        local time, message = line:match('^(%d%d%d%d%-%d%d%-%d%d %d%d:%d%d:%d%d) (.*)$')
        if time then
            entries[#entries + 1] = {
                time = time,
                level = classify_level(message),
                message = message
            }
        end
    end
    return entries
end

function M.get_logs()
    -- 只读当前日志尾部; 64KB 通常足够数百行, 远大于 LOG_LIMIT
    local logs = parse_lines(read_tail(LOG_FILE, TAIL_BYTES))

    -- 当前文件尾部不足 LOG_LIMIT 条时, 再从轮转文件中补读一段
    if #logs < LOG_LIMIT then
        local old = parse_lines(read_tail(LOG_FILE_OLD, TAIL_BYTES))
        for i = #old, 1, -1 do
            table.insert(logs, 1, old[i])
        end
    end

    -- 只保留最后 LOG_LIMIT 条, 最早的在前, 最新的在最后
    if #logs > LOG_LIMIT then
        local trimmed = {}
        for i = #logs - LOG_LIMIT + 1, #logs do
            trimmed[#trimmed + 1] = logs[i]
        end
        logs = trimmed
    end

    return logs
end

-- 读取服务器控制指令历史(最新在前), 数据库不可用或损坏时返回空表
function M.get_commands(params)
    local c = uci.cursor()
    local path = cmd_db_path(c)
    if path == '' then
        return {}
    end

    local limit = tonumber(params and params.limit) or CMD_LIMIT_DEFAULT
    if limit < 1 then
        limit = CMD_LIMIT_DEFAULT
    elseif limit > CMD_LIMIT_MAX then
        limit = CMD_LIMIT_MAX
    end

    -- 数据库尚未创建时直接返回, 避免 sqlite3 创建空库
    local probe = io.open(path, 'r')
    if not probe then
        return {}
    end
    probe:close()

    local sql = string.format(
        'SELECT id, ts, cmd_id, stage, action, params, result, error, elapsed_ms '
        .. 'FROM commands ORDER BY id DESC LIMIT %d;', limit)
    -- 保留 stderr 用于区分"库损坏"与临时忙等
    local out = trim(exec(string.format('sqlite3 -readonly -json %s %s 2>&1',
        shell_quote(path), shell_quote(sql))))
    if out == '' then
        return {}
    end

    local ok, rows = pcall(cjson.decode, out)
    if not ok or type(rows) ~= 'table' then
        local lower = out:lower()
        if lower:find('not a database', 1, true) or lower:find('malformed', 1, true) then
            -- 数据库损坏: 旧文件按时间戳归档, 重建空库
            os.execute(string.format('mv -f %s %s.corrupt.%d 2>/dev/null',
                shell_quote(path), shell_quote(path), os.time()))
            exec(string.format('sqlite3 %s %s 2>/dev/null',
                shell_quote(path), shell_quote('PRAGMA journal_mode=DELETE;' .. CMD_SCHEMA)))
        end
        return {}
    end

    for _, row in ipairs(rows) do
        row.ts = tonumber(row.ts) or 0
        row.time = os.date('%Y-%m-%d %H:%M:%S', row.ts)
        -- sqlite3 -json 的 NULL 会解码成 cjson.null, 统一成空串
        for _, key in ipairs({ 'cmd_id', 'stage', 'action', 'params', 'result', 'error' }) do
            if type(row[key]) ~= 'string' then
                row[key] = ''
            end
        end
        -- received 前缀的记录都按"收到指令"展示, 包含重复收到的 received_dup_xxx 记录
        if row.stage:sub(1, 8) == 'received' then
            row.stage = 'received'
        else
            row.stage = 'finished'
        end
        -- 旧记录没有耗时, 保持 nil 由前端省略
        row.elapsed_ms = tonumber(row.elapsed_ms)
    end
    return rows
end

-- 服务器公告文件, 由 MQTT 动作 announcement_set 写入
local ANNOUNCEMENT_FILE = '/etc/oui-announcements.json'
local ANNOUNCEMENT_MAX = 10

-- 读取服务器公告(按发布时间倒序), 文件不存在或损坏时返回空列表
function M.get_announcements()
    local file = io.open(ANNOUNCEMENT_FILE, 'r')
    if not file then
        return { items = {} }
    end
    local data = file:read('*a') or ''
    file:close()

    local ok, decoded = pcall(cjson.decode, data)
    if not ok or type(decoded) ~= 'table' or type(decoded.items) ~= 'table' then
        return { items = {} }
    end

    local items = {}
    for _, item in ipairs(decoded.items) do
        if #items >= ANNOUNCEMENT_MAX then
            break
        end
        if type(item) == 'table' then
            local content = trim(item.content)
            if content ~= '' then
                items[#items + 1] = {
                    id = tostring(item.id or ''),
                    content = content,
                    created_at = tonumber(item.created_at) or 0
                }
            end
        end
    end
    table.sort(items, function(a, b)
        if a.created_at == b.created_at then
            return a.id > b.id
        end
        return a.created_at > b.created_at
    end)
    return { items = items }
end

return M
