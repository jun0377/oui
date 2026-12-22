local M = {}

local cjson = require 'cjson'
local file = require 'eco.file'

local VERSION_FILE = '/etc/version'
local STATUS_FILE = '/tmp/ota-status.json'
local OTA_BIN = '/usr/bin/ota-upgrade'

local function exec(command)
    local pp = io.popen(command .. ' 2>/dev/null')
    if not pp then
        return ''
    end
    local data = pp:read('*a') or ''
    pp:close()
    return (data:gsub('[\r\n]+$', ''))
end

local function read_local_version()
    local result = {
        version = '',
        build_timestamp = '',
        commit = ''
    }

    if not file.access(VERSION_FILE) then
        return result
    end

    local f = io.open(VERSION_FILE, 'r')
    if not f then
        return result
    end
    local data = f:read('*a') or ''
    f:close()

    local ok, decoded = pcall(cjson.decode, data)
    if ok and type(decoded) == 'table' then
        result.version = tostring(decoded.version or '')
        result.build_timestamp = tostring(decoded.build_timestamp or '')
        result.commit = tostring(decoded.commit or '')
    end
    return result
end

-- 取日期部分 YYYYMMDD: 版本号 20261221-113447 / 时间戳 2026.12.21-10:11 均适用
local function date_digits(value)
    local digits = tostring(value or ''):gsub('%D', '')
    return digits:sub(1, 8)
end

-- 检查更新: 仅向服务器查询固件元数据, 不下载固件
function M.check_update()
    local local_info = read_local_version()
    local result = {
        result = 'ok',
        status = 'error',
        local_version = local_info,
        firmware = cjson.null,
        checked_at = os.time(),
        error = ''
    }

    local out = exec(OTA_BIN .. ' latest-json')
    if out == '' then
        result.error = 'network_error'
        return result
    end

    local ok, data = pcall(cjson.decode, out)
    if not ok or type(data) ~= 'table' then
        result.error = 'invalid_response'
        return result
    end
    if data.result ~= 'ok' then
        result.error = tostring(data.reason or 'server_error')
        return result
    end

    local fw = data.firmware
    if type(fw) ~= 'table' then
        result.status = 'no_firmware'
        return result
    end

    local firmware = {
        version = tostring(fw.version or ''),
        filename = tostring(fw.filename or ''),
        md5 = tostring(fw.md5 or ''),
        size = tonumber(fw.size) or 0,
        release_note = tostring(fw.release_note or ''),
        uploaded_at = tonumber(fw.uploaded_at) or 0
    }
    local remote_date = date_digits(firmware.version)
    if remote_date == '' then
        result.error = 'invalid_firmware'
        return result
    end

    result.firmware = firmware
    local local_date = date_digits(local_info.build_timestamp)
    if local_date == '' or remote_date > local_date then
        result.status = 'update_available'
    elseif remote_date == local_date then
        result.status = 'up_to_date'
    else
        result.status = 'server_older'
    end
    return result
end

-- 读取后台 OTA 任务状态
function M.get_status()
    local default = {
        stage = 'idle',
        percent = 0,
        downloaded = 0,
        total = 0,
        version = '',
        mode = '',
        error = '',
        updated_at = 0
    }

    if not file.access(STATUS_FILE) then
        return default
    end
    local f = io.open(STATUS_FILE, 'r')
    if not f then
        return default
    end
    local data = f:read('*a') or ''
    f:close()

    local ok, decoded = pcall(cjson.decode, data)
    if not ok or type(decoded) ~= 'table' then
        return default
    end
    return {
        stage = tostring(decoded.stage or 'idle'),
        percent = tonumber(decoded.percent) or 0,
        downloaded = tonumber(decoded.downloaded) or 0,
        total = tonumber(decoded.total) or 0,
        version = tostring(decoded.version or ''),
        mode = tostring(decoded.mode or ''),
        error = tostring(decoded.error or ''),
        updated_at = tonumber(decoded.updated_at) or 0
    }
end

-- 启动手动远程升级(后台执行), 参数来自 check_update 返回的 firmware 元数据
function M.start_upgrade(params)
    if type(params) ~= 'table' then
        return { result = 'failed', error = 'invalid_params' }
    end

    local version = tostring(params.version or '')
    local md5 = tostring(params.md5 or '')
    local filename = tostring(params.filename or '')
    local size = tonumber(params.size) or 0

    if not version:match('^%d%d%d%d%d%d%d%d%-%d%d%d%d%d%d$') then
        return { result = 'failed', error = 'invalid_params' }
    end
    if #md5 ~= 32 or not md5:match('^[0-9a-f]+$') then
        return { result = 'failed', error = 'invalid_params' }
    end
    if #filename > 160 or not filename:match('^[%w%.%-]+$') then
        return { result = 'failed', error = 'invalid_params' }
    end
    if size <= 0 or size ~= math.floor(size) then
        return { result = 'failed', error = 'invalid_params' }
    end

    local out = exec(string.format(
        "%s start --mode manual --version '%s' --md5 '%s' --filename '%s' --size %d",
        OTA_BIN, version, md5, filename, size))
    if out == '' then
        return { result = 'failed', error = 'start_failed' }
    end

    local ok, decoded = pcall(cjson.decode, out)
    if not ok or type(decoded) ~= 'table' then
        return { result = 'failed', error = 'start_failed' }
    end
    if decoded.result == 'ok' then
        return { result = 'ok' }
    end
    return { result = 'failed', error = tostring(decoded.error or 'start_failed') }
end

return M
