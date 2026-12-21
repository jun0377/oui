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
          <div v-if="versionInfo" class="upgrade-version-list">
            <div class="upgrade-version-item">
              <span class="upgrade-version-label">版本号</span>
              <span class="upgrade-version-value oui-mono">{{ versionInfo.version || '-' }}</span>
            </div>
            <div class="upgrade-version-item">
              <span class="upgrade-version-label">构建时间</span>
              <span class="upgrade-version-value">{{ versionInfo.build_timestamp || '-' }}</span>
            </div>
            <div class="upgrade-version-item">
              <span class="upgrade-version-label">Commit ID</span>
              <span class="upgrade-version-value oui-mono">{{ versionInfo.commit || '-' }}</span>
            </div>
          </div>
          <div v-else class="oui-muted">
            {{ $t('Loading') }}...
          </div>
        </div>
      </section>

      <section class="oui-section">
        <div class="oui-section-header">
          <span class="oui-section-title">升级</span>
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
              :disabled="uploading || checking || upgrading"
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
            <el-button type="primary" :disabled="!md5 || uploading || checking || upgrading" @click="modalConfirm = true">
              {{ $t('Upgrade') }}
            </el-button>
          </div>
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
        <el-button @click="cancelUpgrade">{{  $t('Cancel') }}</el-button>
        <el-button type="primary" :disabled="!canUpgrade || checking || upgrading" @click="doUpgrade">{{ $t('OK') }}</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script>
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
      versionInfo: null
    }
  },
  computed: {
    canUpgrade() {
      return !!this.firmware.valid || (!!this.firmware.forceable && this.forceUpgrade)
    }
  },
  created() {
    this.fetchVersion()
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
    beforeUpload(file) {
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
      this.upgrading = true
      this.modalConfirm = false

      this.$oui.call('system', 'sysupgrade', {
        keep: this.keepConfig,
        force: this.forceUpgrade
      }).then(() => {
        const loading = this.$loading({
          lock: true,
          text: this.$t('Upgrading') + '...',
          background: 'rgba(0, 0, 0, 0.7)'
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
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-3);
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

</style>
