<template>
  <section class="oui-section">
    <div class="oui-section-header">
      <div class="oui-page-heading">
        <span class="oui-section-title">负载均衡</span>
        <span class="oui-page-desc">按权重在多条链路间分流，不需要服务器。</span>
      </div>
    </div>
    <div class="oui-section-body">
      <div class="balance-grid">
        <div class="balance-config">
          <div class="oui-page-heading balance-subhead">
            <span class="oui-section-title">权重分配</span>
          </div>

          <div class="balance-links-list">
            <div v-for="(link, index) in links" :key="link.id" class="balance-link-row">
              <div class="balance-link-summary">
                <div class="balance-link-title">{{ link.name || `WAN${index}` }}</div>
                <div class="oui-muted balance-link-iface">{{ $t('接口') }}: {{ link.iface || '-' }}</div>
              </div>
              <div class="balance-link-weight">
                <span class="balance-link-label">{{ $t('权重') }}</span>
                <el-input-number v-model="link.weight" :min="0" :max="10" :step="1" controls-position="right" />
              </div>
              <div class="balance-link-progress">
                <div class="balance-link-progress-meta">
                  <span>{{ $t('占比') }}: {{ getLinkPreview(link.id).percent }}%</span>
                </div>
                <el-progress :percentage="getLinkPreview(link.id).percent" :stroke-width="6" :show-text="false" />
              </div>
            </div>
          </div>
        </div>

        <div class="balance-preview">
          <div class="oui-page-heading balance-subhead">
            <span class="oui-section-title">分流预览</span>
          </div>

          <div class="balance-pie">
            <div class="balance-pie-chart">
              <div ref="pieChartEl" class="balance-pie-canvas"></div>
              <div class="balance-pie-inner">
                <div class="oui-metric-value">{{ totalConnections }}</div>
                <div class="oui-metric-label">{{ $t('总连接数') }}</div>
              </div>
            </div>
          </div>

          <div class="balance-legend">
            <div v-for="link in pieLegendLinks" :key="link.id" class="balance-legend-item">
              <span class="balance-legend-dot" :style="{ backgroundColor: link.color }"></span>
              <span class="balance-legend-name">{{ link.name || '-' }}({{ link.iface || '-' }})</span>
              <span class="oui-muted balance-legend-value">{{ link.connections }} · {{ link.sharePercent }}%</span>
            </div>
          </div>
        </div>
      </div>

      <div class="oui-actionbar">
        <el-button :loading="saving" @click="resetConfig">{{ $t('恢复默认') }}</el-button>
        <el-button type="primary" :loading="saving" @click="saveConfig">{{ $t('保存 & 应用') }}</el-button>
      </div>
    </div>
  </section>
</template>

<script>
import * as echarts from 'echarts/core'
import { PieChart } from 'echarts/charts'
import { TooltipComponent } from 'echarts/components'
import { CanvasRenderer } from 'echarts/renderers'

echarts.use([PieChart, TooltipComponent, CanvasRenderer])

function cssVarColor(name, fallback) {
  if (typeof window === 'undefined')
    return fallback
  const value = getComputedStyle(document.documentElement).getPropertyValue(name).trim()
  return value || fallback
}

function normalizeChannelName(value) {
  return String(value || '').trim().toLowerCase()
}

function isSelectableChannel(value) {
  return /^(sim\d+|wan\d+)$/.test(value)
}

function getChannelSortKey(value) {
  const match = /^(sim|wan)(\d+)$/.exec(value)
  if (!match)
    return { group: 9, num: Number.MAX_SAFE_INTEGER, raw: value }
  const group = match[1] === 'sim' ? 0 : 1
  return { group, num: Number(match[2]), raw: value }
}

const cloneLinks = (links) => links.map(link => ({ ...link }))

export default {
  name: 'ModeBalance',
  props: {
    pageActive: {
      type: Boolean,
      default: false
    }
  },
  data() {
    return {
      links: [],
      savedLinks: [],
      nextId: 1,
      conntrackTotal: 0,
      conntrackByChannel: {},
      conntrackUpdatedAt: 0,
      conntrackTimer: null,
      stopped: true,
      // 配置写入(保存/恢复)的加载态, 期间禁止重复提交
      saving: false
    }
  },
  watch: {
    pageActive(value) {
      if (value)
        this.startAll()
      else
        this.stopAll()
    },
    links: {
      deep: true,
      handler() {
        this.syncUnsaved()
      }
    },
    pieChartData: {
      deep: true,
      handler() {
        this.$nextTick(() => this.renderPieChart())
      }
    }
  },
  mounted() {
    this.startAll()
    this.$nextTick(() => this.initPieChart())
  },
  activated() {
    this.startAll()
    this.$nextTick(() => this.resizePieChart())
  },
  deactivated() {
    this.stopAll()
  },
  beforeUnmount() {
    this.stopAll()
    this.disposePieChart()
  },
  computed: {
    pieColors() {
      return [
        'var(--el-color-primary)',
        'var(--el-color-success)',
        'var(--el-color-warning)',
        'var(--el-color-danger)',
        'var(--el-color-info)',
        'var(--el-color-primary-light-3)'
      ]
    },
    activeLinksCount() {
      return this.links.filter(link => link.enabled).length
    },
    totalWeight() {
      return this.links
        .filter(link => link.enabled)
        .reduce((sum, link) => sum + Number(link.weight || 0), 0)
    },
    previewLinks() {
      const previewLinks = this.links.map((link) => {
        const normalizedWeight = Math.max(0, Number(link.weight || 0))
        const percent = link.enabled && this.totalWeight > 0
          ? Math.round((normalizedWeight / this.totalWeight) * 100)
          : 0
        const connections = link.enabled
          ? Number(this.conntrackByChannel[link.name] || 0)
          : 0
        return {
          ...link,
          weight: normalizedWeight,
          percent,
          connections
        }
      })
      const maxConnections = Math.max(1, ...previewLinks.map(link => link.connections || 0))
      return previewLinks.map(link => ({
        ...link,
        connectionsPercent: link.enabled
          ? Math.round((link.connections / maxConnections) * 100)
          : 0
      }))
    },
    // 当前总连接数
    totalConnections() {
      return Number(this.conntrackTotal || 0)
    },
    pieLegendLinks() {
      return this.previewLinks.map((link, index) => ({
        ...link,
        color: this.pieColors[index % this.pieColors.length],
        sharePercent: this.totalConnections > 0
          ? Math.round((link.connections / this.totalConnections) * 100)
          : 0
      }))
    },
    pieChartData() {
      const links = this.pieLegendLinks.filter(link => link.connections > 0)
      if (!links.length) {
        return [{
          name: '暂无连接',
          value: 1,
          itemStyle: { color: cssVarColor('--el-fill-color', '#e5e7eb') },
          tooltip: { show: false },
          label: { show: false },
          labelLine: { show: false },
          emphasis: { disabled: true }
        }]
      }
      return links.map(link => ({
        name: `${link.name || '-'}(${link.iface || '-'})`,
        value: link.connections,
        itemStyle: { color: this.resolveColor(link.color) }
      }))
    }
  },
  methods: {
    resolveColor(color) {
      const text = String(color || '').trim()
      const match = /^var\((--[^)]+)\)$/.exec(text)
      if (match)
        return cssVarColor(match[1], '#1f4e79')
      return text || '#1f4e79'
    },
    initPieChart() {
      const el = this.$refs.pieChartEl
      if (!el || this._pieChart)
        return
      this._pieChart = echarts.init(el)
      this.renderPieChart()
      if (typeof ResizeObserver !== 'undefined') {
        this._pieResizeObserver = new ResizeObserver(() => this.resizePieChart())
        this._pieResizeObserver.observe(el)
      }
    },
    resizePieChart() {
      if (!this._pieChart)
        this.initPieChart()
      else
        this._pieChart.resize()
    },
    renderPieChart() {
      if (!this._pieChart)
        this.initPieChart()
      if (!this._pieChart)
        return
      const data = this.pieChartData
      const hasData = data.some(item => item.value > 0 && item.name !== '暂无连接')
      this._pieChart.setOption({
        animationDuration: 300,
        tooltip: hasData
          ? {
              trigger: 'item',
              formatter: params => `${params.name}<br/>连接数: ${params.value} (${params.percent}%)`
            }
          : { show: false },
        series: [{
          type: 'pie',
          radius: ['62%', '98%'],
          center: ['50%', '50%'],
          avoidLabelOverlap: false,
          label: { show: false },
          labelLine: { show: false },
          itemStyle: {
            borderColor: cssVarColor('--el-bg-color', '#ffffff'),
            borderWidth: 2
          },
          emphasis: { scale: true, scaleSize: 4 },
          data
        }]
      }, { notMerge: true })
    },
    disposePieChart() {
      if (this._pieResizeObserver) {
        this._pieResizeObserver.disconnect()
        this._pieResizeObserver = null
      }
      if (this._pieChart) {
        this._pieChart.dispose()
        this._pieChart = null
      }
    },
    formatTime(ts) {
      const date = ts ? new Date(ts) : null
      if (!date || Number.isNaN(date.getTime()))
        return '--'
      const hh = String(date.getHours()).padStart(2, '0')
      const mm = String(date.getMinutes()).padStart(2, '0')
      const ss = String(date.getSeconds()).padStart(2, '0')
      return `${hh}:${mm}:${ss}`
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
      this.runAfterFirstFrame(async() => {
        if (this.stopped)
          return
        await this.fetchAllChannels()
        if (this.stopped)
          return
        this.startConntrackPolling()
      })
    },
    stopAll() {
      this.stopped = true
      this.stopConntrackPolling()
    },
    startConntrackPolling() {
      this.stopConntrackPolling()
      this.refreshConntrackOnce()
      this.conntrackTimer = setInterval(() => {
        this.refreshConntrackOnce()
      }, 3000)
    },
    stopConntrackPolling() {
      if (this.conntrackTimer) {
        clearInterval(this.conntrackTimer)
        this.conntrackTimer = null
      }
    },
    async refreshConntrackOnce() {
      if (this.stopped)
        return

      try {
        const channels = this.links.map(link => link.name).filter(Boolean)
        const stats = await this.$oui.call('mode', 'getIfContrackCnt', { channels })
        if (this.stopped)
          return

        this.conntrackTotal = Number(stats && stats.total || 0)
        this.conntrackByChannel = (stats && stats.by_channel && typeof stats.by_channel === 'object')
          ? stats.by_channel
          : {}
        this.conntrackUpdatedAt = Date.now()

        console.log('连接数统计:', `total=${this.conntrackTotal}`, Object.entries(this.conntrackByChannel).map(([name, cnt]) => `${name}=${cnt}`).join(', '))
      } catch (err) {
        console.warn('连接数统计获取失败:', err)
      }
    },
    // 获取所有可用链路
    async fetchAllChannels() {
      if (this.stopped)
        return Promise.resolve()

      try {
        const [channels, savedWeights] = await Promise.all([
          this.$oui.call('mode', 'getAllChannel'),
          this.$oui.call('mode', 'getBalanceWeights')
        ])

        if (this.stopped)
          return

        const items = Array.isArray(channels) ? channels : []
        const normalized = items
          .map((item) => {
            if (typeof item === 'string') {
              return {
                name: normalizeChannelName(item),
                iface: ''
              }
            }
            return {
              name: normalizeChannelName(item && (item.name || item.value)),
              iface: String(item && item.iface || '')
            }
          })
          .filter(item => item.name)
          .filter(item => isSelectableChannel(item.name))

        const uniqMap = new Map()
        normalized.forEach((item) => {
          if (!uniqMap.has(item.name))
            uniqMap.set(item.name, item)
        })

        const uniq = Array.from(uniqMap.values())
        uniq.sort((a, b) => {
          const ka = getChannelSortKey(a.name)
          const kb = getChannelSortKey(b.name)
          if (ka.group !== kb.group)
            return ka.group - kb.group
          if (ka.num !== kb.num)
            return ka.num - kb.num
          return ka.raw.localeCompare(kb.raw)
        })

        this.links = uniq.map((item, index) => {
          const weight = (savedWeights && savedWeights[item.name]) !== undefined ? savedWeights[item.name] : 1
          return {
            id: index + 1,
            name: item.name,
            iface: item.iface || '--',
            weight: weight,
            enabled: true
          }
        })
        this.savedLinks = cloneLinks(this.links)
        this.nextId = this.links.length + 1
        this.syncUnsaved()

        console.log('获取链路权重:', this.links.map(l => `${l.name}: ${l.weight}`).join(', '))

      } catch (err) {
        console.error('Fetch channels or weights failed:', err)
      }
    },
    syncUnsaved() {
      this.$oui.setUnsaved(JSON.stringify(this.links) !== JSON.stringify(this.savedLinks))
    },
    getLinkPreview(linkId) {
      return this.previewLinks.find(link => link.id === linkId) || { percent: 0 }
    },
    addLink() {
      this.links.push({
        id: this.nextId++,
        name: `wan${this.links.length}`,
        iface: '',
        weight: 0,
        enabled: true
      })
    },
    removeLink(index) {
      if (this.links.length <= 1)
        return
      this.links.splice(index, 1)
    },
    normalizeLinks() {
      this.links = this.links.map(link => ({
        ...link,
        name: String(link.name || '').trim(),
        iface: String(link.iface || '').trim(),
        weight: Math.max(0, Number(link.weight || 0)),
        enabled: Boolean(link.enabled)
      }))
    },
    // 保存配置
    saveConfig() {
      if (this.saving)
        return
      this.normalizeLinks()
      if (this.activeLinksCount === 0) {
        this.$message.warning(this.$t('请至少启用一条链路'))
        return
      }
      if (this.totalWeight <= 0) {
        this.$message.warning(this.$t('已启用链路的权重总和必须大于 0'))
        return
      }

      const weights = {}
      this.links.forEach(link => {
        if (link.enabled) {
          weights[link.name] = link.weight
        }
      })

      this.saving = true
      this.$oui.call('mode', 'setMode', { mode: 'balance' }).then(() => this.$oui.call('mode', 'setBalanceWeight', { weights })).then(() => {
        this.savedLinks = cloneLinks(this.links)
        this.syncUnsaved()
        this.$message({
          message: this.$t('保存成功'),
          type: 'success'
        })

        console.log('设置链路权重:', Object.entries(weights).map(([name, weight]) => `${name}: ${weight}`).join(', '))

      }).catch((err) => {
        this.$message.error(this.$t('保存失败: ') + err.message)
      }).finally(() => {
        this.saving = false
      })
    },
    // 恢复默认配置
    resetConfig() {
      if (this.saving)
        return
      this.links = cloneLinks(this.savedLinks)
      this.syncUnsaved()
      this.nextId = this.links.reduce((maxId, link) => Math.max(maxId, link.id), 0) + 1

      const weights = {}
      this.links.forEach(link => {
        if (link.enabled) {
          weights[link.name] = link.weight
        }
      })

      this.saving = true
      this.$oui.call('mode', 'setMode', { mode: 'balance' }).then(() => this.$oui.call('mode', 'setBalanceWeight', { weights })).then(() => {
        this.$message({
          message: this.$t('恢复成功'),
          type: 'success'
        })
        console.log('恢复链路权重:', Object.entries(weights).map(([name, weight]) => `${name}: ${weight}`).join(', '))
      }).catch((err) => {
        this.$message.error(this.$t('恢复失败: ') + err.message)
      }).finally(() => {
        this.saving = false
      })
    }
  }
}
</script>

<style scoped>
.balance-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 0;
  align-items: start;
}

.balance-config,
.balance-preview {
  min-width: 0;
}

.balance-config {
  padding-right: var(--oui-space-5);
}

.balance-preview {
  padding-left: var(--oui-space-5);
  border-left: 1px solid var(--el-border-color-lighter);
}

.balance-subhead {
  margin-bottom: var(--oui-space-2);
}

.balance-links-list {
  display: flex;
  flex-direction: column;
}

.balance-link-row {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: var(--oui-space-3);
  padding: var(--oui-space-3) 0;
  border-bottom: 1px solid var(--el-border-color-extra-light);
}

.balance-link-row:last-child {
  border-bottom: 0;
}

.balance-link-summary {
  flex: 1 1 120px;
  min-width: 0;
}

.balance-link-title {
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  font-weight: 600;
  line-height: 1.4;
}

.balance-link-iface {
  font-size: var(--oui-font-caption);
  line-height: 1.5;
}

.balance-link-weight {
  display: flex;
  align-items: center;
  gap: var(--oui-space-2);
  flex: none;
}

.balance-link-label {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

.balance-link-progress {
  flex: 1 1 120px;
  min-width: 0;
}

.balance-link-progress-meta {
  display: flex;
  justify-content: flex-end;
  margin-bottom: var(--oui-space-1);
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

.balance-pie {
  display: flex;
  justify-content: center;
  padding: var(--oui-space-2) 0;
}

.balance-pie-chart {
  position: relative;
  width: 220px;
  max-width: 100%;
  height: 220px;
}

.balance-pie-canvas {
  width: 100%;
  height: 100%;
}

.balance-pie-inner {
  position: absolute;
  top: 50%;
  left: 50%;
  z-index: 1;
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  width: 62%;
  aspect-ratio: 1;
  border: 1px solid var(--el-border-color-lighter);
  border-radius: 50%;
  background: var(--el-bg-color);
  transform: translate(-50%, -50%);
  pointer-events: none;
}

.balance-legend {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-2);
  margin-top: var(--oui-space-4);
  padding-top: var(--oui-space-3);
  border-top: var(--oui-border);
}

.balance-legend-item {
  display: flex;
  align-items: center;
  gap: var(--oui-space-2);
  min-width: 0;
  font-size: var(--oui-font-caption);
}

.balance-legend-dot {
  flex: none;
  width: 8px;
  height: 8px;
  border-radius: 50%;
}

.balance-legend-name {
  flex: 1 1 auto;
  min-width: 0;
  overflow: hidden;
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
  text-overflow: ellipsis;
  white-space: nowrap;
}

.balance-legend-value {
  flex: none;
  font-size: var(--oui-font-caption);
  white-space: nowrap;
}

@media (max-width: 768px) {
  .balance-grid {
    grid-template-columns: 1fr;
    gap: var(--oui-space-4);
  }

  .balance-config {
    padding-right: 0;
  }

  .balance-preview {
    padding-top: var(--oui-space-4);
    padding-left: 0;
    border-top: 1px solid var(--el-border-color-lighter);
    border-left: 0;
  }
}
</style>
