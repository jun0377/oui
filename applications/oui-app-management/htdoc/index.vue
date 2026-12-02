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
                  <div class="oui-metric-label">{{ $t('管理平台服务端地址') }}</div>
                  <div class="oui-metric-value mgmt-address oui-mono">{{ overview.serverIP || '--' }}</div>
                  <div class="oui-metric-meta">{{ $t('上报状态') }}: {{ reportStatusInfo.label }}</div>
                </div>
              </div>
            </section>

            <section class="oui-section">
              <div class="oui-section-header">
                <span class="oui-section-title">{{ $t('连接状态') }}</span>
              </div>
              <div class="oui-section-body">
                <div class="oui-metric">
                  <div class="oui-metric-label">{{ $t('延时') }}</div>
                  <div class="oui-metric-value">
                    {{ overview.latency ?? '--' }}<span class="mgmt-unit"> ms</span>
                  </div>
                  <div class="oui-metric-meta">
                    <span class="oui-status" :class="overview.connected ? 'is-success' : 'is-danger'">
                      {{ overview.connected ? $t('已连接') : $t('未连接') }}
                    </span>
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
                <el-form-item :label="$t('管理平台IP')">
                  <el-input
                    v-model="settings.serverIP"
                    :placeholder="$t('请输入管理平台IP地址')"
                  />
                </el-form-item>

                <el-form-item :label="$t('端口')">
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

              <el-form-item :label="$t('数据上报时间间隔(秒)')">
                <div class="mgmt-form-inline-body">
                  <el-select
                    v-model="settings.interval"
                    :placeholder="$t('单位: 秒')"
                    :disabled="!settings.reportEnabled"
                    class="mgmt-full-width"
                  >
                    <el-option
                      v-for="opt in intervalOptions"
                      :key="opt"
                      :label="opt + ' ' + $t('秒')"
                      :value="opt"
                    />
                  </el-select>
                  <el-tooltip
                    :content="settings.reportEnabled ? $t('当前允许数据上报') : $t('当前禁止数据上报')"
                    placement="top"
                  >
                    <el-button
                      :type="settings.reportEnabled ? 'primary' : 'danger'"
                      plain
                      @click="settings.reportEnabled = !settings.reportEnabled"
                    >
                      {{ settings.reportEnabled ? $t('禁止数据上报') : $t('允许数据上报') }}
                    </el-button>
                  </el-tooltip>
                </div>
              </el-form-item>
            </el-form>

            <div class="oui-actionbar">
              <el-button>{{ $t('恢复默认') }}</el-button>
              <el-button type="primary">{{ $t('保存 & 应用') }}</el-button>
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
            <ul v-if="logs.length" class="log-list">
              <li v-for="item in logs" :key="item.id" class="log-item">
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
export default {
  name: 'Management',
  data() {
    return {
      activeTab: 'overview',
      // 模拟数据: 用于调试, 接入后台逻辑后移除
      overview: {
        serverIP: '192.168.1.100:8080',
        connected: true,
        latency: 23,
        // 上报状态: 'normal' 正常 / 'failed' 连接失败; 'disabled' 由 settings.reportEnabled 决定
        reportStatus: 'normal'
      },
      settings: {
        serverIP: '192.168.1.100',
        serverPort: 8080,
        interval: 5,
        reportEnabled: true
      },
      intervalOptions: [1, 5, 10, 15, 30, 60],
      // 模拟公告: 用于调试, 接入后台逻辑后移除
      announcements: [
        { id: 1, time: '2026-08-09 09:00', content: '系统将于 2026-08-12 02:00 进行例行维护，届时数据上报可能短暂中断。' },
        { id: 2, time: '2026-08-01 15:30', content: '管理平台升级至 v2.4.0，新增设备分组管理功能。' }
      ],
      // 模拟日志: 用于调试, 接入后台逻辑后移除
      logs: [
        { id: 1, time: '2026-08-10 10:32:15', level: 'info', message: '数据上报成功' },
        { id: 2, time: '2026-08-10 10:31:20', level: 'warn', message: '连接延时偏高 (85ms)' },
        { id: 3, time: '2026-08-10 10:30:05', level: 'error', message: '数据上报失败, 重试中' }
      ]
    }
  },
  computed: {
    // 上报状态: 正常 / 连接失败 / 已禁用
    reportStatusInfo() {
      if (!this.settings.reportEnabled) {
        return { label: this.$t('已禁用'), type: 'disabled' }
      }
      if (this.overview.reportStatus === 'failed') {
        return { label: this.$t('连接失败'), type: 'failed' }
      }
      return { label: this.$t('正常'), type: 'normal' }
    }
  },
  methods: {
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

.mgmt-unit {
  color: var(--oui-text-3);
  font-size: var(--oui-font-body);
  font-weight: 400;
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

.mgmt-form-inline-body {
  display: flex;
  align-items: center;
  gap: var(--oui-space-3);
  max-width: 640px;
}

.mgmt-form-inline-body .el-select {
  flex: 0 1 200px;
}

.mgmt-full-width {
  width: 100%;
}

/* ---- 响应式 ---- */
@media (max-width: 768px) {
  .overview-grid,
  .mgmt-form-row {
    grid-template-columns: 1fr;
  }

  .mgmt-form-inline-body {
    flex-wrap: wrap;
  }

  .mgmt-form-inline-body .el-select {
    flex: 1 1 100%;
  }

  .log-level {
    width: auto;
  }
}
</style>

<i18n src="./locale.json"/>
