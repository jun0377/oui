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
                  <div class="boot-step-title">负载均衡模式启动</div>
                  <div class="boot-step-desc">开机进入负载均衡模式并开始探测，仅对 SIM 4 / SIM 5 设置阈值</div>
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
                      <div class="mode-display-name">负载均衡模式</div>
                      <div class="mode-display-desc">通过多链路负载均衡转发流量，并根据探测结果决定是否切换聚合</div>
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
                      :max="3600"
                      :step="60"
                      :precision="0"
                      controls-position="right"
                      class="probe-time-input"
                    />
                    <span class="probe-time-suffix">秒</span>
                  </div>
                  <div class="config-item-hint">持续探测该时长后，按结果决定是否保持负载均衡</div>
                </div>
              </div>

              <div class="sim-config-block">
                <div class="sim-config-head">
                  <span class="sim-config-title">SIM 链路指标</span>
                  <span class="oui-muted" :class="{ 'is-danger-text': !enabledSims.length }">
                    SIM 4 / SIM 5 · 已启用 {{ enabledSims.length }} / {{ strategy.sims.length }} 张
                  </span>
                </div>

                <el-alert
                  v-if="!enabledSims.length"
                  class="sim-warning"
                  type="warning"
                  :closable="false"
                  show-icon
                  title="请至少启用一张 SIM 卡参与启动探测，否则无法判断是否保持负载均衡模式。"
                />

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
                          <span class="metric-field-name">MOS 评分</span>
                          <span class="metric-field-hint">1~5，越高越好</span>
                        </div>
                        <div class="metric-field-control">
                          <span class="metric-op">≥</span>
                          <el-input-number
                            v-model="sim.mos"
                            :min="1"
                            :max="5"
                            :step="0.1"
                            :precision="1"
                            :disabled="!sim.enabled"
                            controls-position="right"
                            class="metric-input"
                          />
                          <span class="metric-unit">分</span>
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

                <el-alert
                  class="sim-note"
                  type="info"
                  :closable="false"
                  show-icon
                  title="方向说明：RTT、抖动数值越小越好，需不超过设定阈值；MOS 越高越好，需不低于设定阈值；RSRP 为负值，数值越大信号越强，需不低于设定阈值。"
                />

                <el-alert
                  class="sim-note mos-note"
                  type="info"
                  :closable="false"
                  show-icon
                  title="MOS 评分说明"
                  description="MOS（Mean Opinion Score）取值范围 1~5，越接近 5 表示链路质量越好，基于 tcp-probe 的平均 RTT 与丢包率按 ITU-T G.107 E-model 计算。参考等级：≥4.0 优秀，3.5~4.0 良好，3.0~3.5 一般，<3.0 较差。建议阈值设为 3.5；要求宽松可设为 3.0，低于 3.0 不建议用于正常业务。"
                />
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
                  <div class="boot-step-desc">按步骤 1 的时长与阈值，通过 tcp-probe 探测已启用的 SIM 卡</div>
                </div>
                <el-tag class="step-tag" size="small" type="info" effect="plain" round>自动探测</el-tag>
              </div>

              <el-descriptions :column="1" border size="small" class="probe-summary">
                <el-descriptions-item label="探测时长">立即开始 · 持续 {{ strategy.probeSeconds ?? '—' }} 秒</el-descriptions-item>
                <el-descriptions-item label="探测对象">{{ enabledSims.length ? enabledSimNames : '未启用' }}</el-descriptions-item>
                <el-descriptions-item label="探测指标">RTT / 抖动 / MOS（tcp-probe）/ 连接稳定性 / RSRP</el-descriptions-item>
              </el-descriptions>

              <div v-if="probeStatus && probeStatus.available" class="probe-runtime">
                <div class="probe-runtime-head">
                  <span class="probe-runtime-title">本次探测状态</span>
                  <el-tag size="small" :type="probePhaseTag" effect="plain">{{ probePhaseText }}</el-tag>
                </div>
                <div class="probe-runtime-message">
                  <span>{{ probeStatusMessage }}</span>
                  <span v-if="probeActive" class="probe-runtime-progress">
                    已探测 {{ probeStatus.elapsed || 0 }} / {{ probeStatus.probe_seconds || strategy.probeSeconds || 0 }} 秒
                  </span>
                </div>
                <div v-if="showProbeResult && probeStatusSims.length" class="probe-runtime-results">
                  <div
                    v-for="sim in probeStatusSims"
                    :key="sim.name"
                    class="probe-runtime-sim"
                    :class="{ 'is-failed': !sim.pass && sim.enabled }"
                  >
                    <span class="probe-runtime-sim-name">SIM {{ String(sim.name || '').replace('sim', '') }}</span>
                    <span class="probe-runtime-sim-text">{{ simStatusText(sim) }}</span>
                  </div>
                </div>
              </div>

              <el-table v-if="enabledSims.length" :data="enabledSims" class="probe-threshold-list" size="small">
                <el-table-column label="SIM" width="90">
                  <template #default="{ row }">
                    <el-tag size="small" type="primary" effect="plain">SIM {{ row.index }}</el-tag>
                  </template>
                </el-table-column>
                <el-table-column label="RTT 阈值" min-width="120">
                  <template #default="{ row }">RTT ≤ {{ row.rtt ?? '—' }} ms</template>
                </el-table-column>
                <el-table-column label="抖动阈值" min-width="120">
                  <template #default="{ row }">抖动 ≤ {{ row.jitter ?? '—' }} ms</template>
                </el-table-column>
                <el-table-column label="MOS 阈值" min-width="110">
                  <template #default="{ row }">MOS ≥ {{ row.mos ?? '—' }}</template>
                </el-table-column>
                <el-table-column label="RSRP 阈值" min-width="130">
                  <template #default="{ row }">RSRP ≥ {{ row.rsrp ?? '—' }} dBm</template>
                </el-table-column>
              </el-table>
              <el-empty v-else :image-size="60" description="尚未启用 SIM 卡，请先在步骤 1 中启用至少一张 SIM 卡参与探测。" />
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
                  <div class="boot-step-desc">按探测结果及可用回退链路情况保持负载均衡或切换聚合模式</div>
                </div>
                <el-tag class="step-tag" size="small" type="info" effect="plain" round>自动切换</el-tag>
              </div>

              <div class="flow-outcomes">
                <el-alert
                  class="flow-outcome is-success"
                  type="success"
                  :closable="false"
                  show-icon
                  title="全部达标"
                  description="保持负载均衡模式"
                />
                <el-alert
                  class="flow-outcome is-warning"
                  type="warning"
                  :closable="false"
                  show-icon
                  title="任一未达标，且回退链路可用"
                  description="SIM1~SIM3 或 WANx 有可用网络，切换到聚合模式"
                />
                <el-alert
                  class="flow-outcome is-info"
                  type="info"
                  :closable="false"
                  show-icon
                  title="任一未达标，且无回退链路"
                  description="SIM1~SIM3 或 WANx 均无网络，聚合模式不可用，保持负载均衡模式"
                />
              </div>

              <el-alert
                class="result-note"
                type="info"
                :closable="false"
                show-icon
                title="判定标准：探测结束后，所有已启用 SIM 卡在 tcp-probe 中保持在线稳定（无 down/degraded/因网络问题导致的异常重连），且 RTT、抖动、MOS、RSRP 均达到步骤 1 设定的阈值时视为全部达标（MOS 按 ITU-T G.107 E-model 基于 tcp-probe 平均 RTT/丢包计算）。未达标时仅当 SIM1~SIM3 或 WANx 中至少一条链路在 tcp-probe 中处于在线可用状态才切换到聚合模式，否则保持负载均衡模式。"
              />
            </div>
          </div>
        </div>

        <div class="oui-actionbar boot-actionbar">
          <el-button class="boot-reset-btn" @click="restoreDefaults">恢复默认</el-button>
          <el-button :loading="stopping" :disabled="!probeActive" @click="stopProbe">停止探测</el-button>
          <el-button :loading="reprobing" @click="restartProbe">重新探测</el-button>
          <el-button type="primary" :loading="saving" @click="saveStrategy">保存 &amp; 应用</el-button>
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
  jitter: 60,
  mos: 3.5,
  rsrp: -105
}

const METRIC_FIELDS = [
  { key: 'rtt', label: 'RTT', min: 1, max: 5000 },
  { key: 'jitter', label: '抖动', min: 1, max: 2000 },
  { key: 'mos', label: 'MOS', min: 1, max: 5 },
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
    mos: DEFAULT_THRESHOLDS.mos,
    rsrp: DEFAULT_THRESHOLDS.rsrp
  }
}

function createDefaultStrategy() {
  return {
    probeSeconds: 300,
    sims: BOOT_SIMS.map(createDefaultSim)
  }
}

export default {
  name: 'BootSet',
  data() {
    return {
      strategy: createDefaultStrategy(),
      savedSnapshot: '',
      unsavedReady: false,
      saving: false,
      stopping: false,
      reprobing: false,
      probeStatus: null,
      statusTimer: null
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
    },
    probeActive() {
      return !!(this.probeStatus && ['waiting', 'probing'].includes(this.probeStatus.phase))
    },
    probeStatusSims() {
      return (this.probeStatus && Array.isArray(this.probeStatus.sims)) ? this.probeStatus.sims : []
    },
    probePhaseText() {
      const phase = this.probeStatus && this.probeStatus.phase
      const map = {
        waiting: '等待链路就绪',
        probing: '正在探测',
        switching: '正在切换模式',
        done: '探测完成',
        stopped: '已停止探测'
      }
      return map[phase] || '未知状态'
    },
    probePhaseTag() {
      const phase = this.probeStatus && this.probeStatus.phase
      if (phase === 'done') {
        return this.probeStatus.result === 'keep_balance' ? 'success' : 'warning'
      }
      if (phase === 'probing') return 'primary'
      if (phase === 'switching') return 'warning'
      if (phase === 'stopped') return 'info'
      return 'info'
    },
    probeStatusMessage() {
      const status = this.probeStatus || {}
      if (status.phase === 'waiting') return '等待负载均衡模式与 SIM 链路就绪'
      if (status.phase === 'probing') return '正在通过 tcp-probe 探测链路质量'
      if (status.phase === 'switching') return '探测未达标，正在切换聚合模式'
      if (status.phase === 'done') {
        if (status.result === 'keep_balance')
          return '全部启用 SIM 达标，保持负载均衡模式'
        if (status.result === 'keep_balance_no_fallback')
          return 'SIM 未达标，但 SIM1~SIM3 / WAN 均无可用网络，聚合模式不可用，保持负载均衡模式'
        return '存在 SIM 未达标，已切换聚合模式'
      }
      if (status.phase === 'stopped') return '探测已停止，当前保持原工作模式'
      return status.message || ''
    },
    showProbeResult() {
      return !!(this.probeStatus && ['done', 'stopped'].includes(this.probeStatus.phase))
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
    this.loadStrategy()
    this.fetchStatus()
    this.startStatusPolling()
  },
  beforeUnmount() {
    this.stopStatusPolling()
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
    toNumber(value, fallback) {
      const n = Number(value)
      return Number.isFinite(n) ? n : fallback
    },
    applyLoadedStrategy(data) {
      if (!data || !Array.isArray(data.sims))
        return false

      const byName = {}
      data.sims.forEach(item => {
        if (item && (item.ifname || item.name))
          byName[item.ifname || item.name] = item
      })

      const sims = BOOT_SIMS.map(base => {
        const src = byName[base.ifname]
        if (!src)
          return createDefaultSim(base)
        return {
          ...base,
          enabled: !!(src.enabled === true || src.enabled === 1 || src.enabled === '1'),
          rtt: this.toNumber(src.rtt, DEFAULT_THRESHOLDS.rtt),
          jitter: this.toNumber(src.jitter, DEFAULT_THRESHOLDS.jitter),
          mos: this.toNumber(src.mos, DEFAULT_THRESHOLDS.mos),
          rsrp: this.toNumber(src.rsrp, DEFAULT_THRESHOLDS.rsrp)
        }
      })

      this.strategy = {
        probeSeconds: this.toNumber(data.probeSeconds, 300),
        sims
      }
      return true
    },
    loadStrategy() {
      this.unsavedReady = false
      if (!this.$oui || typeof this.$oui.call !== 'function') {
        this.$nextTick(() => this.resetUnsavedBaseline())
        return Promise.resolve()
      }
      return this.$oui.call('bootmode', 'get_config').then(res => {
        this.applyLoadedStrategy(res)
      }).catch(() => {}).then(() => {
        this.$nextTick(() => this.resetUnsavedBaseline())
      })
    },
    fetchStatus() {
      if (!this.$oui || typeof this.$oui.call !== 'function')
        return Promise.resolve()
      return this.$oui.call('bootmode', 'get_status').then(res => {
        if (res && res.available)
          this.probeStatus = res
      }).catch(() => {})
    },
    startStatusPolling() {
      this.stopStatusPolling()
      this.statusTimer = setInterval(() => {
        this.fetchStatus()
      }, 2000)
    },
    stopStatusPolling() {
      if (this.statusTimer) {
        clearInterval(this.statusTimer)
        this.statusTimer = null
      }
    },
    fmtMetric(value) {
      if (value === null || value === undefined || value === '')
        return '-'
      const n = Number(value)
      if (!Number.isFinite(n))
        return '-'
      return String(Math.round(n * 10) / 10)
    },
    simStatusText(sim) {
      if (!sim || !sim.enabled)
        return '未参与探测'
      if (sim.state === 'pending' || sim.state === 'disabled')
        return (this.probeStatus && this.probeStatus.phase === 'stopped') ? '探测已停止' : '等待探测结果'
      const reasonMap = {
        tcp_probe_unavailable: 'tcp-probe 无数据',
        tcp_probe_stale: 'tcp-probe 数据过期',
        tcp_probe_unprobeable: 'tcp-probe 无法探测',
        tcp_probe_down: '链路断开',
        tcp_probe_degraded: '链路降级',
        tcp_probe_reconnect: '异常重连',
        tcp_probe_not_up: '链路未在线',
        rtt_exceeded: 'RTT 超限',
        jitter_exceeded: '抖动超限',
        mos_unavailable: 'MOS 无数据',
        mos_below_threshold: 'MOS 偏低',
        rsrp_unavailable: 'RSRP 无数据',
        rsrp_below_threshold: 'RSRP 偏低'
      }
      const reasonText = String(sim.reason || '').split(',').filter(Boolean).map(item => reasonMap[item] || item).join('、')
      const reconnects = sim.reconnects === null || sim.reconnects === undefined ? '-' : sim.reconnects
      return `RTT ${this.fmtMetric(sim.rtt_ms)}ms · 抖动 ${this.fmtMetric(sim.jitter_ms)}ms · MOS ${this.fmtMetric(sim.mos)} · RSRP ${this.fmtMetric(sim.rsrp_dbm)}dBm · 网络重连 ${reconnects} 次 · ${sim.pass ? '达标' : '未达标'}${reasonText ? '（' + reasonText + '）' : ''}`
    },
    stopProbe() {
      if (this.stopping || !this.$oui || typeof this.$oui.call !== 'function')
        return
      this.stopping = true
      return this.$oui.call('bootmode', 'stop_probe', {}).then(res => {
        if (res && res.ok === false)
          throw new Error(res.error || '停止探测失败')
        if (res && res.status && res.status.available)
          this.probeStatus = res.status
        this.$message.success('已停止探测')
        return this.fetchStatus()
      }).catch(err => {
        const msg = (err && (err.message || (err.response && err.response.data && err.response.data.message))) || 'bootmode 服务不可用'
        this.$message.error('停止探测失败：' + msg)
      }).then(() => {
        this.stopping = false
      })
    },
    restartProbe() {
      if (this.reprobing || !this.$oui || typeof this.$oui.call !== 'function')
        return
      this.reprobing = true
      return this.$oui.call('bootmode', 'restart_probe', {}).then(res => {
        if (res && res.ok === false)
          throw new Error(res.error || '重新探测失败')
        this.$message.success('已开始重新探测')
        return this.fetchStatus()
      }).catch(err => {
        const msg = (err && (err.message || (err.response && err.response.data && err.response.data.message))) || 'bootmode 服务不可用'
        this.$message.error('重新探测失败：' + msg)
      }).then(() => {
        this.reprobing = false
        setTimeout(() => {
          this.fetchStatus()
        }, 1200)
      })
    },
    isValidStrategy() {
      const duration = Number(this.strategy.probeSeconds)
      if (this.strategy.probeSeconds === null || this.strategy.probeSeconds === '' ||
        !Number.isFinite(duration) || duration < 1 || duration > 3600) {
        this.$message.warning('探测时长需在 1 ~ 3600 秒之间')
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

      const payload = {
        probeSeconds: Number(this.strategy.probeSeconds),
        sims: this.strategy.sims.map(sim => ({
          ifname: sim.ifname,
          enabled: !!sim.enabled,
          rtt: Number(sim.rtt),
          jitter: Number(sim.jitter),
          mos: Number(sim.mos),
          rsrp: Number(sim.rsrp)
        }))
      }

      this.saving = true
      return this.$oui.call('bootmode', 'save_config', payload).then(res => {
        if (res && res.ok === false)
          throw new Error(res.error || '保存失败')
        if (res && Array.isArray(res.sims))
          this.applyLoadedStrategy(res)
        this.$nextTick(() => this.resetUnsavedBaseline())
        this.$message.success('启动设置已保存')
        this.fetchStatus()
      }).catch(err => {
        const msg = (err && (err.message || (err.response && err.response.data && err.response.data.message))) || 'bootmode 服务不可用'
        this.$message.error('保存启动设置失败：' + msg)
      }).then(() => {
        this.saving = false
      })
    },
    restoreDefaults() {
      this.$confirm('恢复默认启动流程？当前修改将被覆盖。', '恢复默认', {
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
  margin-bottom: var(--oui-space-3);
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
  grid-template-columns: repeat(4, minmax(0, 1fr));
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
  margin-top: var(--oui-space-3);
}

.sim-note .el-icon,
.result-note .el-icon {
  flex: none;
  margin-top: 2px;
}

/* ---- 步骤 2: 探测摘要 ---- */
.probe-summary {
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

.probe-runtime {
  margin-top: var(--oui-space-3);
  padding: 12px 14px;
  border: var(--oui-border);
  border-radius: var(--oui-radius);
  background: var(--el-bg-color);
}

.probe-runtime-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px;
}

.probe-runtime-title {
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  font-weight: 600;
}

.probe-runtime-message {
  display: flex;
  flex-wrap: wrap;
  align-items: baseline;
  justify-content: space-between;
  gap: 4px 12px;
  margin-top: 6px;
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
  line-height: 1.5;
}

.probe-runtime-progress {
  color: var(--oui-text-3);
  white-space: nowrap;
}

.probe-runtime-results {
  display: flex;
  flex-direction: column;
  gap: 6px;
  margin-top: 10px;
  padding-top: 10px;
  border-top: 1px dashed var(--el-border-color-lighter);
}

.probe-runtime-sim {
  display: flex;
  flex-wrap: wrap;
  align-items: baseline;
  gap: 4px 10px;
  padding: 7px 10px;
  border-radius: calc(var(--oui-radius) - 2px);
  background: var(--el-fill-color-light);
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
  line-height: 1.5;
}

.probe-runtime-sim.is-failed {
  background: var(--el-color-warning-light-9);
  color: var(--el-color-warning-dark-2);
}

.probe-runtime-sim-name {
  flex: none;
  color: var(--oui-text-1);
  font-weight: 600;
}

.probe-runtime-sim-text {
  min-width: 0;
}

.probe-threshold-list {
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
  grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
  gap: var(--oui-space-3);
  margin-top: var(--oui-space-3);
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
@media (max-width: 1100px) {
  .sim-metrics {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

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
