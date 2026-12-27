local M = {}

local uci = require 'eco.uci'
local log = require 'log'
local ubus = require 'eco.ubus'

-- log
log.level = 'trace'
log.usecolor = true
log.outfile = '/var/log/mode.log'

-- 异步执行命令
local function exec_async(command)
    log.info('cmd async', command)
    os.execute(string.format("( %s ) >/dev/null 2>/dev/null &", command))
end

local function exec(command)
    local pp = io.popen(command)
    local data = pp:read("*a")
    pp:close()
    return (data or ''):gsub("[\r\n]+$", "")
end

local function trim(s)
    if s == nil then
        return ''
    end
    return tostring(s):gsub('^%s+', ''):gsub('%s+$', '')
end

-- 从 sysfs 中读取网口设备名（兼容未激活的接口）
local function get_device_from_sysfs(c, channel)
    -- 优先从 sim 配置获取 USB 路径（与 wan.lua 中 get_sim_device 逻辑相同）
    local usb = c:get('sim', channel, 'usb')
    usb = trim(usb)
    if usb ~= '' then
        local net_dir = trim(exec(string.format(
            "find '%s' -maxdepth 2 -type d -name net 2>/dev/null | head -n 1 | tr -d '\\r\\n'",
            usb:gsub("'", [['"'"']])
        )))
        local device = trim(exec(string.format(
            "ls '%s' 2>/dev/null | head -n 1 | tr -d '\\r\\n'",
            net_dir ~= '' and net_dir or '/nonexistent'
        )))
        if device ~= '' then
            return device
        end
    end

    -- 无可用物理网口时返回空串
    return ''
end

local function get_channel_iface(ubus_conn, channel)
    if not channel then
        return ''
    end

    -- 优先通过 ubus 获取活跃接口的设备名
    if ubus_conn then
        local status, err = ubus_conn:call('network.interface.' .. channel, 'status', {})
        if status and type(status) == 'table' then
            local device = tostring(status.device or status.l3_device or '')
            if device ~= '' then
                return device
            end
        end
    end

    -- ubus 失败时回退到 sysfs/UCI 读取（兼容未激活/未插卡的接口）
    local c = uci.cursor()
    return get_device_from_sysfs(c, channel)
end


-- 获取所有可用链路
function M.getAllChannel()
    local c = uci.cursor()
    local channel_names = {}

    c:foreach('network', 'interface', function(section)
        if section['.name'] ~= nil then
            channel_names[#channel_names + 1] = tostring(section['.name'])
        end
    end)

    local channels = {}
    local ubus_conn = ubus.connect()

    for _, channel in ipairs(channel_names) do
        channels[#channels + 1] = {
            name = channel,
            iface = get_channel_iface(ubus_conn, channel)
        }
    end

    if ubus_conn then
        ubus_conn:close()
    end

    log.info('get all channel:', table.concat(channel_names, ','))
    return channels
end


-- 获取工作模式
function M.getMode()
    local c = uci.cursor()
    local mode = c:get('global', 'global', 'mode')
    log.info('get mode:', mode)
    return mode
end

-- 设置工作模式
function M.setMode(params)
    log.info('set mode:', params.mode)
    if params == nil or params.mode == nil then
        return -1
    end
    local mode = tostring(params.mode)
    local c = uci.cursor()
    c:set('global', 'global', 'mode', mode)
    c:commit('global')

    exec_async('/etc/init.d/openmptcprouter-vps restart')
end

-- 获取单卡模式所用链路
function M.getSingleChannel()
    local c = uci.cursor()
    local channel = c:get('global', 'single', 'channel')
    log.info('get single channel:', channel)
    return channel
end

-- 设置单卡模式所用链路
function M.setSingleChannel(params)
    log.info('set single channel:', params.channel)
    if params == nil or params.channel == nil then
        return -1
    end

    local channel = tostring(params.channel)
    local c = uci.cursor()
    c:set('global', 'single', 'channel', channel)
    c:commit('global')
    exec_async('/etc/init.d/openmptcprouter-vps restart')
end

-- 获取负载均衡权重
function M.getBalanceWeights()
    local c = uci.cursor()
    local section = 'balance'
    local weights = {}

    c:foreach('global', 'balance', function(s)
        for k, v in pairs(s) do
            if k:match('_weight$') then
                local channel = k:gsub('_weight$', '')
                weights[channel] = tonumber(v) or 0
            end
        end
    end)

    -- 如果 foreach 没拿到数据 (比如 section 类型不是 balance 或者 section 不存在)
    -- 尝试直接根据 section 名获取
    if next(weights) == nil then
        local options = c:get_all('global', section)
        if options then
            for k, v in pairs(options) do
                if k:match('_weight$') then
                    local channel = k:gsub('_weight$', '')
                    weights[channel] = tonumber(v) or 0
                end
            end
        end
    end

    log.info('get balance weights count:', #weights)
    return weights
end

-- 设置负载均衡权重
function M.setBalanceWeight(params)
    if params == nil or params.weights == nil then
        return -1
    end

    local c = uci.cursor()
    local section = 'balance'

    -- 如果 section 不存在则创建
    if not c:get('global', section) then
        c:set('global', section, 'balance')
    end

    for channel, weight in pairs(params.weights) do
        local option = tostring(channel) .. '_weight'
        c:set('global', section, option, tostring(weight))
        log.info('set balance weight:', channel, weight)
    end

    c:commit('global')
    exec_async('/etc/init.d/openmptcprouter-vps restart')
    return 0
end

-- 将 mwan3 接口 id 按 mmx_mask 位映射为 conntrack mark 值（与 lib/mwan3 中 mwan3_id2mask 一致）
local function mwan3_id_to_mask(id, mask)
    local bit_val = 0
    local result = 0
    for bit = 0, 31 do
        if ((mask >> bit) & 1) == 1 then
            if ((id >> bit_val) & 1) == 1 then
                result = result | (1 << bit)
            end
            bit_val = bit_val + 1
        end
    end
    return result
end

-- 读取 /etc/config/mwan3 接口顺序并生成 mark -> 链路名 映射
local function get_mwan3_channel_marks()
    local c = uci.cursor()
    local mask_str = tostring(c:get('mwan3', 'globals', 'mmx_mask') or '0x3F00')
    local mmx_mask = tonumber(mask_str:gsub('^0[xX]', ''), 16) or 0x3F00
    local marks = {}
    local mark_count = 0
    local id = 0

    c:foreach('mwan3', 'interface', function(section)
        local name = section['.name'] or section.name
        if name and tostring(name) ~= '' then
            id = id + 1
            local mark = mwan3_id_to_mask(id, mmx_mask)
            if mark ~= 0 and marks[mark] == nil then
                marks[mark] = tostring(name)
                mark_count = mark_count + 1
            end
        end
    end)

    log.info('getIfContrackCnt: mwan3 mmx_mask=', string.format('0x%x', mmx_mask), ' marks=', mark_count)
    return mmx_mask, marks
end

-- 获取某个网口上的连接数以及总连接数
function M.getIfContrackCnt(params)
    if not params then
        log.warn('getIfContrackCnt: params is nil')
        return 0
    end

    local channels = nil
    if type(params.channels) == 'table' then
        channels = params.channels
    elseif params.channel ~= nil then
        channels = { params.channel }
    end

    if not channels or #channels == 0 then
        log.warn('getIfContrackCnt: no channels')
        return 0
    end

    log.info('getIfContrackCnt channels:', table.concat(channels, ','))

    local requested = {}
    local requested_order = {}
    local by_channel = {}
    for _, channel in ipairs(channels) do
        local name = tostring(channel)
        if name ~= '' then
            if not requested[name] then
                requested[name] = true
                requested_order[#requested_order + 1] = name
            end
            by_channel[name] = 0
        end
    end

    -- 优先按 mwan3 conntrack mark 归属链路，避免接口 IP 配置与实际地址不一致导致漏算/误算
    local mmx_mask, mark_to_channel = get_mwan3_channel_marks()
    local mark_to_requested = {}
    local use_mark = false
    for mark, name in pairs(mark_to_channel) do
        if requested[name] then
            mark_to_requested[mark] = name
            use_mark = true
        end
    end

    -- 缺少 mwan3 配置时回退到按接口 IPv4 匹配
    local ip_to_channels = {}
    if not use_mark then
        local ubus_conn = ubus.connect()
        local channel_ip = {}
        if ubus_conn then
            for _, name in ipairs(requested_order) do
                local ok, status = pcall(ubus_conn.call, ubus_conn, 'network.interface.' .. name, 'status', {})
                if ok and status and type(status) == 'table' then
                    local ipv4 = status['ipv4-address']
                    if type(ipv4) == 'table' and ipv4[1] and ipv4[1].address then
                        channel_ip[name] = tostring(ipv4[1].address)
                    end
                end
            end
            ubus_conn:close()
        end
        for name, ip in pairs(channel_ip) do
            if not ip_to_channels[ip] then
                ip_to_channels[ip] = { name }
            else
                ip_to_channels[ip][#ip_to_channels[ip] + 1] = name
            end
        end
    end

    local file = io.open('/proc/net/nf_conntrack', 'r')
    if not file then
        if type(params.channels) == 'table' then
            return { total = 0, all_total = 0, others = 0, by_channel = {} }
        end
        return 0
    end

    local all_total = 0

    for line in file:lines() do
        -- 排除异常连接
        if line:find('%[UNREPLIED%]') then
            goto continue
        end
        -- 排除ping: 链路健康检测icmp,非用户业务流量
        if line:find('icmp') then
            goto continue
        end

        all_total = all_total + 1

        if use_mark then
            local mark_value = tonumber(line:match('mark=(%d+)') or '') or 0
            local channel = mark_to_requested[mark_value & mmx_mask]
            if channel then
                by_channel[channel] = (by_channel[channel] or 0) + 1
            end
        else
            local touched = {}
            for ip in line:gmatch('src=([%d%.]+)') do
                if ip_to_channels[ip] then
                    for _, channel in ipairs(ip_to_channels[ip]) do
                        touched[channel] = true
                    end
                end
            end
            for ip in line:gmatch('dst=([%d%.]+)') do
                if ip_to_channels[ip] then
                    for _, channel in ipairs(ip_to_channels[ip]) do
                        touched[channel] = true
                    end
                end
            end
            for channel, _ in pairs(touched) do
                by_channel[channel] = (by_channel[channel] or 0) + 1
            end
        end
        ::continue::
    end

    file:close()

    local selected_total = 0
    for _, channel in ipairs(requested_order) do
        selected_total = selected_total + (tonumber(by_channel[channel] or 0) or 0)
    end

    if type(params.channels) == 'table' then
        local others = all_total - selected_total
        if others < 0 then
            others = 0
        end

        local detail = {}
        for _, channel in ipairs(requested_order) do
            detail[#detail + 1] = channel .. '=' .. tostring(by_channel[channel] or 0)
        end
        log.info('getIfContrackCnt result: mode=', use_mark and 'mark' or 'ip', ' total=', selected_total,
            ' all_total=', all_total, ' others=', others, ' detail=', table.concat(detail, ','))
        return { total = selected_total, all_total = all_total, others = others, by_channel = by_channel }
    end

    local single = tostring(params.channel or channels[1])
    log.info('getIfContrackCnt result: mode=', use_mark and 'mark' or 'ip', ' channel=', single,
        ' count=', tonumber(by_channel[single] or 0) or 0)
    return tonumber(by_channel[single] or 0) or 0
end

return M
