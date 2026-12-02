<template>
  <section class="oui-section">
    <div class="oui-section-header">
      <div class="oui-page-heading">
        <span class="oui-section-title">单卡模式</span>
        <span class="oui-page-desc">强制选择一条链路作为当前业务出口，即使该链路异常也不会自动切换。</span>
      </div>
    </div>
    <div class="oui-section-body">
      <div class="mode-field">
        <span class="mode-field-label">链路选择</span>
        <el-radio-group v-model="singleModeLink" class="mode-link-group" @change="handleSingleModeLinkChange">
          <el-radio-button v-for="item in linkOptions" :key="item.value" :value="item.value">
            <span class="mode-option-label">{{ item.label }}</span>
            <span class="mode-option-iface">{{ item.iface || '--' }}</span>
          </el-radio-button>
        </el-radio-group>
      </div>
      <div class="oui-actionbar">
        <el-button type="primary" @click="confirmSaveSingleMode">保存 &amp; 应用</el-button>
      </div>
    </div>
  </section>
</template>

<script>
function normalizeChannelName(value) {
  return String(value || '').trim().toLowerCase()
}
// 只获取sim* / wan* 命名的链路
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

const realtimeLinkDefs = []

export default {
  name: 'ModeSingle',
  props: {
    pageActive: {
      type: Boolean,
      default: false
    }
  },
  data() {
    return {
      linkOptions: [],
      singleModeLink: '',
      savedSingleModeLink: '',
      unsavedReady: false,
      realtimeLinks: [],
      stopped: true,
      pollTimer: null,
      pollIntervalMs: 5000
    }
  },
  watch: {
    pageActive(value) {
      if (value)
        this.startAll()
      else
        this.stopAll()
    },
    singleModeLink() {
      this.syncUnsaved()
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
        await Promise.allSettled([this.fetchAllChannels(), this.fetchSingleModeLink()])
        if (this.stopped)
          return
        this.ensureSelectedChannel()
        this.$nextTick(() => this.resetUnsavedBaseline())
        await this.refreshOnce()
        this.startPolling()
      })
    },
    stopAll() {
      this.stopped = true
      this.stopPolling()
    },
    normalizeSingleModeLinkKey(value) {
      const raw = normalizeChannelName(value)
      if (!raw)
        return ''
      const compact = raw.replace(/[\s_-]/g, '')
      return isSelectableChannel(compact) ? compact : ''
    },
    fetchSingleModeLink() {
      if (this.stopped)
        return Promise.resolve()
      return this.$oui.call('mode', 'getSingleChannel').then((channel) => {
        if (this.stopped)
          return
        const normalized = this.normalizeSingleModeLinkKey(channel)
        if (!normalized)
          return
        if (this.singleModeLink === normalized)
          return
        this.singleModeLink = normalized
      }).catch(() => {})
    },
    // 获取所有可用链路
    fetchAllChannels() {
      if (this.stopped)
        return Promise.resolve()
      return this.$oui.call('mode', 'getAllChannel').then((channels) => {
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
        this.linkOptions = uniq.map(item => ({
          value: item.name,
          label: item.name.toUpperCase(),
          iface: item.iface || '--'
        }))
      }).catch(() => {})
    },
    ensureSelectedChannel() {
      if (this.stopped)
        return
      const values = this.linkOptions.map(item => item.value)
      if (!values.length)
        return
      if (!this.singleModeLink || !values.includes(this.singleModeLink))
        this.singleModeLink = values[0]
    },
    startPolling() {
      if (this.stopped)
        return
      this.stopPolling()
      this.pollTimer = setTimeout(async() => {
        await this.refreshOnce()
        this.startPolling()
      }, this.pollIntervalMs)
    },
    stopPolling() {
      if (this.pollTimer) {
        clearTimeout(this.pollTimer)
        this.pollTimer = null
      }
    },
    async refreshOnce() {
      if (this.stopped)
        return
    },
    handleSingleModeLinkChange() {
      return
    },
    normalizeSingleChannel(value) {
      const raw = String(value || '').trim().toLowerCase()
      if (!raw)
        return 'sim1'
      return raw
    },
    resetUnsavedBaseline() {
      this.savedSingleModeLink = this.singleModeLink
      this.unsavedReady = true
      this.$oui.setUnsaved(false)
    },
    syncUnsaved() {
      if (!this.unsavedReady)
        return
      this.$oui.setUnsaved(this.singleModeLink !== this.savedSingleModeLink)
    },
    // 保存到uci配置文件
    saveSingleMode() {
      const channel = this.normalizeSingleChannel(this.singleModeLink)
      Promise.allSettled([
        this.$oui.call('mode', 'setMode', { mode: 'single' }),
        this.$oui.call('mode', 'setSingleChannel', { channel })
      ]).then(() => {
        this.resetUnsavedBaseline()
        this.$message({
          message: this.$t('保存成功'),
          type: 'success'
        })
      })
    },
    // 单卡模式二次确认
    confirmSaveSingleMode() {
      const message = `确认选择使用出口链路：${this.singleModeLink}`
      const title = '提示'
      if (typeof this.$confirm === 'function') {
        this.$confirm(message, title, {
          confirmButtonText: '确定',
          cancelButtonText: '取消',
          type: 'warning'
        }).then(() => {
          this.saveSingleMode()
        }).catch(() => {})
        return
      }
      if (typeof window !== 'undefined' && typeof window.confirm === 'function') {
        if (window.confirm(message))
          this.saveSingleMode()
      }
    },
    fetchSimRealtimeLink(linkDef) {
      return Promise.allSettled([
        this.$oui.call('sim', 'getStatus', { index: linkDef.index }),
        this.$oui.call('sim', 'getInterfaceStatus', { index: linkDef.index })
      ]).then(([statusResult, interfaceResult]) => {
        if (this.stopped)
          return
        const link = this.findRealtimeLink(linkDef.key)
        if (!link)
          return

        const statusData = this.parseRpcJson(statusResult.status === 'fulfilled' ? statusResult.value : null)
        const interfaceData = this.parseRpcJson(interfaceResult.status === 'fulfilled' ? interfaceResult.value : null)
        const ip = interfaceData.ip || '-'
        const gateway = interfaceData.gateway || '-'
        const rat = statusData && statusData.monsc && statusData.monsc.rat ? statusData.monsc.rat : '-'
        const operator = statusData && statusData.operator_name ? statusData.operator_name : ''
        const simState = statusData && statusData.sim ? String(statusData.sim) : ''

        link.interfaceName = interfaceData.device || interfaceData.ifname || interfaceData.name || `sim${linkDef.index + 1}`
        link.ip = ip
        link.gateway = gateway
        link.protocol = rat
        link.rxBytes = this.normalizeRealtimeNumber(interfaceData.rxBytes)
        link.txBytes = this.normalizeRealtimeNumber(interfaceData.txBytes)
        link.online = ip !== '-' || gateway !== '-' || (simState && simState !== 'nosim')
        link.detail = [operator, simState].filter(Boolean).join(' / ') || '未检测到链路信息'
        link.updatedAt = this.getNowTimeText()
      }).catch(() => {
        const link = this.findRealtimeLink(linkDef.key)
        if (!link)
          return
        link.online = false
        link.detail = '链路状态读取失败'
      })
    },
    fetchWanRealtimeLinks() {
      return this.$oui.call('network', 'get_wan_networks').then((response) => {
        if (this.stopped)
          return
        const networks = response && response.networks
        const items = Array.isArray(networks) ? networks : []
        realtimeLinkDefs
          .filter(link => link.type === 'wan')
          .forEach((linkDef, orderIndex) => {
            const link = this.findRealtimeLink(linkDef.key)
            if (!link)
              return
            const net = items[orderIndex] || {}
            const ipv4 = Array.isArray(net['ipv4-address']) ? net['ipv4-address'][0] : null
            const routes = Array.isArray(net.route) ? net.route : []
            const defaultRoute = routes.find(route => route.target === '0.0.0.0' && route.mask === 0)
            link.interfaceName = net.device || net.l3_device || net.interface || net.ifname || link.title
            link.ip = ipv4 && ipv4.address ? `${ipv4.address}/${ipv4.mask}` : '-'
            link.gateway = defaultRoute && defaultRoute.nexthop ? defaultRoute.nexthop : '-'
            link.protocol = net.proto || '-'
            link.rxBytes = null
            link.txBytes = null
            link.online = Boolean(net.up || (ipv4 && ipv4.address))
            link.detail = net.proto ? `协议 ${net.proto}` : '未检测到 WAN 状态'
            link.updatedAt = this.getNowTimeText()
          })
      }).catch(() => {
        realtimeLinkDefs
          .filter(link => link.type === 'wan')
          .forEach((linkDef) => {
            const link = this.findRealtimeLink(linkDef.key)
            if (!link)
              return
            link.online = false
            link.detail = 'WAN 状态读取失败'
          })
      })
    },
    findRealtimeLink(key) {
      return this.realtimeLinks.find(link => link.key === key)
    },
    parseRpcJson(value) {
      if (!value)
        return {}
      if (typeof value === 'string') {
        try {
          return JSON.parse(value)
        } catch {
          return {}
        }
      }
      return value
    },
    normalizeRealtimeNumber(value) {
      const num = Number(value)
      return Number.isFinite(num) ? num : null
    },
    formatRealtimeBytes(value) {
      if (value === null || value === undefined || value === '')
        return '-'
      const num = Number(value)
      if (!Number.isFinite(num))
        return '-'
      if (num < 1024)
        return `${num.toFixed(0)} B`
      if (num < 1024 * 1024)
        return `${(num / 1024).toFixed(1)} KB`
      if (num < 1024 * 1024 * 1024)
        return `${(num / 1024 / 1024).toFixed(1)} MB`
      return `${(num / 1024 / 1024 / 1024).toFixed(2)} GB`
    },
    getNowTimeText() {
      return new Date().toLocaleTimeString('zh-CN', { hour12: false })
    },
    isRealtimeLinkOnline(link) {
      return Boolean(link && link.online)
    },
    getRealtimeLinkRole(link) {
      if (this.singleModeLink === link.key)
        return '当前业务出口'
      return this.isRealtimeLinkOnline(link) ? '可用备用链路' : '待机/未连接'
    }
  }
}
</script>

<style scoped>
.mode-field {
  display: flex;
  align-items: flex-start;
  gap: var(--oui-space-3);
  flex-wrap: wrap;
}

.mode-field-label {
  flex: 0 0 auto;
  padding-top: 7px;
  color: var(--oui-text-2);
  font-size: var(--oui-font-body);
  line-height: 1.4;
}

.mode-link-group {
  display: flex;
  flex-wrap: wrap;
  min-width: 0;
}

.mode-link-group :deep(.el-radio-button__inner) {
  line-height: 1.3;
}

.mode-option-label {
  display: block;
  font-size: var(--oui-font-body);
  font-weight: 600;
}

.mode-option-iface {
  display: block;
  margin-top: 2px;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  font-weight: 400;
}

@media (max-width: 768px) {
  .mode-field-label {
    padding-top: 0;
  }
}
</style>
