<template>
  <div class="oui-page">
    <div class="oui-page-header">
      <!-- <div class="oui-page-heading">
        <h1 class="oui-page-title">系统升级</h1>
        <div class="oui-page-desc">查看当前固件版本并上传升级包</div>
      </div> -->
    </div>

    <div class="upgrade-grid">
      <section class="oui-section">
        <div class="oui-section-header">
          <span class="oui-section-title">当前版本</span>
        </div>
        <div class="oui-section-body">
          <el-descriptions v-if="versionInfo" :column="1" border size="small" class="upgrade-version-list">
            <el-descriptions-item label="版本号"><span class="oui-mono">{{ versionInfo.version || '-' }}</span></el-descriptions-item>
            <el-descriptions-item label="构建时间">{{ versionInfo.build_timestamp || '-' }}</el-descriptions-item>
            <el-descriptions-item label="Commit ID"><span class="oui-mono">{{ versionInfo.commit || '-' }}</span></el-descriptions-item>
          </el-descriptions>
          <el-skeleton v-else :rows="2" animated />
        </div>
      </section>

      <section class="oui-section">
        <div class="oui-section-header">
          <span class="oui-section-title">{{ $t('Local upgrade') }}</span>
        </div>
        <div class="oui-section-body">
          <div class="upgrade-upload-body">
            <el-upload
              ref="upload"
              drag
              name="file"
              action="/oui-upload"
              :data="{sid: $oui.state.sid, path: '/tmp/firmware.bin'}"
              :show-file-list="false"
              :disabled="uploading || checking || upgrading || remoteBusy"
              :before-upload="beforeUpload"
              :on-progress="onUploadProgress"
              :on-success="onUploadSuccess"
              :on-error="onUploadError"
            >
              <el-icon size="30"><upload-filled/></el-icon>
              <div class="upgrade-upload-text">{{ $t('Click or drag files to this area to upload') }}</div>
            </el-upload>
          </div>

          <div v-if="uploading" class="upgrade-upload-progress">
            <el-progress :percentage="uploadPercent" :stroke-width="8" />
            <span class="oui-muted">{{ $t('Uploading') }} {{ uploadPercent }}%</span>
          </div>
          <div v-else-if="checking" class="upgrade-upload-progress">
            <el-progress :percentage="100" :stroke-width="8" status="success" />
            <span class="oui-muted">{{ $t('Checking image') }}...</span>
          </div>
          <div v-else-if="fileName" class="upgrade-upload-file">
            <span class="oui-muted">{{ fileName }} · {{ bytesToHuman(size) }}</span>
          </div>

          <div class="oui-actionbar">
            <el-button
              type="primary"
              :disabled="!md5 || uploading || checking || upgrading || remoteBusy"
              @click="modalConfirm = true"
            >
              {{ $t('Upgrade') }}
            </el-button>
          </div>
        </div>
      </section>

      <section class="oui-section">
        <div class="oui-section-header">
          <span class="oui-section-title">{{ $t('Remote upgrade') }}</span>
        </div>
        <div class="oui-section-body">
          <!-- 升级进行中(含服务器强制升级触发) -->
          <div v-if="remoteBusy" class="remote-progress">
            <el-progress
              :percentage="remoteStatus.percent || 0"
              :stroke-width="8"
              :status="remoteStatus.stage === 'upgrading' ? 'success' : undefined"
            />
            <span class="oui-muted">{{ remoteStageText }}</span>
          </div>

          <!-- 最近一次远程升级失败 -->
          <div v-else-if="remoteFailed" class="remote-failed">
            <el-alert
              type="error"
              :closable="false"
              show-icon
              :title="$t('Remote upgrade failed') + ': ' + remoteErrorText(remoteStatus.error)"
            />
            <div class="oui-actionbar">
              <el-button :disabled="remoteChecking" @click="checkUpdate(true)">{{ $t('Retry check') }}</el-button>
              <el-button
                v-if="remoteFirmware"
                type="primary"
                :disabled="!remoteCanUpgrade"
                @click="openRemoteConfirm"
              >
                {{ $t('Retry upgrade') }}
              </el-button>
            </div>
          </div>

          <el-text v-else-if="remoteChecking && !remoteResult" type="info">
            {{ $t('Checking for updates') }}
          </el-text>

          <el-text v-else-if="!remoteResult" type="info">
            {{ $t('Checking for updates') }}
          </el-text>

          <template v-else>
            <div v-if="remoteResult.result !== 'ok' || remoteResult.status === 'error'" class="remote-failed">
              <el-alert
                type="error"
                :closable="false"
                show-icon
                :title="$t('Check for updates failed') + ': ' + remoteErrorText(remoteResult.error)"
              />
              <div class="oui-actionbar">
                <el-button :loading="remoteChecking" @click="checkUpdate(true)">{{ $t('Retry check') }}</el-button>
              </div>
            </div>

            <el-text v-else-if="remoteResult.status === 'no_firmware'" type="info">
              {{ $t('No firmware on server') }}
            </el-text>

            <template v-else-if="remoteFirmware">
              <el-alert
                v-if="remoteResult.status === 'update_available'"
                class="remote-banner remote-banner-update"
                type="success"
                :closable="false"
                show-icon
                :title="$t('New version available')"
              />
              <el-alert
                v-else-if="remoteResult.status === 'up_to_date'"
                class="remote-banner remote-banner-latest"
                type="info"
                :closable="false"
                show-icon
                :title="$t('Already up to date') + ' (' + remoteFirmware.version + ')'"
              />
              <el-alert
                v-else
                class="remote-banner remote-banner-older"
                type="warning"
                :closable="false"
                show-icon
                :title="$t('Server firmware is older') + ' (' + remoteFirmware.version + ')'"
              />

              <el-descriptions :column="1" border size="small" class="upgrade-version-list remote-info">
                <el-descriptions-item :label="$t('Remote version')">
                  <span class="oui-mono">{{ remoteFirmware.version }}</span>
                </el-descriptions-item>
                <el-descriptions-item :label="$t('Size')">{{ bytesToHuman(remoteFirmware.size) }}</el-descriptions-item>
                <el-descriptions-item label="MD5">
                  <span class="oui-mono remote-md5">{{ remoteFirmware.md5 }}</span>
                </el-descriptions-item>
                <el-descriptions-item :label="$t('Published at')">{{ formatTime(remoteFirmware.uploaded_at) }}</el-descriptions-item>
                <el-descriptions-item :label="$t('Release note')">
                  <span class="remote-note">{{ remoteFirmware.release_note || '-' }}</span>
                </el-descriptions-item>
              </el-descriptions>

              <div class="oui-actionbar remote-actions">
                <el-button
                  type="primary"
                  plain
                  :loading="remoteChecking"
                  :disabled="remoteBusy"
                  @click="checkUpdate(true)"
                >
                  {{ $t('Check for updates') }}
                </el-button>
                <div class="remote-upgrade-box">
                  <el-button
                    type="primary"
                    :disabled="!remoteCanUpgrade"
                    @click="openRemoteConfirm"
                  >
                    {{ remoteResult.status === 'update_available' ? $t('Upgrade now') : $t('Remote upgrade') }}
                  </el-button>
                  <span v-if="remoteResult.status === 'server_older'" class="remote-force-hint oui-muted">
                    {{ $t('Older force hint') }}
                  </span>
                </div>
              </div>
            </template>
          </template>
        </div>
      </section>
    </div>

    <el-dialog
      v-model="modalConfirm"
      :title="$t('Upgrade')"
      width="560px"
      :close-on-click-modal="false"
      :before-close="beforeDialogClose"
    >
      <div class="upgrade-confirm">
        <p>{{ $t('flash-confirm', { btn: this.$t('OK') }) }}</p>
        <el-descriptions :column="1" border size="small">
          <el-descriptions-item :label="$t('Firmware file')">{{ fileName || '-' }}</el-descriptions-item>
          <el-descriptions-item :label="$t('Size')">{{ bytesToHuman(size) }}</el-descriptions-item>
          <el-descriptions-item label="MD5"><span class="oui-mono">{{ md5 || '-' }}</span></el-descriptions-item>
          <el-descriptions-item :label="$t('Validation')">
            <el-tag v-if="firmware.valid" type="success">{{ $t('Valid') }}</el-tag>
            <el-tag v-else type="danger">{{ $t('Invalid') }}</el-tag>
            <span v-if="!firmware.valid && firmware.forceable" class="upgrade-hint">{{ $t('Force upgrade hint') }}</span>
          </el-descriptions-item>
        </el-descriptions>

        <el-alert
          v-if="!firmware.valid && !firmware.forceable"
          type="error"
          :closable="false"
          :title="$t('This firmware cannot be flashed')"
        />
        <el-alert
          v-if="firmware.allow_backup === false"
          type="warning"
          :closable="false"
          :title="$t('The uploaded firmware does not allow keeping current configuration')"
        />

        <el-checkbox
          v-model="keepConfig"
          :disabled="firmware.allow_backup === false || !canUpgrade"
          :label="$t('Keep settings and retain the current configuration')"
        />
        <el-checkbox
          v-if="!firmware.valid && firmware.forceable"
          v-model="forceUpgrade"
          :label="$t('Force upgrade')"
        />
      </div>
      <template #footer>
        <el-button @click="cancelUpgrade">{{ $t('Cancel') }}</el-button>
        <el-button type="primary" :disabled="!canUpgrade || checking || upgrading || remoteBusy" @click="doUpgrade">{{ $t('OK') }}</el-button>
      </template>
    </el-dialog>

    <el-dialog
      v-model="remoteConfirmVisible"
      :title="$t('Remote upgrade')"
      width="560px"
      :close-on-click-modal="false"
      :close-on-press-escape="!remoteStarting"
      :show-close="!remoteStarting"
    >
      <div v-if="remoteFirmware" class="upgrade-confirm">
        <el-alert
          v-if="remoteResult && remoteResult.status === 'update_available'"
          type="info"
          :closable="false"
          :title="$t('remote-upgrade-hint')"
        />
        <el-alert
          v-else-if="remoteResult && remoteResult.status === 'up_to_date'"
          type="warning"
          :closable="false"
          :title="$t('remote-latest-force-hint')"
        />
        <el-alert
          v-else
          type="warning"
          :closable="false"
          :title="$t('remote-force-hint')"
        />
        <el-descriptions :column="1" border size="small">
          <el-descriptions-item :label="$t('Remote version')">
            <span class="oui-mono">{{ remoteFirmware.version }}</span>
          </el-descriptions-item>
          <el-descriptions-item :label="$t('Firmware file')">{{ remoteFirmware.filename }}</el-descriptions-item>
          <el-descriptions-item :label="$t('Size')">{{ bytesToHuman(remoteFirmware.size) }}</el-descriptions-item>
          <el-descriptions-item label="MD5">
            <span class="oui-mono remote-md5">{{ remoteFirmware.md5 }}</span>
          </el-descriptions-item>
          <el-descriptions-item :label="$t('Release note')">
            <span class="remote-note">{{ remoteFirmware.release_note || '-' }}</span>
          </el-descriptions-item>
          <el-descriptions-item :label="$t('Config policy')">{{ $t('Keep current configuration') }}</el-descriptions-item>
        </el-descriptions>
      </div>
      <template #footer>
        <el-button :disabled="remoteStarting" @click="remoteConfirmVisible = false">{{ $t('Cancel') }}</el-button>
        <el-button type="primary" :loading="remoteStarting" @click="doRemoteUpgrade">{{ $t('OK') }}</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script>
// 检查更新结果的前端缓存(升级页每次进入都会重新挂载, 用 sessionStorage 跨页面复用)
const CHECK_CACHE_KEY = '__oui__ota_check_cache__'
const CHECK_CACHE_TTL = 5 * 60 * 1000
// 后端异步检查的轮询间隔与最大轮询次数(约 90s 兜底)
const CHECK_POLL_INTERVAL = 1500
const CHECK_POLL_MAX = 60

function readCheckCache() {
  try {
    const raw = sessionStorage.getItem(CHECK_CACHE_KEY)
    if (!raw) return null
    const cached = JSON.parse(raw)
    if (!cached || !cached.result || !cached.ts) return null
    if (Date.now() - cached.ts > CHECK_CACHE_TTL) {
      sessionStorage.removeItem(CHECK_CACHE_KEY)
      return null
    }
    return cached.result
  } catch {
    return null
  }
}

function writeCheckCache(result) {
  try {
    sessionStorage.setItem(CHECK_CACHE_KEY, JSON.stringify({ ts: Date.now(), result }))
  } catch {
    // 忽略存储失败(如隐私模式)
  }
}

function clearCheckCache() {
  try {
    sessionStorage.removeItem(CHECK_CACHE_KEY)
  } catch {
    // ignore
  }
}

function normalizeCheckResult(res) {
  if (!res || res.status === undefined) {
    return {
      result: 'error',
      status: 'error',
      firmware: null,
      error: 'invalid_response'
    }
  }
  return res
}

export default {
  data() {
    return {
      modalConfirm: false,
      uploading: false,
      uploadPercent: 0,
      checking: false,
      upgrading: false,
      fileName: '',
      size: 0,
      md5: '',
      firmware: {},
      keepConfig: true,
      forceUpgrade: false,
      versionInfo: null,
      // 远程升级
      remoteChecking: false,
      remoteResult: null,
      remoteStatus: {
        stage: 'idle',
        percent: 0,
        downloaded: 0,
        total: 0,
        version: '',
        mode: '',
        error: '',
        updated_at: 0
      },
      remoteConfirmVisible: false,
      remoteStarting: false,
      remoteRebootHandled: false,
      remoteTimer: null,
      checkPollTimer: null,
      checkPollCount: 0,
      checkManual: false,
      checkToken: 0,
      destroyed: false
    }
  },
  computed: {
    canUpgrade() {
      return !!this.firmware.valid || (!!this.firmware.forceable && this.forceUpgrade)
    },
    remoteBusy() {
      return ['downloading', 'verifying', 'upgrading'].includes(this.remoteStatus.stage)
    },
    remoteFailed() {
      return this.remoteStatus.stage === 'failed'
    },
    remoteFirmware() {
      if (!this.remoteResult || !this.remoteResult.firmware) return null
      return this.remoteResult.firmware
    },
    remoteCanUpgrade() {
      return !!this.remoteFirmware && !this.remoteBusy && !this.remoteStarting && !this.upgrading && !this.remoteChecking
    },
    remoteStageText() {
      const status = this.remoteStatus
      if (status.stage === 'downloading') {
        return this.$t('Downloading') + ' ' + (status.percent || 0) + '% ('
          + this.bytesToHuman(status.downloaded || 0) + ' / ' + this.bytesToHuman(status.total || 0) + ')'
      }
      if (status.stage === 'verifying') return this.$t('Verifying')
      if (status.stage === 'upgrading') return this.$t('Upgrading')
      return ''
    }
  },
  created() {
    this.fetchVersion()
    this.checkUpdate()
    this.refreshRemoteStatus()
    this.remoteTimer = setInterval(() => {
      this.refreshRemoteStatus()
    }, 2000)
  },
  beforeUnmount() {
    this.destroyed = true
    this.checkToken++
    if (this.remoteTimer) {
      clearInterval(this.remoteTimer)
      this.remoteTimer = null
    }
    if (this.checkPollTimer) {
      clearTimeout(this.checkPollTimer)
      this.checkPollTimer = null
    }
  },
  methods: {
    fetchVersion() {
      this.$oui.call('version', 'get_version').then(r => {
        this.versionInfo = r
        console.log('versionInfo:', r)
      }).catch(() => {
        this.versionInfo = null
      })
    },
    bytesToHuman(bytes) {
      if (isNaN(bytes))
        return ''

      if (bytes < 0)
        return ''

      let units = ''

      const k = Math.floor((Math.log2(bytes) / 10))
      if (k > 0)
        units = 'KMGTPEZY'[k - 1] + 'iB'

      return (bytes / Math.pow(1024, k)).toFixed(2) + ' ' + units
    },
    formatTime(ts) {
      if (!ts) return '-'
      return new Date(ts * 1000).toLocaleString()
    },
    remoteErrorText(code) {
      if (!code) return this.$t('Unknown error')
      const key = 'ota-error-' + code
      const translated = this.$t(key)
      if (translated && translated !== key) return translated
      return String(code)
    },
    // ---- 本地上传升级 ----
    beforeUpload(file) {
      if (this.remoteBusy) {
        this.$message.warning(this.$t('Remote upgrade in progress'))
        return false
      }
      this.uploading = true
      this.uploadPercent = 0
      this.checking = false
      this.md5 = ''
      this.size = 0
      this.firmware = {}
      this.forceUpgrade = false
      this.keepConfig = true
      this.fileName = file.name
      return true
    },
    onUploadProgress(event) {
      this.uploadPercent = Math.min(100, Math.floor(event.percent || 0))
    },
    onUploadSuccess(res) {
      this.uploading = false
      this.uploadPercent = 100

      if (!res || !res.size || !res.md5) {
        this.$message.error(this.$t('Upload failed'))
        return
      }

      this.size = res.size
      this.md5 = res.md5
      this.checkFirmware()
    },
    onUploadError() {
      this.uploading = false
      this.uploadPercent = 0
      this.$message.error(this.$t('Upload failed'))
    },
    checkFirmware() {
      this.checking = true

      this.$oui.ubus('system', 'validate_firmware_image', { path: '/tmp/firmware.bin' })
        .then(res => {
          this.firmware = res || {}
          if (this.firmware.allow_backup === false)
            this.keepConfig = false
          this.modalConfirm = true
        })
        .catch(() => {
          this.firmware = { valid: false, forceable: false, allow_backup: false }
          this.modalConfirm = true
          this.$message.error(this.$t('Firmware verification failed. Please upload the firmware again'))
        })
        .finally(() => {
          this.checking = false
        })
    },
    cancelUpgrade() {
      this.cleanupFirmware()
      this.modalConfirm = false
    },
    beforeDialogClose(done) {
      if (!this.upgrading)
        this.cleanupFirmware()
      done()
    },
    cleanupFirmware() {
      this.$oui.call('system', 'remove_firmware').catch(() => {})

      if (this.$refs.upload)
        this.$refs.upload.clearFiles()

      this.md5 = ''
      this.size = 0
      this.fileName = ''
      this.firmware = {}
      this.forceUpgrade = false
      this.keepConfig = true
    },
    doUpgrade() {
      if (this.remoteBusy) {
        this.$message.warning(this.$t('Remote upgrade in progress'))
        return
      }
      this.upgrading = true
      this.modalConfirm = false

      this.$oui.call('system', 'sysupgrade', {
        keep: this.keepConfig,
        force: this.forceUpgrade
      }).then(() => {
        const loading = this.$loading({
          lock: true,
          text: this.$t('Upgrading') + '...',
          background: 'rgba(0, 0, 0, 0.7)',
          customClass: 'upgrade-loading'
        })

        this.$oui.reconnect().then(() => {
          loading.close()
          // 固件已更新, 需要整页刷新以加载新固件的前端资源, 避免旧页面 JS 继续运行
          this.$router.replace('/login').finally(() => window.location.reload())
        })
      }).catch(() => {
        this.upgrading = false
        this.$message.error(this.$t('Upgrade failed'))
      })
    },
    // ---- 远程升级 ----
    // 检查更新: 命中前端缓存直接使用; 否则由后端异步查询并轮询结果
    checkUpdate(manual = false) {
      if (this.remoteBusy) return

      if (!manual) {
        if (this.remoteChecking) return
        const cached = readCheckCache()
        if (cached) {
          this.remoteResult = cached
          return
        }
      } else {
        clearCheckCache()
      }

      if (this.checkPollTimer) {
        clearTimeout(this.checkPollTimer)
        this.checkPollTimer = null
      }
      this.checkManual = !!manual
      this.checkPollCount = 0
      this.remoteChecking = true
      this.requestCheckUpdate(manual)
    },
    requestCheckUpdate(manual) {
      const token = ++this.checkToken
      this.$oui.call('ota', 'check_update', { force: !!manual }).then(res => {
        if (this.destroyed || token !== this.checkToken) return

        if (res && res.checking) {
          // 后端正在后台查询, 稍后轮询直到拿到最终结果
          if (++this.checkPollCount > CHECK_POLL_MAX) {
            this.finishCheck({ result: 'error', status: 'error', firmware: null, error: 'timeout' })
            return
          }
          this.checkPollTimer = setTimeout(() => {
            this.checkPollTimer = null
            if (this.destroyed) return
            this.requestCheckUpdate(false)
          }, CHECK_POLL_INTERVAL)
          return
        }

        const result = normalizeCheckResult(res)
        if (result.result === 'ok' && result.status !== 'error')
          writeCheckCache(result)
        this.finishCheck(result)
      }).catch(() => {
        if (this.destroyed || token !== this.checkToken) return
        this.finishCheck({ result: 'error', status: 'error', firmware: null, error: 'rpc_failed' })
      })
    },
    finishCheck(result) {
      this.remoteResult = result
      this.remoteChecking = false
      if (this.checkManual) {
        this.checkManual = false
        if (result.result !== 'ok') {
          this.$message.error(this.$t('Check for updates failed'))
        } else if (result.status === 'error') {
          this.$message.error(this.$t('Check for updates failed') + ': ' + this.remoteErrorText(result.error))
        }
      }
    },
    refreshRemoteStatus() {
      if (this.destroyed) return
      this.$oui.call('ota', 'get_status').then(status => {
        if (this.destroyed || !status) return
        this.remoteStatus = status
        if (status.stage === 'upgrading') {
          this.handleRemoteReboot()
        }
      }).catch(() => {
        // 升级重启期间 RPC 不可用, 忽略错误
      })
    },
    handleRemoteReboot() {
      if (this.remoteRebootHandled) return
      this.remoteRebootHandled = true
      const loading = this.$loading({
        lock: true,
        text: this.$t('Upgrading') + '...',
        background: 'rgba(0, 0, 0, 0.7)',
        customClass: 'upgrade-loading'
      })
      this.$oui.reconnect().then(() => {
        loading.close()
        this.$router.replace('/login').finally(() => window.location.reload())
      }).catch(() => {
        loading.close()
        this.remoteRebootHandled = false
      })
    },
    openRemoteConfirm() {
      if (!this.remoteFirmware) return
      if (!this.remoteCanUpgrade) {
        if (this.remoteBusy) this.$message.warning(this.$t('Remote upgrade in progress'))
        return
      }
      this.remoteConfirmVisible = true
    },
    doRemoteUpgrade() {
      const fw = this.remoteFirmware
      if (!fw) return
      this.remoteStarting = true
      this.$oui.call('ota', 'start_upgrade', {
        version: fw.version,
        md5: fw.md5,
        filename: fw.filename,
        size: fw.size
      }).then(res => {
        if (res && res.result === 'ok') {
          this.remoteConfirmVisible = false
          this.remoteRebootHandled = false
          this.$message.success(this.$t('Remote upgrade started'))
          this.refreshRemoteStatus()
        } else {
          this.$message.error(this.$t('Remote upgrade failed') + ': ' + this.remoteErrorText(res && res.error))
        }
      }).catch(() => {
        this.$message.error(this.$t('Remote upgrade failed'))
      }).finally(() => {
        this.remoteStarting = false
      })
    }
  }
}
</script>

<i18n src="./locale.json"/>

<style scoped>
.upgrade-grid {
  display: grid;
  grid-template-columns: 1fr;
  gap: var(--oui-space-4);
  align-items: start;
}

/* ---- 版本信息 ---- */
.upgrade-version-list {
  width: 100%;
}

.upgrade-version-item {
  display: grid;
  grid-template-columns: 80px minmax(0, 1fr);
  gap: var(--oui-space-3);
  font-size: var(--oui-font-body);
  line-height: 1.5;
}

.upgrade-version-label {
  color: var(--oui-text-3);
}

.upgrade-version-value {
  overflow: hidden;
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  font-weight: 500;
  text-overflow: ellipsis;
  white-space: nowrap;
}

/* ---- 上传区域 ---- */
.upgrade-upload-body :deep(.el-upload) {
  width: 100%;
}

.upgrade-upload-body :deep(.el-upload-dragger) {
  width: 100%;
  padding: var(--oui-space-5) var(--oui-space-4);
  border-radius: var(--oui-radius);
}

.upgrade-upload-text {
  margin-top: var(--oui-space-2);
  color: var(--oui-text-3);
  font-size: var(--oui-font-body);
}

.upgrade-upload-progress {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-2);
  margin-top: var(--oui-space-3);
}

.upgrade-upload-file {
  margin-top: var(--oui-space-2);
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.upgrade-confirm {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-3);
}

.upgrade-hint {
  margin-left: var(--oui-space-2);
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

/* ---- 远程升级 ---- */
.remote-progress {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-2);
}

.remote-failed {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-3);
}

.remote-banner {
  margin-bottom: var(--oui-space-3);
}

.remote-info {
  margin-bottom: var(--oui-space-3);
}

.remote-md5 {
  word-break: break-all;
  white-space: normal;
}

.remote-note {
  white-space: pre-wrap;
  word-break: break-word;
  overflow: visible;
  text-overflow: clip;
}

.remote-actions {
  display: flex;
  align-items: flex-start;
  gap: var(--oui-space-3);
  flex-wrap: wrap;
}

.remote-upgrade-box {
  display: flex;
  flex-direction: column;
  align-items: flex-start;
  gap: 6px;
}

.remote-force-hint {
  font-size: var(--oui-font-caption);
  line-height: 1.4;
}
</style>

<style>
/* 升级 Loading 遮罩为深色半透明, Element Plus 默认使用主色(深蓝)绘制转圈和文字, 对比度不足几乎不可见, 改为白色高对比样式 */
.upgrade-loading {
  --el-loading-spinner-size: 48px;
}

.upgrade-loading .el-loading-spinner .path {
  stroke: var(--el-color-white);
  stroke-width: 3px;
}

.upgrade-loading .el-loading-spinner .el-loading-text {
  margin-top: 10px;
  color: var(--el-color-white);
  font-size: 15px;
  font-weight: 500;
  letter-spacing: 0.02em;
}
</style>
