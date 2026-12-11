<template>
  <div class="oui-page">
    <div class="oui-page-header">
      <div class="oui-page-heading">
        <h1 class="oui-page-title">{{ $t('管理平台') }}</h1>
        <div class="oui-page-desc">管理平台连接状态、上报配置与运行日志</div>
      </div>
    </div>

    <el-tabs v-model="activeTab" class="management-tabs">

      <!-- Tab 1: 概览 -->
      <el-tab-pane :label="$t('概览')" name="overview">
        <div class="tab-stack">
          <div class="overview-grid">
            <section class="oui-section">
              <div class="oui-section-header">
                <span class="oui-section-title">{{ $t('平台地址') }}</span>
              </div>
              <div class="oui-section-body">
                <div class="oui-metric">
                  <div class="oui-metric-label">{{ $t('服务器IP') }}</div>
                  <div class="oui-metric-value mgmt-address oui-mono">{{ overview.serverAddr || '--' }}</div>
                </div>
              </div>
            </section>

            <section class="oui-section">
              <div class="oui-section-header">
                <span class="oui-section-title">{{ $t('连接状态') }}</span>
              </div>
              <div class="oui-section-body">
                <div class="oui-metric">
                  <span class="oui-status" :class="statusInfo.className">{{ statusInfo.label }}</span>
                  <div class="oui-metric-meta">
                    {{ $t('上报状态') }}: {{ overview.reporting ? $t('上报中') : $t('未上报') }}
                  </div>
                </div>
              </div>
            </section>
          </div>

          <section class="oui-section">
            <div class="oui-section-header">
              <span class="oui-section-title">{{ $t('服务器公告') }}</span>
              <span class="oui-muted">{{ announcements.length }}</span>
            </div>
            <div class="oui-section-body">
              <ul v-if="announcements.length" class="announce-list">
                <li v-for="item in announcements" :key="item.id" class="announce-item">
                  <span class="announce-date oui-mono">{{ item.time }}</span>
                  <span class="announce-text">{{ item.content }}</span>
                </li>
              </ul>
              <div v-else class="announce-empty">{{ $t('暂无公告') }}</div>
            </div>
          </section>
        </div>
      </el-tab-pane>

      <!-- Tab 2: 设置 -->
      <el-tab-pane :label="$t('设置')" name="settings">
        <section class="oui-section">
          <div class="oui-section-header">
            <span class="oui-section-title">{{ $t('设置') }}</span>
          </div>
          <div class="oui-section-body">
            <el-form class="mgmt-settings-form" label-position="top">
              <div class="mgmt-form-row">
                <el-form-item :label="$t('服务器IP')">
                  <el-input
                    v-model="settings.serverAddr"
                    :placeholder="$t('请输入服务器IP')"
                  />
                </el-form-item>

                <el-form-item :label="$t('服务器端口')">
                  <el-input-number
                    v-model="settings.serverPort"
                    :min="1"
                    :max="65535"
                    :placeholder="$t('请输入端口号')"
                    :controls="false"
                    class="mgmt-full-width"
                  />
                </el-form-item>
              </div>

              <el-form-item :label="$t('数据上报')">
                <el-radio-group v-model="reportChoice">
                  <el-radio-button :value="0" class="mgmt-off">{{ $t('不上报') }}</el-radio-button>
                  <el-radio-button v-for="opt in intervalOptions" :key="opt" :value="opt">
                    {{ opt }} {{ $t('秒') }}
                  </el-radio-button>
                </el-radio-group>
              </el-form-item>
            </el-form>

            <div class="oui-actionbar">
              <el-button type="primary" :loading="saving" @click="saveConfig">{{ $t('保存 & 应用') }}</el-button>
            </div>
          </div>
        </section>
      </el-tab-pane>

      <!-- Tab 3: 详细日志 -->
      <el-tab-pane :label="$t('详细日志')" name="logs">
        <section class="oui-section">
          <div class="oui-section-header">
            <span class="oui-section-title">{{ $t('详细日志') }}</span>
            <span class="oui-muted">{{ logs.length }}</span>
          </div>
          <div class="oui-section-body">
            <ul v-if="logs.length" ref="logList" class="log-list">
              <li v-for="(item, index) in logs" :key="index" class="log-item">
                <el-tag :type="getLogTagType(item.level)" size="small" class="log-level">{{ item.level }}</el-tag>
                <span class="log-time oui-mono">{{ item.time }}</span>
                <span class="log-message">{{ item.message }}</span>
              </li>
            </ul>
            <div v-else class="announce-empty">{{ $t('暂无日志') }}</div>
          </div>
        </section>
      </el-tab-pane>

    </el-tabs>
  </div>
</template>

<script>
// 连接状态码 -> 文案/样式
const STATUS_META = {
  not_running: { label: '服务未运行', className: 'is-warning' },
  no_network: { label: '无网络', className: 'is-warning' },
  connecting: { label: '连接中', className: 'is-warning' },
  connected: { label: '已连接', className: 'is-success' },
  auth_failed: { label: '认证失败', className: 'is-danger' },
  cert_error: { label: '证书错误', className: 'is-danger' },
  unreachable: { label: '服务器不可达', className: 'is-danger' },
  failed: { label: '连接失败', className: 'is-danger' }
}

export default {
  name: 'Management',
  data() {
    return {
      activeTab: 'overview',
      saving: false,
      overview: {
        serverAddr: '',
        // 控制通道状态: not_running/no_network/connecting/connected/auth_failed/cert_error/unreachable/failed
        status: 'not_running',
        // 是否正在上报状态/遥测
        reporting: false
      },
      settings: {
        serverAddr: '',
        serverPort: 443,
        interval: 30,
        enable: true
      },
      // 需与 mqtt-client 脚本 normalize_uint(interval, 30, 5, 80) 的范围一致
      intervalOptions: [5, 10, 15, 30, 60],
      // 公告暂未接入 MQTT 主题, 保持静态数据
      announcements: [
        { id: 1, time: '2026-08-09 09:00', content: '系统将于 2026-08-12 02:00 进行例行维护，届时数据上报可能短暂中断。' },
        { id: 2, time: '2026-08-01 15:30', content: '管理平台升级至 v2.4.0，新增设备分组管理功能。' }
      ],
      logs: [],
      logTimer: null
    }
  },
  created() {
    this.refresh()
    // 服务启动或重启有延迟, 稍后再刷新一次状态
    this.statusTimer = setTimeout(() => this.fetchStatus(), 4000)
  },
  beforeUnmount() {
    clearTimeout(this.statusTimer)
    this.stopLogPolling()
  },
  watch: {
    activeTab(tab) {
      if (tab === 'logs') {
        this.startLogPolling()
      } else {
        this.stopLogPolling()
        if (tab === 'overview') {
          this.fetchStatus()
        }
      }
    }
  },
  computed: {
    // 上报选择: 0 表示不上报, 其它值为上报间隔
    reportChoice: {
      get() {
        return this.settings.enable ? this.settings.interval : 0
      },
      set(value) {
        if (value === 0) {
          this.settings.enable = false
          return
        }
        this.settings.enable = true
        this.settings.interval = value
      }
    },
    // 连接状态文案与样式
    statusInfo() {
      const meta = STATUS_META[this.overview.status] || STATUS_META.failed
      return {
        label: this.$t(meta.label),
        className: meta.className
      }
    }
  },
  methods: {
    refresh() {
      this.fetchConfig()
      this.fetchStatus()
      this.fetchLogs()
    },
    fetchConfig() {
      return this.$oui.call('mqtt', 'get_config').then(cfg => {
        if (!cfg) {
          return
        }
        this.settings.serverAddr = cfg.server_ip || ''
        this.settings.serverPort = cfg.server_port || 443
        // 配置值不在预设选项里时补进去, 保证当前值可见
        const interval = cfg.interval || 30
        if (!this.intervalOptions.includes(interval)) {
          this.intervalOptions.push(interval)
          this.intervalOptions.sort((a, b) => a - b)
        }
        this.settings.interval = interval
        this.settings.enable = cfg.enable !== false
        this.overview.serverAddr = cfg.server_ip
          ? `${cfg.server_ip}:${cfg.server_port || 443}`
          : ''
      }).catch(() => {})
    },
    fetchStatus() {
      return this.$oui.call('mqtt', 'get_status').then(st => {
        if (!st) {
          return
        }
        this.overview.status = st.status || 'failed'
        this.overview.reporting = !!st.reporting
      }).catch(() => {
        this.overview.status = 'failed'
        this.overview.reporting = false
      })
    },
    fetchLogs(forceScroll = false) {
      const el = this.$refs.logList
      // 用户停留在底部时才跟随新日志滚动, 避免打断向上翻阅
      const atBottom = !el || (el.scrollHeight - el.scrollTop - el.clientHeight < 30)
      return this.$oui.call('mqtt', 'get_logs').then(logs => {
        this.logs = Array.isArray(logs) ? logs : []
        if (forceScroll || atBottom) {
          this.scrollLogsToBottom()
        }
      }).catch(() => {
        this.logs = []
      })
    },
    // 滚动到日志列表最底部(最新一条)
    scrollLogsToBottom() {
      this.$nextTick(() => {
        const el = this.$refs.logList
        if (el) {
          el.scrollTop = el.scrollHeight
        }
      })
    },
    // 日志页停留期间每 3 秒刷新一次
    startLogPolling() {
      this.stopLogPolling()
      // 进入日志页时强制滚动到最新一条
      this.fetchLogs(true)
      this.logTimer = setInterval(() => {
        if (this.activeTab === 'logs') {
          this.fetchLogs(false)
        }
      }, 3000)
    },
    stopLogPolling() {
      if (this.logTimer) {
        clearInterval(this.logTimer)
        this.logTimer = null
      }
    },
    saveConfig() {
      if (this.saving) {
        return
      }
      const addr = String(this.settings.serverAddr || '').trim()
      // 即使关闭上报, 指令通道仍需服务器地址
      if (!addr) {
        this.$message.error(this.$t('请输入服务器IP'))
        return
      }
      this.saving = true
      this.$oui.call('mqtt', 'save_config', {
        server_ip: addr,
        server_port: this.settings.serverPort,
        interval: this.settings.interval,
        enable: this.settings.enable
      }).then(result => {
        if (result !== 0) {
          this.$message.error(this.$t('保存失败'))
          return
        }
        this.settings.serverAddr = addr
        this.overview.serverAddr = `${addr}:${this.settings.serverPort}`
        this.$message.success(this.$t('保存成功'))
        // 服务重启后重新采集状态和日志
        setTimeout(() => {
          this.fetchStatus()
          this.fetchLogs()
        }, 3000)
      }).catch(() => {
        this.$message.error(this.$t('保存失败'))
      }).finally(() => {
        this.saving = false
      })
    },
    getLogTagType(level) {
      switch (String(level).toLowerCase()) {
      case 'info': return 'info'
      case 'warn':
      case 'warning': return 'warning'
      case 'error':
      case 'fatal': return 'danger'
      default: return 'info'
      }
    }
  }
}
</script>

<style scoped>
.overview-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--oui-space-4);
}

.tab-stack {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-4);
}

.mgmt-address {
  overflow: hidden;
  font-size: var(--oui-font-page-title);
  text-overflow: ellipsis;
  white-space: nowrap;
}

.oui-status.is-warning {
  color: var(--el-color-warning);
}

.oui-status.is-muted {
  color: var(--oui-text-3);
}

/* ---- 服务器公告 / 详细日志 ---- */
.announce-list,
.log-list {
  margin: 0;
  padding: 0;
  list-style: none;
}

.log-list {
  max-height: 420px;
  overflow-y: auto;
}

.announce-item,
.log-item {
  display: flex;
  align-items: baseline;
  gap: var(--oui-space-3);
  padding: var(--oui-space-2) 0;
  border-bottom: 1px solid var(--el-border-color-extra-light);
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  line-height: 1.5;
}

.announce-item:last-child,
.log-item:last-child {
  border-bottom: 0;
}

.announce-date,
.log-time {
  flex-shrink: 0;
  color: var(--oui-text-3);
}

.announce-text,
.log-message {
  flex: 1;
  min-width: 0;
  overflow-wrap: anywhere;
}

.log-level {
  flex-shrink: 0;
  width: 52px;
  justify-content: center;
  text-transform: uppercase;
}

.announce-empty {
  padding: var(--oui-space-4) 0;
  color: var(--oui-text-3);
  font-size: var(--oui-font-body);
  text-align: center;
}

/* ---- 设置表单 ---- */
.mgmt-settings-form {
  max-width: 640px;
}

.mgmt-form-row {
  display: grid;
  grid-template-columns: minmax(0, 1fr) 200px;
  gap: var(--oui-space-4);
}

.mgmt-full-width {
  width: 100%;
}

/* “不上报”选项使用淡红色背景, 与正常上报区分 */
.mgmt-off :deep(.el-radio-button__inner) {
  background: var(--el-color-danger-light-9);
  border-color: var(--el-color-danger-light-5);
  color: var(--el-color-danger);
}

.mgmt-off.is-active :deep(.el-radio-button__inner) {
  background: var(--el-color-danger-light-8);
  border-color: var(--el-color-danger);
  color: var(--el-color-danger);
  box-shadow: -1px 0 0 0 var(--el-color-danger);
}

/* ---- 响应式 ---- */
@media (max-width: 768px) {
  .overview-grid,
  .mgmt-form-row {
    grid-template-columns: 1fr;
  }

  .log-level {
    width: auto;
  }
}
</style>

<i18n src="./locale.json"/>
