<template>
  <div class="oui-page">
    <div class="oui-page-header">
      <div class="oui-page-heading">
        <h1 class="oui-page-title">系统升级</h1>
        <div class="oui-page-desc">查看当前固件版本并上传升级包</div>
      </div>
    </div>

    <div class="upgrade-grid">
      <section class="oui-section">
        <div class="oui-section-header">
          <span class="oui-section-title">版本信息</span>
        </div>
        <div class="oui-section-body">
          <div v-if="versionInfo" class="upgrade-version-list">
            <div class="upgrade-version-item">
              <span class="upgrade-version-label">当前版本</span>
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
          <span class="oui-section-title">上传升级包</span>
        </div>
        <div class="oui-section-body">
          <div class="upgrade-upload-body">
            <el-upload
              v-loading="loading"
              drag
              action="/oui-upload"
              :data="{sid: $oui.state.sid, path: '/tmp/firmware.bin'}"
              :show-file-list="false"
              :on-success="onUploadSuccess"
              :before-upload="() => loading = true"
            >
              <el-icon size="30"><upload-filled/></el-icon>
              <div class="upgrade-upload-text">{{ $t('Click or drag files to this area to upload') }}</div>
            </el-upload>
          </div>

          <div class="oui-actionbar">
            <el-button type="primary" :disabled="!md5" @click="modalConfirm = true">
              {{ $t('Upgrade') }}
            </el-button>
          </div>
        </div>
      </section>
    </div>

    <el-dialog v-model="modalConfirm" :title="$t('Upgrade')">
      <el-space direction="vertical" fill>
        <p>{{ $t('flash-confirm', { btn: this.$t('OK') }) }}</p>
        <el-text type="info">{{ this.$t('Size') + ': ' + bytesToHuman(this.size) }}</el-text>
        <el-text type="info">{{ 'MD5: ' + this.md5 }}</el-text>
        <el-checkbox v-model="keepConfig" :label="$t('Keep settings and retain the current configuration')"/>
      </el-space>
      <template #footer>
        <el-button @click="modalConfirm = false">{{  $t('Cancel') }}</el-button>
        <el-button type="primary" @click="doUpgrade">{{ $t('OK') }}</el-button>
      </template>
    </el-dialog>
  </div>
</template>

<script>
export default {
  data() {
    return {
      loading: false,
      modalConfirm: false,
      size: 0,
      md5: '',
      keepConfig: true,
      versionInfo: null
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
    onUploadSuccess(res) {
      this.loading = false

      this.$oui.ubus('system', 'validate_firmware_image', { path: '/tmp/firmware.bin' }).then(({ valid }) => {
        if (!valid) {
          this.$message.error(this.$t('Firmware verification failed. Please upload the firmware again'))
        } else {
          this.size = res.size
          this.md5 = res.md5
          this.modalConfirm = true
          this.keepConfig = true
        }
      })
    },
    doUpgrade() {
      this.modalConfirm = false

      this.$oui.call('system', 'sysupgrade', { keep: this.keepConfig }).then(() => {
        const loading = this.$loading({
          lock: true,
          text: this.$t('Upgrading') + '...',
          background: 'rgba(0, 0, 0, 0.7)'
        })

        this.$oui.reconnect().then(() => {
          loading.close()
          this.$router.push('/login')
        })
      })
    }
  }
}
</script>

<i18n src="./locale.json"/>

<style scoped>
.upgrade-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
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

@media (max-width: 768px) {
  .upgrade-grid {
    grid-template-columns: 1fr;
  }
}
</style>
