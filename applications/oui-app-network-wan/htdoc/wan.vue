<template>
  <div class="oui-page">
    <div class="oui-page-header">
      <div class="oui-page-heading">
        <h1 class="oui-page-title">广域网设置</h1>
        <div class="oui-page-desc">{{ settings.alias || 'WAN' }} · {{ settings.interface || '-' }}</div>
      </div>
    </div>

    <div class="wan-grid">
      <section class="oui-section">
        <div class="oui-section-header">
          <span class="oui-section-title">{{ $t('Basic Settings') }}</span>
        </div>
        <div class="oui-section-body">
          <el-form :model="settings" class="config-form" label-align="left" label-position="left">
            <el-form-item :label="$t('Label')">
              <el-input v-model="settings.alias" readonly disabled/>
            </el-form-item>
            <el-form-item :label="$t('Interface')">
              <el-input v-model="settings.interface" readonly disabled/>
            </el-form-item>
            <el-form-item label="协议">
              <el-select v-model="settings.proto">
                <el-option label="DHCP" value="DHCP"/>
                <el-option label="静态IP" value="STATIC"/>
              </el-select>
            </el-form-item>
            <el-form-item v-if="settings.proto === 'STATIC'" label="IP地址">
              <el-input v-model="settings.ipaddr" placeholder="请输入静态IP地址"/>
            </el-form-item>
            <el-form-item v-if="settings.proto === 'STATIC'" label="子网掩码">
              <el-input v-model="settings.netmask" placeholder="请输入子网掩码"/>
            </el-form-item>
            <el-form-item v-if="settings.proto === 'STATIC'" label="默认网关">
              <el-input v-model="settings.gateway" placeholder="请输入默认网关"/>
            </el-form-item>
            <el-form-item :label="$t('Enable')">
              <el-switch
                v-model="settings.enable"
                inline-prompt
                :active-text="'开'"
                :inactive-text="'关'"
                @change="handleEnableChange"
                class="wan-enable-switch"
              />
            </el-form-item>
          </el-form>

          <div class="oui-actionbar">
            <el-button type="warning" @click="goBack" native-type="button">
              {{ $t('Back') }}
            </el-button>
            <el-button @click="saveConfig" type="primary">
              {{ $t('保存 & 应用') }}
            </el-button>
          </div>
        </div>
      </section>

      <section class="oui-section">
        <div class="oui-section-header">
          <span class="oui-section-title">实时状态</span>
          <span class="oui-muted">每 3 秒刷新</span>
        </div>
        <div class="oui-section-body">
          <div class="wan-status-list">
            <div class="wan-status-row">
              <span class="wan-status-label">状态</span>
              <span class="oui-status" :class="statusStateClass">{{ status.interface.status }}</span>
            </div>
            <div class="wan-status-row">
              <span class="wan-status-label">IP</span>
              <span class="wan-status-value oui-mono">{{ status.interface.ip }}</span>
            </div>
            <div class="wan-status-row">
              <span class="wan-status-label">掩码</span>
              <span class="wan-status-value oui-mono">{{ status.interface.mask }}</span>
            </div>
            <div class="wan-status-row">
              <span class="wan-status-label">网关</span>
              <span class="wan-status-value oui-mono">{{ status.interface.gateway }}</span>
            </div>
            <div class="wan-status-row">
              <span class="wan-status-label">MAC</span>
              <span class="wan-status-value oui-mono">{{ status.interface.mac }}</span>
            </div>
            <div class="wan-status-row">
              <span class="wan-status-label">接收流量</span>
              <span class="wan-status-value">{{ formatBytes(status.interface.rxBytes) }}</span>
            </div>
            <div class="wan-status-row">
              <span class="wan-status-label">发送流量</span>
              <span class="wan-status-value">{{ formatBytes(status.interface.txBytes) }}</span>
            </div>
          </div>
        </div>
      </section>
    </div>
  </div>
</template>

<script>
export default {
  name: 'wan-settings',
  emits: ['go-back'],
  props: {
    wanData: {
      type: Object,
      required: true
    }
  },
  data() {
    return {
      status: {
        alias: '',
        rat: '-',
        interface: {
          status: '-',
          ip: '-',
          mask: '-',
          gateway: '-',
          mac: '-',
          rxBytes: '-',
          txBytes: '-'
        }
      },
      settings: {
        alias: '',
        name: '',
        interface: '',
        enable: true,
        proto: 'DHCP',
        ipaddr: '',
        netmask: '',
        gateway: ''
      },
      wanStateActive: false,
      wanStateTimerId: null,
      wanStateInFlight: false,
      unsavedBaseline: '',
      unsavedReady: false
    }
  },
  computed: {
    statusStateClass() {
      const value = String(this.status.interface.status || '').trim().toLowerCase()
      if (!value || value === '-')
        return ''
      if (value === '正常' || value === 'up' || value === 'online' || value === 'connected')
        return 'is-success'
      return 'is-warning'
    }
  },
  watch: {
    wanData: {
      handler(newVal) {
        this.applyWanData(newVal)
        if (!this.$oui.unsaved.dirty) {
          this.fetchWanProto().finally(() => {
            this.$nextTick(() => this.resetUnsavedBaseline())
          })
        }
        if (this.wanStateActive)
          this.startWanStatePolling()
      },
      immediate: true
    },
    settings: {
      deep: true,
      handler() {
        this.syncUnsaved()
      }
    }
  },
  activated() {
    this.wanStateActive = true
    this.startWanStatePolling()
  },
  deactivated() {
    this.wanStateActive = false
    this.stopWanStatePolling()
  },
  beforeUnmount() {
    this.stopWanStatePolling()
  },
  methods: {
    formatBytes(bytes) {
      const n = Number(bytes)
      if (!Number.isFinite(n) || n < 0)
        return '-'
      const units = ['B', 'KB', 'MB', 'GB', 'TB']
      let v = n
      let u = 0
      while (v >= 1024 && u < units.length - 1) {
        v /= 1024
        u += 1
      }
      const digits = u === 0 ? 0 : 2
      return `${v.toFixed(digits)} ${units[u]}`
    },
    // 获取协议: DHCP or 静态IP
    fetchWanProto() {
      const section = this.settings && this.settings.name ? this.settings.name : ''
      if (!section || section === '-')
        return Promise.resolve()

      return this.$oui.call('wan', 'getWanProto', { section }).then((result) => {
        let data = result
        if (typeof result === 'string') {
          try {
            data = JSON.parse(result)
          } catch {
            data = null
          }
        }

        const proto = data && typeof data.proto === 'string'
          ? data.proto.trim().toLowerCase()
          : ''

        if (proto === 'static') {
          this.settings.proto = 'STATIC'
          if (typeof data.ipaddr === 'string') this.settings.ipaddr = data.ipaddr
          if (typeof data.netmask === 'string') this.settings.netmask = data.netmask
          if (typeof data.gateway === 'string') this.settings.gateway = data.gateway
        } else if (proto === 'dhcp') {
          this.settings.proto = 'DHCP'
          this.settings.ipaddr = ''
          this.settings.netmask = ''
          this.settings.gateway = ''
        }
      }).catch(() => {})
    },
    applyWanData(data) {
      if (!data || data.kind !== 'wan')
        return

      const uci = data.uci || {}
      const iface = data.status && data.status.interface ? data.status.interface : {}
      const alias = data.settings && data.settings.alias
        ? data.settings.alias
        : (uci.name ? String(uci.name).toUpperCase() : 'WAN')
      const proto = String(uci.proto || (data.status && data.status.rat) || '').trim().toLowerCase()

      this.status = {
        alias,
        rat: data.status && data.status.rat ? data.status.rat : (uci.proto ? String(uci.proto).toUpperCase() : '-'),
        interface: {
          status: '-',
          ip: iface.ip || '-',
          mask: iface.mask || '-',
          gateway: iface.gateway || '-',
          mac: iface.mac || '-',
          rxBytes: iface.rxBytes ?? '-',
          txBytes: iface.txBytes ?? '-'
        }
      }

      // 用户正在编辑时不要用轮询数据覆盖表单
      if (!this.$oui.unsaved.dirty) {
        this.settings.alias = alias
        this.settings.name = uci.name || '-'
        this.settings.interface = data.settings && data.settings.interface ? data.settings.interface : (uci.device || '-')
        this.settings.enable = typeof data.settings?.enable === 'boolean'
          ? data.settings.enable
          : !(String(uci.auto || '1') === '0')
        this.settings.proto = proto === 'static' ? 'STATIC' : 'DHCP'
        this.settings.ipaddr = uci.ipaddr || (proto === 'static' ? (iface.ip || '') : '')
        this.settings.netmask = uci.netmask || (proto === 'static' ? (iface.mask || '') : '')
        this.settings.gateway = uci.gateway || (proto === 'static' ? (iface.gateway || '') : '')
      }
    },
    getSettingsSnapshot() {
      return JSON.stringify(this.settings)
    },
    resetUnsavedBaseline() {
      this.unsavedBaseline = this.getSettingsSnapshot()
      this.unsavedReady = true
      this.$oui.setUnsaved(false)
    },
    syncUnsaved() {
      if (!this.unsavedReady)
        return
      this.$oui.setUnsaved(this.getSettingsSnapshot() !== this.unsavedBaseline)
    },
    handleEnableChange(enabled) {
      this.settings.enable = enabled
    },
    async goBack() {
      const canLeave = await this.$oui.confirmUnsaved()

      if (!canLeave)
        return

      this.resetUnsavedBaseline()
      this.$emit('go-back', { refresh: true })
    },
    fetchWanState() {
      const iface = this.settings && this.settings.interface ? this.settings.interface : ''
      if (!iface || iface === '-')
        return Promise.resolve()
      if (this.wanStateInFlight)
        return Promise.resolve()

      const section = this.settings && this.settings.name ? this.settings.name : ''
      this.wanStateInFlight = true
      return this.$oui.call('wan', 'getWanState', { section, interface: iface }).then((result) => {
        let data = result
        if (typeof result === 'string') {
          try {
            data = JSON.parse(result)
          } catch {
            data = null
          }
        }
        if (!data || data.code !== 0)
          return

        const v = data
        if (!this.status.interface)
          this.status.interface = {}
        if (typeof v.status === 'string') this.status.interface.status = v.status
        if (typeof v.ip === 'string') this.status.interface.ip = v.ip
        if (typeof v.mask === 'string') this.status.interface.mask = v.mask
        if (typeof v.gateway === 'string') this.status.interface.gateway = v.gateway
        if (typeof v.mac === 'string') this.status.interface.mac = v.mac
        if (v.rxBytes !== undefined && v.rxBytes !== null) this.status.interface.rxBytes = v.rxBytes
        if (v.txBytes !== undefined && v.txBytes !== null) this.status.interface.txBytes = v.txBytes
      }).catch(() => {}).finally(() => {
        this.wanStateInFlight = false
      })
    },
    startWanStatePolling() {
      this.stopWanStatePolling()
      this.fetchWanState()
      this.wanStateTimerId = setInterval(() => {
        this.fetchWanState()
      }, 3000)
    },
    stopWanStatePolling() {
      if (this.wanStateTimerId) {
        clearInterval(this.wanStateTimerId)
        this.wanStateTimerId = null
      }
      this.wanStateInFlight = false
    },
    parseIPv4(value) {
      if (typeof value !== 'string')
        return null
      const v = value.trim()
      const parts = v.split('.')
      if (parts.length !== 4)
        return null
      const nums = parts.map(p => (p === '' ? NaN : Number(p)))
      if (nums.some(n => !Number.isInteger(n) || n < 0 || n > 255))
        return null
      return nums
    },
    ipv4ToInt(parts) {
      return ((parts[0] << 24) >>> 0) | (parts[1] << 16) | (parts[2] << 8) | parts[3]
    },
    isValidNetmask(parts) {
      const mask = this.ipv4ToInt(parts) >>> 0
      if (mask === 0)
        return false
      const inv = (~mask) >>> 0
      return (inv & (inv + 1)) === 0
    },
    // 保存配置并应用
    saveConfig() {
      const section = this.settings && this.settings.name ? this.settings.name : ''
      if (!section || section === '-') {
        this.$message.error('WAN section 缺失')
        return
      }

      // 静态IP时校验配置是否合法
      if (this.settings.proto === 'STATIC') {
        const ipParts = this.parseIPv4(this.settings.ipaddr)
        if (!ipParts) {
          this.$message.error('IP地址格式不正确')
          return
        }

        const maskParts = this.parseIPv4(this.settings.netmask)
        if (!maskParts || !this.isValidNetmask(maskParts)) {
          this.$message.error('子网掩码格式不正确')
          return
        }

        const gwParts = this.parseIPv4(this.settings.gateway)
        if (!gwParts) {
          this.$message.error('默认网关格式不正确')
          return
        }

        const ipInt = this.ipv4ToInt(ipParts) >>> 0
        const maskInt = this.ipv4ToInt(maskParts) >>> 0
        const gwInt = this.ipv4ToInt(gwParts) >>> 0

        const network = (ipInt & maskInt) >>> 0
        const broadcast = (network | ((~maskInt) >>> 0)) >>> 0

        if (ipInt === 0 || ipInt === 0xFFFFFFFF) {
          this.$message.error('IP地址不合法')
          return
        }

        if (ipInt === network || ipInt === broadcast) {
          this.$message.error('IP地址不能是网络地址或广播地址')
          return
        }

        if (gwInt === ipInt) {
          this.$message.error('默认网关不能与IP地址相同')
          return
        }

        if (((gwInt & maskInt) >>> 0) !== network) {
          this.$message.error('默认网关不在同一网段')
          return
        }
      }

      const payload = {
        section,
        proto: this.settings.proto,
        enable: this.settings.enable,
        ipaddr: this.settings.ipaddr,
        netmask: this.settings.netmask,
        gateway: this.settings.gateway
      }
      if (payload.enable === false)
        this.$message.warning('链路已关闭')

      this.$oui.call('wan', 'setWanConf', payload).then((result) => {
        let data = result
        if (typeof result === 'string') {
          try {
            data = JSON.parse(result)
          } catch {
            data = null
          }
        }
        if (data && data.code === 0) {
          this.resetUnsavedBaseline()
          this.$message.success(this.$t('保存成功'))
        } else
          this.$message.error(data && data.msg ? data.msg : '保存失败')
      }).catch(() => {
        this.$message.error('保存失败')
      })
    }
  }
}
</script>

<style scoped>
.wan-grid {
  display: grid;
  grid-template-columns: minmax(0, 1.4fr) minmax(280px, 0.8fr);
  gap: var(--oui-space-4);
  align-items: start;
}

.config-form :deep(.el-input),
.config-form :deep(.el-select) {
  width: 100%;
  max-width: 360px;
}

.config-form :deep(.el-form-item__label) {
  flex: 0 0 120px;
  width: 120px;
  justify-content: flex-start;
  padding-right: var(--oui-space-3);
}

.wan-status-list {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-2);
}

.wan-status-row {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: var(--oui-space-3);
  min-width: 0;
  font-size: var(--oui-font-body);
}

.wan-status-label {
  flex: none;
  color: var(--oui-text-3);
  font-size: var(--oui-font-body);
}

.wan-status-value {
  min-width: 0;
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  text-align: right;
  overflow-wrap: anywhere;
}

:deep(.wan-enable-switch:not(.is-checked) .el-switch__inner .is-text) {
  color: var(--el-color-danger);
}

@media (max-width: 1024px) {
  .wan-grid {
    grid-template-columns: 1fr;
  }
}

@media (max-width: 768px) {
  .config-form :deep(.el-form-item) {
    flex-direction: column;
    align-items: flex-start;
  }

  .config-form :deep(.el-form-item__label) {
    flex: none;
    width: auto;
    padding: 0 0 var(--oui-space-1);
    line-height: 1.5;
  }

  .config-form :deep(.el-form-item__content) {
    width: 100%;
  }

  .config-form :deep(.el-input),
  .config-form :deep(.el-select) {
    max-width: none;
  }
}
</style>

<i18n src="./locale.json"/>
