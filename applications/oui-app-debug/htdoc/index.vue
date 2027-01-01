<template>
  <div class="oui-page omr-debug-page">
    <div class="oui-page-header">
      <div class="oui-page-heading">
        <h1 class="oui-page-title">调试</h1>
      </div>
      <div class="oui-page-actions">
        <el-button
          :type="debugEnabled ? 'default' : 'primary'"
          :loading="switching"
          @click="toggleDebug"
        >{{ debugEnabled ? '关闭调试' : '启用调试' }}</el-button>
      </div>
    </div>

    <el-card shadow="never">
      <template #header>
        <span class="oui-section-title">链路状态</span>
      </template>

      <el-empty
        v-if="!loading && probes.length === 0"
        :description="probeError || (debugEnabled ? '暂无 tcp-probe 状态数据，请确认 tcp-probe 服务已启动' : '调试未启用，点击右上角「启用调试」后开始采集')"
        :image-size="60"
      />
      <el-table v-else :data="probes" size="small" class="od-table">
        <el-table-column label="链路 / 隧道" min-width="140">
          <template #default="{ row }">
            <div class="od-link-name">{{ displayName(row) }}</div>
            <div class="od-link-dev oui-muted oui-mono">{{ row.device || '-' }}</div>
          </template>
        </el-table-column>
        <el-table-column label="MOS/评分(1~5,越接近5越好)" width="200" align="center">
          <template #header>
            <span title="基于 ITU-T G.107 E-model（G.711 参数，单向时延=RTT/2，丢包取最近 60s 平均）计算，1~5 分越接近 5 越好">MOS/评分(1~5,越接近5越好)</span>
          </template>
          <template #default="{ row }">
            <span class="od-num oui-mono od-mos" :class="mosClass(row)">{{ mosText(row) }}</span>
          </template>
        </el-table-column>
        <el-table-column label="状态" width="92">
          <template #default="{ row }">
            <el-tag :type="tagType(row.state, row.unprobeable)" size="small">{{ stateLabel(row.state, row.unprobeable) }}</el-tag>
          </template>
        </el-table-column>
        <el-table-column label="RTT/ms" width="88" align="right">
          <template #default="{ row }">
            <span class="od-num oui-mono">{{ fmt(row.rtt_ms, 1) }}</span>
          </template>
        </el-table-column>
        <el-table-column label="平滑 RTT/ms" width="108" align="right">
          <template #default="{ row }">
            <span class="od-num oui-mono">{{ fmt(row.rtt_ewma_ms, 1) }}</span>
          </template>
        </el-table-column>
        <el-table-column label="抖动/ms" width="88" align="right">
          <template #default="{ row }">
            <span class="od-num oui-mono">{{ fmt(row.jitter_ms, 1) }}</span>
          </template>
        </el-table-column>
        <el-table-column label="丢包/%" width="78" align="right">
          <template #default="{ row }">
            <span class="od-num oui-mono">{{ fmt(row.loss_pct, 1) }}</span>
          </template>
        </el-table-column>
        <el-table-column label="拥塞窗口/段" width="104" align="right">
          <template #default="{ row }">
            <span class="od-num oui-mono">{{ row.state === 'down' ? '--' : fmt(primaryServer(row).cwnd, 0) }}</span>
          </template>
        </el-table-column>
        <el-table-column label="MSS/B" width="82" align="right">
          <template #default="{ row }">
            <span class="od-num oui-mono">{{ row.state === 'down' ? '--' : fmt(primaryServer(row).mss, 0) }}</span>
          </template>
        </el-table-column>
        <el-table-column label="Pacing/Mbps" width="108" align="right">
          <template #default="{ row }">
            <span class="od-num oui-mono">{{ fmt(primaryServer(row).pacing_mbps, 1) }}</span>
          </template>
        </el-table-column>
        <el-table-column label="累计重传/次" width="100" align="right">
          <template #default="{ row }">
            <span class="od-num oui-mono">{{ fmt(primaryServer(row).retrans, 0) }}</span>
          </template>
        </el-table-column>
      </el-table>
    </el-card>

    <el-card v-if="probes.length" shadow="never" class="od-mos-card">
      <template #header>
        <div class="od-card-header">
          <span class="oui-section-title">MOS 指标/链路评分</span>
          <span class="od-chart-meta">ITU-T G.107 E-model · 1~5（越接近 5 越好）</span>
        </div>
      </template>
      <div class="od-mos-grade-legend">
        <span v-for="g in mosGrades" :key="g.label" class="od-mos-grade-item">
          <i :style="{ background: g.color }"></i>{{ g.label }}
        </span>
      </div>
      <div id="od-mos-chart" class="od-mos-chart"></div>
    </el-card>

    <el-card v-for="p in probes" :key="p.name" shadow="never" class="od-chart-card">
      <template #header>
        <div class="od-card-header">
          <div class="od-chart-title-wrap">
            <el-tag :type="tagType(p.state, p.unprobeable)" size="small">{{ stateLabel(p.state, p.unprobeable) }}</el-tag>
            <span class="oui-section-title">{{ displayName(p) }}</span>
            <span class="od-chart-meta">{{ p.device || '-' }} · 采样 {{ sampleCounts[p.name] || 0 }} 点<template v-if="showProbeChart(p)"> · 点击曲线放大</template></span>
          </div>
          <div v-if="showProbeChart(p)" class="od-legend" role="group" aria-label="指标显示切换">
            <button
              v-for="item in legendItems"
              :key="item.key"
              type="button"
              class="od-legend-item"
              :class="{ 'is-off': isHidden(p.name, item.key) }"
              :title="'点击显示/隐藏 ' + item.label"
              @click="toggleSeries(p.name, item.key)"
            >
              <i :style="{ background: item.color }"></i><span>{{ item.label }}</span>
            </button>
          </div>
        </div>
      </template>

      <div v-if="showProbeChart(p)" :id="'od-chart-' + p.name" class="od-chart"></div>
      <div v-else class="od-chart-compact">
        <span class="od-chart-compact-title">{{ p.unprobeable ? '服务器未启用链路探测，无法探测' : (p.state === 'down' ? '链路当前离线，暂不绘制曲线' : '暂无可探测数据，暂不绘制曲线') }}</span>
        <span>{{ p.unprobeable ? '请升级服务器或检查 tcp-probe 服务' : (p.state === 'down' ? '恢复在线后自动显示图表' : '收到采样数据后自动显示图表') }}</span>
      </div>
      <div class="od-state-band" title="链路状态时间带">
        <span
          v-for="(seg, idx) in (segments[p.name] || [])"
          :key="idx"
          :class="'seg ' + seg.state"
          :style="{ flex: seg.weight }"
        ></span>
      </div>
    </el-card>

    <el-dialog
      v-model="zoomVisible"
      class="od-zoom-dialog"
      width="92%"
      top="4vh"
      @opened="initZoomChart"
      @closed="closeZoomChart"
    >
      <template #header>
        <div class="od-zoom-header">
          <div class="od-chart-title-wrap">
            <el-tag v-if="zoomProbe" :type="tagType(zoomProbe.state, zoomProbe.unprobeable)" size="small">{{ stateLabel(zoomProbe.state, zoomProbe.unprobeable) }}</el-tag>
            <span class="oui-section-title">{{ zoomTitle }}</span>
            <span class="od-chart-meta">{{ zoomMeta }}</span>
          </div>
          <div v-if="zoomProbe" class="od-legend" role="group" aria-label="放大图表指标显示切换">
            <button
              v-for="item in legendItems"
              :key="item.key"
              type="button"
              class="od-legend-item"
              :class="{ 'is-off': isHidden(zoomProbe.name, item.key) }"
              :title="'点击显示/隐藏 ' + item.label"
              @click="toggleSeries(zoomProbe.name, item.key)"
            >
              <i :style="{ background: item.color }"></i><span>{{ item.label }}</span>
            </button>
          </div>
        </div>
      </template>

      <div v-if="zoomTarget === '__mos__'" class="od-mos-grade-legend">
        <span v-for="g in mosGrades" :key="g.label" class="od-mos-grade-item">
          <i :style="{ background: g.color }"></i>{{ g.label }}
        </span>
      </div>
      <div class="od-zoom-hint">
        <span>鼠标滚轮缩放横坐标比例尺 · 按住左键拖动平移 · 缩放限制：最短 1 秒，最长 1 小时</span>
        <span v-if="zoomExtentText" class="od-zoom-extent">{{ zoomExtentText }}</span>
      </div>
      <div id="od-zoom-chart" class="od-zoom-chart"></div>
      <template v-if="zoomProbe">
        <div class="od-state-band" title="链路状态时间带">
          <span
            v-for="(seg, idx) in (segments[zoomProbe.name] || [])"
            :key="idx"
            :class="'seg ' + seg.state"
            :style="{ flex: seg.weight }"
          ></span>
        </div>
      </template>
    </el-dialog>
  </div>
</template>

<script>
import * as echarts from 'echarts/core'
import { LineChart } from 'echarts/charts'
import { GridComponent, TooltipComponent, TitleComponent, LegendComponent, MarkAreaComponent, AxisPointerComponent, DataZoomComponent } from 'echarts/components'
import { CanvasRenderer } from 'echarts/renderers'

echarts.use([LineChart, GridComponent, TooltipComponent, TitleComponent, LegendComponent, MarkAreaComponent, AxisPointerComponent, DataZoomComponent, CanvasRenderer])

const STATE_TEXT = { up: '在线', degraded: '降级', down: '离线', unprobeable: '无法探测' }
const STATE_TAG = { up: 'success', degraded: 'warning', down: 'danger', unprobeable: 'info' }
// 固定展示最近 1 小时采样（与 UCI 默认 sample_interval_ms=1000 / sample_max=3600 对应）
const HISTORY_WINDOW_SEC = 3600
// 图表最多渲染的点数（1 小时 3600 点做降采样，降低浏览器重绘开销）
const MAX_CHART_POINTS = 800
// 放大图表时间轴滚轮缩放范围：1 秒 ~ 1 小时
const ZOOM_MIN_SPAN_MS = 1000
const ZOOM_MAX_SPAN_MS = 3600000
const LEGEND_ITEMS = [
  { key: 'rtt', name: 'RTT', label: 'RTT', color: '#1f8fff' },
  { key: 'jitter', name: '抖动', label: '抖动', color: '#60a5fa' },
  { key: 'cwnd', name: 'CWND', label: 'CWND', color: '#10b981' },
  { key: 'pacing', name: 'Pacing', label: 'Pacing', color: '#8b5cf6' },
  { key: 'retrans', name: '重传', label: '重传', color: '#ef4444' },
  { key: 'loss', name: '丢包', label: '丢包', color: '#ff8a3d' }
]
// MOS 评分区间与对应颜色（1~5，越接近 5 越好）
const MOS_GRADES = [
  { name: '优秀', label: '优秀 ≥4.0', min: 4.0, max: 5.0, color: '#52c41a', bg: 'rgba(82, 196, 26, 0.12)' },
  { name: '良好', label: '良好 3.5~4.0', min: 3.5, max: 4.0, color: '#13c2c2', bg: 'rgba(19, 194, 194, 0.12)' },
  { name: '一般', label: '一般 3.0~3.5', min: 3.0, max: 3.5, color: '#faad14', bg: 'rgba(250, 173, 20, 0.14)' },
  { name: '较差', label: '较差 2.0~3.0', min: 2.0, max: 3.0, color: '#fa8c16', bg: 'rgba(250, 140, 22, 0.14)' },
  { name: '极差', label: '极差 <2.0', min: 1.0, max: 2.0, color: '#f5222d', bg: 'rgba(245, 34, 45, 0.12)' }
]

function pad2(n) {
  return (n < 10 ? '0' : '') + n
}

function formatClock(ts) {
  if (!ts)
    return '--'
  const d = new Date(ts * 1000)
  return pad2(d.getHours()) + ':' + pad2(d.getMinutes()) + ':' + pad2(d.getSeconds())
}

function formatDuration(ms) {
  const total = Math.max(1, Math.round(ms / 1000))
  if (total >= 3600)
    return '1 小时'
  if (total < 60)
    return total + ' 秒'
  const mins = Math.floor(total / 60)
  const secs = total % 60
  return secs ? mins + ' 分 ' + secs + ' 秒' : mins + ' 分钟'
}

function cssVarColor(name, fallback) {
  if (typeof window === 'undefined')
    return fallback
  const value = getComputedStyle(document.documentElement).getPropertyValue(name).trim()
  return value || fallback
}

function toNum(v) {
  return (v === null || v === undefined || Number.isNaN(Number(v))) ? null : Number(v)
}

/**
 * ITU-T G.107 E-model 简化网络 MOS 计算（G.711 默认参数）：
 *   delay(单向) = RTT / 2
 *   Id   = 0.024*d + 0.11*(d - 177.3) [d > 177.3]
 *   Ie_eff = 95 * Ppl / (Ppl + 4.3)   （G.711: Ie=0, Bpl=4.3）
 *   R    = 93.2 - Id - Ie_eff
 *   MOS  = 1 + 0.035R + R(R-60)(100-R)*7e-6，R<0 取 1，R>100 取 4.5
 */
function calcG107Mos(rttMs, lossPct) {
  const rtt = toNum(rttMs)
  if (rtt === null)
    return null
  const delay = Math.max(0, rtt / 2)
  const loss = Math.max(0, Math.min(100, Number(lossPct) || 0))
  const id = 0.024 * delay + (delay > 177.3 ? 0.11 * (delay - 177.3) : 0)
  const ieEff = (95 * loss) / (loss + 4.3)
  const r = 93.2 - id - ieEff
  if (r <= 0)
    return 1
  if (r >= 100)
    return 4.5
  const mos = 1 + 0.035 * r + r * (r - 60) * (100 - r) * 7e-6
  return Math.min(4.5, Math.max(1, mos))
}

const LINK_COLOR_MAP = {
  omrvpn: '#1f4e79',
  wan1: '#10b981',
  wan2: '#8b5cf6',
  sim1: '#06b6d4',
  sim2: '#ef4444',
  sim3: '#60a5fa',
  sim4: '#ec4899',
  sim5: '#f59e0b'
}
const LINK_COLOR_PALETTE = ['#1f8fff', '#8b5cf6', '#06b6d4', '#ef4444', '#60a5fa', '#ec4899', '#14b8a6', '#f97316']

function linkColor(name) {
  if (LINK_COLOR_MAP[name])
    return LINK_COLOR_MAP[name]
  let hash = 0
  const s = String(name || '')
  for (let i = 0; i < s.length; i++)
    hash = (hash + s.charCodeAt(i)) % LINK_COLOR_PALETTE.length
  return LINK_COLOR_PALETTE[hash]
}

function mosGradeName(v) {
  if (v === null || v === undefined)
    return '--'
  const n = Number(v)
  if (n >= 4.0)
    return '优秀'
  if (n >= 3.5)
    return '良好'
  if (n >= 3.0)
    return '一般'
  if (n >= 2.0)
    return '较差'
  return '极差'
}

// 保留首尾的均匀降采样，仅用于图表渲染；Tooltip 仍按完整数据查询
function downsampleData(data, maxPoints) {
  if (!data || data.length <= maxPoints)
    return data
  const step = Math.ceil(data.length / maxPoints)
  const out = []
  for (let i = 0; i < data.length; i += step)
    out.push(data[i])
  const last = data[data.length - 1]
  if (out[out.length - 1] !== last)
    out.push(last)
  return out
}

export default {
  name: 'Debug',
  data() {
    return {
      probes: [],
      sampleCounts: {},
      segments: {},
      hiddenSeries: {},
      legendItems: LEGEND_ITEMS,
      mosGrades: MOS_GRADES,
      loading: true,
      debugEnabled: false,
      probeError: '',
      switching: false,
      justToggledAt: 0,
      stopped: true,
      statusTimer: null,
      chartTimer: null,
      polling: false,
      chartDirty: false,
      resizeHandler: null,
      retryTimer: null,
      zoomVisible: false,
      zoomTarget: '',
      zoomExtentText: ''
    }
  },
  computed: {
    zoomProbe() {
      if (!this.zoomTarget || this.zoomTarget === '__mos__')
        return null
      return this.probes.find(p => p.name === this.zoomTarget) || null
    },
    zoomTitle() {
      if (this.zoomTarget === '__mos__')
        return 'MOS 指标/链路评分'
      return this.zoomProbe ? this.displayName(this.zoomProbe) + ' · 放大图表' : '放大图表'
    },
    zoomMeta() {
      if (this.zoomTarget === '__mos__')
        return 'ITU-T G.107 E-model · 1~5（越接近 5 越好）'
      const p = this.zoomProbe
      if (!p)
        return ''
      return (p.device || '-') + ' · 采样 ' + (this.sampleCounts[p.name] || 0) + ' 点'
    },
    chartVisibilityKey() {
      return this.probes.map(p => p.name + ':' + (this.showProbeChart(p) ? '1' : '0')).join('|')
    }
  },
  watch: {
    chartVisibilityKey() {
      const self = this
      self.$nextTick(() => {
        window.requestAnimationFrame(() => {
          if (!self.stopped)
            self.syncCharts()
        })
      })
    }
  },
  created() {
    // ECharts 实例与历史采样数据量较大，不放入 Vue 响应式数据，避免深层 Proxy 带来的滚动/渲染开销
    this.charts = {}
    this.histories = {}
    this.chartEmpty = {}
    this.zoomChart = null
    this.zoomRange = null
    this.mosSeriesKey = ''
    this.scrolling = false
    this.scrollTimer = null
    this.startPolling()
  },
  mounted() {
    // 滚动期间暂停图表重绘，滚动停止后再补一次刷新，避免每秒全量重绘造成滚动卡顿
    this.scrollHandler = () => {
      this.scrolling = true
      if (this.scrollTimer)
        clearTimeout(this.scrollTimer)
      this.scrollTimer = setTimeout(() => {
        this.scrolling = false
        this.scrollTimer = null
        if (this.chartDirty) {
          this.chartDirty = false
          this.updateCharts()
        }
      }, 180)
    }
    window.addEventListener('scroll', this.scrollHandler, true)
    this.resizeHandler = () => {
      if (this.zoomVisible) {
        this.resizeZoomChart()
        return
      }
      const self = this
      Object.keys(this.charts).forEach(name => {
        const chart = self.charts[name]
        if (!chart)
          return
        try {
          chart.resize()
        } catch {
          // 个别 ECharts 版本在容器尺寸突变时 resize 可能异常，回退为重建实例
          try {
            chart.dispose()
          } catch {
            // 忽略销毁异常
          }
          delete self.charts[name]
        }
      })
      this.syncCharts()
    }
    window.addEventListener('resize', this.resizeHandler)
  },
  activated() {
    if (!this.stopped)
      return
    this.startPolling()
  },
  deactivated() {
    this.stopPolling()
  },
  beforeUnmount() {
    this.stopPolling()
    if (this.retryTimer) {
      clearTimeout(this.retryTimer)
      this.retryTimer = null
    }
    if (this.scrollTimer) {
      clearTimeout(this.scrollTimer)
      this.scrollTimer = null
    }
    if (this.scrollHandler) {
      window.removeEventListener('scroll', this.scrollHandler, true)
      this.scrollHandler = null
    }
    if (this.resizeHandler) {
      window.removeEventListener('resize', this.resizeHandler)
      this.resizeHandler = null
    }
    this.disposeZoomChart()
    this.disposeCharts()
  },
  methods: {
    startPolling() {
      this.stopped = false
      this.loading = true
      this.bootstrap().finally(() => {
        if (this.stopped)
          return
        // 实时状态每 1 秒读取一次（数据量极小），不再周期性读历史数据库
        this.statusTimer = setInterval(() => this.pollStatus(), 1000)
        // 图表每 1 秒与表格同步刷新；用户滚动期间跳过，停止滚动后再补刷
        this.chartTimer = setInterval(() => {
          if (!this.chartDirty || this.scrolling)
            return
          this.chartDirty = false
          this.updateCharts()
        }, 1000)
      })
    },
    stopPolling() {
      this.stopped = true
      if (this.statusTimer) {
        clearInterval(this.statusTimer)
        this.statusTimer = null
      }
      if (this.chartTimer) {
        clearInterval(this.chartTimer)
        this.chartTimer = null
      }
    },
    sortProbes(res) {
      const probes = (res && Array.isArray(res.probes)) ? res.probes.slice() : []
      probes.sort((a, b) => {
        if (a.name === 'omrvpn' && b.name !== 'omrvpn')
          return -1
        if (b.name === 'omrvpn' && a.name !== 'omrvpn')
          return 1
        return String(a.name).localeCompare(String(b.name))
      })
      return probes
    },
    applyProbes(probes) {
      const self = this
      probes.forEach(p => self.ensureHidden(p.name))
      const alive = {}
      probes.forEach(p => {
        alive[p.name] = true
      })
      if (probes.length)
        alive.__mos__ = true
      Object.keys(self.histories).forEach(n => {
        if (!alive[n]) {
          delete self.histories[n]
          delete self.segments[n]
          delete self.sampleCounts[n]
        }
      })
      Object.keys(self.charts).forEach(n => {
        if (!alive[n]) {
          try {
            self.charts[n].dispose()
          } catch {
            // 忽略销毁异常
          }
          delete self.charts[n]
        }
      })
      self.probes = probes
      if (self.zoomTarget && (self.zoomTarget === '__mos__' ? !probes.length : !alive[self.zoomTarget]))
        self.closeZoomDialog()
    },
    toggleDebug() {
      if (this.switching)
        return
      const self = this
      const target = !this.debugEnabled
      this.switching = true
      this.justToggledAt = Date.now()
      return this.$oui.call('tcp_probe', 'control', { enable: target }).then(res => {
        self.justToggledAt = Date.now()
        self.debugEnabled = (res && res.enabled !== undefined) ? !!res.enabled : target
        if (!self.debugEnabled) {
          self.closeZoomDialog()
          self.probes = []
          self.histories = {}
          self.sampleCounts = {}
          self.segments = {}
          self.disposeCharts()
          self.loading = false
        } else {
          self.loading = true
          setTimeout(() => {
            if (!self.stopped)
              self.bootstrap()
          }, 500)
        }
      }).catch(err => {
        const status = err && err.response && err.response.status
        let msg = '设置失败'
        if (status === 404)
          msg = '调试服务接口不存在，请确认路由器固件已包含 oui-app-debug'
        else if (status === 401)
          msg = '未登录或会话已过期，请重新登录'
        else if (status === 403)
          msg = '没有权限执行该操作'
        else if (err && err.message)
          msg = '设置失败: ' + err.message
        self.$message.error(msg)
      }).finally(() => {
        self.switching = false
      })
    },
    extractSamples(h) {
      const samples = (h && Array.isArray(h.samples)) ? h.samples.slice() : []
      samples.sort((a, b) => a.ts - b.ts)
      if (!samples.length)
        return []
      const latest = samples[samples.length - 1].ts
      const minTs = latest - HISTORY_WINDOW_SEC - 5
      return samples.filter(s => s.ts >= minTs)
    },
    mergeHistory(name, h, since) {
      const news = (h && Array.isArray(h.samples)) ? h.samples.slice() : []
      if (!news.length)
        return
      const cached = this.histories[name] || []
      if (!cached.length) {
        const samples = this.extractSamples(h)
        this.histories[name] = samples
        this.sampleCounts[name] = samples.length
        this.segments[name] = this.computeSegments(samples)
        this.chartDirty = true
        return
      }
      news.sort((a, b) => a.ts - b.ts)
      const fresh = news.filter(n => n.ts > since)
      if (!fresh.length)
        return
      const merged = cached.concat(fresh)
      const latest = merged[merged.length - 1].ts
      const minTs = latest - HISTORY_WINDOW_SEC - 5
      const trimmed = merged.filter(s => s.ts >= minTs)
      this.histories[name] = trimmed
      this.sampleCounts[name] = trimmed.length
      this.segments[name] = this.computeSegments(trimmed)
      this.chartDirty = true
    },
    /**
     * 首次进入页面/激活页面时，从数据库拉取一次历史数据（已有缓存时只增量补齐空档）；
     * 之后页面实时数据全部由每秒的 status 文件解析得到并追加到内存，不再查询数据库。
     */
    bootstrap() {
      const self = this
      return this.$oui.call('tcp_probe', 'status').then(res => {
        self.probeError = ''
        self.debugEnabled = (res && res.enabled !== undefined) ? !!res.enabled : true
        const probes = self.sortProbes(res)
        self.applyProbes(probes)
        const tasks = probes.map(p => {
          const cached = self.histories[p.name]
          if (cached && cached.length) {
            const since = cached[cached.length - 1].ts
            return self.$oui.call('tcp_probe', 'history', {
              link: p.name,
              since: since,
              limit: HISTORY_WINDOW_SEC
            }).then(h => {
              self.mergeHistory(p.name, h, since)
            }).catch(() => {})
          }
          return self.$oui.call('tcp_probe', 'history', {
            link: p.name,
            limit: HISTORY_WINDOW_SEC
          }).then(h => {
            const samples = self.extractSamples(h)
            self.histories[p.name] = samples
            self.sampleCounts[p.name] = samples.length
            self.segments[p.name] = self.computeSegments(samples)
          }).catch(() => {
            self.histories[p.name] = []
            self.sampleCounts[p.name] = 0
            self.segments[p.name] = []
          })
        })
        return Promise.all(tasks)
      }).catch(err => {
        self.probes = []
        const status = err && err.response && err.response.status
        self.probeError = status === 404 ? '无法探测：服务器缺少 tcp-probe 模块' : '无法探测：无法连接设备服务'
      }).finally(() => {
        self.loading = false
        self.chartDirty = true
        // 等待路由切换/卡片布局完成后，在下一帧初始化 ECharts，避免容器尺寸为 0 时创建坐标系失败
        self.$nextTick(() => {
          window.requestAnimationFrame(() => self.syncCharts())
        })
      })
    },
    liveSample(p) {
      if (!p || !p.ts)
        return null
      const s = this.primaryServer(p)
      return {
        ts: p.ts,
        state: p.state,
        unprobeable: !!p.unprobeable,
        rtt_ms: p.rtt_ms,
        rtt_ewma_ms: p.rtt_ewma_ms,
        jitter_ms: p.jitter_ms,
        loss_pct: p.loss_pct,
        retrans: s.retrans,
        unacked: s.unacked,
        cwnd: s.cwnd,
        mss: s.mss,
        pacing_mbps: s.pacing_mbps
      }
    },
    pollStatus() {
      if (this.polling || this.stopped)
        return Promise.resolve()
      if (Date.now() - this.justToggledAt < 1200)
        return Promise.resolve()
      this.polling = true
      const self = this
      return this.$oui.call('tcp_probe', 'status').then(res => {
        self.probeError = ''
        self.debugEnabled = (res && res.enabled !== undefined) ? !!res.enabled : self.debugEnabled
        if (!self.debugEnabled) {
          if (self.probes.length)
            self.applyProbes([])
          return
        }
        const wasEmpty = self.probes.length === 0
        const prevNames = {}
        self.probes.forEach(p => {
          prevNames[p.name] = true
        })
        const probes = self.sortProbes(res)
        const hasNewLink = probes.some(p => !prevNames[p.name])
        const hasRemovedLink = Object.keys(prevNames).some(n => !probes.some(p => p.name === n))
        self.applyProbes(probes)
        if ((wasEmpty && probes.length > 0) || hasNewLink) {
          // 由关闭状态重新启用、或运行期间新增/重新出现链路：拉取一次历史并初始化新图表
          return self.bootstrap()
        }
        let appended = false
        probes.forEach(p => {
          const row = self.liveSample(p)
          if (!row)
            return
          const arr = self.histories[p.name] || []
          const lastTs = arr.length ? arr[arr.length - 1].ts : 0
          if (row.ts <= lastTs)
            return
          const merged = arr.concat([row])
          const minTs = row.ts - HISTORY_WINDOW_SEC - 5
          const trimmed = merged.filter(s => s.ts >= minTs)
          self.histories[p.name] = trimmed
          self.sampleCounts[p.name] = trimmed.length
          self.segments[p.name] = self.computeSegments(trimmed)
          appended = true
        })
        if (appended || hasRemovedLink)
          self.chartDirty = true
      }).catch(err => {
        const status = err && err.response && err.response.status
        if (status === 404)
          self.probeError = '无法探测：服务器缺少 tcp-probe 模块'
      }).finally(() => {
        self.polling = false
      })
    },
    computeSegments(list) {
      if (!list || !list.length)
        return []
      const segments = []
      let current = null
      list.forEach(s => {
        const state = s.unprobeable ? 'unprobeable' : (STATE_TEXT[s.state] ? s.state : 'down')
        if (current && current.state === state) {
          current.weight += 1
          return
        }
        if (current)
          segments.push(current)
        current = { state: state, weight: 1 }
      })
      if (current)
        segments.push(current)
      return segments
    },
    ensureHidden(name) {
      if (!this.hiddenSeries[name]) {
        const init = {}
        LEGEND_ITEMS.forEach(item => {
          init[item.key] = false
        })
        this.hiddenSeries[name] = init
      }
      return this.hiddenSeries[name]
    },
    isHidden(name, key) {
      return !!(this.hiddenSeries[name] && this.hiddenSeries[name][key])
    },
    toggleSeries(name, key) {
      const hidden = this.ensureHidden(name)
      hidden[key] = !hidden[key]
      const item = LEGEND_ITEMS.find(it => it.key === key)
      const chart = this.charts[name]
      if (chart && item) {
        // 通过 ECharts 原生 legend 状态切换曲线显隐，避免每次点击重建整份 option
        chart.dispatchAction({ type: 'legendToggleSelect', name: item.name })
      }
      if (this.zoomChart && item && this.zoomTarget === name) {
        this.zoomChart.dispatchAction({ type: 'legendToggleSelect', name: item.name })
      }
    },
    disposeCharts() {
      Object.keys(this.charts).forEach(name => {
        const chart = this.charts[name]
        if (chart)
          chart.dispose()
      })
      this.charts = {}
    },
    bindCardChartClick(chart, target) {
      const self = this
      chart.on('click', params => {
        if (!params || params.componentType !== 'series')
          return
        const seriesName = String(params.seriesName || '')
        if (!seriesName || seriesName.indexOf('__mos_band_') === 0)
          return
        self.openZoom(target)
      })
      // 点击任意绘图网格区域都打开放大弹窗（图例位于网格外，仍只切换显隐）
      chart.getZr().on('click', e => {
        if (!e || !self.isPointInChartGrid(chart, e.offsetX, e.offsetY))
          return
        self.openZoom(target)
      })
    },
    isPointInChartGrid(chart, x, y) {
      let option
      try {
        option = chart.getOption()
      } catch {
        return false
      }
      const series = (option && option.series) || []
      for (let si = 0; si < series.length; si++) {
        const s = series[si]
        if (!s || s.type !== 'line')
          continue
        const name = String(s.name || '')
        if (!name || name.indexOf('__mos_band_') === 0)
          continue
        if (chart.containPixel({ seriesIndex: si }, [x, y]))
          return true
      }
      return false
    },
    openZoom(target) {
      if (!target)
        return
      if (target !== '__mos__' && !this.probes.some(p => p.name === target))
        return
      if (this.zoomVisible && this.zoomTarget === target)
        return
      this.zoomTarget = target
      this.zoomRange = null
      this.zoomExtentText = ''
      this.zoomVisible = true
    },
    closeZoomDialog() {
      this.zoomVisible = false
    },
    initZoomChart() {
      const self = this
      self.$nextTick(() => {
        window.requestAnimationFrame(() => {
          const el = document.getElementById('od-zoom-chart')
          if (!el || !self.zoomVisible || !el.clientWidth || !el.clientHeight)
            return
          self.disposeZoomChart()
          self.zoomChart = echarts.init(el)
          self.zoomRange = null
          self.zoomExtentText = ''
          self.zoomChart.on('dataZoom', params => {
            const batch = (params && Array.isArray(params.batch)) ? params.batch : []
            const item = batch.length ? batch[0] : params
            if (item && typeof item.start === 'number' && typeof item.end === 'number')
              self.zoomRange = { start: item.start, end: item.end }
            self.updateZoomExtentText()
          })
          self.renderZoomChart(true)
        })
      })
    },
    resizeZoomChart() {
      if (!this.zoomChart)
        return
      try {
        this.zoomChart.resize()
      } catch {
        // 个别 ECharts 版本在容器尺寸变化时 resize 异常，回退重建
        this.initZoomChart()
        return
      }
      this.updateZoomChart()
    },
    renderZoomChart(notMerge) {
      if (!this.zoomChart)
        return
      const el = document.getElementById('od-zoom-chart')
      const height = el ? el.clientHeight : 0
      if (this.zoomTarget === '__mos__') {
        this.zoomChart.setOption(this.buildMosOption({ enlarged: true, height: height, zoomRange: this.zoomRange }), !!notMerge)
        this.updateZoomExtentText()
        return
      }
      const p = this.probes.find(item => item.name === this.zoomTarget)
      if (!p) {
        this.closeZoomDialog()
        return
      }
      this.zoomChart.setOption(this.buildOption(p, { enlarged: true, height: height, zoomRange: this.zoomRange }), !!notMerge)
      this.updateZoomExtentText()
    },
    updateZoomExtentText() {
      if (!this.zoomChart || !this.zoomVisible) {
        if (this.zoomExtentText)
          this.zoomExtentText = ''
        return
      }
      let extent = null
      try {
        const axis = this.zoomChart.getModel().getComponent('xAxis', 0)
        const scale = axis && axis.axis && axis.axis.scale
        if (scale)
          extent = scale.getExtent()
      } catch {
        extent = null
      }
      if (!extent || !Number.isFinite(extent[0]) || !Number.isFinite(extent[1]) || extent[1] <= extent[0]) {
        if (this.zoomExtentText)
          this.zoomExtentText = ''
        return
      }
      const text = '可视范围 ' + formatClock(extent[0] / 1000) + ' ~ ' + formatClock(extent[1] / 1000) + '（跨度 ' + formatDuration(extent[1] - extent[0]) + '）'
      if (text !== this.zoomExtentText)
        this.zoomExtentText = text
    },
    updateZoomChart() {
      if (!this.zoomChart)
        return
      this.renderZoomChart(false)
    },
    disposeZoomChart() {
      if (this.zoomChart) {
        try {
          this.zoomChart.dispose()
        } catch {
          // 忽略销毁异常
        }
        this.zoomChart = null
      }
    },
    closeZoomChart() {
      this.disposeZoomChart()
      this.zoomTarget = ''
      this.zoomRange = null
      this.zoomExtentText = ''
      this.updateCharts()
    },
    syncCharts() {
      const valid = {}
      let pending = false
      this.probes.forEach(p => {
        const el = document.getElementById('od-chart-' + p.name)
        if (!el)
          return
        valid[p.name] = true
        if (!el.clientWidth || !el.clientHeight) {
          pending = true
          return
        }
        if (!this.charts[p.name] || this.charts[p.name].getDom() !== el) {
          if (this.charts[p.name])
            this.charts[p.name].dispose()
          this.charts[p.name] = echarts.init(el)
          this.bindCardChartClick(this.charts[p.name], p.name)
        }
      })
      if (this.probes.length) {
        const mosEl = document.getElementById('od-mos-chart')
        if (!mosEl) {
          pending = true
        } else {
          valid.__mos__ = true
          if (!mosEl.clientWidth || !mosEl.clientHeight) {
            pending = true
          } else if (!this.charts.__mos__ || this.charts.__mos__.getDom() !== mosEl) {
            if (this.charts.__mos__)
              this.charts.__mos__.dispose()
            this.charts.__mos__ = echarts.init(mosEl)
            this.bindCardChartClick(this.charts.__mos__, '__mos__')
          }
        }
      }
      Object.keys(this.charts).forEach(name => {
        if (!valid[name]) {
          this.charts[name].dispose()
          delete this.charts[name]
        }
      })
      this.updateCharts()
      if (pending && !this.retryTimer) {
        this.retryTimer = setTimeout(() => {
          this.retryTimer = null
          this.syncCharts()
        }, 150)
      }
    },
    updateCharts() {
      if (this.zoomVisible && this.zoomTarget) {
        this.updateZoomChart()
        return
      }
      const self = this
      this.probes.forEach(p => {
        const chart = self.charts[p.name]
        if (!chart)
          return
        const arr = self.histories[p.name] || []
        const isEmpty = !arr.length
        const prevEmpty = self.chartEmpty[p.name]
        const notMerge = prevEmpty !== undefined && prevEmpty !== isEmpty
        self.chartEmpty[p.name] = isEmpty
        chart.setOption(self.buildOption(p), notMerge)
      })
      const mosChart = self.charts.__mos__
      if (mosChart) {
        const key = self.probes.map(p => p.name).join('|')
        const notMerge = key !== self.mosSeriesKey
        self.mosSeriesKey = key
        // 链路集合不变时使用合并更新，避免每秒整图重建
        mosChart.setOption(self.buildMosOption(), notMerge)
      }
    },
    computeMosSeries(p) {
      const samples = this.histories[p.name] || []
      if (!samples.length)
        return []
      const endTs = samples[samples.length - 1].ts
      const minTs = endTs - HISTORY_WINDOW_SEC
      let left = 0
      let rttSum = 0
      let rttCnt = 0
      let lossSum = 0
      let lossCnt = 0
      const data = []
      for (let i = 0; i < samples.length; i++) {
        const s = samples[i]
        let rtt = toNum(s.rtt_ewma_ms)
        if (rtt === null)
          rtt = toNum(s.rtt_ms)
        if (rtt !== null) {
          rttSum += rtt
          rttCnt += 1
        }
        const loss = toNum(s.loss_pct)
        if (loss !== null) {
          lossSum += loss
          lossCnt += 1
        }
        while (left < i && samples[left].ts < s.ts - 60) {
          const old = samples[left]
          let oldRtt = toNum(old.rtt_ewma_ms)
          if (oldRtt === null)
            oldRtt = toNum(old.rtt_ms)
          if (oldRtt !== null) {
            rttSum -= oldRtt
            rttCnt -= 1
          }
          const oldLoss = toNum(old.loss_pct)
          if (oldLoss !== null) {
            lossSum -= oldLoss
            lossCnt -= 1
          }
          left += 1
        }
        if (s.ts < minTs)
          continue
        if (s.state === 'down' || s.unprobeable) {
          data.push([s.ts * 1000, null])
          continue
        }
        const avgRtt = rttCnt ? rttSum / rttCnt : null
        const avgLoss = lossCnt ? lossSum / lossCnt : 0
        if (avgRtt === null) {
          data.push([s.ts * 1000, null])
          continue
        }
        data.push([s.ts * 1000, calcG107Mos(avgRtt, avgLoss)])
      }
      return downsampleData(data, MAX_CHART_POINTS)
    },
    buildMosOption(opts) {
      const enlarged = !!(opts && opts.enlarged)
      const zoomRange = opts && opts.zoomRange
      const textColor = cssVarColor('--el-text-color-regular', '#606266')
      const splitColor = cssVarColor('--el-border-color-lighter', '#ebeef5')
      let endTs = 0
      this.probes.forEach(p => {
        const arr = this.histories[p.name] || []
        const last = arr.length ? arr[arr.length - 1].ts : (p.ts || 0)
        if (last > endTs)
          endTs = last
      })
      const maxTs = endTs || Math.floor(Date.now() / 1000)
      const minTs = maxTs - HISTORY_WINDOW_SEC
      const legendNames = this.probes.map(p => this.displayName(p))
      const series = this.probes.map(p => {
        const color = linkColor(p.name)
        return {
          name: this.displayName(p),
          type: 'line',
          smooth: 0.25,
          showSymbol: false,
          connectNulls: false,
          data: this.computeMosSeries(p),
          lineStyle: { width: 2.2, color: color },
          itemStyle: { color: color },
          triggerLineEvent: true,
          z: 2
        }
      })
      const mosZoomable = enlarged && series.some(item => Array.isArray(item.data) && item.data.length > 1)
      // 用不同颜色的背景色带标识 MOS 分数区间（优秀/良好/一般/较差/极差）
      MOS_GRADES.forEach((g, idx) => {
        series.push({
          name: '__mos_band_' + idx,
          type: 'line',
          data: [],
          silent: true,
          tooltip: { show: false },
          z: 0,
          markArea: {
            silent: true,
            z: 0,
            itemStyle: { color: g.bg },
            data: [[
              { xAxis: minTs * 1000, yAxis: g.min },
              { xAxis: maxTs * 1000, yAxis: g.max }
            ]]
          }
        })
      })
      const xAxis = {
        type: 'time',
        axisLine: { lineStyle: { color: splitColor } },
        axisLabel: {
          color: textColor,
          fontSize: enlarged ? 13 : 12,
          formatter: value => {
            const d = new Date(value)
            return pad2(d.getHours()) + ':' + pad2(d.getMinutes()) + ':' + pad2(d.getSeconds())
          }
        },
        splitLine: { show: false }
      }
      if (!mosZoomable) {
        xAxis.min = minTs * 1000
        xAxis.max = maxTs * 1000
      }
      const option = {
        animation: false,
        title: {
          text: 'MOS 趋势（1~5）',
          left: 0,
          top: 2,
          textStyle: { color: textColor, fontSize: enlarged ? 14 : 12, fontWeight: 600 }
        },
        tooltip: {
          trigger: 'axis',
          confine: true,
          formatter: params => {
            if (!params || !params.length)
              return ''
            const valid = params.filter(item => item.seriesName && !item.seriesName.startsWith('__mos_band_'))
            if (!valid.length)
              return ''
            let html = '<b>' + formatClock(valid[0].value[0] / 1000) + '</b><br/>'
            valid.forEach(item => {
              const v = item.value[1]
              html += item.marker + item.seriesName + ': ' + ((v === null || v === undefined) ? '--' : Number(v).toFixed(2) + '（' + mosGradeName(v) + '）') + '<br/>'
            })
            return html
          }
        },
        legend: {
          data: legendNames,
          top: 0,
          right: 0,
          icon: 'roundRect',
          itemWidth: 12,
          itemHeight: 4,
          textStyle: { color: textColor, fontSize: enlarged ? 13 : 12 }
        },
        grid: enlarged
          ? { left: 64, right: 34, top: 62, bottom: 54 }
          : { left: 50, right: 26, top: 40, bottom: 42 },
        xAxis: xAxis,
        yAxis: {
          type: 'value',
          min: 1,
          max: 5,
          interval: 1,
          axisLabel: {
            color: textColor,
            formatter: value => {
              const tick = Math.round(Number(value))
              const idx = 5 - tick
              const grade = (tick >= 1 && tick <= 5) ? MOS_GRADES[idx] : null
              return grade ? '{mos_grade_' + idx + '|' + grade.name + '}' : String(value)
            },
            rich: MOS_GRADES.reduce((rich, g, idx) => {
              rich['mos_grade_' + idx] = { color: g.color, fontSize: enlarged ? 13 : 12, fontWeight: 600 }
              return rich
            }, {})
          },
          splitLine: { lineStyle: { color: splitColor } }
        },
        series: series
      }
      if (enlarged) {
        option.dataZoom = [{
          type: 'inside',
          xAxisIndex: [0],
          filterMode: 'filter',
          zoomOnMouseWheel: true,
          moveOnMouseWheel: false,
          moveOnMouseMove: true,
          throttle: 50,
          minValueSpan: ZOOM_MIN_SPAN_MS,
          maxValueSpan: ZOOM_MAX_SPAN_MS,
          start: zoomRange ? zoomRange.start : 0,
          end: zoomRange ? zoomRange.end : 100
        }]
      }
      return option
    },
    buildOption(p, opts) {
      const enlarged = !!(opts && opts.enlarged)
      const zoomRange = opts && opts.zoomRange
      const chartHeight = (opts && opts.height) || 540
      const samples = this.histories[p.name] || []
      const empty = !samples.length
      const hidden = this.ensureHidden(p.name)
      const selectedMap = {}
      LEGEND_ITEMS.forEach(item => {
        selectedMap[item.name] = !hidden[item.key]
      })
      const maxTs = empty ? (p.ts || Math.floor(Date.now() / 1000)) : samples[samples.length - 1].ts
      const minTs = maxTs - HISTORY_WINDOW_SEC
      const list = empty ? [] : samples.filter(s => s.ts >= minTs)
      const textColor = cssVarColor('--el-text-color-regular', '#606266')
      const splitColor = cssVarColor('--el-border-color-lighter', '#ebeef5')
      const emptyColor = cssVarColor('--el-text-color-secondary', '#909399')

      const rttData = list.map(s => {
        let v = s.rtt_ewma_ms
        if (v === null || v === undefined)
          v = s.rtt_ms
        return [s.ts * 1000, toNum(v)]
      })
      const jitterData = list.map(s => [s.ts * 1000, toNum(s.jitter_ms)])
      const lossData = list.map(s => [s.ts * 1000, Number(s.loss_pct) || 0])
      const cwndData = list.map(s => [s.ts * 1000, toNum(s.cwnd)])
      const pacingData = list.map(s => [s.ts * 1000, toNum(s.pacing_mbps)])
      const retransData = list.map((s, idx) => {
        const cur = toNum(s.retrans)
        if (cur === null || idx === 0)
          return [s.ts * 1000, null]
        const prev = toNum(list[idx - 1].retrans)
        return [s.ts * 1000, prev === null ? null : Math.max(0, cur - prev)]
      })
      const sampleMap = {}
      list.forEach(s => {
        sampleMap[s.ts * 1000] = s
      })
      const xMin = (minTs < maxTs ? minTs : maxTs - 60) * 1000
      const xMax = maxTs * 1000
      const zoomable = enlarged && list.length > 1
      const leftMargin = enlarged ? 66 : 58
      const rightMargin = enlarged ? 74 : 62
      let grids
      let titleTops
      if (enlarged) {
        const topPad = 48
        const bottomPad = 34
        const gap = 46
        const usable = Math.max(300, chartHeight - topPad - bottomPad - gap * 2)
        const h0 = Math.round(usable * 0.36)
        const h1 = Math.round(usable * 0.36)
        const h2 = Math.max(70, usable - h0 - h1)
        const top0 = topPad
        const top1 = top0 + h0 + gap
        const top2 = top1 + h1 + gap
        grids = [
          { left: leftMargin, right: rightMargin, top: top0, height: h0 },
          { left: leftMargin, right: rightMargin, top: top1, height: h1 },
          { left: leftMargin, right: rightMargin, top: top2, height: h2 }
        ]
        titleTops = [top0 - 28, top1 - 28, top2 - 28]
      } else {
        grids = [
          { left: leftMargin, right: rightMargin, top: 40, height: 120 },
          { left: leftMargin, right: rightMargin, top: 208, height: 120 },
          { left: leftMargin, right: rightMargin, top: 376, height: 96 }
        ]
        titleTops = [12, 180, 348]
      }
      const axisFontSize = enlarged ? 13 : 12
      const makeXAxis = (gridIndex, showLabels) => {
        const axis = {
          type: 'time',
          gridIndex: gridIndex,
          axisLine: { lineStyle: { color: splitColor } },
          axisTick: { show: showLabels },
          axisLabel: { show: false },
          splitLine: { show: false }
        }
        if (!zoomable) {
          axis.min = xMin
          axis.max = xMax
        }
        if (showLabels) {
          axis.axisLabel = {
            color: textColor,
            fontSize: axisFontSize,
            formatter: value => {
              const d = new Date(value)
              return pad2(d.getHours()) + ':' + pad2(d.getMinutes()) + ':' + pad2(d.getSeconds())
            }
          }
        }
        return axis
      }
      const makeLeftYAxis = (gridIndex, formatter, minV, maxV) => {
        const axis = {
          type: 'value',
          gridIndex: gridIndex,
          axisLabel: { color: textColor, fontSize: axisFontSize, formatter: formatter || '{value}' },
          splitLine: { lineStyle: { color: splitColor } }
        }
        if (minV !== null && minV !== undefined)
          axis.min = minV
        if (maxV !== null && maxV !== undefined)
          axis.max = maxV
        return axis
      }
      const makeRightYAxis = (gridIndex, formatter, minV, maxV) => {
        const axis = {
          type: 'value',
          gridIndex: gridIndex,
          position: 'right',
          axisLabel: { color: textColor, fontSize: axisFontSize, formatter: formatter || '{value}' },
          splitLine: { show: false }
        }
        if (minV !== null && minV !== undefined)
          axis.min = minV
        if (maxV !== null && maxV !== undefined)
          axis.max = maxV
        return axis
      }

      const fmtTip = (v, digits, suffix) => (v === null || v === undefined || Number.isNaN(Number(v))) ? '--' : Number(v).toFixed(digits) + (suffix || '')
      const dot = color => '<span style="display:inline-block;width:8px;height:8px;border-radius:2px;background:' + color + ';margin-right:5px"></span>'
      const tooltipFormatter = params => {
        if (!params || !params.length)
          return ''
        const ts = params[0].value[0]
        const s = sampleMap[ts] || sampleMap[Math.round(ts / 1000) * 1000] || list[list.length - 1]
        if (!s)
          return ''
        const curRetrans = toNum(s.retrans)
        let delta = 0
        const pos = list.indexOf(s)
        if (pos > 0 && curRetrans !== null) {
          const prev = toNum(list[pos - 1].retrans)
          if (prev !== null)
            delta = Math.max(0, curRetrans - prev)
        }
        const rttValue = (s.rtt_ewma_ms === null || s.rtt_ewma_ms === undefined) ? s.rtt_ms : s.rtt_ewma_ms
        return '<div style="min-width:215px;line-height:1.75">'
          + '<div><b>' + formatClock(s.ts) + '</b> · ' + (STATE_TEXT[s.state] || '离线') + '</div>'
          + '<div>' + dot('#1f8fff') + 'RTT ' + fmtTip(rttValue, 1, ' ms') + ' / 抖动 ' + fmtTip(s.jitter_ms, 1, ' ms') + '</div>'
          + '<div>' + dot('#10b981') + 'CWND ' + (s.cwnd !== null && s.cwnd !== undefined ? s.cwnd + ' 段' : '--')
          + ' / MSS ' + (s.mss ? s.mss + ' B' : '--') + '</div>'
          + '<div>' + dot('#8b5cf6') + 'Pacing ' + fmtTip(s.pacing_mbps, 1, ' Mbps') + '</div>'
          + '<div>' + dot('#ef4444') + '重传 +' + delta + '（累计 ' + (curRetrans !== null ? curRetrans : '--') + '） · 未确认 ' + (s.unacked || 0) + '</div>'
          + '<div>' + dot('#ff8a3d') + '丢包 ' + fmtTip(s.loss_pct, 1, '%') + '</div>'
          + '</div>'
      }

      const titleFontSize = enlarged ? 14 : 12
      const option = {
        animation: false,
        legend: {
          show: false,
          data: LEGEND_ITEMS.map(item => item.name),
          selected: selectedMap
        },
        title: [
          { text: '延迟与抖动（ms）', left: leftMargin, top: titleTops[0], textStyle: { color: textColor, fontSize: titleFontSize, fontWeight: 600 } },
          { text: '拥塞窗口（段）与发送速率（Mbps）', left: leftMargin, top: titleTops[1], textStyle: { color: textColor, fontSize: titleFontSize, fontWeight: 600 } },
          { text: '重传（次/采样）与丢包（%）', left: leftMargin, top: titleTops[2], textStyle: { color: textColor, fontSize: titleFontSize, fontWeight: 600 } }
        ].concat(empty ? [{
          text: '暂无历史采样数据',
          left: 'center',
          top: 'middle',
          textStyle: { color: emptyColor, fontSize: enlarged ? 15 : 13, fontWeight: 'normal' }
        }] : []),
        axisPointer: {
          type: 'line',
          link: [{ xAxisIndex: 'all' }]
        },
        tooltip: {
          trigger: 'axis',
          axisPointer: { type: 'line' },
          confine: true,
          formatter: tooltipFormatter
        },
        grid: grids,
        xAxis: [
          makeXAxis(0, false),
          makeXAxis(1, false),
          makeXAxis(2, true)
        ],
        yAxis: [
          makeLeftYAxis(0, '{value}', empty ? 0 : null, empty ? 100 : null),
          makeLeftYAxis(1, '{value}', empty ? 0 : null, empty ? 100 : null),
          makeRightYAxis(1, '{value}', empty ? 0 : null, empty ? 10 : null),
          makeLeftYAxis(2, '{value}', empty ? 0 : null, empty ? 10 : null),
          makeRightYAxis(2, '{value}%', 0, 100)
        ],
        series: [
          {
            name: 'RTT',
            type: 'line',
            triggerLineEvent: true,
            xAxisIndex: 0,
            yAxisIndex: 0,
            smooth: 0.25,
            showSymbol: false,
            connectNulls: true,
            data: downsampleData(rttData, MAX_CHART_POINTS),
            lineStyle: { width: 2.4, color: '#1f8fff' },
            itemStyle: { color: '#1f8fff' },
            areaStyle: {
              color: {
                type: 'linear',
                x: 0, y: 0, x2: 0, y2: 1,
                colorStops: [
                  { offset: 0, color: 'rgba(31, 143, 255, 0.26)' },
                  { offset: 1, color: 'rgba(31, 143, 255, 0.02)' }
                ]
              }
            }
          },
          {
            name: '抖动',
            type: 'line',
            triggerLineEvent: true,
            xAxisIndex: 0,
            yAxisIndex: 0,
            smooth: 0.25,
            showSymbol: false,
            connectNulls: true,
            data: downsampleData(jitterData, MAX_CHART_POINTS),
            lineStyle: { width: 1.5, color: '#60a5fa', type: 'dashed' },
            itemStyle: { color: '#60a5fa' }
          },
          {
            name: 'CWND',
            type: 'line',
            triggerLineEvent: true,
            xAxisIndex: 1,
            yAxisIndex: 1,
            step: 'end',
            showSymbol: false,
            connectNulls: true,
            data: downsampleData(cwndData, MAX_CHART_POINTS),
            lineStyle: { width: 2, color: '#10b981' },
            itemStyle: { color: '#10b981' },
            areaStyle: { color: 'rgba(16, 185, 129, 0.12)' }
          },
          {
            name: 'Pacing',
            type: 'line',
            triggerLineEvent: true,
            xAxisIndex: 1,
            yAxisIndex: 2,
            smooth: 0.2,
            showSymbol: false,
            connectNulls: true,
            data: downsampleData(pacingData, MAX_CHART_POINTS),
            lineStyle: { width: 1.8, color: '#8b5cf6' },
            itemStyle: { color: '#8b5cf6' }
          },
          {
            name: '重传',
            type: 'line',
            triggerLineEvent: true,
            xAxisIndex: 2,
            yAxisIndex: 3,
            step: 'middle',
            showSymbol: false,
            connectNulls: false,
            data: downsampleData(retransData, MAX_CHART_POINTS),
            lineStyle: { width: 1.6, color: '#ef4444' },
            itemStyle: { color: '#ef4444' },
            areaStyle: { color: 'rgba(239, 68, 68, 0.18)' }
          },
          {
            name: '丢包',
            type: 'line',
            triggerLineEvent: true,
            xAxisIndex: 2,
            yAxisIndex: 4,
            smooth: 0.2,
            showSymbol: false,
            connectNulls: true,
            data: downsampleData(lossData, MAX_CHART_POINTS),
            lineStyle: { width: 1.6, color: '#ff8a3d' },
            itemStyle: { color: '#ff8a3d' }
          }
        ]
      }
      if (enlarged) {
        option.dataZoom = [{
          type: 'inside',
          xAxisIndex: [0, 1, 2],
          filterMode: 'filter',
          zoomOnMouseWheel: true,
          moveOnMouseWheel: false,
          moveOnMouseMove: true,
          throttle: 50,
          minValueSpan: ZOOM_MIN_SPAN_MS,
          maxValueSpan: ZOOM_MAX_SPAN_MS,
          start: zoomRange ? zoomRange.start : 0,
          end: zoomRange ? zoomRange.end : 100
        }]
      }
      return option
    },
    stateClass(state, unprobeable) {
      if (unprobeable)
        return 'unprobeable'
      if (state === 'up')
        return 'up'
      if (state === 'degraded')
        return 'degraded'
      return 'down'
    },
    stateLabel(state, unprobeable) {
      return STATE_TEXT[this.stateClass(state, unprobeable)] || '离线'
    },
    tagType(state, unprobeable) {
      return STATE_TAG[this.stateClass(state, unprobeable)] || 'danger'
    },
    displayName(p) {
      return p && p.name === 'omrvpn' ? '聚合隧道' : (p ? p.name : '')
    },
    showProbeChart(p) {
      if (!p || !p.name)
        return false
      if (p.unprobeable || this.stateClass(p.state) === 'down')
        return false
      return (this.sampleCounts[p.name] || 0) > 0
    },
    primaryServer(p) {
      return (p && p.servers && p.servers.length) ? p.servers[0] : {}
    },
    fmt(v, digits, suffix) {
      if (v === null || v === undefined || Number.isNaN(Number(v)))
        return '--'
      return Number(v).toFixed(digits) + (suffix || '')
    },
    calcMosDetail(p) {
      if (!p || p.state === 'down' || p.unprobeable)
        return { mos: null, rtt: null, loss: null }
      const samples = this.histories[p.name] || []
      const endTs = p.ts || (samples.length ? samples[samples.length - 1].ts : 0)
      const minTs = endTs - 60
      let rttSum = 0
      let rttCnt = 0
      let lossSum = 0
      let lossCnt = 0
      for (let i = samples.length - 1; i >= 0; i--) {
        const s = samples[i]
        if (s.ts < minTs)
          break
        let rtt = toNum(s.rtt_ewma_ms)
        if (rtt === null)
          rtt = toNum(s.rtt_ms)
        if (rtt !== null) {
          rttSum += rtt
          rttCnt += 1
        }
        const loss = toNum(s.loss_pct)
        if (loss !== null) {
          lossSum += loss
          lossCnt += 1
        }
      }
      let avgRtt = rttCnt ? rttSum / rttCnt : toNum(p.rtt_ewma_ms)
      if (avgRtt === null)
        avgRtt = toNum(p.rtt_ms)
      if (avgRtt === null)
        return { mos: null, rtt: null, loss: null }
      let avgLoss = lossCnt ? lossSum / lossCnt : toNum(p.loss_pct)
      if (avgLoss === null)
        avgLoss = 0
      return { mos: calcG107Mos(avgRtt, avgLoss), rtt: avgRtt, loss: avgLoss }
    },
    calcMosFor(p) {
      return this.calcMosDetail(p).mos
    },
    mosText(p) {
      const mos = this.calcMosFor(p)
      return mos === null ? '--' : mos.toFixed(2)
    },
    mosClass(p) {
      const mos = this.calcMosFor(p)
      if (mos === null)
        return ''
      if (mos >= 4.0)
        return 'is-good'
      if (mos >= 3.5)
        return 'is-fair'
      return 'is-poor'
    }
  }
}
</script>

<style>
.omr-debug-page .od-card-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  flex-wrap: wrap;
  min-width: 0;
}

.omr-debug-page .od-table .od-link-name {
  color: var(--oui-text-1, var(--el-text-color-primary));
  font-weight: 600;
  line-height: 1.4;
}

.omr-debug-page .od-table .od-link-dev {
  font-size: 12px;
  line-height: 1.4;
}

.omr-debug-page .od-num {
  font-variant-numeric: tabular-nums;
}

.omr-debug-page .od-mos.is-good {
  color: var(--el-color-success);
}

.omr-debug-page .od-mos.is-fair {
  color: var(--el-color-warning);
}

.omr-debug-page .od-mos.is-poor {
  color: var(--el-color-danger);
}

.omr-debug-page .od-mos-grade-legend {
  display: flex;
  flex-wrap: wrap;
  gap: 8px 18px;
  margin-bottom: 8px;
  color: var(--oui-text-2, var(--el-text-color-regular));
  font-size: 12px;
}

.omr-debug-page .od-mos-grade-item {
  display: inline-flex;
  align-items: center;
  white-space: nowrap;
}

.omr-debug-page .od-mos-grade-item i {
  display: inline-block;
  width: 14px;
  height: 8px;
  margin-right: 6px;
  border-radius: 2px;
}

.omr-debug-page .od-mos-chart {
  width: 100%;
  height: 340px;
}

.omr-debug-page .od-chart-title-wrap {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-wrap: wrap;
  min-width: 0;
}

.omr-debug-page .od-chart-meta {
  color: var(--oui-text-3, var(--el-text-color-secondary));
  font-size: var(--oui-font-caption, 12px);
  font-weight: 400;
}

.omr-debug-page .od-legend {
  display: flex;
  flex-wrap: wrap;
  justify-content: flex-end;
  gap: 6px;
}

.omr-debug-page .od-legend-item {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  height: 30px;
  padding: 0 10px;
  border: 1px solid var(--el-border-color);
  border-radius: var(--oui-radius, 4px);
  background: var(--el-bg-color);
  color: var(--oui-text-2, var(--el-text-color-regular));
  font-size: 12px;
  font-weight: 500;
  line-height: 1;
  cursor: pointer;
  transition: opacity 0.15s ease, border-color 0.15s ease, background 0.15s ease, color 0.15s ease;
}

.omr-debug-page .od-legend-item:hover {
  border-color: var(--el-color-primary-light-5);
  color: var(--el-color-primary);
  background: var(--el-color-primary-light-9);
}

.omr-debug-page .od-legend-item i {
  display: inline-block;
  width: 8px;
  height: 8px;
  flex: none;
  border-radius: 2px;
}

.omr-debug-page .od-legend-item.is-off {
  opacity: 0.45;
  background: var(--el-fill-color-light);
  text-decoration: line-through;
}

.omr-debug-page .od-chart {
  width: 100%;
  height: 540px;
}

.omr-debug-page .od-chart-compact {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 8px 16px;
  flex-wrap: wrap;
  padding: 12px 14px;
  border: 1px dashed var(--el-border-color);
  border-radius: 6px;
  background: var(--el-fill-color-lighter);
  color: var(--el-text-color-secondary);
  font-size: 12px;
  line-height: 1.5;
}

.omr-debug-page .od-chart-compact-title {
  color: var(--el-text-color-regular);
  font-weight: 500;
}

.omr-debug-page .od-state-band {
  display: flex;
  width: 100%;
  height: 8px;
  margin-top: 8px;
  border-radius: 2px;
  overflow: hidden;
  background: var(--el-fill-color, #f0f2f5);
}

.omr-debug-page .od-state-band .seg {
  display: block;
  min-width: 2px;
  height: 100%;
}

.omr-debug-page .od-state-band .seg.up { background: #2f9e76; }
.omr-debug-page .od-state-band .seg.degraded { background: #d89a12; }
.omr-debug-page .od-state-band .seg.down { background: #d65a5a; }
.omr-debug-page .od-state-band .seg.unprobeable { background: #9ca3af; }

.od-zoom-dialog {
  max-width: 1480px;
}

.od-zoom-dialog .el-dialog__body {
  padding-top: 8px;
}

.od-zoom-dialog .od-zoom-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 12px;
  flex-wrap: wrap;
  padding-right: 28px;
}

.od-zoom-dialog .od-chart-title-wrap {
  display: flex;
  align-items: center;
  gap: 8px;
  flex-wrap: wrap;
  min-width: 0;
}

.od-zoom-dialog .od-chart-meta {
  color: var(--oui-text-3, var(--el-text-color-secondary));
  font-size: var(--oui-font-caption, 12px);
  font-weight: 400;
}

.od-zoom-dialog .od-legend {
  display: flex;
  flex-wrap: wrap;
  justify-content: flex-end;
  gap: 6px;
}

.od-zoom-dialog .od-legend-item {
  display: inline-flex;
  align-items: center;
  gap: 6px;
  height: 30px;
  padding: 0 10px;
  border: 1px solid var(--el-border-color);
  border-radius: var(--oui-radius, 4px);
  background: var(--el-bg-color);
  color: var(--oui-text-2, var(--el-text-color-regular));
  font-size: 12px;
  font-weight: 500;
  line-height: 1;
  cursor: pointer;
  transition: opacity 0.15s ease, border-color 0.15s ease, background 0.15s ease, color 0.15s ease;
}

.od-zoom-dialog .od-legend-item:hover {
  border-color: var(--el-color-primary-light-5);
  color: var(--el-color-primary);
  background: var(--el-color-primary-light-9);
}

.od-zoom-dialog .od-legend-item i {
  display: inline-block;
  width: 8px;
  height: 8px;
  flex: none;
  border-radius: 2px;
}

.od-zoom-dialog .od-legend-item.is-off {
  opacity: 0.45;
  background: var(--el-fill-color-light);
  text-decoration: line-through;
}

.od-zoom-dialog .od-zoom-hint {
  display: flex;
  justify-content: space-between;
  align-items: center;
  gap: 6px 16px;
  flex-wrap: wrap;
  margin-bottom: 6px;
  color: var(--oui-text-3, var(--el-text-color-secondary));
  font-size: var(--oui-font-caption, 12px);
}

.od-zoom-dialog .od-zoom-extent {
  color: var(--oui-text-2, var(--el-text-color-regular));
  font-variant-numeric: tabular-nums;
}

.od-zoom-dialog .od-zoom-chart {
  width: 100%;
  height: 68vh;
  min-height: 480px;
  max-height: 720px;
}

.od-zoom-dialog .od-mos-grade-legend {
  display: flex;
  flex-wrap: wrap;
  gap: 8px 18px;
  margin-bottom: 6px;
  color: var(--oui-text-2, var(--el-text-color-regular));
  font-size: 12px;
}

.od-zoom-dialog .od-mos-grade-item {
  display: inline-flex;
  align-items: center;
  white-space: nowrap;
}

.od-zoom-dialog .od-mos-grade-item i {
  display: inline-block;
  width: 14px;
  height: 8px;
  margin-right: 6px;
  border-radius: 2px;
}

.od-zoom-dialog .od-state-band {
  display: flex;
  width: 100%;
  height: 8px;
  margin-top: 8px;
  border-radius: 2px;
  overflow: hidden;
  background: var(--el-fill-color, #f0f2f5);
}

.od-zoom-dialog .od-state-band .seg {
  display: block;
  min-width: 2px;
  height: 100%;
}

.od-zoom-dialog .od-state-band .seg.up { background: #2f9e76; }
.od-zoom-dialog .od-state-band .seg.degraded { background: #d89a12; }
.od-zoom-dialog .od-state-band .seg.down { background: #d65a5a; }
.od-zoom-dialog .od-state-band .seg.unprobeable { background: #9ca3af; }

@media (max-width: 900px) {
  .omr-debug-page .od-legend {
    justify-content: flex-start;
  }
  .omr-debug-page .od-chart {
    height: 480px;
  }
}
</style>
