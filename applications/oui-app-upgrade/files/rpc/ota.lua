local M = {}

local cjson = require 'cjson'
local file = require 'eco.file'

local VERSION_FILE = '/etc/version'
local STATUS_FILE = '/tmp/ota-status.json'
local OTA_BIN = '/usr/bin/ota-upgrade'

-- 检查更新的异步结果文件与缓存:
--   LATEST_RAW_FILE  : 后台 `ota-upgrade latest-json` 的输出(仅成功时存在)
--   LATEST_FAIL_FILE : 后台查询失败标记
--   LATEST_LOCK_FILE : 后台任务运行锁(内容为启动时间戳)
--   LATEST_CACHE_FILE: 已整理好的检查结果缓存(带 checked_at)
local LATEST_RAW_FILE = '/tmp/ota-latest.raw'
local LATEST_FAIL_FILE = '/tmp/ota-latest.fail'
local LATEST_LOCK_FILE = '/tmp/ota-latest.lock'
local LATEST_CACHE_FILE = '/tmp/ota-latest.json'
-- 检查结果缓存有效期(秒)与后台任务锁超时时间(秒)
local CHECK_CACHE_TTL = 300
local CHECK_LOCK_TIMEOUT = 120

local function exec(command)
    local pp = io.popen(command .. ' 2>/dev/null')
    if not pp then
        return ''
    end
    local data = pp:read('*a') or ''
    pp:close()
    return (data:gsub('[\r\n]+$', ''))
end

local function read_file(path)
    local f = io.open(path, 'r')
    if not f then
        return nil
    end
    local data = f:read('*a')
    f:close()
    return data
end

local function write_file(path, data)
    local tmp = path .. '.tmp'
    local f = io.open(tmp, 'w')
    if not f then
        return false
    end
    f:write(data)
    f:close()
    os.rename(tmp, path)
    return true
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

-- 将后台 latest-json 输出整理为前端使用的检查结果
local function build_check_result(raw)
    local local_info = read_local_version()
    local result = {
        result = 'ok',
        status = 'error',
        local_version = local_info,
        firmware = cjson.null,
        checked_at = os.time(),
        error = ''
    }

    if not raw or raw == '' then
        result.error = 'network_error'
        return result
    end

    local ok, data = pcall(cjson.decode, raw)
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

local function read_cache()
    local raw = read_file(LATEST_CACHE_FILE)
    if not raw then
        return nil
    end
    local ok, decoded = pcall(cjson.decode, raw)
    if not ok or type(decoded) ~= 'table' then
        return nil
    end
    return decoded
end

local function write_cache(result)
    write_file(LATEST_CACHE_FILE, cjson.encode(result))
end

-- 后台检查任务是否仍在运行; 超时的残留锁自动清理
local function check_job_running()
    local data = read_file(LATEST_LOCK_FILE)
    if not data then
        return false
    end
    local started = tonumber(data:match('%d+') or '') or 0
    if os.time() - started > CHECK_LOCK_TIMEOUT then
        os.remove(LATEST_LOCK_FILE)
        return false
    end
    return true
end

-- 启动后台检查: 不等待网络请求, 立即返回; 结果写入临时文件, 由后续轮询消费
local function start_check_job()
    local tmp = LATEST_RAW_FILE .. '.tmp'
    os.remove(tmp)
    os.remove(LATEST_FAIL_FILE)
    os.remove(LATEST_RAW_FILE)
    write_file(LATEST_LOCK_FILE, tostring(os.time()))

    local cmd = string.format(
        "( %s latest-json > %s 2>/dev/null; " ..
        "if [ -s %s ]; then mv -f %s %s; rm -f %s; " ..
        "else rm -f %s; date +%%s > %s; fi; " ..
        "rm -f %s ) </dev/null >/dev/null 2>&1 &",
        OTA_BIN, tmp, tmp, tmp, LATEST_RAW_FILE, LATEST_FAIL_FILE,
        tmp, LATEST_FAIL_FILE, LATEST_LOCK_FILE)

    local pp = io.popen(cmd, 'r')
    if pp then
        pp:close()
    end
end

local function checking_result()
    return {
        result = 'ok',
        status = 'checking',
        checking = true,
        local_version = read_local_version(),
        firmware = cjson.null,
        checked_at = os.time(),
        error = ''
    }
end

-- 检查更新(异步): 不再在事件循环内同步等待网络请求。
-- 非强制检查优先返回有效缓存; 无有效缓存时启动后台任务并返回 checking,
-- 前端轮询本接口直到拿到最终结果; params.force 为 true 时忽略缓存强制重新检查。
function M.check_update(params)
    local force = type(params) == 'table'
        and (params.force == true or params.force == 1 or params.force == '1' or params.force == 'true')

    -- 后台任务已完成: 消费本次结果
    local raw = read_file(LATEST_RAW_FILE)
    if raw and raw ~= '' then
        local result = build_check_result(raw)
        write_cache(result)
        os.remove(LATEST_RAW_FILE)
        return result
    end

    -- 后台任务失败(网络错误等): 返回失败结果并清除标记
    if read_file(LATEST_FAIL_FILE) then
        os.remove(LATEST_FAIL_FILE)
        local result = build_check_result(nil)
        write_cache(result)
        return result
    end

    local running = check_job_running()
    local cached = read_cache()

    if not force and cached then
        local age = os.time() - (tonumber(cached.checked_at) or 0)
        if age >= 0 and age <= CHECK_CACHE_TTL then
            return cached
        end
    end

    if running then
        if cached and not force then
            cached.checking = true
            return cached
        end
        return checking_result()
    end

    start_check_job()

    if cached and not force then
        cached.checking = true
        return cached
    end
    return checking_result()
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
