<template>
  <div class="oui-page home-page">
    <div class="oui-page-header">
      <div class="oui-page-heading">
        <h1 class="oui-page-title">系统概览</h1>
      </div>
    </div>

    <div class="home-top-grid">
      <section class="oui-section home-workmode">
        <div class="oui-section-header">
          <span class="oui-section-title">工作模式</span>
        </div>
        <div class="oui-section-body home-workmode-body">
          <div class="oui-metric">
            <div class="home-workmode-value">{{ featuredWorkModeCard.value }}</div>
            <div class="oui-metric-meta">{{ featuredWorkModeCard.subtitle }}</div>
          </div>
          <div class="home-workmode-foot">
            <span class="oui-muted">链路配置</span>
            <span class="home-workmode-foot-value">{{ featuredWorkModeCard.detail }}</span>
          </div>
        </div>
      </section>

      <div class="home-services-grid">
        <section v-for="card in primaryStatusCards" :key="card.key" class="oui-section home-service-card">
          <fieldset class="home-service-box">
            <legend class="home-service-card-title">{{ card.title }}</legend>
            <div class="home-service-card-body">
              <div class="home-service-card-status">
                <span class="oui-status" :class="serviceStatusClass(card)">{{ card.value }}</span>
              </div>
              <div class="home-service-card-desc">{{ card.subtitle }}</div>
            </div>
          </fieldset>
        </section>
      </div>
    </div>

    <div class="home-bottom-grid">
      <section class="oui-section home-resource">
        <div class="oui-section-header">
          <span class="oui-section-title">系统资源</span>
        </div>
        <div class="oui-section-body">
          <div class="home-resource-usage-list">
            <div v-for="item in resourceUsageItems" :key="item.title" class="home-resource-usage-item">
              <div class="home-resource-usage-label">{{ item.title }}</div>
              <div class="home-resource-usage-value">{{ item.value }}</div>
              <div class="home-resource-usage-sparkline">
                <svg viewBox="0 0 96 30" preserveAspectRatio="none" aria-hidden="true">
                  <rect x="0" y="0" width="96" height="30" rx="4" class="home-resource-sparkline-bg"/>
                  <line x1="0" y1="26" x2="96" y2="26" class="home-resource-axis-line"/>
                  <polyline
                    :points="getUsageSparklinePoints(item.title)"
                    fill="none"
                    class="home-resource-curve-line"
                    vector-effect="non-scaling-stroke"
                    stroke-linecap="round"
                    stroke-linejoin="round"
                  />
                </svg>
              </div>
            </div>
          </div>

          <div class="home-resource-info-list">
            <div v-for="item in resourceInfoItems" :key="item.title" class="home-resource-info-item">
              <span class="home-resource-info-title">{{ item.title }}</span>
              <span class="home-resource-info-value">{{ item.value }}</span>
            </div>
          </div>
        </div>
      </section>

      <section class="oui-section home-interface-panel">
        <div class="oui-section-header">
          <span class="oui-section-title">网络接口状态</span>
          <span class="oui-muted">{{ interfaceSummaryText || '0 个接口' }}</span>
        </div>
        <div class="oui-section-body">
          <div v-if="interfaceLoading" class="home-interface-loading">
            <div
              v-for="n in 3"
              :key="'skel-' + n"
              class="home-interface-skeleton"
            >
              <div class="home-interface-skeleton-row">
                <div class="home-interface-skeleton-summary">
                  <div class="home-interface-skeleton-name skeleton-bar" />
                  <div class="home-interface-skeleton-ifname skeleton-bar skeleton-bar-short" />
                </div>
                <div class="home-interface-skeleton-fields">
                  <div class="home-interface-skeleton-field skeleton-bar" />
                  <div class="home-interface-skeleton-field skeleton-bar" />
                  <div class="home-interface-skeleton-field skeleton-bar skeleton-bar-narrow" />
                </div>
                <div class="home-interface-skeleton-tag skeleton-bar skeleton-bar-tag" />
              </div>
            </div>
          </div>

          <div v-else-if="interfaceStates.length" class="home-interface-list">
            <div class="home-interface-head-row">
              <div class="home-interface-summary home-interface-summary-head">接口</div>
              <div class="home-interface-inline-fields home-interface-inline-fields-head">
                <div
                  v-for="field in interfaceFieldMeta"
                  :key="`head-${field.key}`"
                  class="home-interface-inline-field home-interface-inline-field-head"
                >
                  {{ field.label }}
                </div>
              </div>
              <div class="home-interface-status-head">状态</div>
            </div>
            <div
              v-for="card in interfaceStates"
              :key="card.key"
              class="home-interface-card"
            >
              <div class="home-interface-row">
                <div class="home-interface-summary">
                  <div class="home-interface-name">{{ card.name }}</div>
                  <div class="home-interface-ifname">{{ card.ifname }}</div>
                </div>
                <div class="home-interface-inline-fields">
                  <div
                    v-for="field in interfaceFieldMeta"
                    :key="`${card.key}-${field.key}`"
                    class="home-interface-inline-field"
                    :class="{ 'is-grouped': field.items }"
                  >
                    <template v-if="field.items">
                      <div
                        v-for="item in field.items"
                        :key="`${card.key}-${field.key}-${item.key}`"
                        class="home-interface-value-pair"
                      >
                        <span class="home-interface-subvalue-label">{{ item.label }}</span>
                        <span class="home-interface-value">{{ card[item.key] }}</span>
                      </div>
                    </template>
                    <span v-else class="home-interface-value">{{ card[field.key] }}</span>
                  </div>
                </div>
                <el-tag
                  class="home-interface-status-tag"
                  :type="card.statusTagType || (card.online ? 'success' : 'danger')"
                >
                  {{ card.statusText || (card.online ? '在线' : '离线') }}
                </el-tag>
              </div>
            </div>
          </div>
          <el-empty v-else description="暂无数据" />
        </div>
      </section>
    </div>

    <section class="oui-section home-announcements">
      <div class="oui-section-header">
        <span class="oui-section-title">服务器公告</span>
        <span class="oui-muted">{{ announcements.length }}</span>
      </div>
      <div class="oui-section-body">
        <ul v-if="announcements.length" class="home-announcement-list">
          <li
            v-for="item in announcements"
            :key="item.id || (item.created_at + '-' + item.content)"
            class="home-announcement-item"
          >
            <span class="home-announcement-time">{{ formatAnnouncementTime(item.created_at) }}</span>
            <span class="home-announcement-content">{{ item.content }}</span>
          </li>
        </ul>
        <div v-else class="home-announcement-empty">暂无公告</div>
      </div>
    </section>
  </div>
</template>

<script>
const WORK_MODE_META = {
  single: {
    label: '单卡模式',
    description: '组网的流量经过服务器中转, 其它流量固定走单条链路(不经过服务器)'
  },
  aggregate: {
    label: '聚合模式',
    description: '聚合多链路带宽'
  },
  balance: {
    label: '负载均衡',
    description: '并发的连接按链路权重分流'
  }
}

const DEFAULT_WORK_MODE_META = {
  label: '未知模式',
  description: '等待模式数据'
}

// 卡片显示顺序与在此数据中的顺序相同
const SERVICE_CARD_META = [
  { key: 'admin-backend', title: '管理平台' },
  { key: 'network-status', title: '组网状态' },
  { key: 'dhcp-status', title: 'DHCP服务' },
  { key: 'dns-status', title: 'DNS服务' }
]

// 管理平台连接状态码(mqtt get_status) -> 文案
const SERVER_STATUS_META = {
  not_running: { label: '服务未运行' },
  no_network: { label: '无网络' },
  connecting: { label: '连接中' },
  connected: { label: '已连接' },
  auth_failed: { label: '认证失败' },
  cert_error: { label: '证书错误' },
  unreachable: { label: '服务器不可达' },
  failed: { label: '连接失败' }
}

const INTERFACE_FIELD_META = [
  { key: 'ipv4', label: 'IPv4' },
  { key: 'gateway', label: '网关' },
  {
    key: 'traffic-total',
    label: '流量统计',
    items: [
      { key: 'rxTotal', label: '↓' },
      { key: 'txTotal', label: '↑' }
    ]
  },
  {
    key: 'traffic-rate',
    label: '实时带宽',
    items: [
      { key: 'rxRate', label: '↓' },
      { key: 'txRate', label: '↑' }
    ]
  }
]

export default {
  data() {
    return {
      cpuTimes: [],
      sysinfo: null,
      boardinfo: null,
      interfaceStates: [],
      interfaceLoading: true,
      interfaceFetching: false,
      interfaceSnapshots: {},
      serial: null,
      version: null,
      workMode: '',
      // 工作模式设置
      workModeSettings: null,
      // DHCP地址池设置
      dhcpSettings: null,
      // DHCP租约状态
      dhcpLeases: [],
      // dns解析状态
      dnsStatusData: null,
      // openvpn组网状态
      openvpnStatus: null,
      // cpu温度
      cpuTemperature: null,
      // 当前时间
      currentTimeText: '',
      // 定时器
      clockTimer: null,
      // 是否定制刷新
      stopped: false,
      // 资源使用历史数据（用于sparkline曲线）
      usageHistory: { 'CPU温度': [], 'CPU使用率': [], '内存使用率': [] },
      // 管理平台地址与端口, 来自 mqtt-client 配置
      serverIp: '',
      serverPort: null,
      // 管理平台连接状态, 来自 mqtt get_status
      mqttStatus: null,
      // 服务器通过 MQTT 同步的公告(来自 /etc/oui-announcements.json)
      announcements: []
    }
  },
  computed: {
    // CPU使用率
    cpuUsage() {
      if (this.cpuTimes.length < 2)
        return { cpu: 0 }

      const values = {}
      Object.keys(this.cpuTimes[0]).forEach(name => {
        values[name] = this.calcCpuUsage(this.cpuTimes[0][name], this.cpuTimes[1][name])
      })
      return values
    },
    // 内存使用率
    memUsage() {
      if (!this.sysinfo)
        return 0
      const memory = this.sysinfo.memory
      return parseFloat(((memory.total - memory.free) * 100 / memory.total).toFixed(2))
    },
    // 工作模式
    workModeMeta() {
      return WORK_MODE_META[this.workMode] || DEFAULT_WORK_MODE_META
    },
    // DHCP租约状态
    dhcpLeaseCount() {
      return Array.isArray(this.dhcpLeases) ? this.dhcpLeases.length : 0
    },
    // DHCP范围
    dhcpRangeText() {
      if (!this.dhcpSettings)
        return '未获取地址池'
      const start = this.formatIpv4Sections(this.dhcpSettings.dhcpStart)
      const end = this.formatIpv4Sections(this.dhcpSettings.dhcpEnd)
      if (start === '-' || end === '-')
        return '未配置地址池'
      return `${start} - ${end}`
    },
    // DHCP状态
    dhcpStatus() {
      if (!this.dhcpSettings)
        return {
          label: '待检测',
          subtitle: '正在获取 DHCP 配置'
        }
      return {
        label: '运行中',
        subtitle: `租约数 ${this.dhcpLeaseCount} / 地址池 ${this.dhcpRangeText}`
      }
    },
    // 组网状态
    networkingStatus() {
      const status = this.openvpnStatus
      if (!status) {
        return {
          label: '待检测',
          subtitle: '正在获取 OpenVPN 组网状态'
        }
      }

      const rx_bytes = Number.isFinite(Number(status.rx_bytes)) ? Number(status.rx_bytes) : 0
      const tx_bytes = Number.isFinite(Number(status.tx_bytes)) ? Number(status.tx_bytes) : 0
      const totalBytes = rx_bytes + tx_bytes
      const updated = status.updated ? `更新时间 ${status.updated}` : '未获取到更新时间'

      if (status.connected) {
        return {
          label: '组网已连接',
          subtitle: `上行: ${this.formatBytes(tx_bytes)} | 下行: ${this.formatBytes(rx_bytes)} | 总计: ${this.formatBytes(totalBytes)}`
        }
      }
      // 运行中, 但是未连接成功
      if (status.running) {
        return {
          label: '运行中,未连接',
          subtitle: '组网进程运行中, 但是尚未建立连接'
        }
      }

      return {
        label: '组网未启动',
        subtitle: status.updated ? `${status.msg || '组网进程未运行'} / ${updated}` : (status.msg || '组网进程未运行')
      }
    },
    // CPU温度
    cpuTemperatureText() {
      return this.cpuTemperature === null ? '-' : `${this.cpuTemperature}°C`
    },
    cpuTemperaturePercent() {
      if (this.cpuTemperature === null)
        return 0
      return Math.max(0, Math.min(100, this.cpuTemperature))
    },
    // 系统资源状态
    resourceUsageItems() {
      return [
        {
          title: 'CPU温度',
          value: this.cpuTemperatureText,
          percentage: this.cpuTemperaturePercent
        },
        {
          title: 'CPU使用率',
          value: `${this.cpuUsage.cpu || 0}%`,
          percentage: this.cpuUsage.cpu || 0
        },
        {
          title: '内存使用率',
          value: `${this.memUsage}%`,
          percentage: this.memUsage
        }
      ]
    },
    // 系统信息
    resourceInfoItems() {
      return [
        {
          title: '设备型号',
          value: this.boardinfo?.model || '-'
        },
        {
          title: '序列号',
          value: this.serial
        },
        {
          title: '固件版本',
          value: this.version || '-'
        },
        {
          title: '已启动',
          value: this.sysinfo ? this.secondsToHuman(this.sysinfo.uptime) : '-'
        },
        {
          title: '系统时间',
          value: this.currentTimeText || '-'
        }
      ]
    },
    interfaceFieldMeta() {
      return INTERFACE_FIELD_META
    },
    interfaceSummaryText() {
      const simCount = this.interfaceStates.filter(card => card.kind === 'sim').length
      const wanCount = this.interfaceStates.filter(card => card.kind === 'wan').length
      const parts = []

      if (simCount)
        parts.push(`${simCount}xSIM`)
      if (wanCount)
        parts.push(`${wanCount}xWAN`)

      return parts.join('+')
    },
    // 工作模式卡片
    featuredWorkModeCard() {
      return {
        key: 'work-mode',
        title: '工作模式',
        value: this.workModeMeta.label,
        subtitle: this.workModeMeta.description,
        detail: this.workModeSettings?.detail || '等待工作模式配置'
      }
    },
    sharedServiceStatus() {
      return {
        value: this.dhcpStatus.label,
        subtitle: this.dhcpStatus.subtitle
      }
    },
    // DNS 服务器状态
    dnsServiceStatus() {
      const status = this.dnsStatusData
      // 获取DNS状态失败
      if (!status) {
        return {
          value: '检测中',
          subtitle: '正在获取 DNS 解析状态'
        }
      }
      // 进程未启动, 服务未运行
      if (!status.running) {
        return {
          value: '未启动',
          subtitle: status.msg || 'DNS 服务未运行'
        }
      }
      // 解析正常
      if (status.resolved) {
        return {
          value: '解析正常',
          subtitle: `正常: ${status.query} -> ${status.answer}`
        }
      }
      // 其它异常
      return {
        value: '解析异常',
        subtitle: status.msg || `${status.resolver || 'DNS'} 解析失败`
      }
    },
    // 管理平台状态: 与控制后台一致, 取 mqtt-client 的连接状态
    serverStatus() {
      const addr = this.serverIp && this.serverPort ? `${this.serverIp}:${this.serverPort}` : (this.serverIp || '-')
      if (!this.mqttStatus) {
        return {
          value: '检测中',
          subtitle: `地址: ${addr}`
        }
      }
      const meta = SERVER_STATUS_META[this.mqttStatus.status] || SERVER_STATUS_META.failed
      return {
        value: meta.label,
        subtitle: `地址: ${addr} · 上报状态: ${this.mqttStatus.reporting ? '上报中' : '未上报'}`
      }
    },
    serviceCards() {
      const statusMap = {
        'network-status': this.networkingStatus,
        'admin-backend': this.serverStatus,
        'dhcp-status': this.sharedServiceStatus,
        'dns-status': this.dnsServiceStatus
      }

      return SERVICE_CARD_META.map(({ key, title }) => this.createStatusCard(key, title, statusMap[key]))
    },
    primaryStatusCards() {
      return this.serviceCards
    }
  },
  methods: {
    secondsToHuman(second) {
      if (isNaN(second))
        return ''
      const days = Math.floor(second / 86400)
      const hours = Math.floor((second % 86400) / 3600)
      const minutes = Math.floor(((second % 86400) % 3600) / 60)
      const seconds = Math.floor(((second % 86400) % 3600) % 60)
      return `${days}天 ${hours}小时 ${minutes}分钟 ${seconds}秒`
    },
    calcCpuUsage(times0, times1) {
      const times0CPU = times0[0] + times0[1] + times0[2]
      const times1CPU = times1[0] + times1[1] + times1[2]
      const val = (times1CPU - times0CPU) * 100.0 / ((times1CPU + times1[3]) - (times0CPU + times0[3]))
      return parseFloat(val.toFixed(2))
    },
    createStatusCard(key, title, status) {
      return {
        key,
        title,
        value: status.value || status.label || '-',
        subtitle: status.subtitle || '',
        percentage: null
      }
    },
    serviceStatusClass(card) {
      const value = String(card.value || '')

      if (/异常|失败|未启动|未运行|不可达|离线|错误|认证|证书/.test(value))
        return 'is-danger'
      if (/检测中|等待|连接中|无网络|未连接/.test(value))
        return 'is-warning'
      if (/已连接|正常|运行|在线/.test(value))
        return 'is-success'

      return ''
    },
    parseRpcResult(result) {
      if (typeof result === 'string') {
        try {
          return JSON.parse(result)
        } catch {
          return null
        }
      }
      return result
    },
    maskToPrefix(mask) {
      if (!mask || mask === '-' || mask === '-')
        return ''
      const parts = String(mask).split('.').map(value => Number.parseInt(value, 10))
      if (parts.length !== 4 || parts.some(value => Number.isNaN(value)))
        return mask
      const bitCount = parts
        .map(value => value.toString(2).padStart(8, '0'))
        .join('')
        .replace(/0/g, '').length
      return bitCount ? String(bitCount) : mask
    },
    formatAddressWithMask(ip, mask) {
      if (!ip || ip === '-' || ip === '-')
        return '-'
      const prefix = this.maskToPrefix(mask)
      return prefix ? `${ip}/${prefix}` : ip
    },
    getRsrpFromStatus(simStatus) {
      if (!simStatus || !simStatus.hcsq)
        return '-'
      let h = simStatus.hcsq
      if (typeof h === 'string') {
        try {
          h = JSON.parse(h)
        } catch {
          return '-'
        }
      }
      const sysmode = String(h.sysmode || '').toUpperCase()
      if (sysmode.indexOf('NR') !== -1 || sysmode.indexOf('LTE') !== -1) {
        if (h.rsrp_dbm)
          return String(h.rsrp_dbm)
      }
      // fallback to monsc cell rsrp
      if (simStatus.monsc && simStatus.monsc.cell && simStatus.monsc.cell.rsrp) {
        const m = String(simStatus.monsc.cell.rsrp).match(/-?\d+/)
        return m ? m[0] : '-'
      }
      return '-'
    },
    getRsrpLevel(rsrp) {
      if (rsrp === '-' || rsrp === '')
        return 0
      const n = parseFloat(rsrp)
      if (!Number.isFinite(n) || n >= 0)
        return 0
      if (n >= -80) return 4
      if (n >= -90) return 3
      if (n >= -100) return 2
      return 1
    },
    parseByteValue(value) {
      const parsed = Number.parseInt(value, 10)
      return Number.isFinite(parsed) && parsed >= 0 ? parsed : null
    },
    // 流量单位转换
    formatBytes(bytes) {
      if (!Number.isFinite(bytes) || bytes < 0)
        return '-'
      const units = ['B', 'KB', 'MB', 'GB', 'TB']
      let value = bytes
      let unitIndex = 0
      while (value >= 1024 && unitIndex < units.length - 1) {
        value /= 1024
        unitIndex += 1
      }
      const precision = value >= 100 || unitIndex === 0 ? 0 : value >= 10 ? 1 : 2
      return `${value.toFixed(precision)} ${units[unitIndex]}`
    },
    // 带宽单位转换
    formatRate(bytesPerSecond) {
      if (!Number.isFinite(bytesPerSecond) || bytesPerSecond < 0)
        return '-'
      const units = ['bps', 'Kbps', 'Mbps', 'Gbps', 'Tbps']
      let value = bytesPerSecond * 8
      let unitIndex = 0
      while (value >= 1000 && unitIndex < units.length - 1) {
        value /= 1000
        unitIndex += 1
      }
      const precision = value >= 100 ? 0 : value >= 10 ? 1 : 2
      return `${value.toFixed(precision)} ${units[unitIndex]}`
    },
    attachInterfaceStats(card, rxBytes, txBytes, now) {
      const rxValue = this.parseByteValue(rxBytes)
      const txValue = this.parseByteValue(txBytes)
      const previous = this.interfaceSnapshots[card.key]
      let rxRate = '-'
      let txRate = '-'

      if (previous && Number.isFinite(previous.timestamp) && now > previous.timestamp) {
        const seconds = (now - previous.timestamp) / 1000
        if (seconds > 0) {
          if (rxValue !== null && previous.rxBytes !== null && rxValue >= previous.rxBytes)
            rxRate = this.formatRate((rxValue - previous.rxBytes) / seconds)
          if (txValue !== null && previous.txBytes !== null && txValue >= previous.txBytes)
            txRate = this.formatRate((txValue - previous.txBytes) / seconds)
        }
      }

      this.interfaceSnapshots[card.key] = {
        rxBytes: rxValue,
        txBytes: txValue,
        timestamp: now
      }

      return {
        ...card,
        rxTotal: this.formatBytes(rxValue),
        txTotal: this.formatBytes(txValue),
        rxRate,
        txRate
      }
    },
    buildDefaultInterfaceCard(link, index) {
      const key = link?.name || link?.device || `link-${index}`
      return {
        key,
        name: link?.name || link?.device || `wan${index}`,
        ifname: '-',
        ipv4: '-',
        gateway: '-',
        rxTotal: '-',
        txTotal: '-',
        rxRate: '-',
        txRate: '-',
        online: false
      }
    },
    // 网口 网络接口状态 (数据来自 home.getInterfaceOverview 聚合结果)
    buildWanInterfaceCard(link, index) {
      const section = link?.name ? String(link.name) : ''
      const iface = link?.device ? String(link.device) : ''
      const baseCard = {
        ...this.buildDefaultInterfaceCard(link, index),
        kind: 'wan'
      }
      const status = link.status || {}
      if (!section || !iface || status.code !== 0)
        return baseCard

      const ip = status.ip && status.ip !== '-' ? status.ip : ''
      return {
        key: section,
        kind: 'wan',
        name: section,
        ifname: iface || '-',
        ipv4: this.formatAddressWithMask(status.ip, status.mask),
        gateway: status.gateway && status.gateway !== '-' ? status.gateway : '-',
        rxBytes: status.rxBytes,
        txBytes: status.txBytes,
        online: status.status === '正常' || Boolean(ip)
      }
    },
    // sim卡 网络接口状态 (数据来自 home.getInterfaceOverview 聚合结果)
    buildSimInterfaceCard(link, index) {
      const settings = link.settings || {}
      const status = link.status || {}
      const simStatus = link.simStatus || {}
      const productInfo = link.product || {}

      const iface = settings.interface || status.interface || link.device || link.name || ''
      const ifname = settings.ifname || status.interface || link.device || '-'
      const ip = status.ip || ''

      // 解析 hcsq（可能是 JSON 字符串，聚合结果一般已是对象）
      let hcsq = simStatus.hcsq || null
      if (typeof hcsq === 'string') {
        try {
          hcsq = JSON.parse(hcsq)
        } catch {
          hcsq = null
        }
      }

      // 构建状态文本（与 network-wan 的 getStatusText 逻辑一致）
      let statusText = '离线'
      let statusTagType = 'danger'
      if (settings.enable === '0' || settings.enable === 'false') {
        statusText = '已禁用'
        statusTagType = 'danger'
      } else if (link.moduleExist === false) {
        // 模组未被系统识别(未安装模组 / 未上电)
        statusText = '模组不存在'
        statusTagType = 'danger'
      } else {
        const iccid = productInfo.iccid || ''
        const simStatusText = String(simStatus.sim || '').toLowerCase()
        if (simStatusText.includes('not inserted') || simStatusText.includes('sim removed') || iccid === '' || iccid === '-') {
          statusText = '未识别SIM卡'
          statusTagType = 'danger'
        } else if (hcsq && hcsq.sysmode === 'NOSERVICE') {
          statusText = '无服务'
          statusTagType = 'warning'
        } else if (ip && ip !== '-') {
          // 计算信号强度描述
          const rsrp = this.getRsrpFromStatus(simStatus)
          const rsrpLevel = this.getRsrpLevel(rsrp)
          const labels = { 4: '信号极好', 3: '信号良好', 2: '信号一般', 1: '信号差' }
          const signalLabel = labels[rsrpLevel] || ''
          statusText = signalLabel ? '在线 ' + signalLabel : '在线'
          statusTagType = 'success'
        } else {
          // 无 IP 时检查 SIM 卡状态
          const simState = (simStatus.sim || '').toUpperCase()
          if (simState && !simState.includes('NOT'))
            statusText = '拨号中...'
        }
      }

      const key = link?.name || iface || `sim${index}`
      return {
        key,
        kind: 'sim',
        name: settings.alias || link?.name || iface || `sim${index}`,
        ifname,
        ipv4: this.formatAddressWithMask(ip, status.mask),
        gateway: status.gateway || '-',
        rxBytes: status.rxBytes,
        txBytes: status.txBytes,
        online: Boolean(ip && ip !== '-'),
        statusText,
        statusTagType
      }
    },
    // 获取网络接口状态
    fetchInterfaceStates() {
      // 上一次请求尚未返回时跳过本轮, 避免请求堆积
      if (this.interfaceFetching)
        return
      this.interfaceFetching = true
      this.$oui.call('home', 'getInterfaceOverview').then((result) => {
        const data = this.parseRpcResult(result)
        const links = Array.isArray(data?.links) ? data.links : []

        if (!links.length) {
          this.interfaceStates = []
          return
        }

        const cards = links
          .map((link, index) => {
            if (link?.kind === 'sim')
              return this.buildSimInterfaceCard(link, index)
            return this.buildWanInterfaceCard(link, index)
          })
          .filter(Boolean)

        const now = Date.now()
        this.interfaceStates = cards.map(card => this.attachInterfaceStats(card, card.rxBytes, card.txBytes, now))
      }).catch(() => {
        this.interfaceStates = []
      }).finally(() => {
        this.interfaceLoading = false
        this.interfaceFetching = false
      })
    },
    formatIpv4Sections(sections) {
      if (!sections)
        return '-'
      const values = ['section1', 'section2', 'section3', 'section4']
        .map(key => sections[key])
        .filter(value => value !== undefined && value !== null && value !== '')
      return values.length === 4 ? values.join('.') : '-'
    },
    getCpuTimes() {
      this.$oui.call('system', 'get_cpu_time').then(({ times }) => {
        this.cpuTimes.push(times)
        if (this.cpuTimes.length === 3)
          this.cpuTimes.shift()
      }).catch(() => {})
    },
    getSysinfo() {
      this.$oui.ubus('system', 'info').then(r => {
        this.sysinfo = r
      }).catch(() => {})
    },
    // 负载均衡模式配置
    workModeBalanceSettings() {
      return {
        detail: '不同链路按权重承载不同比例的连接数,同一连接的所有数据包始终走同一条链路'
      }
    },
    // 聚合模式配置
    workModeAggregateSettings(result) {

      const settings = result.settings
      const vps_ip = settings.vps_ip
      const vps_port = settings.vps_port

      return {
        detail: `聚合服务器: ${vps_ip}:${vps_port}`
      }
    },
    // 单卡模式配置
    workModeSingleSettings(result) {
      const settings = result.settings
      const channel = settings.channel
      const ifname = settings.ifname

      return {
        detail: `当前所有的流量都固定走 ${channel}(${ifname})`
      }
    },
    // 工作模式配置信息
    fetchWorkMode() {
      this.$oui.call('home', 'workModeSettings').then((result) => {
        const mode = result.mode
        this.workMode = mode
        switch (mode) {
        case 'single':
          this.workModeSettings = this.workModeSingleSettings(result)
          break
        case 'aggregate':
          this.workModeSettings = this.workModeAggregateSettings(result)
          break
        case 'balance':
          this.workModeSettings = this.workModeBalanceSettings()
          break
        default:
          this.workModeSettings = result.settings || null
          break
        }
      }).catch(() => {
        this.workMode = ''
        this.workModeSettings = null
      })
    },
    fetchDHCPSettings() {
      this.$oui.call('dhcp', 'getDHCPSettings').then((dhcpSettings) => {
        this.dhcpSettings = dhcpSettings
      }).catch(() => {
        this.dhcpSettings = null
      })
    },
    // 获取DNS解析状态
    fetchDNSStatus() {
      this.$oui.call('home', 'getDNSStatus').then((result) => {
        if (this.stopped)
          return
        this.dnsStatusData = result || null
      }).catch(() => {
        if (this.stopped)
          return
        this.dnsStatusData = null
      })
    },
    // 获取DHCP租约状态
    fetchDhcpLeases() {
      this.$oui.call('network', 'dhcp_leases').then(({ leases }) => {
        this.dhcpLeases = Array.isArray(leases) ? leases : []
      }).catch(() => {
        this.dhcpLeases = []
      })
    },
    // 获取CPU温度
    fetchCpuTemperature() {
      this.$oui.ubus('file', 'exec', {
        command: 'sh',
        params: ['-c', 'for f in /sys/class/thermal/thermal_zone*/temp; do [ -f "$f" ] && cat "$f" && break; done']
      }).then(r => {
        const raw = parseInt(String(r.stdout || '').trim(), 10)
        if (Number.isNaN(raw)) {
          this.cpuTemperature = null
          return
        }
        this.cpuTemperature = raw > 1000 ? Math.round(raw / 1000) : raw
      }).catch(() => {
        this.cpuTemperature = null
      })
    },
    updateCurrentTime() {
      const now = new Date()
      const pad = value => String(value).padStart(2, '0')
      this.currentTimeText = `${now.getFullYear()}-${pad(now.getMonth() + 1)}-${pad(now.getDate())} ${pad(now.getHours())}:${pad(now.getMinutes())}:${pad(now.getSeconds())}`
    },
    // 获取管理平台地址与端口(mqtt-client 配置)
    fetchMqttConfig() {
      this.$oui.call('mqtt', 'get_config').then(cfg => {
        if (this.stopped || !cfg)
          return
        this.serverIp = cfg.server_ip || ''
        this.serverPort = cfg.server_port || null
      }).catch(() => {})
    },
    // 获取管理平台连接状态(mqtt get_status)
    fetchMqttStatus() {
      this.$oui.call('mqtt', 'get_status').then(st => {
        if (this.stopped)
          return
        this.mqttStatus = st || null
      }).catch(() => {
        if (this.stopped)
          return
        this.mqttStatus = null
      })
    },
    fetchOpenVPNStatus() {
      this.$oui.call('home', 'getOpenVPNStatus').then((result) => {
        if (this.stopped)
          return
        this.openvpnStatus = result || null
      }).catch(() => {
        if (this.stopped)
          return
        this.openvpnStatus = null
      })
    },
    // 读取服务器公告(按发布时间倒序)
    fetchAnnouncements() {
      this.$oui.call('mqtt', 'get_announcements').then(result => {
        if (this.stopped)
          return
        const list = result && Array.isArray(result.items) ? result.items : []
        this.announcements = list
          .map(item => ({
            id: item && item.id ? String(item.id) : '',
            content: item && item.content ? String(item.content) : '',
            created_at: Number(item && item.created_at) || 0
          }))
          .filter(item => item.content)
      }).catch(() => {
        if (this.stopped)
          return
        this.announcements = []
      })
    },
    // 公告发布时间: 秒级时间戳格式化为本地时间
    formatAnnouncementTime(timestamp) {
      const value = Number(timestamp)
      if (!Number.isFinite(value) || value <= 0)
        return ''
      const date = new Date(value * 1000)
      const pad = n => String(n).padStart(2, '0')
      return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())} ${pad(date.getHours())}:${pad(date.getMinutes())}`
    },
    // 采集资源使用历史数据（用于sparkline曲线）
    collectUsageHistory() {
      const items = this.resourceUsageItems
      const samples = this.usageHistory
      items.forEach(item => {
        if (!samples[item.title])
          samples[item.title] = []
        const arr = samples[item.title]
        arr.push(item.percentage)
        if (arr.length > 50)
          arr.shift()
      })
    },
    getUsageMaxSamples() {
      return 50
    },
    // 生成资源使用sparkline曲线点坐标
    getUsageSparklinePoints(title) {
      const arr = this.usageHistory[title]
      if (!arr || arr.length < 2)
        return ''
      const range = this.getUsageSparklineRange(title)
      const startX = 0
      const endX = 96
      const topY = 4
      const bottomY = 26
      const width = endX - startX
      const height = bottomY - topY
      const maxSamples = this.getUsageMaxSamples()
      const stepX = width / Math.max(1, maxSamples - 1)
      const offset = maxSamples - arr.length
      return arr.map((v, i) => {
        const x = startX + (offset + i) * stepX
        const y = bottomY - ((v - range.min) / (range.range || 1)) * height
        return `${x.toFixed(1)},${y.toFixed(1)}`
      }).join(' ')
    },
    // 获取sparkline范围（用于坐标轴标注）
    getUsageSparklineRange(title) {
      const arr = this.usageHistory[title]
      if (!arr || arr.length === 0)
        return { min: 0, max: 100, range: 100 }
      const rawMin = Math.min(...arr)
      const rawMax = Math.max(...arr)
      const padding = Math.max(2, (rawMax - rawMin) * 0.2)
      const min = Math.max(0, rawMin - padding)
      const max = Math.min(100, rawMax + padding)
      return { min, max, range: max - min || 1 }
    }
  },
  created() {
    this.$timer.create('homeGetCpuTimes', this.getCpuTimes, { repeat: true, immediate: true, time: 3000 })
    this.$timer.create('homeGetSysinfo', this.getSysinfo, { repeat: true, immediate: true, time: 3000 })
    this.$timer.create('homeCollectUsageHistory', this.collectUsageHistory, { repeat: true, immediate: true, time: 3000 })
    this.$timer.create('homeGetInterfaceStates', this.fetchInterfaceStates, { repeat: true, immediate: true, time: 1000 })
    // 从uci配置文件中获取工作模式配置
    this.fetchWorkMode()
    this.$timer.create('homeGetDhcpSettings', this.fetchDHCPSettings, { repeat: true, immediate: true, time: 5000 })
    this.$timer.create('homeGetDNSStatus', this.fetchDNSStatus, { repeat: true, immediate: true, time: 5000 })
    this.$timer.create('homeGetDhcpLeases', this.fetchDhcpLeases, { repeat: true, immediate: true, time: 5000 })
    this.$timer.create('homeGetCpuTemperature', this.fetchCpuTemperature, { repeat: true, immediate: true, time: 5000 })
    this.$timer.create('homeGetOpenVPNStatus', this.fetchOpenVPNStatus, { repeat: true, immediate: true, time: 5000 })
    this.$timer.create('homeGetMqttConfig', this.fetchMqttConfig, { repeat: true, immediate: true, time: 10000 })
    this.$timer.create('homeGetMqttStatus', this.fetchMqttStatus, { repeat: true, immediate: true, time: 5000 })
    this.$timer.create('homeGetAnnouncements', this.fetchAnnouncements, { repeat: true, immediate: true, time: 5000 })

    this.updateCurrentTime()
    this.clockTimer = setInterval(this.updateCurrentTime, 1000)

    this.$oui.ubus('system', 'board').then(r => {
      this.boardinfo = r
    }).catch(() => {})

    this.$oui.ubus('file', 'exec', {
      command: 'sh',
      params: ['-c', 'cat /proc/cpuinfo | grep Serial | awk \'{print $3}\'']
    }).then(r => {
      this.serial = r.stdout && r.stdout.trim() ? r.stdout.trim() : '-'
    }).catch(() => {
      this.serial = '-'
    })

    this.$oui.ubus('file', 'exec', {
      command: 'sh',
      params: ['-c', 'cat /etc/version']
    }).then(r => {
      try {
        const v = JSON.parse(r.stdout)
        this.version = 'V' + ([v.version, v.build_timestamp, v.commit].filter(Boolean).join('-') || '-')
      } catch {
        this.version = '-'
      }
    }).catch(() => {
      this.version = '-'
    })
  },
  beforeUnmount() {
    this.stopped = true
    if (this.clockTimer) {
      clearInterval(this.clockTimer)
      this.clockTimer = null
    }
  }
}
</script>

<style scoped>
.home-announcement-list {
  margin: 0;
  padding: 0;
  list-style: none;
}

.home-announcement-item {
  display: flex;
  align-items: flex-start;
  gap: var(--oui-space-3);
  padding: var(--oui-space-2) 0;
  border-bottom: 1px solid var(--el-border-color-extra-light);
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  line-height: 1.5;
}

.home-announcement-item:first-child {
  padding-top: 0;
}

.home-announcement-item:last-child {
  padding-bottom: 0;
  border-bottom: 0;
}

.home-announcement-time {
  flex-shrink: 0;
  color: var(--oui-text-3);
  font-variant-numeric: tabular-nums;
}

.home-announcement-content {
  flex: 1;
  min-width: 0;
  white-space: pre-wrap;
  overflow-wrap: anywhere;
}

.home-announcement-empty {
  padding: var(--oui-space-4) 0;
  color: var(--oui-text-3);
  font-size: var(--oui-font-body);
  text-align: center;
}

.home-top-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--oui-space-4);
}

.home-bottom-grid {
  display: grid;
  grid-template-columns: minmax(320px, 0.9fr) minmax(0, 1.6fr);
  gap: var(--oui-space-4);
  align-items: stretch;
}

.home-workmode-body {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-4);
}

.home-workmode-value {
  color: var(--oui-text-1);
  font-size: var(--oui-font-metric);
  font-weight: 600;
  line-height: 1.2;
}

.home-workmode-foot {
  display: flex;
  align-items: center;
  gap: var(--oui-space-3);
  padding-top: var(--oui-space-3);
  border-top: var(--oui-border);
  font-size: var(--oui-font-caption);
}

.home-workmode-foot-value {
  color: var(--oui-text-1);
  font-size: var(--oui-font-caption);
  font-weight: 500;
}

/* 服务状态: 四个独立状态卡片, 2x2 排列 */
.home-services-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  grid-auto-rows: 1fr;
  gap: var(--oui-space-4);
  min-width: 0;
}

.home-service-card {
  display: flex;
  flex-direction: column;
  box-sizing: border-box;
  min-width: 0;
  padding: 0;
}

.home-service-box {
  display: flex;
  flex: 1 1 auto;
  flex-direction: column;
  box-sizing: border-box;
  min-width: 0;
  min-inline-size: 0;
  margin: 10px;
  padding: 0 var(--oui-space-3) var(--oui-space-2);
  border: 1px dashed var(--el-border-color);
  border-radius: var(--oui-radius);
  background: transparent;
}

.home-service-card-title {
  padding: 0 var(--oui-space-2);
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  font-weight: 600;
  line-height: 1.4;
}

.home-service-card-body {
  display: flex;
  flex: 1 1 auto;
  flex-direction: column;
  gap: 6px;
  padding: var(--oui-space-2) 0 0;
}

.home-service-card-status {
  min-width: 0;
}

.home-service-card-status .oui-status {
  white-space: nowrap;
}

.home-service-card-desc {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  line-height: 1.5;
  overflow-wrap: anywhere;
}

.home-resource-usage-list {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-4);
}

.home-resource-usage-item {
  display: grid;
  grid-template-columns: minmax(0, 1fr) auto;
  gap: 6px var(--oui-space-3);
  align-items: center;
}

.home-resource-usage-label {
  color: var(--oui-text-2);
  font-size: var(--oui-font-body);
}

.home-resource-usage-value {
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  font-weight: 600;
  font-variant-numeric: tabular-nums;
}

.home-resource-usage-sparkline {
  grid-column: 1 / -1;
}

.home-resource-usage-sparkline svg {
  display: block;
  width: 100%;
  height: 30px;
}

.home-resource-sparkline-bg {
  fill: var(--el-fill-color-lighter);
}

.home-resource-axis-line {
  stroke: var(--el-border-color);
  stroke-width: 1;
}

.home-resource-curve-line {
  stroke: var(--el-color-primary);
  stroke-width: 1.5;
}

.home-resource-info-list {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--oui-space-3) var(--oui-space-5);
  margin-top: var(--oui-space-4);
  padding-top: var(--oui-space-4);
  border-top: var(--oui-border);
}

.home-resource-info-item {
  display: flex;
  align-items: flex-start;
  justify-content: space-between;
  gap: var(--oui-space-3);
  min-width: 0;
}

.home-resource-info-title {
  flex: none;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  white-space: nowrap;
}

.home-resource-info-value {
  min-width: 0;
  color: var(--oui-text-1);
  font-size: var(--oui-font-caption);
  font-weight: 500;
  line-height: 1.5;
  text-align: right;
  overflow-wrap: anywhere;
  white-space: normal;
}

.home-interface-list {
  display: flex;
  flex-direction: column;
}

.home-interface-head-row,
.home-interface-row {
  display: grid;
  grid-template-columns: minmax(150px, 1.1fr) minmax(0, 2.4fr) 84px;
  gap: var(--oui-space-3);
  align-items: center;
}

.home-interface-head-row {
  padding: 0 0 var(--oui-space-2);
  border-bottom: var(--oui-border);
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  font-weight: 500;
}

.home-interface-summary {
  min-width: 0;
}

.home-interface-name {
  overflow: hidden;
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  font-weight: 600;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.home-interface-ifname {
  margin-top: 2px;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

.home-interface-card {
  padding: var(--oui-space-3) 0;
  border-bottom: 1px solid var(--el-border-color-extra-light);
}

.home-interface-card:last-child {
  padding-bottom: 0;
  border-bottom: 0;
}

.home-interface-inline-fields {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: var(--oui-space-2);
  min-width: 0;
}

.home-interface-inline-field {
  min-width: 0;
}

.home-interface-inline-field.is-grouped {
  display: flex;
  flex-direction: column;
  gap: 2px;
}

.home-interface-value-pair {
  display: flex;
  align-items: center;
  gap: 4px;
  min-width: 0;
}

.home-interface-subvalue-label {
  flex: none;
  width: 12px;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

.home-interface-value {
  display: block;
  overflow: hidden;
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
  text-overflow: ellipsis;
  white-space: nowrap;
}

.home-interface-status-tag {
  justify-self: end;
}

.skeleton-bar {
  background: linear-gradient(90deg, var(--el-fill-color) 25%, var(--el-fill-color-light) 50%, var(--el-fill-color) 75%);
  background-size: 200% 100%;
  border-radius: var(--oui-radius-sm);
  animation: shimmer 1.4s ease-in-out infinite;
}

@keyframes shimmer {
  0% { background-position: 200% 0; }
  100% { background-position: -200% 0; }
}

.home-interface-loading {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-3);
}

.home-interface-skeleton {
  padding: var(--oui-space-3);
  border: var(--oui-border);
  border-radius: var(--oui-radius);
}

.home-interface-skeleton-row {
  display: flex;
  align-items: center;
  gap: var(--oui-space-4);
}

.home-interface-skeleton-summary {
  display: flex;
  flex: 0 0 120px;
  flex-direction: column;
  gap: 6px;
}

.home-interface-skeleton-name {
  width: 80px;
  height: 16px;
}

.skeleton-bar-short {
  width: 60px;
  height: 12px;
}

.home-interface-skeleton-fields {
  display: flex;
  flex: 1;
  gap: var(--oui-space-5);
}

.home-interface-skeleton-field {
  width: 64px;
  height: 16px;
}

.skeleton-bar-narrow {
  width: 48px;
}

.skeleton-bar-tag {
  width: 52px;
  height: 24px;
  border-radius: var(--oui-radius-sm);
}

.home-interface-skeleton-tag {
  flex-shrink: 0;
}

@media (max-width: 1024px) {
  .home-top-grid,
  .home-bottom-grid {
    grid-template-columns: 1fr;
  }
}

@media (max-width: 768px) {
  .home-services-grid {
    grid-template-columns: minmax(0, 1fr);
  }

  .home-resource-info-list {
    grid-template-columns: 1fr;
  }

  .home-interface-head-row {
    display: none;
  }

  .home-interface-row {
    grid-template-columns: minmax(0, 1fr) auto;
    row-gap: var(--oui-space-2);
  }

  .home-interface-summary {
    grid-column: 1;
    grid-row: 1;
  }

  .home-interface-status-tag {
    grid-column: 2;
    grid-row: 1;
    justify-self: end;
  }

  .home-interface-inline-fields {
    grid-column: 1 / -1;
    grid-row: 2;
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}
</style>

<i18n src="./locale.json"/>
