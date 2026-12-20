<template>
  <div class="oui-page boot-page">
    <div class="oui-page-header">
      <!-- <div class="oui-page-heading">
        <h1 class="oui-page-title">启动设置</h1>
        <div class="oui-page-desc">配置设备开机后的启动流程、SIM 4 / SIM 5 链路指标与探测时长</div>
      </div> -->
      <div v-if="isDirty" class="oui-page-actions">
        <el-tag type="warning" effect="light" round>有未保存修改</el-tag>
      </div>
    </div>

    <!-- 启动流程 -->
    <section class="oui-section">
      <div class="oui-section-header">
        <span class="oui-section-title">启动流程策略</span>
        <span class="oui-muted">开机后自动执行</span>
      </div>
      <div class="oui-section-body">
        <div class="boot-steps">
          <!-- 步骤 1 -->
          <div class="boot-step">
            <div class="boot-step-rail">
              <span class="boot-step-index">1</span>
              <span class="boot-step-line"></span>
            </div>
            <div class="boot-step-card">
              <div class="boot-step-head">
                <div class="boot-step-heading">
                  <div class="boot-step-title">直连模式启动</div>
                  <div class="boot-step-desc">开机后立即进入直连模式并开始探测，同时仅设置 SIM 4 / SIM 5 的链路指标与探测时长</div>
                </div>
                <el-tag size="small" type="primary" effect="plain" round>初始模式</el-tag>
              </div>

              <div class="step-config-grid">
                <div class="config-item">
                  <div class="config-item-label">开机初始模式</div>
                  <div class="mode-display">
                    <div class="mode-display-icon">
                      <el-icon :size="18"><Connection /></el-icon>
                    </div>
                    <div class="mode-display-main">
                      <div class="mode-display-name">直连模式</div>
                      <div class="mode-display-desc">不经过聚合服务器，直接通过 SIM 链路转发</div>
                    </div>
                    <el-tag size="small" type="primary" effect="plain" round>默认</el-tag>
                  </div>
                </div>

                <div class="config-item">
                  <div class="config-item-label">探测时长</div>
                  <div class="probe-time-control">
                    <span class="probe-time-prefix">持续探测</span>
                    <el-input-number
                      v-model="strategy.probeSeconds"
                      :min="1"
                      :max="600"
                      :step="1"
                      :precision="0"
                      controls-position="right"
                      class="probe-time-input"
                    />
                    <span class="probe-time-suffix">秒</span>
                  </div>
                  <div class="config-item-hint">开机后在直连模式下立即开始探测，持续该时长后根据探测结果决定模式</div>
                </div>
              </div>

              <div class="sim-config-block">
                <div class="sim-config-head">
                  <span class="sim-config-title">SIM 链路指标</span>
                  <span class="oui-muted" :class="{ 'is-danger-text': !enabledSims.length }">
                    SIM 4 / SIM 5 · 已启用 {{ enabledSims.length }} / {{ strategy.sims.length }} 张
                  </span>
                </div>

                <div v-if="!enabledSims.length" class="sim-warning">
                  <el-icon :size="16"><WarningFilled /></el-icon>
                  <span>请至少启用一张 SIM 卡参与启动探测，否则无法判断是否保持直连模式。</span>
                </div>

                <div class="sim-list">
                  <div
                    v-for="sim in strategy.sims"
                    :key="sim.index"
                    class="sim-row"
                    :class="{ 'is-off': !sim.enabled }"
                  >
                    <div class="sim-side">
                      <div class="sim-identity">
                        <div class="sim-badge">
                          <span class="sim-badge-label">SIM</span>
                          <span class="sim-badge-num">{{ sim.index }}</span>
                        </div>
                        <div class="sim-meta">
                          <div class="sim-name">SIM {{ sim.index }}</div>
                          <div class="sim-ifname oui-mono" :title="`${sim.alias} · ${sim.ifname}`">
                            {{ sim.alias }} · {{ sim.ifname }}
                          </div>
                        </div>
                      </div>
                      <div class="sim-switch">
                        <el-switch v-model="sim.enabled" />
                        <span class="sim-switch-label" :class="{ 'is-on': sim.enabled }">
                          {{ sim.enabled ? '参与启动探测' : '不参与探测' }}
                        </span>
                      </div>
                    </div>

                    <div class="sim-metrics">
                      <div class="metric-field" :class="{ 'is-disabled': !sim.enabled }">
                        <div class="metric-field-head">
                          <span class="metric-field-name">RTT</span>
                          <span class="metric-field-hint">时延上限</span>
                        </div>
                        <div class="metric-field-control">
                          <span class="metric-op">≤</span>
                          <el-input-number
                            v-model="sim.rtt"
                            :min="1"
                            :max="5000"
                            :step="10"
                            :precision="0"
                            :disabled="!sim.enabled"
                            controls-position="right"
                            class="metric-input"
                          />
                          <span class="metric-unit">ms</span>
                        </div>
                      </div>

                      <div class="metric-field" :class="{ 'is-disabled': !sim.enabled }">
                        <div class="metric-field-head">
                          <span class="metric-field-name">抖动</span>
                          <span class="metric-field-hint">上限</span>
                        </div>
                        <div class="metric-field-control">
                          <span class="metric-op">≤</span>
                          <el-input-number
                            v-model="sim.jitter"
                            :min="1"
                            :max="2000"
                            :step="5"
                            :precision="0"
                            :disabled="!sim.enabled"
                            controls-position="right"
                            class="metric-input"
                          />
                          <span class="metric-unit">ms</span>
                        </div>
                      </div>

                      <div class="metric-field" :class="{ 'is-disabled': !sim.enabled }">
                        <div class="metric-field-head">
                          <span class="metric-field-name">RSRP 信号强度</span>
                          <span class="metric-field-hint">下限</span>
                        </div>
                        <div class="metric-field-control">
                          <span class="metric-op">≥</span>
                          <el-input-number
                            v-model="sim.rsrp"
                            :min="-140"
                            :max="-40"
                            :step="1"
                            :precision="0"
                            :disabled="!sim.enabled"
                            controls-position="right"
                            class="metric-input"
                          />
                          <span class="metric-unit">dBm</span>
                        </div>
                      </div>
                    </div>
                  </div>
                </div>

                <div class="sim-note">
                  <el-icon :size="14"><InfoFilled /></el-icon>
                  <span>方向说明：RTT、抖动数值越小越好，需不超过设定阈值；RSRP 为负值，数值越大信号越强，需不低于设定阈值。</span>
                </div>
              </div>
            </div>
          </div>

          <!-- 步骤 2 -->
          <div class="boot-step">
            <div class="boot-step-rail">
              <span class="boot-step-index">2</span>
              <span class="boot-step-line"></span>
            </div>
            <div class="boot-step-card">
              <div class="boot-step-head">
                <div class="boot-step-heading">
                  <div class="boot-step-title">执行链路探测</div>
                  <div class="boot-step-desc">开机进入直连模式后立即开始，按步骤 1 设置的时长与指标阈值对已启用的 SIM 卡持续探测</div>
                </div>
                <span class="step-tag">自动探测</span>
              </div>

              <div class="probe-summary">
                <div class="probe-summary-item">
                  <span class="probe-label">探测时长</span>
                  <span class="probe-value">立即开始 · 持续 {{ strategy.probeSeconds ?? '—' }} 秒</span>
                </div>
                <div class="probe-summary-item">
                  <span class="probe-label">探测对象</span>
                  <span class="probe-value">{{ enabledSims.length ? enabledSimNames : '未启用' }}</span>
                </div>
                <div class="probe-summary-item">
                  <span class="probe-label">探测指标</span>
                  <span class="probe-value">RTT / 抖动 / RSRP</span>
                </div>
              </div>

              <div v-if="enabledSims.length" class="probe-threshold-list">
                <div v-for="sim in enabledSims" :key="sim.index" class="probe-threshold-item">
                  <span class="probe-sim-badge">SIM {{ sim.index }}</span>
                  <span class="probe-threshold">RTT ≤ {{ sim.rtt ?? '—' }} ms</span>
                  <span class="probe-threshold">抖动 ≤ {{ sim.jitter ?? '—' }} ms</span>
                  <span class="probe-threshold">RSRP ≥ {{ sim.rsrp ?? '—' }} dBm</span>
                </div>
              </div>
              <div v-else class="probe-empty">尚未启用 SIM 卡，请先在步骤 1 中启用至少一张 SIM 卡参与探测。</div>
            </div>
          </div>

          <!-- 步骤 3 -->
          <div class="boot-step">
            <div class="boot-step-rail">
              <span class="boot-step-index">3</span>
            </div>
            <div class="boot-step-card">
              <div class="boot-step-head">
                <div class="boot-step-heading">
                  <div class="boot-step-title">结果判定</div>
                  <div class="boot-step-desc">探测结束后，根据不同的探测结果决定保持直连模式还是切换到聚合模式</div>
                </div>
                <span class="step-tag">自动切换</span>
              </div>

              <div class="flow-outcomes">
                <div class="flow-outcome is-success">
                  <el-icon :size="18"><CircleCheckFilled /></el-icon>
                  <div class="flow-outcome-main">
                    <div class="flow-outcome-label">全部达标</div>
                    <div class="flow-outcome-title">保持直连模式</div>
                  </div>
                </div>
                <div class="flow-outcome is-warning">
                  <el-icon :size="18"><Switch /></el-icon>
                  <div class="flow-outcome-main">
                    <div class="flow-outcome-label">任一未达标</div>
                    <div class="flow-outcome-title">切换到聚合模式</div>
                  </div>
                </div>
              </div>

              <div class="result-note">
                <el-icon :size="14"><InfoFilled /></el-icon>
                <span>判定标准：探测结束后，所有已启用 SIM 卡的 RTT、抖动、RSRP 均达到步骤 1 设定的阈值时视为全部达标。</span>
              </div>
            </div>
          </div>
        </div>

        <div class="oui-actionbar boot-actionbar">
          <el-button class="boot-reset-btn" @click="restoreDefaults">恢复默认</el-button>
          <el-button type="primary" @click="saveStrategy">保存 &amp; 应用</el-button>
        </div>
      </div>
    </section>
  </div>
</template>

<script>
const BOOT_SIMS = [
  { index: 4, alias: '5G-4', ifname: 'sim4' },
  { index: 5, alias: '5G-5', ifname: 'sim5' }
]

const DEFAULT_THRESHOLDS = {
  rtt: 100,
  jitter: 30,
  rsrp: -105
}

const METRIC_FIELDS = [
  { key: 'rtt', label: 'RTT', min: 1, max: 5000 },
  { key: 'jitter', label: '抖动', min: 1, max: 2000 },
  { key: 'rsrp', label: 'RSRP', min: -140, max: -40 }
]

function createDefaultSim(sim) {
  return {
    index: sim.index,
    alias: sim.alias,
    ifname: sim.ifname,
    enabled: true,
    rtt: DEFAULT_THRESHOLDS.rtt,
    jitter: DEFAULT_THRESHOLDS.jitter,
    rsrp: DEFAULT_THRESHOLDS.rsrp
  }
}

function createDefaultStrategy() {
  return {
    probeSeconds: 30,
    sims: BOOT_SIMS.map(createDefaultSim)
  }
}

export default {
  name: 'BootSet',
  data() {
    return {
      strategy: createDefaultStrategy(),
      savedSnapshot: '',
      unsavedReady: false
    }
  },
  computed: {
    enabledSims() {
      return this.strategy.sims.filter(sim => sim.enabled)
    },
    enabledSimNames() {
      return this.enabledSims.map(sim => `SIM ${sim.index}`).join(' / ')
    },
    isDirty() {
      return this.unsavedReady && this.getSnapshot() !== this.savedSnapshot
    }
  },
  watch: {
    strategy: {
      deep: true,
      handler() {
        this.syncUnsaved()
      }
    }
  },
  mounted() {
    this.resetUnsavedBaseline()
  },
  beforeUnmount() {
    this.$oui.setUnsaved(false)
  },
  methods: {
    getSnapshot() {
      return JSON.stringify(this.strategy)
    },
    resetUnsavedBaseline() {
      this.savedSnapshot = this.getSnapshot()
      this.unsavedReady = true
      this.$oui.setUnsaved(false)
    },
    syncUnsaved() {
      if (!this.unsavedReady)
        return
      this.$oui.setUnsaved(this.isDirty)
    },
    isValidStrategy() {
      const duration = Number(this.strategy.probeSeconds)
      if (this.strategy.probeSeconds === null || this.strategy.probeSeconds === '' ||
        !Number.isFinite(duration) || duration < 1 || duration > 600) {
        this.$message.warning('探测时长需在 1 ~ 600 秒之间')
        return false
      }

      if (!this.enabledSims.length) {
        this.$message.warning('请至少启用一张 SIM 卡参与启动探测')
        return false
      }

      for (const sim of this.enabledSims) {
        for (const field of METRIC_FIELDS) {
          const raw = sim[field.key]
          const value = Number(raw)
          if (raw === null || raw === '' || !Number.isFinite(value)) {
            this.$message.warning(`请填写 SIM ${sim.index} 的 ${field.label} 阈值`)
            return false
          }
          if (value < field.min || value > field.max) {
            this.$message.warning(`SIM ${sim.index} 的 ${field.label} 阈值需在 ${field.min} ~ ${field.max} 之间`)
            return false
          }
        }
      }

      return true
    },
    saveStrategy() {
      if (!this.isValidStrategy())
        return

      this.savedSnapshot = this.getSnapshot()
      this.$oui.setUnsaved(false)
      this.$message.success('启动设置已保存')
    },
    restoreDefaults() {
      this.$confirm('确定要恢复默认启动流程吗？当前修改将被覆盖。', '恢复默认', {
        confirmButtonText: '恢复默认',
        cancelButtonText: '取消',
        type: 'warning'
      }).then(() => {
        this.strategy = createDefaultStrategy()
        this.$nextTick(() => this.syncUnsaved())
        this.$message.success('已恢复默认启动流程')
      }).catch(() => {})
    }
  }
}
</script>

<style scoped>
/* ---- 步骤布局 ---- */
.boot-steps {
  display: flex;
  flex-direction: column;
}

.boot-step {
  display: grid;
  grid-template-columns: 30px minmax(0, 1fr);
  column-gap: 14px;
}

.boot-step-rail {
  display: flex;
  flex-direction: column;
  align-items: center;
}

.boot-step-index {
  display: flex;
  flex: none;
  align-items: center;
  justify-content: center;
  width: 28px;
  height: 28px;
  margin-top: 14px;
  border-radius: 50%;
  background: var(--el-color-primary-light-9);
  color: var(--el-color-primary);
  font-size: 13px;
  font-weight: 700;
  line-height: 1;
}

.boot-step-line {
  flex: 1;
  width: 2px;
  min-height: 16px;
  margin: 6px 0;
  border-radius: 1px;
  background: var(--el-color-primary-light-7);
}

.boot-step:last-child .boot-step-line {
  display: none;
}

.boot-step-card {
  min-width: 0;
  margin-bottom: 12px;
  padding: 14px 16px;
  border: var(--oui-border);
  border-radius: var(--oui-radius);
  background: var(--el-fill-color-lighter);
}

.boot-step:last-child .boot-step-card {
  margin-bottom: 0;
}

.boot-step-head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: var(--oui-space-3);
}

.boot-step-heading {
  min-width: 0;
}

.boot-step-title {
  color: var(--oui-text-1);
  font-size: var(--oui-font-section);
  font-weight: 600;
  line-height: 1.45;
}

.boot-step-desc {
  margin-top: 2px;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  line-height: 1.5;
}

.step-tag {
  flex: none;
  padding: 2px 8px;
  border: 1px solid var(--el-border-color);
  border-radius: var(--oui-radius-full);
  color: var(--oui-text-3);
  font-size: 11px;
  line-height: 1.5;
  white-space: nowrap;
}

/* ---- 步骤 1: 参数设置 ---- */
.step-config-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--oui-space-3);
  margin-top: var(--oui-space-3);
}

.config-item {
  display: flex;
  flex-direction: column;
  gap: 8px;
  min-width: 0;
  padding: 12px 14px;
  border: var(--oui-border);
  border-radius: var(--oui-radius);
  background: var(--el-bg-color);
}

.config-item-label {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

.config-item-hint {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  line-height: 1.5;
}

.mode-display {
  display: flex;
  align-items: center;
  gap: 10px;
}

.mode-display-icon {
  display: flex;
  flex: none;
  align-items: center;
  justify-content: center;
  width: 34px;
  height: 34px;
  border-radius: var(--oui-radius);
  background: var(--el-color-primary-light-9);
  color: var(--el-color-primary);
}

.mode-display-main {
  flex: 1;
  min-width: 0;
}

.mode-display-name {
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  font-weight: 600;
  line-height: 1.4;
}

.mode-display-desc {
  margin-top: 1px;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  line-height: 1.5;
}

.probe-time-control {
  display: flex;
  align-items: center;
  gap: 8px;
  min-height: 34px;
}

.probe-time-prefix,
.probe-time-suffix {
  color: var(--oui-text-2);
  font-size: var(--oui-font-body);
  white-space: nowrap;
}

.probe-time-input {
  width: 120px;
}

.sim-config-block {
  margin-top: var(--oui-space-4);
}

.sim-config-head {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: var(--oui-space-3);
  margin-bottom: var(--oui-space-2);
}

.sim-config-title {
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  font-weight: 600;
}

.is-danger-text {
  color: var(--el-color-danger);
}

.sim-warning {
  display: flex;
  align-items: center;
  gap: 8px;
  margin-bottom: var(--oui-space-3);
  padding: 9px 12px;
  border: 1px solid var(--el-color-danger-light-7);
  border-radius: var(--oui-radius);
  background: var(--el-color-danger-light-9);
  color: var(--el-color-danger);
  font-size: var(--oui-font-caption);
  line-height: 1.5;
}

.sim-list {
  display: flex;
  flex-direction: column;
  gap: 10px;
}

.sim-row {
  display: grid;
  grid-template-columns: 220px minmax(0, 1fr);
  align-items: center;
  gap: var(--oui-space-4);
  padding: 12px 16px;
  border: var(--oui-border);
  border-radius: var(--oui-radius);
  background: var(--el-bg-color);
  transition: border-color 0.2s, background-color 0.2s;
}

.sim-row:hover {
  border-color: var(--el-border-color);
}

.sim-row.is-off {
  background: var(--el-fill-color-light);
}

.sim-row.is-off .sim-side {
  opacity: 0.85;
}

.sim-row.is-off .sim-metrics {
  opacity: 0.55;
}

.sim-side {
  display: flex;
  flex-direction: column;
  gap: 10px;
  min-width: 0;
}

.sim-identity {
  display: flex;
  align-items: center;
  gap: 10px;
  min-width: 0;
}

.sim-badge {
  display: flex;
  flex: none;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  width: 40px;
  height: 40px;
  border-radius: 10px;
  background: var(--el-color-primary-light-9);
  color: var(--el-color-primary);
  line-height: 1;
}

.sim-badge-label {
  font-size: 9px;
  font-weight: 600;
  letter-spacing: 0.4px;
  opacity: 0.85;
}

.sim-badge-num {
  margin-top: 2px;
  font-size: 15px;
  font-weight: 700;
}

.sim-meta {
  min-width: 0;
}

.sim-name {
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  font-weight: 600;
  line-height: 1.45;
}

.sim-ifname {
  margin-top: 2px;
  overflow: hidden;
  color: var(--oui-text-3);
  font-size: 11px;
  line-height: 1.4;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.sim-switch {
  display: flex;
  align-items: center;
  gap: 8px;
}

.sim-switch-label {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  white-space: nowrap;
}

.sim-switch-label.is-on {
  color: var(--el-color-primary);
}

.sim-metrics {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: var(--oui-space-3);
  transition: opacity 0.2s;
}

.metric-field {
  display: flex;
  flex-direction: column;
  gap: 6px;
  min-width: 0;
}

.metric-field-head {
  display: flex;
  align-items: baseline;
  gap: 6px;
  padding-left: 2px;
}

.metric-field-name {
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
  font-weight: 600;
  white-space: nowrap;
}

.metric-field-hint {
  overflow: hidden;
  color: var(--oui-text-3);
  font-size: 11px;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.metric-field-control {
  display: flex;
  align-items: center;
  gap: 6px;
}

.metric-op {
  flex: none;
  color: var(--oui-text-3);
  font-size: 14px;
  font-weight: 600;
  line-height: 1;
}

.metric-input {
  width: 118px;
  flex: none;
}

.metric-unit {
  flex: none;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  white-space: nowrap;
}

.sim-note,
.result-note {
  display: flex;
  align-items: flex-start;
  gap: 6px;
  margin-top: var(--oui-space-3);
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  line-height: 1.6;
}

.sim-note .el-icon,
.result-note .el-icon {
  flex: none;
  margin-top: 2px;
}

/* ---- 步骤 2: 探测摘要 ---- */
.probe-summary {
  display: grid;
  grid-template-columns: repeat(3, minmax(0, 1fr));
  gap: var(--oui-space-3);
  margin-top: var(--oui-space-3);
}

.probe-summary-item {
  display: flex;
  flex-direction: column;
  gap: 3px;
  min-width: 0;
  padding: 10px 12px;
  border: var(--oui-border);
  border-radius: var(--oui-radius);
  background: var(--el-bg-color);
}

.probe-label {
  color: var(--oui-text-3);
  font-size: 11px;
  line-height: 1.4;
}

.probe-value {
  overflow: hidden;
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  font-weight: 600;
  line-height: 1.5;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.probe-threshold-list {
  display: flex;
  flex-direction: column;
  gap: 8px;
  margin-top: var(--oui-space-3);
}

.probe-threshold-item {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 6px 14px;
  padding: 9px 12px;
  border: var(--oui-border);
  border-radius: var(--oui-radius);
  background: var(--el-bg-color);
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
  line-height: 1.5;
}

.probe-sim-badge {
  padding: 1px 8px;
  border-radius: var(--oui-radius-full);
  background: var(--el-color-primary-light-9);
  color: var(--el-color-primary);
  font-size: 11px;
  font-weight: 600;
}

.probe-threshold {
  white-space: nowrap;
}

.probe-empty {
  margin-top: var(--oui-space-3);
  padding: 12px 14px;
  border: 1px dashed var(--el-border-color);
  border-radius: var(--oui-radius);
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  line-height: 1.5;
  text-align: center;
}

/* ---- 步骤 3: 判定结果 ---- */
.flow-outcomes {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--oui-space-3);
  margin-top: var(--oui-space-3);
}

.flow-outcome {
  display: flex;
  align-items: center;
  gap: 10px;
  padding: 12px 14px;
  border: 1px solid transparent;
  border-radius: var(--oui-radius);
}

.flow-outcome.is-success {
  border-color: var(--el-color-success-light-7);
  background: var(--el-color-success-light-9);
  color: var(--el-color-success);
}

.flow-outcome.is-warning {
  border-color: var(--el-color-warning-light-7);
  background: var(--el-color-warning-light-9);
  color: var(--el-color-warning);
}

.flow-outcome-main {
  min-width: 0;
}

.flow-outcome-label {
  font-size: 11px;
  line-height: 1.4;
  opacity: 0.9;
}

.flow-outcome-title {
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  font-weight: 600;
  line-height: 1.45;
}

.boot-actionbar .boot-reset-btn {
  margin-right: auto;
}

/* ---- 响应式 ---- */
@media (max-width: 900px) {
  .step-config-grid {
    grid-template-columns: 1fr;
  }

  .sim-row {
    grid-template-columns: 1fr;
    gap: var(--oui-space-3);
  }

  .sim-side {
    flex-direction: row;
    align-items: center;
    justify-content: space-between;
  }

  .probe-summary {
    grid-template-columns: 1fr;
  }
}

@media (max-width: 640px) {
  .boot-step {
    grid-template-columns: 24px minmax(0, 1fr);
    column-gap: 10px;
  }

  .boot-step-index {
    width: 24px;
    height: 24px;
    font-size: 12px;
  }

  .sim-metrics {
    grid-template-columns: 1fr;
  }

  .flow-outcomes {
    grid-template-columns: 1fr;
  }

  .sim-config-head {
    flex-direction: column;
    align-items: flex-start;
    gap: 4px;
  }
}
</style>

<i18n src="./locale.json"/>
