<template>
  <div class="oui-page">
    <div class="oui-page-header">
      <div class="oui-page-heading">
        <h1 class="oui-page-title">{{ $t('管理平台') }}</h1>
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
                  <div class="oui-metric-value mgmt-address oui-mono">{{ overview.serverAddr || '--' }}</div>
                </div>
              </div>
            </section>

            <section class="oui-section">
              <div class="oui-section-header">
                <span class="oui-section-title">{{ $t('连接状态') }}</span>
              </div>
              <div class="oui-section-body">
                <div class="mgmt-status-line">
                  <el-tag :type="statusInfo.className || 'info'" effect="light" round class="mgmt-status-tag">{{ statusInfo.label }}</el-tag>
                  <span class="oui-metric-meta">
                    {{ $t('上报状态') }}: {{ overview.reporting ? $t('上报中') : $t('未上报') }}
                  </span>
                  <span v-if="statusReason" class="oui-metric-meta mgmt-status-reason">{{ statusReason }}</span>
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
              <el-table v-if="announcements.length" :data="announcements" class="announce-list notice-list" size="small">
                <el-table-column label="时间" width="160">
                  <template #default="{ row }">
                    <span class="announce-date oui-mono">{{ formatAnnouncementTime(row.created_at) }}</span>
                  </template>
                </el-table-column>
                <el-table-column label="内容" min-width="200">
                  <template #default="{ row }">
                    <span class="announce-text notice-content">{{ row.content }}</span>
                  </template>
                </el-table-column>
              </el-table>
              <el-empty v-else :description="$t('暂无公告')" :image-size="60" />
            </div>
          </section>

          <section class="oui-section">
            <div class="oui-section-header">
              <span class="oui-section-title">{{ $t('服务器控制日志') }}</span>
              <span class="oui-muted">{{ commandLogs.length }}</span>
            </div>
            <div class="oui-section-body">
              <el-table v-if="commandLogs.length" :data="commandLogs" class="announce-list cmd-list" size="small">
                <el-table-column label="时间" width="160">
                  <template #default="{ row }">
                    <span class="announce-date oui-mono">{{ row.time }}</span>
                  </template>
                </el-table-column>
                <el-table-column label="指令" width="150">
                  <template #default="{ row }">
                    <el-tag size="small" class="cmd-tag">{{ row.action }}</el-tag>
                  </template>
                </el-table-column>
                <el-table-column label="参数 / 状态" min-width="200">
                  <template #default="{ row }">
                    <template v-if="row.stage === 'received'">
                      <span
                        class="announce-text cmd-params"
                        :title="buildRawCommandText(row)"
                      >{{ describeCommand(row) }}</span>
                      <el-tag
                        v-if="row.result === 'duplicate'"
                        size="small"
                        class="cmd-tag"
                        type="warning"
                      >{{ $t('重复') }}</el-tag>
                    </template>
                    <span v-else class="announce-text cmd-elapsed">{{ formatElapsed(row) }}</span>
                  </template>
                </el-table-column>
                <el-table-column label="结果" width="120">
                  <template #default="{ row }">
                    <el-tag
                      v-if="row.stage === 'finished'"
                      size="small"
                      class="cmd-tag"
                      :type="getResultTagType(row.result)"
                      :title="row.error || ''"
                    >{{ getResultLabel(row.result) }}</el-tag>
                  </template>
                </el-table-column>
              </el-table>
              <el-empty v-else :description="$t('暂无控制指令')" :image-size="60" />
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

              <!-- for="" 让 Element 用 div 渲染标签, 避免 label[for] 指向 radio-group 容器 -->
              <el-form-item :label="$t('数据上报间隔')" for="">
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
            <div v-if="logs.length" ref="logList" class="log-list">
              <el-table :data="logs" size="small" style="width: 100%">
                <el-table-column label="级别" width="100">
                  <template #default="{ row }">
                    <el-tag :type="getLogTagType(row.level)" size="small" class="log-level">{{ row.level }}</el-tag>
                  </template>
                </el-table-column>
                <el-table-column label="时间" width="160">
                  <template #default="{ row }">
                    <span class="log-time oui-mono">{{ row.time }}</span>
                  </template>
                </el-table-column>
                <el-table-column label="内容" min-width="200">
                  <template #default="{ row }">
                    <span class="log-message" :class="{ 'log-message-json': hasJsonPayload(row.message) }">{{ row.message }}</span>
                  </template>
                </el-table-column>
              </el-table>
            </div>
            <el-empty v-else :description="$t('暂无日志')" :image-size="60" />
          </div>
        </section>
      </el-tab-pane>

    </el-tabs>
  </div>
</template>

<script>
import { describeCommand as buildCommandDescription, buildRawCommandText as buildCommandTooltip } from './commandCatalog'

// 连接状态码 -> 文案/样式(el-tag type)
const STATUS_META = {
  not_running: { label: '服务未运行', className: 'warning' },
  no_network: { label: '无网络', className: 'warning' },
  connecting: { label: '连接中', className: 'warning' },
  connected: { label: '已连接', className: 'success' },
  auth_failed: { label: '认证失败', className: 'danger' },
  cert_error: { label: '证书错误', className: 'danger' },
  unreachable: { label: '服务器不可达', className: 'danger' },
  failed: { label: '连接失败', className: 'danger' }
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
        // 简短失败原因码与 broker 地址, 用于连接状态提示
        reason: '',
        broker: '',
        // 是否正在上报状态/遥测
        reporting: false
      },
      settings: {
        serverAddr: '',
        serverPort: 65333,
        interval: 30,
        enable: true
      },
      // 需与 mqtt-client 脚本 normalize_uint(interval, 30, 5, 80) 的范围一致
      intervalOptions: [5, 10, 15, 30, 60],
      // 服务器通过 MQTT 同步的公告(来自 /etc/oui-announcements.json)
      announcements: [],
      // 服务器通过 MQTT 下发的控制指令历史(来自 /opt/db/mqtt-commands.db)
      commandLogs: [],
      commandTimer: null,
      logs: [],
      logTimer: null
    }
  },
  created() {
    this.refresh()
    this.startCommandPolling()
    // 服务启动或重启有延迟, 稍后再刷新一次状态
    this.statusTimer = setTimeout(() => this.fetchStatus(), 4000)
  },
  beforeUnmount() {
    clearTimeout(this.statusTimer)
    this.stopLogPolling()
    this.stopCommandPolling()
  },
  watch: {
    activeTab(tab) {
      if (tab === 'logs') {
        this.stopCommandPolling()
        this.startLogPolling()
      } else {
        this.stopLogPolling()
        if (tab === 'overview') {
          this.fetchStatus()
          this.fetchCommands()
          this.fetchAnnouncements()
          this.startCommandPolling()
        } else {
          this.stopCommandPolling()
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
    },
    statusReason() {
      const status = this.overview.status
      if (!status || status === 'connected' || status === 'not_running')
        return ''
      if (status === 'connecting' && !this.overview.reason)
        return ''
      const addr = this.overview.broker || this.overview.serverAddr || ''
      switch (this.overview.reason) {
      case 'server_public_ip_unset':
        return this.$t('服务器公网IP未设置')
      case 'auth':
        return this.$t('认证失败')
      case 'cert':
        return this.$t('证书错误')
      case 'dns':
        return this.$t('域名解析失败 {addr}', { addr })
      case 'refused':
        return this.$t('服务器拒绝连接 {addr}', { addr })
      case 'timeout':
        return this.$t('连接超时 {addr}', { addr })
      case 'no_route':
        return this.$t('无可用默认路由')
      case 'unreachable':
        return this.$t('无法连接 {addr}', { addr })
      default:
        if (status === 'no_network')
          return this.$t('无可用默认路由')
        return addr ? this.$t('无法连接 {addr}', { addr }) : this.$t('连接失败')
      }
    }
  },
  methods: {
    refresh() {
      this.fetchConfig()
      this.fetchStatus()
      this.fetchAnnouncements()
      this.fetchCommands()
      this.fetchLogs()
    },
    // 读取服务器公告(按发布时间倒序)
    fetchAnnouncements() {
      return this.$oui.call('mqtt', 'get_announcements').then(result => {
        const list = result && Array.isArray(result.items) ? result.items : []
        this.announcements = list
          .map(item => ({
            id: item && item.id ? String(item.id) : '',
            content: item && item.content ? String(item.content) : '',
            created_at: Number(item && item.created_at) || 0
          }))
          .filter(item => item.content)
      }).catch(() => {
        this.announcements = []
      })
    },
    // 公告发布时间: 秒级时间戳格式化为本地时间
    formatAnnouncementTime(timestamp) {
      const value = Number(timestamp)
      if (!Number.isFinite(value) || value <= 0) {
        return ''
      }
      const date = new Date(value * 1000)
      const pad = n => String(n).padStart(2, '0')
      return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())} ${pad(date.getHours())}:${pad(date.getMinutes())}`
    },
    fetchConfig() {
      return this.$oui.call('mqtt', 'get_config').then(cfg => {
        if (!cfg) {
          return
        }
        this.settings.serverAddr = cfg.server_ip || ''
        this.settings.serverPort = cfg.server_port || 65333
        // 配置值不在预设选项里时补进去, 保证当前值可见
        const interval = cfg.interval || 30
        if (!this.intervalOptions.includes(interval)) {
          this.intervalOptions.push(interval)
          this.intervalOptions.sort((a, b) => a - b)
        }
        this.settings.interval = interval
        this.settings.enable = cfg.enable !== false
        this.overview.serverAddr = cfg.server_ip
          ? `${cfg.server_ip}:${cfg.server_port || 65333}`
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
        this.overview.reason = st.reason || ''
        this.overview.broker = st.broker || ''
      }).catch(() => {
        this.overview.status = 'failed'
        this.overview.reporting = false
        this.overview.reason = ''
        this.overview.broker = ''
      })
    },
    // 读取服务器控制指令历史(最新在前)
    fetchCommands() {
      return this.$oui.call('mqtt', 'get_commands', { limit: 100 }).then(list => {
        this.commandLogs = Array.isArray(list) ? list : []
      }).catch(() => {
        this.commandLogs = []
      })
    },
    // 指令描述: 只描述服务器下发了什么操作, 与执行结果无关
    describeCommand(item) {
      return buildCommandDescription(item, this.$t)
    },
    // 悬停展示原始 action/params/cmd_id
    buildRawCommandText(item) {
      return buildCommandTooltip(item)
    },
    // 执行耗时: 异步指令没有结束耗时, 旧记录也可能没有
    formatElapsed(item) {
      if (!item || item.result === 'accepted') {
        return ''
      }
      if (item.elapsed_ms === null || item.elapsed_ms === undefined) {
        return ''
      }
      const ms = Number(item.elapsed_ms)
      if (!Number.isFinite(ms) || ms < 0) {
        return ''
      }
      if (ms < 1000) {
        return this.$t('耗时 {ms} ms', { ms })
      }
      return this.$t('耗时 {s} 秒', { s: (ms / 1000).toFixed(1) })
    },
    getResultTagType(result) {
      switch (result) {
      case 'ok': return 'success'
      case 'unsupported': return 'warning'
      case 'accepted': return 'info'
      default: return 'danger'
      }
    },
    getResultLabel(result) {
      const labels = {
        ok: '执行完毕',
        failed: '执行失败',
        timeout: '执行超时',
        unsupported: '不支持',
        accepted: '执行中'
      }
      return this.$t(labels[result] || '执行失败')
    },
    // 概览页停留期间每 5 秒刷新一次控制日志
    startCommandPolling() {
      this.stopCommandPolling()
      this.commandTimer = setInterval(() => {
        if (this.activeTab === 'overview') {
          this.fetchAnnouncements()
          this.fetchCommands()
        }
      }, 5000)
    },
    stopCommandPolling() {
      if (this.commandTimer) {
        clearInterval(this.commandTimer)
        this.commandTimer = null
      }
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
    },
    // 含 JSON 负载的日志: 允许按宽度断行, 否则只会在连字符(如 5G-2)处折行
    hasJsonPayload(message) {
      return typeof message === 'string' && message.includes('{"')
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

.mgmt-status-line {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--oui-space-3);
  min-width: 0;
}

.mgmt-status-tag {
  flex: 0 0 auto;
}

.oui-status.is-warning {
  color: var(--el-color-warning);
}

.oui-status.is-muted {
  color: var(--oui-text-3);
}

/* ---- 服务器控制日志 / 详细日志 ---- */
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
}

.announce-text {
  overflow-wrap: anywhere;
}

/* 控制指令行: 标签与文本垂直居中, 参数单行省略 */
.cmd-list .announce-item {
  align-items: center;
}

.cmd-tag {
  flex-shrink: 0;
}

.cmd-params {
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
  overflow-wrap: normal;
}

/* 公告行: 时间与正文顶部对齐, 保留换行 */
.notice-item {
  align-items: flex-start;
}

.notice-content {
  white-space: pre-wrap;
}

/* 收到指令行弱化, 执行结果行突出 */
.cmd-received .cmd-params {
  color: var(--oui-text-2);
}

.cmd-elapsed {
  color: var(--oui-text-3);
}

/* 日志正文: 中文词组不拆行, 超长英文串再按需断开 */
.log-message {
  word-break: keep-all;
  overflow-wrap: break-word;
}

/* 含 JSON 负载的行: 按容器宽度断行, 避免只在连字符(如 5G-2)处折行 */
.log-message.log-message-json {
  word-break: break-all;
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

/* “不上报”选项未选中时与普通选项一致, 仅选中时显示红色(样式见下方全局样式块) */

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

<style>
/* “不上报”选项仅选中时显示红色, 未选中时与普通选项一致 */
.mgmt-settings-form .el-radio-button.mgmt-off.is-active .el-radio-button__inner {
  background: var(--el-color-danger-light-8);
  border-color: var(--el-color-danger);
  color: var(--el-color-danger);
  box-shadow: -1px 0 0 0 var(--el-color-danger);
}
</style>

<i18n src="./locale.json"/>
