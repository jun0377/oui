<template>
  <section class="oui-section">
    <div class="oui-section-header">
      <div class="oui-page-heading">
        <span class="oui-section-title">聚合模式</span>
        <span class="oui-page-desc">多条链路聚合，需要连接聚合服务器。</span>
      </div>
    </div>
    <div class="oui-section-body">
      <div class="aggregate-grid">
        <el-form :model="ServerConfig" :rules="rules" ref="serverForm" label-width="120px" label-position="left" hide-required-asterisk class="config-form">
          <el-form-item :label="$t('服务器IP')" prop="ip">
            <el-input v-model="ServerConfig.ip" class="server-ip-input" :placeholder="$t('请输入服务器IP')" @focus="isEditing = true" @blur="isEditing = false" @input="handleServerIpInput"/>
          </el-form-item>
          <el-form-item :label="$t('服务器端口')">
            <el-input-number v-model="ServerConfig.port" class="server-port-input" :min="0" :max="65535" :controls="false" disabled/>
          </el-form-item>
          <el-form-item label-width="0">
            <div class="transport-row">
              <span id="aggregate-transport-label" class="transport-label">{{ $t('传输模式') }}</span>
              <el-radio-group
                v-model="ServerConfig.transport"
                class="transport-group"
                aria-labelledby="aggregate-transport-label"
                @change="handleTransportChange"
              >
                <el-radio value="tcp">TCP</el-radio>
                <el-radio value="udp">UDP</el-radio>
              </el-radio-group>
            </div>
          </el-form-item>

          <el-form-item v-if="ServerConfig.mptcpEndpointAvailable" :label="$t('排除差链路')">
            <div class="exclude-row">
              <el-switch
                v-model="ServerConfig.excludeBadLinks"
                :disabled="ServerConfig.transport !== 'tcp'"
                @change="markUnsavedChanges"
              />
              <span class="exclude-hint">{{ $t('仅 TCP 模式可用，自动将质量差的链路降级或排除出聚合主用') }}</span>
            </div>
          </el-form-item>

          <div class="oui-actionbar">
            <el-button type="primary" :loading="saving" @click="saveConfig">{{ $t('保存 & 应用') }}</el-button>
          </div>
        </el-form>

        <div class="aggregate-status">
          <div class="oui-page-heading">
            <span class="oui-section-title">连接详情</span>
          </div>

          <el-descriptions :column="1" border size="small" class="aggregate-status-list">
            <el-descriptions-item :label="$t('连接状态')">
              <el-tag size="small" :type="getStatusTagType()">{{ getConnectionStatusText() }}</el-tag>
            </el-descriptions-item>
            <el-descriptions-item :label="$t('延时')">
              <el-tag size="small" :type="getRttTagType(serverStatus.rtt)">{{ getRttText() }}</el-tag>
            </el-descriptions-item>
            <el-descriptions-item :label="$t('服务器节点')">{{ serverStatus.location || '-' }}</el-descriptions-item>
            <el-descriptions-item :label="$t('服务器版本')">{{ serverStatus.version || '-' }}</el-descriptions-item>
          </el-descriptions>
        </div>
      </div>
    </div>
  </section>
</template>

<script>
export default {
  name: 'ModeAggregate',
  props: {
    pageActive: {
      type: Boolean,
      default: false
    }
  },
  data() {
    return {
      // 服务器地址
      ServerConfig: {
        ip: '',
        // 服务器端口默认 65500, 实际以服务端配置为准
        port: 65500,
        transport: 'tcp',
        excludeBadLinks: false,
        mptcpEndpointAvailable: false
      },
      // 服务器状态
      serverStatus: {
        checked: false,
        connected: false,
        rtt: 0,
        location: '',
        version: ''
      },
      hasUnsavedChanges: false,
      isEditing: false,
      stopped: true,
      statusInFlight: false,
      // 保存按钮的加载态, 避免保存过程中重复点击
      saving: false,
      pollTimer: null,
      settleTimer: null,
      statusSettling: false,
      pollIntervalMs: 5000,
      fastPollIntervalMs: 1000,
      fastPollDurationMs: 15000,
      rules: {
        ip: [
          { required: true, message: this.$t('服务器IP不能为空'), trigger: 'blur' },
          { validator: this.validateIP, trigger: 'blur' }
        ]
      }
    }
  },
  watch: {
    pageActive(value) {
      if (value)
        this.startAll()
      else
        this.stopAll()
    }
  },
  mounted() {
    if (this.pageActive)
      this.startAll()
  },
  beforeUnmount() {
    this.stopAll()
  },
  methods: {
    normalizeServerIp(value) {
      return String(value || '').trim()
    },
    runAfterFirstFrame(fn) {
      let called = false
      const run = () => {
        if (called)
          return
        called = true
        fn()
      }

      if (typeof requestAnimationFrame === 'function')
        requestAnimationFrame(() => requestAnimationFrame(run))
      else
        setTimeout(run, 0)

      // 后台标签页/无渲染环境可能暂停 rAF, 超时兜底保证页面能完成初始化
      setTimeout(run, 100)
    },
    startAll() {
      if (!this.stopped)
        return
      this.stopped = false
      this.statusInFlight = false
      this.fetchServerConfig()
      this.runAfterFirstFrame(() => {
        if (this.stopped)
          return
        this.fetchStaticInfo()
        this.refreshOnce()
        this.startPolling()
      })
    },
    stopAll() {
      this.stopped = true
      this.stopPolling()
      if (this.settleTimer) {
        clearTimeout(this.settleTimer)
        this.settleTimer = null
      }
      this.statusSettling = false
    },
    startPolling(intervalMs = this.pollIntervalMs) {
      if (this.stopped)
        return
      this.stopPolling()
      this.pollTimer = setTimeout(async() => {
        await this.refreshOnce()
        if (this.stopped)
          return
        const nextInterval = this.statusSettling && !this.serverStatus.connected
          ? this.fastPollIntervalMs
          : this.pollIntervalMs
        this.startPolling(nextInterval)
      }, intervalMs)
    },
    stopPolling() {
      if (this.pollTimer) {
        clearTimeout(this.pollTimer)
        this.pollTimer = null
      }
    },
    finishSettling() {
      if (!this.statusSettling)
        return
      this.statusSettling = false
      if (this.settleTimer) {
        clearTimeout(this.settleTimer)
        this.settleTimer = null
      }
    },
    startFastStatusPolling() {
      if (this.stopped)
        return
      this.statusSettling = true
      if (this.settleTimer)
        clearTimeout(this.settleTimer)
      this.settleTimer = setTimeout(() => {
        this.settleTimer = null
        this.statusSettling = false
      }, this.fastPollDurationMs)
      this.fetchServerStatus()
      this.startPolling(this.fastPollIntervalMs)
    },
    // 获取服务器配置信息
    fetchServerConfig() {
      if (this.isEditing || this.hasUnsavedChanges)
        return
      this.$oui.call('serverManager', 'getAggregateConfig').then(config => {
        if (this.stopped || !config)
          return
        this.ServerConfig.ip = this.normalizeServerIp(config.ip)
        // 端口以服务端实际配置为准, 避免展示值与保存值不一致
        const port = Number(config.port)
        if (port >= 1 && port <= 65535)
          this.ServerConfig.port = port
        const transport = String(config.transport || '').trim().toLowerCase()
        // 默认使用 TCP: 只有明确返回 udp 才切换到 UDP
        this.ServerConfig.transport = transport === 'udp' ? 'udp' : 'tcp'
        // 排除差链路仅在固件安装了 mptcp-endpoint 且 TCP 模式下可用/默认开启
        const meAvailable = config.mptcpEndpointAvailable === true
        this.ServerConfig.mptcpEndpointAvailable = meAvailable
        this.ServerConfig.excludeBadLinks = (!meAvailable || transport === 'udp')
          ? false
          : config.excludeBadLinks !== false
        this.hasUnsavedChanges = false
        this.$oui.setUnsaved(false)
      }).catch(() => {})
    },
    // 获取状态信息
    fetchStaticInfo() {
      this.fetchServerNode()
      this.fetchServerVersion()
    },
    async refreshOnce() {
      if (this.stopped || this.isEditing || this.hasUnsavedChanges)
        return
      await this.fetchServerStatus()
    },
    withTimeout(promise, ms, operation) {
      return new Promise((resolve, reject) => {
        const timer = setTimeout(() => {
          reject(new Error(`${operation} timeout after ${ms}ms`))
        }, ms)
        Promise.resolve(promise).then((value) => {
          clearTimeout(timer)
          resolve(value)
        }, (err) => {
          clearTimeout(timer)
          reject(err)
        })
      })
    },
    // 保存配置
    saveConfig() {
      if (this.saving)
        return
      this.$refs.serverForm.validate(async(valid) => {
        if (!valid)
          return
        this.saving = true
        try {
          const result = await this.applyConfig().catch(() => -1)
          if (result !== 0) {
            this.$message.error(this.$t('保存失败: '))
            return
          }
          this.hasUnsavedChanges = false
          this.$oui.setUnsaved(false)
          this.$message({
            message: this.$t('保存成功'),
            type: 'success'
          })
          this.startFastStatusPolling()
        } finally {
          this.saving = false
        }
      })
    },
    // 保存聚合模式配置: 工作模式 + 服务器IP/端口 + 传输模式, 一次下发
    // 返回 0 表示成功
    applyConfig() {
      const params = {
        mode: 'aggregate',
        ip: this.ServerConfig.ip,
        port: this.ServerConfig.port,
        transport: this.ServerConfig.transport,
        excludeBadLinks: this.ServerConfig.mptcpEndpointAvailable === true &&
          this.ServerConfig.transport === 'tcp' && this.ServerConfig.excludeBadLinks === true
      }
      this.serverStatus.checked = false
      this.serverStatus.connected = false
      this.serverStatus.rtt = 0
      return this.$oui.call('serverManager', 'applyAggregateConfig', params)
    },
    // IP格式是否合法(空值由 required 规则校验)
    validateIP(rule, value, callback) {
      const ip = String(value)
      if (!/^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$/.test(ip) ||
        ip.split('.').some(part => parseInt(part, 10) < 0 || parseInt(part, 10) > 255)) {
        callback(new Error(this.$t('非法的IP地址')))
        return
      }
      callback()
    },
    fetchServerNode() {
      this.$oui.call('serverManager', 'getServerNode').then(node => {
        if (this.stopped)
          return
        if (node) {
          this.serverStatus.location = node
        }
      }).catch(() => {})
    },
    fetchServerVersion() {
      this.$oui.call('serverManager', 'getServerVersion').then(version => {
        if (this.stopped)
          return
        if (version) {
          this.serverStatus.version = version
        }
      }).catch(() => {})
    },
    // 获取tun口rtt
    fetchServerRTT() {
      return this.withTimeout(this.$oui.call('serverManager', 'getHostRtt'), 5000, 'getHostRtt').then(state => {
        if (this.stopped)
          return
        this.serverStatus.checked = true
        if (!state || !state.reachable) {
          this.serverStatus.connected = false
          this.serverStatus.rtt = 0
          return
        }
        this.serverStatus.rtt = parseInt(state.rtt_ms)
      }).catch(() => {
        if (this.stopped)
          return
        this.serverStatus.checked = false
        this.serverStatus.rtt = 0
      })
    },
    fetchVPNrtt() {
      return this.withTimeout(this.$oui.call('serverManager', 'getVPNrtt'), 5000, 'getVPNrtt').then(state => {
        if (this.stopped)
          return
        this.serverStatus.checked = true
        if (!state || !state.reachable) {
          // 隧道不可达时回退探测服务器主机, 用于区分"服务器不可达"与"隧道异常"
          this.serverStatus.connected = false
          return this.fetchServerRTT()
            .catch(() => {})
        }
        this.serverStatus.connected = true
        this.serverStatus.rtt = parseInt(state.rtt_ms)
        this.finishSettling()
      }).catch(() => {
        if (this.stopped)
          return
        this.serverStatus.checked = false
        this.serverStatus.connected = false
        this.serverStatus.rtt = 0
      })
    },
    async fetchServerStatus() {
      if (this.stopped || this.statusInFlight)
        return
      this.statusInFlight = true
      try {
        await this.fetchVPNrtt()
      } finally {
        this.statusInFlight = false
      }
    },
    getConnectionStatusText() {
      if (this.statusSettling && !this.serverStatus.connected)
        return this.$t('检测中')
      if (!this.serverStatus.checked)
        return this.$t('检测中')
      return this.serverStatus.connected ? this.$t('已连接') : this.$t('未连接')
    },
    getRttText() {
      if (this.statusSettling && !this.serverStatus.connected)
        return this.$t('检测中')
      if (!this.serverStatus.checked)
        return this.$t('检测中')
      return `${this.serverStatus.rtt} ms`
    },
    getRttTagType(rtt) {
      if (this.statusSettling && !this.serverStatus.connected)
        return 'warning'
      if (!this.serverStatus.checked)
        return 'warning'
      if (rtt < 50) {
        return 'success'
      } else if (rtt < 100) {
        return 'info'
      } else if (rtt < 150) {
        return 'warning'
      } else {
        return 'danger'
      }
    },
    getStatusTagType() {
      if (this.statusSettling && !this.serverStatus.connected)
        return 'warning'
      if (!this.serverStatus.checked)
        return 'warning'
      return this.serverStatus.connected ? 'success' : 'danger'
    },
    handleServerIpInput(value) {
      this.ServerConfig.ip = this.normalizeServerIp(value)
      this.markUnsavedChanges()
    },
    handleTransportChange() {
      // 仅在固件安装了 mptcp-endpoint 时，切到 TCP 默认开启；切到 UDP 关闭且不可用
      this.ServerConfig.excludeBadLinks =
        this.ServerConfig.mptcpEndpointAvailable === true && this.ServerConfig.transport === 'tcp'
      this.markUnsavedChanges()
    },
    markUnsavedChanges() {
      this.hasUnsavedChanges = true
      this.$oui.setUnsaved(true)
    }
  }
}
</script>

<style scoped>
.aggregate-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 0;
  align-items: start;
}

.aggregate-grid > .config-form {
  min-width: 0;
  padding-right: var(--oui-space-5);
}

.server-ip-input {
  width: 100%;
  max-width: 280px;
}

:deep(.server-port-input) {
  width: 160px;
}

:deep(.server-port-input .el-input__inner) {
  text-align: left;
}

.config-form,
.aggregate-status {
  min-width: 0;
}

.aggregate-status {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-3);
  padding-left: var(--oui-space-5);
  border-left: 1px solid var(--el-border-color-lighter);
}

.aggregate-status-list {
  width: 100%;
}

.aggregate-status-row {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--oui-space-3);
  padding: var(--oui-space-2) 0;
  border-bottom: 1px solid var(--el-border-color-extra-light);
}

.aggregate-status-row:last-child {
  border-bottom: 0;
}

.aggregate-status-label {
  flex: none;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

.aggregate-status-value {
  min-width: 0;
  color: var(--oui-text-1);
  font-size: var(--oui-font-caption);
  text-align: right;
  overflow-wrap: anywhere;
}

.transport-row {
  display: flex;
  align-items: center;
}

.transport-label {
  box-sizing: border-box;
  flex: none;
  width: 120px;
  padding-right: 12px;
  color: var(--oui-text-2);
  font-size: var(--oui-font-body);
  text-align: left;
  line-height: 32px;
}

.transport-group {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: var(--oui-space-4);
}

.exclude-row {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: var(--oui-space-3);
}

.exclude-hint {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  line-height: 1.5;
}

:deep(.transport-group .el-radio) {
  margin-right: 0;
  height: auto;
}

:deep(.transport-group .el-radio__label) {
  padding-left: 6px;
  font-size: var(--oui-font-body);
}

:deep(.config-form .el-form-item__label) {
  color: var(--oui-text-2);
  font-size: var(--oui-font-body);
}

:deep(.config-form .el-form-item) {
  margin-bottom: var(--oui-space-4);
}

:deep(.config-form .el-button.is-loading .el-icon) {
  display: none;
}

:deep(.config-form .el-button.is-loading .el-icon + span) {
  margin-left: 0;
}

@media (max-width: 768px) {
  .aggregate-grid {
    grid-template-columns: 1fr;
  }

  .aggregate-grid > .config-form {
    padding-right: 0;
  }

  .aggregate-status {
    padding-top: var(--oui-space-4);
    padding-left: 0;
    border-top: 1px solid var(--el-border-color-lighter);
    border-left: 0;
  }
}
</style>
