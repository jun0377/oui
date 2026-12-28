<template>
  <div class="oui-page relay-page">
    <div class="oui-page-header">
      <div class="oui-page-heading">
        <h1 class="oui-page-title">中继组网</h1>
      </div>
      <div class="oui-page-actions">
        <span v-if="overview.checked_at" class="oui-muted relay-updated">刷新于 {{ formatTime(overview.checked_at) }}</span>
        <el-button size="small" :loading="refreshing" @click="refreshAll">刷新</el-button>
      </div>
    </div>

    <el-tabs v-model="activeTab" class="relay-tabs">
      <!-- 概览 -->
      <el-tab-pane label="概览" name="overview">
        <div v-if="!overviewLoaded" class="relay-tab-body">
          <section class="oui-section">
            <div class="oui-section-body">
              <el-skeleton :rows="5" animated />
            </div>
          </section>
        </div>
        <div v-else class="relay-tab-body">
          <div class="summary-row">
            <section v-for="item in summaryItems" :key="item.key" class="oui-section summary-card">
              <div class="summary-label">{{ item.label }}</div>
              <template v-if="item.lines">
                <div class="summary-traffic">
                  <div v-for="line in item.lines" :key="line.key" class="traffic-line">
                    <span class="traffic-direction">{{ line.label }}</span>
                    <span class="traffic-value" :class="line.className">{{ line.value }}</span>
                    <span class="traffic-flow">{{ line.flow }}</span>
                  </div>
                </div>
              </template>
              <template v-else>
                <div class="summary-value scroll-wrap" :title="item.value">
                  <el-tag v-if="item.key === 'status'" :type="item.className || 'info'">{{ item.value }}</el-tag>
                  <span v-else class="scroll-inner">{{ item.value }}</span>
                </div>
                <div class="summary-meta scroll-wrap" :title="item.meta">
                  <span class="scroll-inner">{{ item.meta }}</span>
                </div>
              </template>
            </section>
          </div>

          <section class="oui-section topology-section">
            <div class="oui-section-header">
              <span class="oui-section-title">组网结构图</span>
              <div class="topology-legend">
                <span class="legend-item"><i class="legend-dot online"></i>在线</span>
                <span class="legend-item"><i class="legend-dot offline"></i>离线</span>
              </div>
            </div>
            <div class="oui-section-body topology-body">
              <el-empty
                v-if="!overview.enabled && !overview.available"
                class="topology-empty"
                description="中继组网未启用：请等待中继管理平台下发组网配置，或确认本机组网服务状态"
              />
              <el-empty
                v-else-if="!relayNode && !topologyChildren.length"
                class="topology-empty"
                :description="'未获取到组网节点：' + (overview.running ? '尚未发现可用的中继节点或路由' : '组网核心程序未运行')"
              />
              <div v-else class="topology-chart-wrap">
                <svg
                  v-if="topologyLinks.length"
                  class="topology-link-layer"
                  :viewBox="`0 0 ${topologyChartWidth} ${topologyChartHeight}`"
                  preserveAspectRatio="none"
                  aria-hidden="true"
                >
                  <path
                    v-for="link in topologyLinks"
                    :key="link.key"
                    :d="link.d"
                    class="link-dash"
                  />
                </svg>
                <div ref="topologyChartEl" class="topology-echart" :style="{ height: topologyChartHeight + 'px' }"></div>
              </div>
            </div>
          </section>
        </div>
      </el-tab-pane>

      <!-- 设置 -->
      <el-tab-pane label="设置" name="settings">
        <div class="relay-tab-body">
          <el-alert
            class="relay-settings-note"
            type="info"
            :closable="false"
            show-icon
            title="说明"
          >本机组网参数由中继管理平台统一下发，以下为设备当前已保存的组网配置，仅供查看；如需调整请在管理平台网页的“组网节点设置”中修改。</el-alert>

          <div class="settings-grid">
            <section class="oui-section">
              <div class="oui-section-header">
                <span class="oui-section-title">中继服务器</span>
              </div>
              <div class="oui-section-body">
                <el-form label-position="top" class="relay-form">
                  <div class="form-grid">
                    <el-form-item label="中继服务器地址">
                      <el-input :model-value="settings.remote_ip || '--'" disabled />
                    </el-form-item>
                    <el-form-item label="中继服务器端口">
                      <el-input :model-value="settings.remote_port || '--'" disabled />
                    </el-form-item>
                    <el-form-item label="通信协议">
                      <el-input :model-value="settings.protocol || settings.default_protocol || '--'" disabled />
                    </el-form-item>
                    <el-form-item label="组网连接地址">
                      <el-input :model-value="(settings.peers || []).join('  ') || '--'" disabled />
                    </el-form-item>
                  </div>
                </el-form>
              </div>
            </section>

            <section class="oui-section">
              <div class="oui-section-header">
                <span class="oui-section-title">本机组网配置</span>
              </div>
              <div class="oui-section-body">
                <el-form label-position="top" class="relay-form">
                  <div class="form-grid">
                    <el-form-item label="主机名">
                      <el-input :model-value="settings.hostname || '--'" disabled />
                    </el-form-item>
                    <el-form-item label="组网开关">
                      <div class="switch-field">
                        <el-switch :model-value="settings.enabled" disabled />
                        <span class="switch-text">{{ settings.enabled ? '已启用' : '已禁用' }}</span>
                      </div>
                    </el-form-item>
                    <el-form-item label="本机组网 IP">
                      <el-input :model-value="localIpAddress" disabled />
                    </el-form-item>
                    <el-form-item label="子网掩码">
                      <el-input :model-value="settings.mask || '--'" disabled />
                    </el-form-item>
                  </div>
                </el-form>
              </div>
            </section>
          </div>
        </div>
      </el-tab-pane>
    </el-tabs>
  </div>
</template>

<script>
import * as echarts from 'echarts/core'
import { GraphChart } from 'echarts/charts'
import { TooltipComponent } from 'echarts/components'
import { CanvasRenderer } from 'echarts/renderers'

echarts.use([GraphChart, TooltipComponent, CanvasRenderer])

function cssVarColor(name, fallback) {
  if (typeof window === 'undefined')
    return fallback
  const value = getComputedStyle(document.documentElement).getPropertyValue(name).trim()
  return value || fallback
}

function escapeHtml(value) {
  return String(value === null || value === undefined ? '' : value)
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
}

const STATUS_META = {
  normal: { label: '正常', className: 'success' },
  disconnected: { label: '未连接', className: 'warning' },
  stopped: { label: '未启动', className: 'warning' },
  disabled: { label: '已禁用', className: 'info' }
}

const toList = (value) => {
  if (Array.isArray(value)) return value
  if (!value) return []
  if (typeof value === 'string') return value.split(/\s+/).filter(Boolean)
  if (typeof value === 'object') return Object.values(value)
  return []
}

const emptyOverview = () => ({
  available: false,
  enabled: true,
  running: false,
  connected: false,
  status: 'stopped',
  core_version: '',
  node: {},
  center: null,
  nodes: [],
  peers: [],
  routes: [],
  traffic: { rx_bytes: 0, tx_bytes: 0 },
  apply: { has_state: false },
  checked_at: 0
})

const emptySettings = () => ({
  enabled: false,
  network_name: '',
  has_secret: false,
  ipaddr: '',
  mask: '',
  hostname: '',
  instance_name: '',
  peers: [],
  remote_ip: '',
  remote_port: 0,
  protocol: '',
  default_protocol: '',
  proxy_networks: [],
  check: false,
  checkip: [],
  apply: { has_state: false },
  core_version: ''
})

export default {
  data() {
    return {
      activeTab: 'overview',
      refreshing: false,
      overview: emptyOverview(),
      settings: emptySettings(),
      topologyChartHeight: 330,
      topologyChartWidth: 0,
      topologyLinks: [],
      refreshTimer: null,
      settingsTimer: null,
      resizeObserver: null,
      overviewLoaded: false,
      overviewLoading: false,
      settingsLoading: false
    }
  },
  computed: {
    statusMeta() {
      const code = this.overview.status || 'stopped'
      return STATUS_META[code] || { label: '未知状态', className: 'info' }
    },
    relayPresent() {
      const center = this.overview.center
      // center 存在且 online 不为 false 表示路由/peer 中实际发现中继节点;
      // 后端生成的离线占位节点(online=false)说明中继节点未在组网中出现
      return !!(center && center.online !== false)
    },
    relayConnected() {
      if (!this.overview.running || !this.overview.connected) return false
      return this.relayPresent
    },
    statusHint() {
      if (!this.overview.running) return '组网服务未运行'
      if (!this.relayPresent) return '中继节点不存在'
      if (!this.relayConnected) return '中继节点未连接'
      return '组网服务运行中'
    },
    relayOnline() {
      return this.relayConnected
    },
    relayNode() {
      const center = this.overview.center
      if (center) {
        return {
          ...center,
          online: this.relayOnline
        }
      }
      const relayInfo = this.overview.relay || {}
      const remoteIp = relayInfo.peeradd
        || (Array.isArray(relayInfo.peers) && relayInfo.peers[0])
        || this.settings.relay_peeradd
        || this.settings.remote_ip
        || ''
      if (remoteIp || this.overview.running) {
        return {
          key: 'relay:unknown',
          ipv4: remoteIp || '—',
          ip: remoteIp,
          peeradd: remoteIp,
          hostname: remoteIp || '中继节点',
          proxy_cidrs: '',
          role: 'relay',
          online: false,
          latency_ms: null,
          tunnel: ''
        }
      }
      return null
    },
    localIpAddress() {
      const ipaddr = this.settings.ipaddr || ''
      if (!ipaddr) return '--'
      return ipaddr.split('/')[0]
    },
    relayNodeTitle() {
      const relay = this.relayNode
      if (!relay) return '中继节点'
      return relay.peeradd || relay.hostname || relay.ipv4 || relay.ip || '中继节点'
    },
    relayNodeSub() {
      const relay = this.relayNode
      if (!relay) return ''
      const addr = relay.peeradd || relay.ipv4 || relay.ip || '—'
      return addr === this.relayNodeTitle ? '' : addr
    },
    allNodes() {
      return Array.isArray(this.overview.nodes) ? this.overview.nodes : []
    },
    topologyChildren() {
      const list = this.allNodes.filter(node => node.role !== 'relay')
      if (!list.some(node => node.role === 'self') && this.overview.node && this.overview.node.ipv4) {
        const node = this.overview.node
        list.unshift({
          key: 'self:' + (node.ip || node.ipv4),
          ipv4: node.ipv4,
          ip: node.ip || '',
          hostname: this.overview.device_name || node.hostname || '本机节点',
          serial: this.overview.serial || '',
          proxy_cidrs: node.proxy_cidrs || '',
          role: 'self',
          online: this.overview.running,
          direct: true,
          next_hop_ipv4: '-',
          next_hop_hostname: 'Local',
          path_len: 0,
          latency_ms: 0,
          tunnel: ''
        })
      }
      return list
    },
    summaryItems() {
      const meta = this.statusMeta
      const relay = this.relayNode
      const relayLabel = relay
        ? (relay.peeradd || relay.hostname || relay.ipv4 || relay.ip || '中继节点')
        : '--'
      const relayMeta = relay
        ? (relay.virtual_ip ? `组网 IP ${relay.virtual_ip}` : '中继服务器')
        : '未发现中继节点'
      return [
        {
          key: 'status',
          label: '组网状态',
          value: meta.label,
          className: meta.className,
          meta: this.statusHint
        },
        {
          key: 'relay',
          label: '中继节点',
          value: relayLabel,
          className: '',
          meta: relayMeta
        },
        {
          key: 'rtt',
          label: '链路时延',
          value: this.formatLatency(relay && relay.latency_ms),
          className: '',
          meta: '本机到中继节点'
        },
        {
          key: 'traffic',
          label: '本次连接流量',
          lines: [
            {
              key: 'up',
              label: '上行',
              value: this.formatTraffic(this.overview.traffic && this.overview.traffic.tx_bytes),
              className: 'up',
              flow: '本机 → 中继节点'
            },
            {
              key: 'down',
              label: '下行',
              value: this.formatTraffic(this.overview.traffic && this.overview.traffic.rx_bytes),
              className: 'down',
              flow: '中继节点 → 本机'
            }
          ]
        }
      ]
    }
  },
  watch: {
    activeTab(tab) {
      if (tab === 'settings') {
        this.fetchSettings()
      }
      this.$nextTick(() => {
        if (tab === 'overview') {
          this.setupTopologyObserver()
        }
        this.updateOverflowScroll()
      })
    },
    overview: {
      deep: true,
      flush: 'post',
      handler() {
        if (this.activeTab !== 'overview')
          return
        if (this.$refs.topologyChartEl)
          this.renderTopologyChart()
        else
          this.setupTopologyObserver()
      }
    },
    overviewLoaded(loaded) {
      if (!loaded || this.activeTab !== 'overview')
        return
      this.setupTopologyObserver()
    }
  },
  created() {
    this.fetchOverview()
    this.refreshTimer = setInterval(() => {
      if (!document.hidden && this.activeTab === 'overview') {
        this.fetchOverview()
      }
    }, 5000)
    this.settingsTimer = setInterval(() => {
      if (!document.hidden && this.activeTab === 'settings') {
        this.fetchSettings()
      }
    }, 10000)
  },
  mounted() {
    window.addEventListener('resize', this.handleResize)
    this.$nextTick(() => {
      if (this.activeTab === 'overview') {
        this.setupTopologyObserver()
      }
      this.updateOverflowScroll()
    })
  },
  beforeUnmount() {
    if (this.refreshTimer) clearInterval(this.refreshTimer)
    if (this.settingsTimer) clearInterval(this.settingsTimer)
    window.removeEventListener('resize', this.handleResize)
    if (this.resizeObserver) {
      this.resizeObserver.disconnect()
      this.resizeObserver = null
    }
    this.disposeTopologyChart()
  },
  methods: {
    refreshAll() {
      this.refreshing = true
      return Promise.all([this.fetchOverview(), this.fetchSettings()])
        .finally(() => {
          this.refreshing = false
        })
    },
    fetchOverview() {
      if (this.overviewLoading) return Promise.resolve()
      this.overviewLoading = true
      return this.$oui.call('sdwan', 'getRelayOverview').then(data => {
        const base = emptyOverview()
        if (!data || typeof data !== 'object') {
          this.overview = base
          this.setupTopologyObserver()
          return
        }
        this.overview = {
          ...base,
          ...data,
          node: data.node && typeof data.node === 'object' ? data.node : {},
          center: data.center && typeof data.center === 'object' ? data.center : null,
          nodes: toList(data.nodes).filter(item => item && typeof item === 'object'),
          peers: toList(data.peers).filter(item => item && typeof item === 'object'),
          routes: toList(data.routes).filter(item => item && typeof item === 'object'),
          traffic: {
            rx_bytes: Number((data.traffic && data.traffic.rx_bytes) || 0),
            tx_bytes: Number((data.traffic && data.traffic.tx_bytes) || 0)
          },
          apply: data.apply && typeof data.apply === 'object' ? data.apply : { has_state: false }
        }
        if (this.activeTab === 'overview') {
          this.setupTopologyObserver()
        }
        this.updateOverflowScroll()
      }).catch(() => {
        this.overview = emptyOverview()
      }).finally(() => {
        this.overviewLoading = false
        this.overviewLoaded = true
      })
    },
    fetchSettings() {
      if (this.settingsLoading) return Promise.resolve()
      this.settingsLoading = true
      return this.$oui.call('sdwan', 'getRelaySettings').then(data => {
        const base = emptySettings()
        if (!data || typeof data !== 'object') {
          this.settings = base
          this.$nextTick(() => this.updateOverflowScroll())
          return
        }
        this.settings = {
          ...base,
          ...data,
          peers: toList(data.peers),
          proxy_networks: toList(data.proxy_networks),
          checkip: toList(data.checkip),
          remote_port: Number(data.remote_port || 0),
          apply: data.apply && typeof data.apply === 'object' ? data.apply : { has_state: false }
        }
        this.$nextTick(() => this.updateOverflowScroll())
      }).catch(() => {}).finally(() => {
        this.settingsLoading = false
      })
    },
    setupTopologyObserver() {
      this.$nextTick(() => {
        this.renderTopologyChart()
        this.updateOverflowScroll()
        const stage = this.$refs.topologyChartEl
        if (this.resizeObserver) {
          this.resizeObserver.disconnect()
          this.resizeObserver = null
        }
        if (stage && typeof ResizeObserver !== 'undefined') {
          this.resizeObserver = new ResizeObserver(() => {
            if (this.activeTab === 'overview' && this.$refs.topologyChartEl)
              this.renderTopologyChart()
          })
          this.resizeObserver.observe(stage)
        }
      })
    },
    handleResize() {
      if (this.activeTab === 'overview')
        this.renderTopologyChart()
      this.updateOverflowScroll()
    },
    updateOverflowScroll() {
      const root = this.$el
      if (!root || !root.querySelectorAll) return
      root.querySelectorAll('.scroll-wrap').forEach(wrap => {
        const inner = wrap.querySelector('.scroll-inner')
        wrap.classList.remove('is-overflow')
        if (!inner) return
        const distance = inner.scrollWidth - wrap.clientWidth
        if (distance > 2) {
          wrap.classList.add('is-overflow')
          wrap.style.setProperty('--scroll-distance', `-${Math.ceil(distance)}px`)
          wrap.style.setProperty('--scroll-duration', `${Math.max(4, distance / 30).toFixed(1)}s`)
        }
      })
    },
    disposeTopologyChart() {
      if (this._topologyChart) {
        this._topologyChart.dispose()
        this._topologyChart = null
      }
      this._topologyChartEl = null
      this.topologyLinks = []
    },
    renderTopologyChart() {
      const el = this.$refs.topologyChartEl
      if (!el) {
        this.disposeTopologyChart()
        return
      }
      const width = Math.max(el.clientWidth || (el.parentElement && el.parentElement.clientWidth) || 800, 280)
      const relay = this.relayNode
      const children = this.topologyChildren
      const nodeH = 92
      const gapX = 18
      const gapY = 46
      const topPad = 20
      const minNodeW = 190
      const cols = children.length
        ? Math.max(1, Math.min(children.length, Math.floor((width - 28 + gapX) / (minNodeW + gapX))))
        : 1
      const rows = children.length ? Math.ceil(children.length / cols) : 0
      const nodeW = cols > 1
        ? Math.max(minNodeW, Math.floor((width - 28 - (cols - 1) * gapX) / cols))
        : Math.min(230, Math.max(minNodeW, width - 28))
      const relayW = Math.min(250, nodeW + 20)
      const relayY = topPad + nodeH / 2
      const childrenTopY = relay ? topPad + nodeH + gapY + nodeH / 2 : topPad + nodeH / 2
      const contentBottom = children.length
        ? childrenTopY + (rows - 1) * (nodeH + gapY) + nodeH / 2
        : relayY + nodeH / 2
      const chartHeight = Math.max(300, Math.ceil(contentBottom + topPad))
      if (this.topologyChartWidth !== width)
        this.topologyChartWidth = width
      if (this.topologyChartHeight !== chartHeight)
        this.topologyChartHeight = chartHeight
      el.style.height = `${chartHeight}px`
      if (!this._topologyChart || this._topologyChartEl !== el) {
        this.disposeTopologyChart()
        this._topologyChart = echarts.init(el)
        this._topologyChartEl = el
      }
      this._topologyChart.resize()

      const text1 = cssVarColor('--el-text-color-primary', '#303133')
      const text2 = cssVarColor('--el-text-color-regular', '#606266')
      const text3 = cssVarColor('--el-text-color-secondary', '#909399')
      const bgCard = cssVarColor('--el-bg-color', '#ffffff')
      const bgOffline = cssVarColor('--el-fill-color-light', '#f5f7fa')
      const borderLighter = cssVarColor('--el-border-color', '#dcdfe6')
      const borderLight = cssVarColor('--el-border-color-light', '#e4e7ed')
      const primaryBorder = cssVarColor('--el-color-primary-light-3', '#6283a1')
      const successBorder = cssVarColor('--el-color-success', '#67c23a')
      const dangerColor = cssVarColor('--el-color-danger', '#f56c6c')
      const tooltipBg = cssVarColor('--el-bg-color-overlay', '#ffffff')

      const clean = value => String(value === null || value === undefined ? '' : value).replace(/[{}|]/g, '').trim()
      // 不可见锚点固定坐标范围，确保 view 坐标系统等比 1:1 映射，避免节点卡片被压缩
      const nodes = [
        { name: '__anchor-tl', x: 0, y: 0, symbolSize: 1, silent: true, itemStyle: { opacity: 0 }, label: { show: false } },
        { name: '__anchor-br', x: width, y: chartHeight, symbolSize: 1, silent: true, itemStyle: { opacity: 0 }, label: { show: false } }
      ]
      if (relay) {
        const online = this.relayOnline
        nodes.push({
          name: 'relay',
          x: width / 2,
          y: relayY,
          symbol: 'roundRect',
          symbolSize: [relayW, nodeH],
          raw: relay,
          online,
          titleText: this.relayNodeTitle,
          subText: this.relayNodeSub || (relay.virtual_ip ? `组网 IP ${relay.virtual_ip}` : '中继服务器'),
          metaText: `${online ? '在线' : '离线'} · 中继节点`,
          itemStyle: {
            color: online ? bgCard : bgOffline,
            borderColor: online ? primaryBorder : borderLighter,
            borderWidth: 1.5,
            borderType: online ? 'solid' : 'dashed'
          }
        })
      }
      const childPositions = []
      children.forEach((node, index) => {
        const row = Math.floor(index / cols)
        const col = index % cols
        const itemsInRow = row === rows - 1 ? children.length - row * cols : cols
        const rowWidth = itemsInRow * nodeW + (itemsInRow - 1) * gapX
        const startX = (width - rowWidth) / 2 + nodeW / 2
        const x = startX + col * (nodeW + gapX)
        const y = childrenTopY + row * (nodeH + gapY)
        const online = !!node.online
        childPositions.push({ x, y, online })
        const isSelf = node.role === 'self'
        const latency = this.formatLatency(this.displayLatency(node))
        nodes.push({
          name: `child-${index}`,
          x,
          y,
          symbol: 'roundRect',
          symbolSize: [nodeW, nodeH],
          raw: node,
          online,
          titleText: node.hostname || node.ipv4 || '未知节点',
          subText: node.ipv4 || node.ip || '—',
          metaText: `${this.roleLabel(node.role)} · ${online ? '在线' : '离线'}${latency !== '—' ? ' · ' + latency : ''}`,
          itemStyle: {
            color: online ? bgCard : bgOffline,
            borderColor: online ? (isSelf ? successBorder : primaryBorder) : borderLighter,
            borderWidth: 1.5,
            borderType: online ? 'solid' : 'dashed'
          }
        })
      })
      // 在线链路用外层 SVG 绘制动态虚线: 从中继卡片底部到节点卡片顶部的平滑曲线
      const linkPaths = []
      if (relay) {
        const x1 = width / 2
        const y1 = relayY + nodeH / 2
        childPositions.forEach((pos, index) => {
          if (!this.relayOnline || !pos.online)
            return
          const x2 = pos.x
          const y2 = pos.y - nodeH / 2
          if (y2 <= y1)
            return
          const bend = (y2 - y1) * 0.45
          linkPaths.push({
            key: `link-${index}`,
            d: `M ${x1.toFixed(1)} ${y1.toFixed(1)} C ${x1.toFixed(1)} ${(y1 + bend).toFixed(1)}, ${x2.toFixed(1)} ${(y2 - bend).toFixed(1)}, ${x2.toFixed(1)} ${y2.toFixed(1)}`
          })
        })
      }
      this.topologyLinks = linkPaths

      const links = []
      if (relay) {
        children.forEach((node, index) => {
          const online = this.relayOnline && !!node.online
          links.push({
            source: 'relay',
            target: `child-${index}`,
            raw: {
              sourceName: this.relayNodeTitle,
              targetName: node.hostname || node.ipv4 || '未知节点',
              online
            },
            lineStyle: {
              color: online ? primaryBorder : borderLighter,
              width: 1.5,
              type: online ? 'solid' : 'dashed',
              curveness: 0.12,
              // 在线链路改由外层 SVG 绘制动态虚线, 画布中保留透明链路以维持链路 tooltip
              opacity: online ? 0 : 1
            },
            label: online
              ? { show: false }
              : {
                show: true,
                position: 'insideMiddle',
                formatter: '✕',
                color: dangerColor,
                fontSize: 14,
                fontWeight: 'bold',
                lineHeight: 14,
                padding: [4, 4],
                borderRadius: 12,
                backgroundColor: bgCard
              }
          })
        })
      }
      const labelWidth = Math.max(120, nodeW - 18)
      this._topologyChart.setOption({
        animationDuration: 300,
        tooltip: {
          trigger: 'item',
          confine: true,
          backgroundColor: tooltipBg,
          borderColor: borderLight,
          textStyle: { color: text1, fontSize: 12 },
          formatter: (params) => {
            if (params.dataType === 'edge') {
              const raw = (params.data && params.data.raw) || {}
              return `${escapeHtml(raw.sourceName)} → ${escapeHtml(raw.targetName)}<br/>${raw.online ? '链路在线' : '链路离线'}`
            }
            const node = (params.data && params.data.raw) || {}
            const lines = [`<b>${escapeHtml(params.data && params.data.titleText)}</b>`]
            if (node.role === 'relay') {
              if (node.ipv4 || node.ip) lines.push(`地址: ${escapeHtml(node.ipv4 || node.ip)}`)
              if (node.virtual_ip) lines.push(`组网 IP: ${escapeHtml(node.virtual_ip)}`)
              lines.push('角色: 中继节点')
              lines.push(`状态: ${params.data && params.data.raw && this.relayOnline ? '在线' : '离线'}`)
            } else {
              if (node.ipv4 || node.ip) lines.push(`IPv4: ${escapeHtml(node.ipv4 || node.ip)}`)
              lines.push(`角色: ${escapeHtml(this.roleLabel(node.role))}`)
              lines.push(`状态: ${node.online ? '在线' : '离线'}`)
              lines.push(`序列号: ${escapeHtml(node.serial || '—')}`)
              lines.push(`子网代理: ${escapeHtml(node.proxy_cidrs || '—')}`)
              lines.push(`链路时延: ${escapeHtml(this.formatLatency(this.displayLatency(node)))}`)
            }
            return lines.join('<br/>')
          }
        },
        series: [{
          type: 'graph',
          layout: 'none',
          left: 0,
          right: 0,
          top: 0,
          bottom: 0,
          roam: false,
          symbol: 'roundRect',
          edgeSymbol: ['none', 'none'],
          label: {
            show: true,
            position: 'inside',
            formatter: (params) => {
              const d = params.data || {}
              const titleStyle = d.online ? 'title' : 'offTitle'
              const metaStyle = d.online ? 'meta' : 'offMeta'
              const lines = [`{${titleStyle}|${clean(d.titleText)}}`]
              if (d.subText) lines.push(`{sub|${clean(d.subText)}}`)
              if (d.metaText) lines.push(`{${metaStyle}|${clean(d.metaText)}}`)
              return lines.join('\n')
            },
            rich: {
              title: { color: text1, fontSize: 13, fontWeight: 600, lineHeight: 19, width: labelWidth, align: 'center', overflow: 'truncate' },
              offTitle: { color: text3, fontSize: 13, fontWeight: 600, lineHeight: 19, width: labelWidth, align: 'center', overflow: 'truncate' },
              sub: { color: text3, fontSize: 11, lineHeight: 16, width: labelWidth, align: 'center', overflow: 'truncate' },
              meta: { color: text2, fontSize: 11, lineHeight: 16, width: labelWidth, align: 'center', overflow: 'truncate' },
              offMeta: { color: text3, fontSize: 11, lineHeight: 16, width: labelWidth, align: 'center', overflow: 'truncate' }
            }
          },
          lineStyle: { color: primaryBorder, width: 1.5, opacity: 1 },
          emphasis: { focus: 'adjacency', lineStyle: { width: 2 } },
          data: nodes,
          links
        }]
      }, { notMerge: true })
    },
    roleLabel(role) {
      if (role === 'self') return '本机节点'
      if (role === 'relay') return '中继节点'
      return '节点'
    },
    nextHopLabel(node) {
      if (!node) return '—'
      if (node.direct || node.next_hop_ipv4 === 'DIRECT') return '直连'
      const host = node.next_hop_hostname && node.next_hop_hostname !== '-' && node.next_hop_hostname !== 'DIRECT'
        ? node.next_hop_hostname
        : ''
      const ip = node.next_hop_ipv4 && node.next_hop_ipv4 !== '-' ? node.next_hop_ipv4 : ''
      if (host && ip) return `${host} (${ip})`
      return host || ip || '—'
    },
    // 本机节点的链路时延取本机到中继节点的时延(relay.latency_ms), 其他节点保持自身时延
    displayLatency(node) {
      if (!node) return null
      if (node.role === 'self') {
        const relay = this.relayNode
        if (relay && relay.latency_ms !== null && relay.latency_ms !== undefined && relay.latency_ms !== '') {
          return relay.latency_ms
        }
      }
      return node.latency_ms
    },
    formatLatency(ms) {
      if (ms === null || ms === undefined || ms === '') return '—'
      const n = Number(ms)
      if (!Number.isFinite(n) || n <= 0) return '—'
      return `${n.toFixed(2)} ms`
    },
    formatTraffic(bytes) {
      if (bytes === null || bytes === undefined || bytes === '') return '—'
      const n = Number(bytes)
      if (!Number.isFinite(n) || n < 0) return '—'
      if (n === 0) return '0 B'
      const units = ['B', 'KB', 'MB', 'GB', 'TB']
      let value = n
      let index = 0
      while (value >= 1024 && index < units.length - 1) {
        value /= 1024
        index++
      }
      return `${value >= 100 ? Math.round(value) : value.toFixed(1)} ${units[index]}`
    },
    formatTime(ts) {
      const n = Number(ts)
      if (!Number.isFinite(n) || n <= 0) return '—'
      const d = new Date(n > 1e12 ? n : n * 1000)
      const pad = v => String(v).padStart(2, '0')
      return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`
    }
  }
}
</script>

<style scoped>
.relay-updated {
  font-size: var(--oui-font-caption);
}

.relay-tabs :deep(.el-tabs__header) {
  margin-bottom: var(--oui-space-4);
}

.relay-tab-body {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-4);
}

.scroll-wrap {
  min-width: 0;
  overflow: hidden;
}

.scroll-inner {
  display: block;
  overflow: hidden;
  text-overflow: ellipsis;
  white-space: nowrap;
}

/* ---- 概览摘要卡片 ---- */
.summary-row {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: var(--oui-space-3);
}

.summary-card {
  display: flex;
  flex-direction: column;
  gap: 4px;
  min-width: 0;
  padding: 14px 16px;
}

.summary-label {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

.summary-value {
  min-width: 0;
  overflow: hidden;
  color: var(--oui-text-1);
  font-size: 20px;
  font-weight: 700;
  line-height: 1.25;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.summary-value.is-success {
  color: var(--el-color-success);
}

.summary-value.is-warning {
  color: var(--el-color-warning);
}

.summary-value.is-danger {
  color: var(--el-color-danger);
}

.summary-value.is-muted {
  color: var(--oui-text-3);
}

.summary-meta {
  min-width: 0;
  overflow: hidden;
  color: var(--oui-text-3);
  font-size: 11px;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.summary-traffic {
  display: flex;
  flex-direction: column;
  gap: 6px;
  margin-top: 2px;
}

.traffic-line {
  display: grid;
  grid-template-columns: 26px 68px minmax(0, 1fr);
  align-items: baseline;
  column-gap: 6px;
  min-width: 0;
  white-space: nowrap;
}

.traffic-direction {
  color: var(--oui-text-2);
  font-size: 12px;
}

.traffic-value {
  color: var(--oui-text-1);
  font-size: 14px;
  font-variant-numeric: tabular-nums;
  font-weight: 700;
  text-align: right;
}

.traffic-value.up {
  color: var(--el-color-success);
}

.traffic-value.down {
  color: var(--el-color-primary);
}

.traffic-flow {
  overflow: hidden;
  color: var(--oui-text-3);
  font-size: 11px;
  text-overflow: ellipsis;
}

/* ---- 首次加载 ---- */
.relay-loading {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: 14px;
  min-height: 320px;
}

.relay-spinner {
  width: 34px;
  height: 34px;
  border: 3px solid var(--el-color-primary-light-8);
  border-top-color: var(--el-color-primary);
  border-radius: 50%;
  animation: relay-spin 0.8s linear infinite;
}

.relay-loading-text {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

@keyframes relay-spin {
  to {
    transform: rotate(360deg);
  }
}

/* ---- 组网结构图 ---- */
.topology-section {
  overflow: hidden;
}

.topology-legend {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 14px;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

.legend-item {
  display: inline-flex;
  align-items: center;
  gap: 6px;
}

.legend-dot {
  display: inline-block;
  width: 7px;
  height: 7px;
  border-radius: 50%;
}

.legend-dot.online {
  background: var(--el-color-success);
}

.legend-dot.offline {
  background: var(--el-color-info-light-5);
}

.legend-dot.self {
  background: var(--el-color-primary);
}

.topology-body {
  padding: 0;
}

.topology-chart-wrap {
  position: relative;
  width: 100%;
}

.topology-echart {
  position: relative;
  z-index: 1;
  width: 100%;
  min-height: 300px;
}

/* 在线链路: 位于画布下方的 SVG 叠加层, 由透明的画布露出动态虚线, 节点卡片仍可遮挡链路 */
.topology-link-layer {
  position: absolute;
  inset: 0;
  z-index: 0;
  width: 100%;
  height: 100%;
  overflow: visible;
  pointer-events: none;
}

.topology-link-layer .link-dash {
  fill: none;
  stroke: var(--el-color-primary-light-3);
  stroke-width: 1.5;
  stroke-linecap: round;
  stroke-dasharray: 6 5;
  animation: topology-link-flow 0.9s linear infinite;
}

@keyframes topology-link-flow {
  from {
    stroke-dashoffset: 0;
  }

  to {
    stroke-dashoffset: -11;
  }
}

@media (prefers-reduced-motion: reduce) {
  .topology-link-layer .link-dash {
    animation: none;
  }
}

.topology-stage {
  position: relative;
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 60px;
  min-height: 330px;
  padding: 28px 18px 30px;
  box-sizing: border-box;
}

.topology-lines {
  position: absolute;
  inset: 0;
  z-index: 0;
  width: 100%;
  height: 100%;
  overflow: visible;
  pointer-events: none;
}

.link-line {
  fill: none;
  stroke: var(--oui-border-color);
  stroke-width: 1.5;
  stroke-linecap: round;
  opacity: 0.9;
}

.link-line:not(.offline) {
  stroke: var(--el-color-primary-light-5);
}

.link-line.offline {
  stroke: var(--el-border-color);
  stroke-dasharray: 3 5;
  opacity: 0.8;
}

.link-x line {
  stroke: var(--el-color-danger);
  stroke-width: 2;
  stroke-linecap: round;
}

.topology-card {
  position: relative;
  z-index: 1;
  box-sizing: border-box;
  width: 250px;
  padding: 14px 16px;
  border: 1px solid var(--oui-border-color);
  border-radius: var(--oui-radius-card);
  background: var(--oui-card-bg);
}

.relay-node {
  width: 270px;
  border-color: var(--el-color-primary-light-5);
}

.child-node.is-self {
  border-color: var(--el-color-success-light-5);
}

.topology-card.offline {
  border-color: var(--el-border-color-lighter);
  border-style: dashed;
  background: var(--el-fill-color-light);
  box-shadow: none;
  opacity: 0.78;
}

.topology-card.offline .node-avatar,
.topology-card.offline .node-avatar.relay-avatar,
.topology-card.offline .node-avatar.self {
  background: var(--el-fill-color-dark);
  color: var(--el-color-info);
}

.topology-card.offline .node-name,
.topology-card.offline .topology-field b {
  color: var(--el-color-info);
}

.topology-card.offline .topology-fields {
  border-top-color: var(--el-border-color-lighter);
}

.topology-card-head {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: 10px;
}

.node-identity {
  display: flex;
  align-items: center;
  gap: 10px;
  min-width: 0;
}

.node-avatar {
  display: flex;
  flex: none;
  align-items: center;
  justify-content: center;
  width: 34px;
  height: 34px;
  border-radius: var(--oui-radius);
  background: var(--el-fill-color-light);
  color: var(--el-color-primary);
  font-size: 12px;
  font-weight: 600;
  line-height: 1;
  white-space: nowrap;
}

.node-avatar.relay-avatar {
  background: var(--el-color-primary);
  color: #fff;
}

.node-avatar.self {
  background: var(--el-color-success-light-9);
  color: var(--el-color-success);
}

.node-titles {
  min-width: 0;
}

.node-name {
  max-width: 150px;
  overflow: hidden;
  color: var(--oui-text-1);
  font-size: 13px;
  font-weight: 600;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.node-sub {
  overflow: hidden;
  color: var(--oui-text-3);
  font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
  font-size: 11px;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.status-pill {
  display: inline-flex;
  flex: none;
  align-items: center;
  gap: 5px;
  padding: 2px 8px;
  border: 1px solid transparent;
  border-radius: 999px;
  font-size: 11px;
  font-weight: 500;
  white-space: nowrap;
}

.status-pill.online {
  border-color: var(--el-color-success-light-7);
  background: var(--el-color-success-light-9);
  color: var(--el-color-success);
}

.status-pill.offline {
  border-color: var(--el-border-color-lighter);
  background: var(--el-fill-color-light);
  color: var(--el-color-info);
}

.status-dot {
  display: inline-block;
  width: 6px;
  height: 6px;
  border-radius: 50%;
  background: currentColor;
}

.topology-fields {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 8px 12px;
  margin-top: 12px;
  padding-top: 10px;
  border-top: 1px solid var(--el-border-color-extra-light);
}

.topology-field {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}

.topology-field span {
  color: var(--oui-text-3);
  font-size: 11px;
}

.topology-field b {
  overflow: hidden;
  color: var(--oui-text-1);
  font-size: 12px;
  font-weight: 600;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.topology-field b.mono {
  font-family: ui-monospace, SFMono-Regular, Menlo, Consolas, monospace;
  font-size: 11px;
  font-weight: 500;
}

.topology-children {
  position: relative;
  z-index: 1;
  display: flex;
  flex-wrap: wrap;
  justify-content: center;
  gap: 24px 20px;
  width: 100%;
}

.topology-empty {
  display: flex;
  flex-direction: column;
  gap: 6px;
  padding: 48px 16px;
  text-align: center;
}

.topology-empty-title {
  color: var(--oui-text-1);
  font-size: 14px;
  font-weight: 600;
}

/* ---- 设置 ---- */
.relay-settings-note {
  padding: 10px 14px;
  border: 1px solid var(--el-color-primary-light-7);
  border-radius: var(--oui-radius);
  background: var(--el-color-primary-light-9);
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
  line-height: 1.6;
}

.settings-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--oui-space-4);
  align-items: start;
}

.relay-form :deep(.el-form-item) {
  margin-bottom: var(--oui-space-3);
}

.switch-field {
  display: flex;
  align-items: center;
  gap: 8px;
  min-height: 32px;
}

.switch-text {
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
}

.form-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: 0 var(--oui-space-4);
}

/* ---- 响应式 ---- */
@media (max-width: 1100px) {
  .summary-row {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

@media (max-width: 960px) {
  .settings-grid {
    grid-template-columns: 1fr;
  }
}

@media (max-width: 768px) {
  .summary-row {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }

  .form-grid {
    grid-template-columns: 1fr;
  }

  .topology-stage {
    gap: 40px;
    padding: 20px 12px 24px;
  }

  .relay-node,
  .topology-card {
    width: 100%;
    max-width: 320px;
  }
}
</style>

<i18n src="./locale.json"/>
