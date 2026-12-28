<template>
  <div>
    <!-- 主页面 -->
    <div v-if="currentView === 'main'" class="oui-page">
      <div class="oui-page-header">
        <div class="oui-page-heading">
          <h1 class="oui-page-title">广域网</h1>
        </div>
      </div>

      <section v-if="loading" class="oui-section">
        <div class="oui-section-body">
          <el-skeleton :rows="6" animated />
        </div>
      </section>

      <template v-else>
        <section class="oui-section">
          <div class="oui-section-body">
            <div class="wan-group">
              <div class="wan-group-header">
                <span class="wan-group-title">移动数据</span>
              </div>
              <div class="wan-table-scroll">
                <el-table
                  :data="simEntries"
                  class="wan-table"
                  row-key="index"
                  @row-click="item => editSubWan(item.wan, item.index)"
                >
                  <el-table-column width="44" align="center">
                    <template #default>
                      <el-icon class="wan-row-icon is-sim" aria-hidden="true"><SimCardIcon /></el-icon>
                    </template>
                  </el-table-column>
                  <el-table-column label="名称" min-width="110">
                    <template #default="{ row }">
                      <span class="wan-cell wan-cell-name" :title="row.wan.settings.alias">{{ row.wan.settings.alias }}</span>
                      <span v-if="row.wan.smsUnread" class="sms-new-tag" title="有新短信">新短信</span>
                    </template>
                  </el-table-column>
                  <el-table-column :label="$t('Operator')" min-width="110">
                    <template #default="{ row }">
                      <span class="wan-cell" :title="row.wan.sim.operator || (row.wan.sim.mcc + row.wan.sim.mnc) || '-'">{{ row.wan.sim.operator || (row.wan.sim.mcc + row.wan.sim.mnc) || '-' }}</span>
                    </template>
                  </el-table-column>
                  <el-table-column :label="$t('Real Network Access')" min-width="110">
                    <template #default="{ row }">
                      <span class="wan-cell" :title="row.wan.status.rat === 'NOSERVICE' ? '无服务' : (row.wan.status.rat || '-')">{{ row.wan.status.rat === 'NOSERVICE' ? '无服务' : (row.wan.status.rat || '-') }}</span>
                    </template>
                  </el-table-column>
                  <el-table-column label="APN" min-width="100">
                    <template #default="{ row }">
                      <span class="wan-cell" :title="row.wan.settings.apn">{{ row.wan.settings.apn }}</span>
                    </template>
                  </el-table-column>
                  <el-table-column :label="$t('Frequency Band')" min-width="120">
                    <template #default="{ row }">
                      <span class="wan-cell" :title="getRealBandTypeText(row.index)">{{ getRealBandTypeText(row.index) }}</span>
                    </template>
                  </el-table-column>
                  <el-table-column label="RSRP/dBm" min-width="110">
                    <template #default="{ row }">
                      <span class="wan-cell wan-signal-cell">
                        <el-icon
                          class="wan-signal-icon"
                          :class="{ 'is-active': getRsrpLevel(row.index) >= 1, 'is-weak': getRsrpLevel(row.index) === 1 }"
                          aria-hidden="true"
                        >
                          <SignalStrengthIcon />
                        </el-icon>
                        <span class="wan-rsrp" :class="{ 'is-weak': getRsrpLevel(row.index) === 1 }" :title="getRsrpText(row.index)">{{ getRsrpText(row.index) }}</span>
                      </span>
                    </template>
                  </el-table-column>
                  <el-table-column :label="$t('Status')" min-width="130">
                    <template #default="{ row }">
                      <el-tag
                        size="small"
                        :type="getStatusTone(row.index) || 'info'"
                        :title="getStatusText(row.index)"
                      >{{ getStatusText(row.index) }}</el-tag>
                    </template>
                  </el-table-column>
                  <el-table-column width="36" align="right">
                    <template #default>
                      <el-icon class="wan-arrow"><ArrowRight /></el-icon>
                    </template>
                  </el-table-column>
                </el-table>
              </div>
            </div>

            <div v-if="wanPortEntries.length > 0" class="wan-group">
              <div class="wan-group-header">
                <span class="wan-group-title">有线网</span>
              </div>
              <div class="wan-table-scroll">
                <el-table
                  :data="wanPortEntries"
                  class="wan-table"
                  row-key="index"
                  @row-click="item => editSubWan(item.wan, item.index)"
                >
                  <el-table-column width="44" align="center">
                    <template #default>
                      <el-icon class="wan-row-icon is-wan" aria-hidden="true"><WanNetworkIcon /></el-icon>
                    </template>
                  </el-table-column>
                  <el-table-column label="名称" min-width="110">
                    <template #default="{ row }">
                      <span class="wan-cell wan-cell-name" :title="row.wan.settings.alias">{{ row.wan.settings.alias }}</span>
                    </template>
                  </el-table-column>
                  <el-table-column :label="$t('Interface')" min-width="100">
                    <template #default="{ row }">
                      <span class="wan-cell" :title="row.wan.settings.interface || '-'">{{ row.wan.settings.interface || '-' }}</span>
                    </template>
                  </el-table-column>
                  <el-table-column label="协议" min-width="100">
                    <template #default="{ row }">
                      <span class="wan-cell" :title="row.wan.status.interface.proto === 'STATIC' ? '静态IP' : (row.wan.status.interface.proto || '-')">{{ row.wan.status.interface.proto === 'STATIC' ? '静态IP' : (row.wan.status.interface.proto || '-') }}</span>
                    </template>
                  </el-table-column>
                  <el-table-column :label="$t('Status')" min-width="110">
                    <template #default="{ row }">
                      <el-tag
                        size="small"
                        :type="getPortStatusTone(row.wan.status.interface.status) || 'info'"
                        :title="row.wan.status.interface.status || '-'"
                      >{{ row.wan.status.interface.status || '-' }}</el-tag>
                    </template>
                  </el-table-column>
                  <el-table-column width="36" align="right">
                    <template #default>
                      <el-icon class="wan-arrow"><ArrowRight /></el-icon>
                    </template>
                  </el-table-column>
                </el-table>
              </div>
            </div>
          </div>
        </section>

        <section class="oui-section">
          <div class="oui-section-header">
            <span class="oui-section-title">实时流量</span>
            <el-button size="small" @click="refreshTrafficNow">刷新</el-button>
          </div>
          <div class="oui-section-body">
            <div class="traffic-panes">
            <div class="traffic-pane">
              <div class="traffic-title">下行</div>
              <div class="traffic-chart">
                <div ref="trafficRxChart" class="traffic-echart"></div>
              </div>
              <div class="traffic-scale">{{ getTrafficScaleText() }}</div>
            </div>

            <div class="traffic-pane">
              <div class="traffic-title">上行</div>
              <div class="traffic-chart">
                <div ref="trafficTxChart" class="traffic-echart"></div>
              </div>
              <div class="traffic-scale">{{ getTrafficScaleText() }}</div>
            </div>
          </div>

            <div class="traffic-legend">
              <div class="traffic-legend-scroll">
              <el-table :data="trafficLegendRows" class="traffic-legend-table" size="small">
                <el-table-column label="链路" min-width="110">
                  <template #default="{ row }">
                    <span class="traffic-legend-name">
                      <span class="traffic-legend-dot" :style="{ background: getTrafficColor(row.isTotal ? -1 : row.index) }" />
                      <span v-if="row.isTotal" class="oui-nowrap">总计</span>
                      <span v-else class="oui-nowrap" :title="row.wan.settings.alias || ('WAN' + (row.index + 1))">{{ row.wan.settings.alias || ('WAN' + (row.index + 1)) }}</span>
                    </span>
                  </template>
                </el-table-column>
                <el-table-column label="下行带宽" min-width="120">
                  <template #default="{ row }">
                    <span class="traffic-legend-value oui-mono">
                      {{ formatRateValue(row.isTotal ? getTrafficTotal('rx', 'cur') : getTrafficStat('rx', row.index, 'cur')) }}
                      <span class="oui-muted">{{ formatRateUnit(row.isTotal ? getTrafficTotal('rx', 'cur') : getTrafficStat('rx', row.index, 'cur')) }}</span>
                      <span v-if="!row.isTotal" class="traffic-legend-pct">{{ formatPercent(getTrafficStat('rx', row.index, 'cur'), getTrafficTotal('rx', 'cur')) }}</span>
                    </span>
                  </template>
                </el-table-column>
                <el-table-column label="下行流量" min-width="110">
                  <template #default="{ row }">
                    <span class="traffic-legend-value oui-mono">
                      {{ formatBytesValue(row.isTotal ? getInterfaceBytesTotal('rx') : getInterfaceBytes(row.index, 'rx')) }}
                      <span class="oui-muted">{{ formatBytesUnit(row.isTotal ? getInterfaceBytesTotal('rx') : getInterfaceBytes(row.index, 'rx')) }}</span>
                    </span>
                  </template>
                </el-table-column>
                <el-table-column label="上行带宽" min-width="120">
                  <template #default="{ row }">
                    <span class="traffic-legend-value oui-mono">
                      {{ formatRateValue(row.isTotal ? getTrafficTotal('tx', 'cur') : getTrafficStat('tx', row.index, 'cur')) }}
                      <span class="oui-muted">{{ formatRateUnit(row.isTotal ? getTrafficTotal('tx', 'cur') : getTrafficStat('tx', row.index, 'cur')) }}</span>
                      <span v-if="!row.isTotal" class="traffic-legend-pct">{{ formatPercent(getTrafficStat('tx', row.index, 'cur'), getTrafficTotal('tx', 'cur')) }}</span>
                    </span>
                  </template>
                </el-table-column>
                <el-table-column label="上行流量" min-width="110">
                  <template #default="{ row }">
                    <span class="traffic-legend-value oui-mono">
                      {{ formatBytesValue(row.isTotal ? getInterfaceBytesTotal('tx') : getInterfaceBytes(row.index, 'tx')) }}
                      <span class="oui-muted">{{ formatBytesUnit(row.isTotal ? getInterfaceBytesTotal('tx') : getInterfaceBytes(row.index, 'tx')) }}</span>
                    </span>
                  </template>
                </el-table-column>
              </el-table>
              </div>
            </div>
          </div>
        </section>
      </template>
    </div>

    <KeepAlive>
      <SimConfig v-if="currentView === 'sim-config' && selectedWan" :wan-data="selectedWan" @go-back="goBackToMain" @saved="handleSimConfigSaved" />
    </KeepAlive>
    <KeepAlive>
      <WanConfig v-if="currentView === 'wan-config' && selectedWan" :wan-data="selectedWan" @go-back="goBackToMain" />
    </KeepAlive>
  </div>
</template>

<script>
import * as echarts from 'echarts/core'
import { LineChart } from 'echarts/charts'
import { GridComponent, TooltipComponent } from 'echarts/components'
import { CanvasRenderer } from 'echarts/renderers'
import {
  Network2 as WanNetworkIcon,
  SignalStrength as SignalStrengthIcon,
  SimCard as SimCardIcon
} from '@vicons/carbon'
import SimConfig from './sim.vue'
import WanConfig from './wan.vue'

echarts.use([LineChart, GridComponent, TooltipComponent, CanvasRenderer])

function cssVarColor(name, fallback) {
  if (typeof window === 'undefined')
    return fallback
  const value = getComputedStyle(document.documentElement).getPropertyValue(name).trim()
  return value || fallback
}

const createEmptyMonsc = () => ({
  rat: '',
  mcc: '',
  mnc: '',
  cell: {
    type: '',
    arfcn: '',
    scs: '',
    cell_id: '',
    pci: '',
    tac: '',
    rsrp: '',
    rsrq: '',
    sinr: '',
    rssi: ''
  }
})

const createEmptyMonnc = () => ({
  gsm: [],
  wcdma: [],
  lte: [],
  nr: []
})

const createDefaultWanLink = (index) => {

  return {
    // 模组是否被系统识别(未安装模组 / 未上电时为 false)
    moduleExist: true,
    settings: {
      index: index,
      ifname: '',
      enable: true,
      alias: '',
      interface: '',
      net: '',
      band: '-',
      pcid: '-',
      apn: '',
      auth: '-',
      username: '-',
      password: '-'
    },
    productInfo: {
      vendor: '',
      product: '',
      revision: '',
      imei: '',
      iccid: '',
      imsi: ''
    },
    sim: {
      operator: '',
      status: '',
      country: '',
      mcc: '',
      mnc: ''
    },
    freqInfo: {
      sysmode: '',
      class: []
    },
    NR_5GCore: {
      stat: '',
      tac: '',
      ci: '',
      act: ''
    },
    CS: {
      stat: '',
      lac: '',
      ci: '',
      act: ''
    },
    monsc: createEmptyMonsc(),
    monnc: createEmptyMonnc(),
    // 自动优选小区探测状态(由后端 tracker-sim 提供, 探测结果仅本次运行有效)
    pciAutoSelect: {
      enabled: false,
      running: false,
      remain: 0,
      round: 0,
      timeout: 0,
      count: 2,
      reason: '',
      nr: null,
      lte: null,
      cells: [],
      rounds: []
    },
    // 配置
    realSettings:{
      rat:'',
      pdp: {
        cid: '',
        pdp_type: '',
        apn: '',
        pdp_addr: ''
      },
      auth:{
        cid: '',
        auth_type: '',
        passwd: '',
        username: '',
        plmn: ''
      },
      nrfreqlock:{
        operatetype: '',
        forbid_flag: '',
        num: '',
        band: [],
        arfcn: [],
        scstype: [],
        pci: []
      },
      ltefreqlock:{
        operatetype: '',
        forbid_flag: '',
        num: '',
        band: [],
        arfcn: [],
        pci: []
      },
      // 最近一次锁频/锁小区配置应用结果(成功/失败原因)
      lockApply: null
    },
    // 实时状态
    status: {
      status: '',
      timestamp: '',
      routerTime: '',
      rat: '-',
      // 5G NR实时状态
      nr: {
        rsrp: '',
        rsrq: '',
        sinr: '',
        band: ''
      },
      // LTE 实时状态
      lte: {
        rsrp: '',
        rsrq: '',
        sinr: '',
        rssi: '',
        band: ''
      },
      // 网口interface实时状态
      interface: {
        up: false,
        proto: '',
        status: '-',
        ip: '-',
        mask: '-',
        gateway: '-',
        mac: '-',
        rxBytes: '-',
        txBytes: '-'
      },
      // HCSQ 信号强度
      hcsq: {
        sysmode: '',
        rsrp: '',
        rsrp_dbm: '',
        rsrq: '',
        rsrq_db: '',
        sinr: '',
        sinr_db: '',
        rssi: '',
        rssi_dbm: ''
      }
    }
  }
}

export default {
  components: {
    SimConfig,
    WanConfig,
    SimCardIcon,
    WanNetworkIcon,
    SignalStrengthIcon
  },
  computed: {
    simEntries() {
      return (this.wanLinks || [])
        .map((wan, index) => ({ wan, index }))
        .filter(item => item.wan && item.wan.kind === 'sim')
    },
    wanPortEntries() {
      return (this.wanLinks || [])
        .map((wan, index) => ({ wan, index }))
        .filter(item => item.wan && item.wan.kind === 'wan')
    },
    // 返回所有的可用链路
    trafficEntries() {
      return (this.wanLinks || [])
        .map((wan, index) => ({ wan, index }))
        .filter(item => item.wan && (item.wan.kind === 'sim' || item.wan.kind === 'wan'))
    },
    trafficMarkerEntriesRx() {
      return this.trafficEntries.filter((item) => {
        if (!this.hasTrafficSeries('rx', item.index))
          return false
        return this.getTrafficStat('rx', item.index, 'cur') > 0
      })
    },
    trafficMarkerEntriesTx() {
      return this.trafficEntries.filter((item) => {
        if (!this.hasTrafficSeries('tx', item.index))
          return false
        return this.getTrafficStat('tx', item.index, 'cur') > 0
      })
    },
    // 实时流量图例行：首行为总计，其后为各链路
    trafficLegendRows() {
      return [
        { key: 'total', isTotal: true },
        ...this.trafficEntries
      ]
    }
  },
  data() {
    return {
      currentView: 'main', // 'main' 或 'wan-config'
      selectedWan: null,
      selectedWanIndex: null,
      wanLinks: [],
      loading: false,
      wanPortStateTimerId: null,
      traffic: {
        width: 760,
        height: 300,
        step: 5,
        dataWanted: 152,
        intervalSec: 1,
        fillOpacity: 0.35,
        series: {
          rx: {},
          tx: {}
        },
        last: {}
      },
      trafficEnabled: true
    }
  },
  watch: {
    currentView(val) {
      this.updatePolling()
      this.updateWanPortStatePolling()
      if (val === 'main')
        this.$nextTick(() => this.initTrafficCharts())
      else
        this.disposeTrafficCharts()
    },
    loading(val) {
      if (!val)
        this.$nextTick(() => this.initTrafficCharts())
    },
    'traffic.series': {
      deep: true,
      handler() {
        if (this.currentView === 'main')
          this.renderTrafficCharts()
      }
    },
    selectedWanIndex() {
      this.updatePolling()
    },
    '$route.query': {
      handler(q) {
        const sub = q.sub
        const idx = q.idx !== undefined ? parseInt(q.idx, 10) : undefined
        if (!sub) {
          if (this.currentView !== 'main') this.goBackToMain()
          return
        }
        if ((sub === 'sim' || sub === 'wan') && idx !== undefined && Number.isFinite(idx)) {
          const view = sub === 'sim' ? 'sim-config' : 'wan-config'
          const link = this.wanLinks && this.wanLinks[idx]
          if (link) {
            this.selectedWan = link
            this.selectedWanIndex = idx
            this.currentView = view
          }
        }
      }
    }
  },

  methods: {
    // 从 URL query 解析当前视图
    parseQuery() {
      const sub = this.$route.query.sub
      const idx = this.$route.query.idx !== undefined ? parseInt(this.$route.query.idx, 10) : undefined
      if (sub === 'sim' && idx !== undefined && Number.isFinite(idx))
        return { view: 'sim-config', index: idx }
      if (sub === 'wan' && idx !== undefined && Number.isFinite(idx))
        return { view: 'wan-config', index: idx }
      return { view: 'main' }
    },
    // 同步当前视图到 URL query
    writeQuery(view, index) {
      const query = {}
      if (view === 'sim-config') {
        query.sub = 'sim'
        query.idx = String(index)
      } else if (view === 'wan-config') {
        query.sub = 'wan'
        query.idx = String(index)
      }
      // main view: empty query
      this.$router.replace({ query }).catch(() => {})
    },
    // 页面初始化后从 query 恢复视图
    restoreFromQuery() {
      const { view, index } = this.parseQuery()
      if (view === 'main') return
      if ((view === 'sim-config' || view === 'wan-config') && index !== null) {
        const link = this.wanLinks && this.wanLinks[index]
        if (link) {
          this.selectedWan = link
          this.selectedWanIndex = index
          this.currentView = view
        }
      }
    },
    // 获取指定索引链路的 RPC 参数（返回 {ifname: "sim1"} 或 null）
    getRpcIndex(index) {
      const link = this.wanLinks && this.wanLinks[index]
      if (link && link.kind && link.kind !== 'sim')
        return null
      const v = link && link.settings && link.settings.ifname
      return v || null
    },
    // 初始化组件：加载可用 WAN 链路、初始化流量数据、启动所有定时任务
    bootstrap() {
      this.loading = true
      return this.loadAvailWanLinks().then(() => {
        this.initTrafficSeries()

        // 先获取 SIM 配置
        const simPromises = this.wanLinks.map((_, index) => this.getSimSettings(index).catch(() => {}))

        // 创建轮询定时器（先不启动，等首轮数据加载完成后再启动）
        this.wanLinks.forEach((_, index) => {
          if (this.getRpcIndex(index) === null)
            return
          this.$timer.create('sim-overview' + index, () => this.getSimOverview(index), { time: 1000, repeat: true, autostart: false })
          this.$timer.create('modules' + index, () => this.getModuleSettings(index), { time: 12000, repeat: true, autostart: false })
        })

        return Promise.all(simPromises).then(() => {
          // 首轮手动获取状态/产品/模块/接口数据
          const firstRoundPromises = []
          this.wanLinks.forEach((_, index) => {
            if (this.getRpcIndex(index) === null)
              return
            firstRoundPromises.push(this.getSimOverview(index).catch(() => {}))
            firstRoundPromises.push(this.getModuleSettings(index).catch(() => {}))
          })

          return Promise.all(firstRoundPromises).then(() => {
            this.loading = false
            // 首轮数据就绪后启动轮询
            this.updatePolling()
          })
        })
      }).catch(() => {
        this.loading = false
      })
    },
    // 通过 RPC 调用 'wan' 模块的 'getAvailWan' 方法，获取可用链路列表，并构建 wanLinks 数组
    loadAvailWanLinks() {
      return this.$oui.call('wan', 'getAvailWan', {}).then((result) => {
        let data = result
        if (typeof result === 'string') {
          try {
            data = JSON.parse(result)
          } catch {
            data = null
          }
        }

        const links = data && Array.isArray(data.links) ? data.links : []
        const uiLinks = []

        for (const item of links) {
          if (!item || !item.kind)
            continue
          // sim卡链路
          if (item.kind === 'sim') {
            const n = Number(item.sim_index)
            if (!Number.isFinite(n) || n < 0)
              continue
            const model = createDefaultWanLink(n)
            model.kind = 'sim'
            model.uci = item
            model.settings.index = n
            model.settings.ifname = item.name || ''
            if (item.name) model.settings.interfaceName = item.name
            model.settings.interface = item.device || ''
            uiLinks.push(model)
            continue
          }
          // 网线
          if (item.kind === 'wan') {
            const model = createDefaultWanLink(0)
            model.kind = 'wan'
            model.uci = item
            model.settings.index = null
            model.settings.alias = item.name ? String(item.name).toUpperCase() : 'WAN'
            model.settings.interface = item.device || ''
            // model.status.rat = item.proto ? String(item.proto).toUpperCase() : '-'
            model.status.interface.proto = item.proto ? String(item.proto).toUpperCase() : ''
            uiLinks.push(model)
          }
        }

        // 排序：sim 在前，wan 在后
        if (uiLinks.length) {
          uiLinks.sort((a, b) => {
            const ak = a && a.kind === 'sim' ? 0 : 1
            const bk = b && b.kind === 'sim' ? 0 : 1
            if (ak !== bk)
              return ak - bk

            if (ak === 0) {
              const ai = Number(a?.settings?.index)
              const bi = Number(b?.settings?.index)
              if (Number.isFinite(ai) && Number.isFinite(bi))
                return ai - bi
              if (Number.isFinite(ai))
                return -1
              if (Number.isFinite(bi))
                return 1
              return 0
            }

            const aw = Number(a?.uci?.wan_index)
            const bw = Number(b?.uci?.wan_index)
            if (Number.isFinite(aw) && Number.isFinite(bw))
              return aw - bw
            if (Number.isFinite(aw))
              return -1
            if (Number.isFinite(bw))
              return 1
            return 0
          })
          this.wanLinks = uiLinks
          this.updateWanPortStatePolling()
          return
        }

        // 降级：创建三个默认 SIM 链路
        this.wanLinks = [createDefaultWanLink(0), createDefaultWanLink(1), createDefaultWanLink(2)]
        this.updateWanPortStatePolling()
      }).catch(() => {
        this.wanLinks = [createDefaultWanLink(0), createDefaultWanLink(1), createDefaultWanLink(2)]
        this.updateWanPortStatePolling()
      })
    },
    updateWanPortStatePolling() {
      if (this.currentView === 'main')
        this.startWanPortStatePolling()
      else
        this.stopWanPortStatePolling()
    },
    // 获取所有 WAN 类型链路的状态（一次性），并记录流量样本
    fetchWanPortStatesOnce() {
      if (this.currentView !== 'main')
        return

      const links = Array.isArray(this.wanLinks) ? this.wanLinks : []
      for (let index = 0; index < links.length; index += 1) {
        const wan = links[index]
        if (!wan || wan.kind !== 'wan')
          continue
        const section = wan.uci && wan.uci.name ? String(wan.uci.name) : ''
        const iface = wan.settings && wan.settings.interface ? String(wan.settings.interface) : ''
        if (!section || !iface)
          continue

        this.$oui.call('wan', 'getWanState', { section, interface: iface }).then((result) => {
          let data = result
          if (typeof result === 'string') {
            try {
              data = JSON.parse(result)
            } catch {
              data = null
            }
          }
          if (!data || data.code !== 0)
            return
          if (!wan.status || !wan.status.interface)
            return
          const inter = wan.status.interface
          if (typeof data.status === 'string') inter.status = data.status
          if (typeof data.ip === 'string') inter.ip = data.ip
          if (typeof data.mask === 'string') inter.mask = data.mask
          if (typeof data.gateway === 'string') inter.gateway = data.gateway
          if (typeof data.mac === 'string') inter.mac = data.mac
          if (data.rxBytes !== undefined && data.rxBytes !== null) inter.rxBytes = data.rxBytes
          if (data.txBytes !== undefined && data.txBytes !== null) inter.txBytes = data.txBytes
          if (this.trafficEnabled)
            this.recordTrafficSample(index, data.rxBytes, data.txBytes)
        }).catch(() => {})
      }
    },
    // 启动 WAN 端口状态轮询定时器
    startWanPortStatePolling() {
      this.stopWanPortStatePolling()
      this.fetchWanPortStatesOnce()
      this.wanPortStateTimerId = setInterval(() => {
        this.fetchWanPortStatesOnce()
      }, this.traffic.intervalSec * 1000)
    },
    // 停止 WAN 端口状态轮询定时器
    stopWanPortStatePolling() {
      if (this.wanPortStateTimerId) {
        clearInterval(this.wanPortStateTimerId)
        this.wanPortStateTimerId = null
      }
    },
    // 强制刷新流量数据：重置流量序列，重新获取接口状态
    refreshTrafficNow() {
      if (this.currentView !== 'main' || !this.trafficEnabled)
        return

      this.resetTrafficSeries()

      this.wanLinks.forEach((_, index) => this.getSimOverview(index))
      this.fetchWanPortStatesOnce()
      setTimeout(() => {
        if (this.currentView !== 'main' || !this.trafficEnabled)
          return
        this.wanLinks.forEach((_, index) => this.getSimOverview(index))
        this.fetchWanPortStatesOnce()
      }, this.traffic.intervalSec * 1000)
    },
    // 重置所有链路的流量数据序列（归零）
    resetTrafficSeries() {
      const wanted = this.traffic.dataWanted
      this.wanLinks.forEach((_, index) => {
        this.traffic.series.rx[index] = Array.from({ length: wanted }, () => 0)
        this.traffic.series.tx[index] = Array.from({ length: wanted }, () => 0)
      })
      this.traffic.last = {}
    },
    // 根据当前视图和选中的链路，启动或停止对应 SIM 卡的数据轮询
    updatePolling() {
      this._pollingToken = (this._pollingToken || 0) + 1
      this._inFlight = {}
      this.stopAllPolling()

      if (this.currentView === 'main') {
        const indexes = this.wanLinks
          .map((_, index) => index)
          .filter(index => this.getRpcIndex(index) !== null)
        this.startPollingForIndexes(indexes, { overview: true, modules: true })
        return
      }

      if (this.currentView === 'sim-config' && typeof this.selectedWanIndex === 'number') {
        this.startPollingForIndexes([this.selectedWanIndex], { overview: true, modules: true })
      }
    },
    // 为指定的索引列表启动轮询任务
    startPollingForIndexes(indexes, plan) {
      indexes.forEach((index) => {
        if (this.getRpcIndex(index) === null)
          return
        if (plan.overview) {
          this.$timer.start('sim-overview' + index)
          this.getSimOverview(index)
        }
        if (plan.modules) {
          this.$timer.start('modules' + index)
          this.getModuleSettings(index)
        }
      })
    },
    // 停止所有 SIM 相关的轮询定时器
    stopAllPolling() {
      this.wanLinks.forEach((_, index) => {
        this.$timer.stop('sim-overview' + index)
        this.$timer.stop('modules' + index)
      })
    },
    // 防止重复调用 RPC 的辅助函数
    withInFlight(key, fn) {
      if (!this._inFlight)
        this._inFlight = {}
      if (this._inFlight[key])
        return
      this._inFlight[key] = true
      return Promise.resolve(fn()).finally(() => {
        this._inFlight[key] = false
      })
    },
    // 状态文本对应的语义颜色(Element Plus el-tag type)
    getStatusTone(index) {
      const text = this.getStatusText(index)
      if (/在线/.test(text))
        return 'success'
      if (/无服务|拨号中/.test(text))
        return 'warning'
      if (/离线|不存在|未插卡|已禁用/.test(text))
        return 'danger'
      return 'info'
    },
    getPortStatusTone(status) {
      const text = String(status || '').trim().toLowerCase()
      if (!text || text === '-')
        return ''
      if (/^(up|online|connected)$|在线|已连接|正常/.test(text))
        return 'success'
      if (/拨号|connecting|pending/.test(text))
        return 'warning'
      return 'danger'
    },
    // 一次 RPC 拉取 sim 链路全部展示数据(后端 sim.getOverview 聚合
    // getStatus + getProductInfo + getInterfaceStatus 三个旧接口)
    getSimOverview(index) {
      return this.withInFlight('getSimOverview:' + index, () => {
        const token = this._pollingToken
        const rpcIndex = this.getRpcIndex(index)
        if (rpcIndex === null)
          return
        return this.$oui.call('sim', 'getOverview', { ifname: rpcIndex }).then(result => {
          if (token !== this._pollingToken)
            return
          const isDetail = this.currentView === 'sim-config' && this.selectedWanIndex === index
          const isMain = this.currentView === 'main'
          if (!isDetail && !isMain)
            return

          let data = result
          if (typeof result === 'string') {
            try {
              data = JSON.parse(result)
            } catch {
              return
            }
          }
          if (!data || typeof data !== 'object')
            return

          const link = this.wanLinks[index]
          if (!link)
            return

          // 模组是否被系统识别(后端通过 sysfs 判断)
          if (typeof data.moduleExist === 'boolean')
            link.moduleExist = data.moduleExist

          // 使能标志(取UCI配置): 状态列据此优先显示"已禁用", 随轮询同步以免开关链路后状态滞后
          if (data.enable !== undefined && data.enable !== null)
            link.settings.enable = data.enable === true || data.enable === 'true' || data.enable === '1' || data.enable === 1
          if (data.smsUnread !== undefined && data.smsUnread !== null)
            link.smsUnread = Number(data.smsUnread) || 0

          // 拔卡/未插卡时清除SIM相关展示字段, 避免残留的运营商/频段/信号/小区信息
          if (!data.iccid)
            this.clearSimDisplayFields(link)

          // 产品信息
          const productInfo = link.productInfo
          if (data.vendor) productInfo.vendor = data.vendor
          if (data.product) productInfo.product = data.product
          if (data.revision) productInfo.revision = data.revision
          if (data.imei) productInfo.imei = data.imei
          if (data.iccid) productInfo.iccid = data.iccid
          if (data.imsi) productInfo.imsi = data.imsi

          // sim 概要
          const sim = link.sim
          if (data.sim) sim.status = data.sim
          if (data.operator_name) sim.operator = data.operator_name
          if (data.country) sim.country = data.country
          if (data.mcc) sim.mcc = data.mcc
          if (data.mnc) sim.mnc = data.mnc

          // 网口实时状态
          const inter = link.status.interface
          if (data.up !== undefined) inter.up = !!data.up
          if (data.ip !== undefined) inter.ip = data.ip || ''
          if (data.mask !== undefined) inter.mask = data.mask || ''
          if (data.gateway !== undefined) inter.gateway = data.gateway || ''
          if (data.mac !== undefined) inter.mac = data.mac || ''
          if (data.rxBytes) inter.rxBytes = data.rxBytes
          if (data.txBytes) inter.txBytes = data.txBytes
          this.recordTrafficSample(index, data.rxBytes, data.txBytes)

          // NR/LTE频率频段信息
          if (data.freqInfo) {
            let freqInfo = data.freqInfo
            if (typeof freqInfo === 'string') {
              try {
                freqInfo = JSON.parse(freqInfo)
              } catch {
                freqInfo = null
              }
            }

            if (freqInfo) {
              const fi = link.freqInfo
              if (freqInfo.sysmode !== null && freqInfo.sysmode !== undefined)
                fi.sysmode = String(freqInfo.sysmode)

              const classes = freqInfo.class || freqInfo.classes || freqInfo.bands
              fi.class = Array.isArray(classes) ? classes : []
            }
          }

          // 5G 核心网注册状态
          {
            let c5 = data.C5GCore || data['5GCore']
            if (typeof c5 === 'string') {
              try {
                c5 = JSON.parse(c5)
              } catch {
                c5 = null
              }
            }
            if (c5) {
              if (c5.stat) link.NR_5GCore.stat = c5.stat
              if (c5.tac) link.NR_5GCore.tac = c5.tac
              if (c5.ci) link.NR_5GCore.ci = c5.ci
              if (c5.act) link.NR_5GCore.act = c5.act
            }
          }

          // CS域注册状态
          {
            let cs = data.C4GCore || data['4GCore']
            if (typeof cs === 'string') {
              try {
                cs = JSON.parse(cs)
              } catch {
                cs = null
              }
            }
            if (cs) {
              if (cs.stat) link.CS.stat = cs.stat
              if (cs.lac) link.CS.lac = cs.lac
              if (cs.ci) link.CS.ci = cs.ci
              if (cs.act) link.CS.act = cs.act
            }
          }

          // HCSQ 信号强度(优先于 monsc 中的值)
          if (data.hcsq) {
            let h = data.hcsq
            if (typeof h === 'string') {
              try {
                h = JSON.parse(h)
              } catch {
                h = null
              }
            }
            if (h) {
              const hcsq = link.status.hcsq
              if (h.sysmode) hcsq.sysmode = h.sysmode
              if (h.rsrp) hcsq.rsrp = h.rsrp
              if (h.rsrp_dbm) hcsq.rsrp_dbm = h.rsrp_dbm
              if (h.rsrq) hcsq.rsrq = h.rsrq
              if (h.rsrq_db) hcsq.rsrq_db = h.rsrq_db
              if (h.sinr) hcsq.sinr = h.sinr
              if (h.sinr_db) hcsq.sinr_db = h.sinr_db
              if (h.rssi) hcsq.rssi = h.rssi
              if (h.rssi_dbm) hcsq.rssi_dbm = h.rssi_dbm
              // HCSQ 的 sysmode 比 monsc.rat 更准
              const sysmode = String(h.sysmode).toUpperCase()
              const status = link.status
              if (sysmode.indexOf('NR') !== -1) {
                if (h.rsrp_dbm) status.nr.rsrp = String(h.rsrp_dbm) + 'dBm'
                if (h.rsrq_db) status.nr.rsrq = String(h.rsrq_db) + 'dB'
                if (h.sinr_db) status.nr.sinr = String(h.sinr_db) + 'dB'
              } else if (sysmode.indexOf('LTE') !== -1) {
                if (h.rsrp_dbm) status.lte.rsrp = String(h.rsrp_dbm) + 'dBm'
                if (h.rsrq_db) status.lte.rsrq = String(h.rsrq_db) + 'dB'
                if (h.sinr_db) status.lte.sinr = String(h.sinr_db) + 'dB'
                if (h.rssi_dbm) status.lte.rssi = String(h.rssi_dbm) + 'dBm'
              }
              if (h.sysmode) status.rat = h.sysmode
            }
          }

          // 状态时间戳
          if (data.timestamp) link.status.timestamp = data.timestamp
          if (data.now) link.status.routerTime = data.now

          // 小区信息
          if (data.monsc) {
            const monsc = data.monsc
            const status = link.status
            if (data.monsc.rat) status.rat = data.monsc.rat
            const cell = monsc.cell
            if (cell) {
              if (cell.type === 'nr') {
                if (cell.rsrp) status.nr.rsrp = cell.rsrp
                if (cell.rsrq) status.nr.rsrq = cell.rsrq
                if (cell.sinr) status.nr.sinr = cell.sinr
                if (cell.band) status.nr.band = cell.band
              } else if (cell.type === 'lte') {
                if (cell.rsrp) status.lte.rsrp = cell.rsrp
                if (cell.rsrq) status.lte.rsrq = cell.rsrq
                if (cell.sinr) status.lte.sinr = cell.sinr
                if (cell.rssi) status.lte.rssi = cell.rssi
                if (cell.band) status.lte.band = cell.band
              }
            }

            const newest = createEmptyMonsc()
            if (monsc.rat) newest.rat = monsc.rat
            if (monsc.mcc) newest.mcc = monsc.mcc
            if (monsc.mnc) newest.mnc = monsc.mnc
            if (monsc.cell) {
              if (monsc.cell.type) newest.cell.type = monsc.cell.type
              if (monsc.cell.arfcn) newest.cell.arfcn = monsc.cell.arfcn
              if (monsc.cell.scs) newest.cell.scs = monsc.cell.scs
              if (monsc.cell.cell_id) newest.cell.cell_id = monsc.cell.cell_id
              if (monsc.cell.pci) newest.cell.pci = monsc.cell.pci
              if (monsc.cell.tac) newest.cell.tac = monsc.cell.tac
              if (monsc.cell.rsrp) newest.cell.rsrp = monsc.cell.rsrp
              if (monsc.cell.rsrq) newest.cell.rsrq = monsc.cell.rsrq
              if (monsc.cell.sinr) newest.cell.sinr = monsc.cell.sinr
              if (monsc.cell.rssi) newest.cell.rssi = monsc.cell.rssi
            }
            link.monsc = newest
          } else {
            link.monsc = createEmptyMonsc()
          }

          // 邻区列表
          const monnc = createEmptyMonnc()
          if (data.monnc) {
            if (Array.isArray(data.monnc.gsm)) monnc.gsm = data.monnc.gsm
            if (Array.isArray(data.monnc.wcdma)) monnc.wcdma = data.monnc.wcdma
            if (Array.isArray(data.monnc.lte)) monnc.lte = data.monnc.lte
            if (Array.isArray(data.monnc.nr)) monnc.nr = data.monnc.nr
          }
          link.monnc = monnc

          // 自动优选小区探测状态(剩余时间/轮次/选优结果均由后端计算)
          if (data.pciAutoSelect && typeof data.pciAutoSelect === 'object') {
            const pas = data.pciAutoSelect
            link.pciAutoSelect = {
              enabled: pas.enabled === true,
              running: pas.running === true,
              remain: Number(pas.remain) || 0,
              round: Number(pas.round) || 0,
              timeout: Number(pas.timeout) || 0,
              count: Number(pas.count) || 2,
              reason: pas.reason || '',
              nr: pas.nr || null,
              lte: pas.lte || null,
              cells: Array.isArray(pas.cells) ? pas.cells : [],
              rounds: Array.isArray(pas.rounds) ? pas.rounds : []
            }
          }
        }).catch(err => {
          console.warn('getSimOverview failed for index', index, err)
        })
      })
    },
    // 查询模组配置,是从模组中通过at指令查询到的配置,并不是uci配置
    getModuleSettings(index) {
      return this.withInFlight('getModuleSettings:' + index, () => {
        const token = this._pollingToken
        const rpcIndex = this.getRpcIndex(index)
        if (rpcIndex === null)
          return
        return this.$oui.call('sim', 'getModuleSettings', { ifname: rpcIndex }).then(result => {
          if (token !== this._pollingToken)
            return
          if (this.currentView === 'sim-config' && this.selectedWanIndex !== index)
            return
          if (this.currentView !== 'sim-config' && this.currentView !== 'main')
            return

          let data = result
          if (typeof result === 'string') {
            try {
              data = JSON.parse(result)
            } catch {
              return
            }
          }
          const real = this.wanLinks[index].realSettings
          if (data.rat) real.rat = data.rat
          if (data.pdp) {
            if (data.pdp.cid) real.pdp.cid = data.pdp.cid
            if (data.pdp.pdp_type) real.pdp.pdp_type = data.pdp.pdp_type
            if (data.pdp.apn) real.pdp.apn = data.pdp.apn
            if (data.pdp.pdp_addr) real.pdp.pdp_addr = data.pdp.pdp_addr
          }
          if (data.auth) {
            if (data.auth.cid) real.auth.cid = data.auth.cid
            if (data.auth.auth_type) real.auth.auth_type = data.auth.auth_type
            if (data.auth.passwd) real.auth.passwd = data.auth.passwd
            if (data.auth.username) real.auth.username = data.auth.username
            if (data.auth.plmn) real.auth.plmn = data.auth.plmn
          }
          if (data.nrfreqlock) {
            if (data.nrfreqlock.operatetype) real.nrfreqlock.operatetype = data.nrfreqlock.operatetype
            if (data.nrfreqlock.forbid_flag) real.nrfreqlock.forbid_flag = data.nrfreqlock.forbid_flag
            if (data.nrfreqlock.num) real.nrfreqlock.num = data.nrfreqlock.num
            if (data.nrfreqlock.band) real.nrfreqlock.band = data.nrfreqlock.band
            if (data.nrfreqlock.arfcn) real.nrfreqlock.arfcn = data.nrfreqlock.arfcn
            if (data.nrfreqlock.scstype) real.nrfreqlock.scstype = data.nrfreqlock.scstype
            if (data.nrfreqlock.pci) real.nrfreqlock.pci = data.nrfreqlock.pci
          }
          if (data.ltefreqlock) {
            if (data.ltefreqlock.operatetype) real.ltefreqlock.operatetype = data.ltefreqlock.operatetype
            if (data.ltefreqlock.forbid_flag) real.ltefreqlock.forbid_flag = data.ltefreqlock.forbid_flag
            if (data.ltefreqlock.num) real.ltefreqlock.num = data.ltefreqlock.num
            if (data.ltefreqlock.band) real.ltefreqlock.band = data.ltefreqlock.band
            if (data.ltefreqlock.arfcn) real.ltefreqlock.arfcn = data.ltefreqlock.arfcn
            if (data.ltefreqlock.pci) real.ltefreqlock.pci = data.ltefreqlock.pci
          }
          // 锁频/锁小区配置应用结果(失败原因等)
          if (data.lockApply !== undefined)
            real.lockApply = data.lockApply || null
        })
      })
    },
    // 初始化所有链路的流量数据序列（填充0）
    initTrafficSeries() {
      const wanted = this.traffic.dataWanted
      this.wanLinks.forEach((_, index) => {
        if (!this.traffic.series.rx[index]) this.traffic.series.rx[index] = Array.from({ length: wanted }, () => 0)
        if (!this.traffic.series.tx[index]) this.traffic.series.tx[index] = Array.from({ length: wanted }, () => 0)
      })
    },
    // 将传入的值转换为数值，若无效则返回 null
    normalizeBytes(value) {
      if (value === null || value === undefined)
        return null
      const n = Number(value)
      return Number.isFinite(n) ? n : null
    },
    // 记录一次流量样本（根据前后两次字节数差值计算瞬时速率）
    recordTrafficSample(index, rxBytes, txBytes) {
      if (!this.trafficEnabled || this.currentView !== 'main')
        return
      const now = Date.now()
      const rx = this.normalizeBytes(rxBytes)
      const tx = this.normalizeBytes(txBytes)
      if (rx === null || tx === null)
        return
      const last = this.traffic.last[index]
      this.traffic.last[index] = { rxBytes: rx, txBytes: tx, ts: now }
      if (!last || !last.ts)
        return
      const dt = (now - last.ts) / 1000
      if (!(dt > 0))
        return
      const rxBps = (rx - last.rxBytes) / dt
      const txBps = (tx - last.txBytes) / dt
      if (!(Number.isFinite(rxBps) && Number.isFinite(txBps)))
        return
      if (!this.traffic.series.rx[index] || !this.traffic.series.tx[index])
        this.initTrafficSeries()
      this.traffic.series.rx[index].push(Math.max(0, rxBps))
      this.traffic.series.tx[index].push(Math.max(0, txBps))
      if (this.traffic.series.rx[index].length > this.traffic.dataWanted) this.traffic.series.rx[index].shift()
      if (this.traffic.series.tx[index].length > this.traffic.dataWanted) this.traffic.series.tx[index].shift()
    },
    // 每个链路用不同的颜色标识(统一使用主题语义色)
    getTrafficColor(index) {
      if (index < 0)
        return 'var(--el-text-color-secondary)'
      const colors = [
        'var(--el-color-primary)',
        'var(--el-color-success)',
        'var(--el-color-warning)',
        'var(--el-color-danger)',
        'var(--el-color-info)',
        'var(--el-text-color-secondary)'
      ]
      return colors[index % colors.length]
    },
    // 获取流量图表的线条样式（填充色、透明度、边框等）
    getTrafficLineStyle(index) {
      const color = this.getTrafficColor(index)
      return `fill:${color};fill-opacity:${this.traffic.fillOpacity};stroke:${color};stroke-width:1;stroke-linejoin:round;stroke-linecap:round`
    },
    // 判断指定方向（rx/tx）的链路是否已有流量数据序列
    hasTrafficSeries(direction, index) {
      const series = this.traffic.series && this.traffic.series[direction] && this.traffic.series[direction][index]
      return Array.isArray(series) && series.length > 0
    },
    // 获取流量图中最后一个点的 X 坐标（时间轴位置）
    getTrafficLatestX(direction, index) {
      const series = this.traffic.series && this.traffic.series[direction] && this.traffic.series[direction][index]
      if (!Array.isArray(series) || !series.length)
        return 0
      return (series.length - 1) * this.traffic.step
    },
    // 获取流量图中最后一个点的 Y 坐标（速率值映射到画布高度）
    getTrafficLatestY(direction, index) {
      const series = this.traffic.series && this.traffic.series[direction] && this.traffic.series[direction][index]
      const h = this.traffic.height
      if (!Array.isArray(series) || !series.length)
        return h
      const max = this.getTrafficMax(direction) || 1
      const v = series[series.length - 1] || 0
      const y = h - (v / max) * h
      if (!Number.isFinite(y))
        return h
      return Math.min(h, Math.max(0, y))
    },
    resolveColor(color) {
      const text = String(color || '').trim()
      const match = /^var\((--[^)]+)\)$/.exec(text)
      if (match)
        return cssVarColor(match[1], '#1f4e79')
      return text || '#1f4e79'
    },
    initTrafficCharts() {
      if (this.currentView !== 'main' || !this.$refs.trafficRxChart || !this.$refs.trafficTxChart)
        return
      if (!this._trafficCharts)
        this._trafficCharts = {}
      if (!this._trafficCharts.rx)
        this._trafficCharts.rx = echarts.init(this.$refs.trafficRxChart)
      if (!this._trafficCharts.tx)
        this._trafficCharts.tx = echarts.init(this.$refs.trafficTxChart)
      this.renderTrafficCharts()
      if (!this._trafficResizeObserver && typeof ResizeObserver !== 'undefined') {
        this._trafficResizeObserver = new ResizeObserver(() => {
          if (this._trafficCharts) {
            Object.values(this._trafficCharts).forEach(chart => chart && chart.resize())
          }
        })
        this._trafficResizeObserver.observe(this.$refs.trafficRxChart)
      }
    },
    renderTrafficCharts() {
      if (!this._trafficCharts)
        return
      ;['rx', 'tx'].forEach(direction => {
        const chart = this._trafficCharts[direction]
        if (chart)
          chart.setOption(this.buildTrafficOption(direction), { notMerge: true })
      })
    },
    buildTrafficOption(direction) {
      const textColor = cssVarColor('--el-text-color-secondary', '#6b7280')
      const splitColor = cssVarColor('--el-border-color-lighter', '#ebeef5')
      const tooltipBg = cssVarColor('--el-bg-color-overlay', '#ffffff')
      const borderColor = cssVarColor('--el-border-color-light', '#e4e7ed')
      const max = this.getTrafficMax(direction)
      const series = this.trafficEntries.map((item) => {
        const raw = (this.traffic.series[direction] && this.traffic.series[direction][item.index]) || []
        const color = this.resolveColor(this.getTrafficColor(item.index))
        const name = item.wan.settings.alias || ('WAN' + (item.index + 1))
        const values = raw.map(v => Number(v) || 0)
        const latest = values.length ? values[values.length - 1] : 0
        return {
          name,
          type: 'line',
          data: values,
          smooth: 0.35,
          showSymbol: false,
          symbol: 'circle',
          symbolSize: 5,
          lineStyle: { width: 1.5, color },
          itemStyle: { color },
          areaStyle: { color, opacity: this.traffic.fillOpacity * 0.5 },
          emphasis: { focus: 'series' },
          endLabel: {
            show: true,
            color,
            fontSize: 11,
            formatter: () => `${this.formatRateValue(latest)} ${this.formatRateUnit(latest)}`
          }
        }
      })
      return {
        animation: false,
        grid: {
          left: 12,
          right: 92,
          top: 16,
          bottom: 10,
          containLabel: true
        },
        tooltip: {
          trigger: 'axis',
          backgroundColor: tooltipBg,
          borderColor,
          textStyle: { color: cssVarColor('--el-text-color-primary', '#303133'), fontSize: 12 },
          formatter: (params) => {
            if (!params || !params.length)
              return ''
            const rows = params.map(p => {
              const v = Array.isArray(p.value) ? p.value[1] : p.value
              return `${p.marker}${p.seriesName}: ${this.formatRateValue(v)} ${this.formatRateUnit(v)}`
            })
            return rows.join('<br/>')
          }
        },
        xAxis: {
          type: 'category',
          show: false,
          boundaryGap: false,
          data: Array.from({ length: this.traffic.dataWanted }, (_, i) => i)
        },
        yAxis: {
          type: 'value',
          min: 0,
          max,
          splitNumber: 3,
          axisLine: { show: false },
          axisTick: { show: false },
          axisLabel: {
            color: textColor,
            fontSize: 11,
            formatter: value => `${this.formatRateValue(value)} ${this.formatRateUnit(value)}`
          },
          splitLine: { lineStyle: { color: splitColor, type: 'dashed' } }
        },
        series
      }
    },
    disposeTrafficCharts() {
      if (this._trafficResizeObserver) {
        this._trafficResizeObserver.disconnect()
        this._trafficResizeObserver = null
      }
      if (this._trafficCharts) {
        Object.values(this._trafficCharts).forEach(chart => chart && chart.dispose())
        this._trafficCharts = null
      }
    },
    // 获取所有链路中指定方向（rx/tx）的最大速率（字节/秒
    getTrafficMax(direction) {
      let max = 0
      this.wanLinks.forEach((_, index) => {
        const s = this.traffic.series && this.traffic.series[direction] && this.traffic.series[direction][index]
        if (!Array.isArray(s))
          return
        for (let i = 0; i < s.length; i += 1) {
          const v = s[i]
          if (v > max) max = v
        }
      })

      if (!(max > 1))
        return 1

      const bits = max * 8
      const kbit = bits / 1024
      const mbit = kbit / 1024
      const gbit = mbit / 1024

      const roundNice = (x) => {
        const v = Number(x)
        if (!(Number.isFinite(v) && v > 0))
          return 1
        const exp = Math.floor(Math.log10(v))
        const base = 10 ** exp
        const m = v / base
        const steps = [1, 2, 3, 4, 5, 6, 8, 10]
        for (let i = 0; i < steps.length; i += 1) {
          if (m <= steps[i])
            return steps[i] * base
        }
        return 10 * base
      }

      if (gbit >= 1) {
        const nice = roundNice(gbit)
        return (nice * 1024 * 1024 * 1024) / 8
      }
      if (mbit >= 1) {
        const nice = roundNice(mbit)
        return (nice * 1024 * 1024) / 8
      }
      const nice = roundNice(kbit)
      return (nice * 1024) / 8
    },
    // 获取流量图表 Y 轴标签（根据最大速率的一定比例生成）
    getTrafficLabel(direction, ratio) {
      const max = this.getTrafficMax(direction)
      return this.formatTraffic(max * ratio)
    },
    // 获取流量图表的时间范围描述文本
    getTrafficScaleText() {
      const minutes = Math.round((this.traffic.dataWanted * this.traffic.intervalSec) / 60)
      return `(${minutes}分钟, ${this.traffic.intervalSec}秒采样)`
    },
    // 对流量序列进行平滑处理（相邻5点平均）
    smoothTrafficSeries(series) {
      const n = series.length
      const out = new Array(n)
      for (let i = 0; i < n; i += 1) {
        let sum = 0
        let count = 0
        for (let j = i - 2; j <= i + 2; j += 1) {
          if (j < 0 || j >= n)
            continue
          sum += series[j]
          count += 1
        }
        out[i] = count ? (sum / count) : series[i]
      }
      return out
    },
    // 获取用于绘制 SVG 多边形（流量填充图）的点字符串
    getTrafficPoints(direction, index) {
      const series = this.traffic.series && this.traffic.series[direction] && this.traffic.series[direction][index]
      if (!Array.isArray(series) || !series.length)
        return ''
      const smooth = this.smoothTrafficSeries(series)
      const max = this.getTrafficMax(direction)
      const h = this.traffic.height
      const w = this.traffic.width
      const step = this.traffic.step
      const points = []
      for (let i = 0; i < smooth.length; i += 1) {
        const x = i * step
        const y = h - (smooth[i] / max) * h
        points.push(`${x},${y.toFixed(2)}`)
      }
      points.push(`${w},${h}`)
      points.push(`0,${h}`)
      return points.join(' ')
    },
    // 获取指定链路指定方向（rx/tx）的流量统计值（当前/峰值/平均）
    getTrafficStat(direction, index, type) {
      const series = this.traffic.series && this.traffic.series[direction] && this.traffic.series[direction][index]
      if (!Array.isArray(series) || !series.length)
        return 0
      if (type === 'cur')
        return series[series.length - 1] || 0
      if (type === 'peak') {
        let max = 0
        for (let i = 0; i < series.length; i += 1) {
          if (series[i] > max) max = series[i]
        }
        return max
      }
      let sum = 0
      for (let i = 0; i < series.length; i += 1)
        sum += series[i]
      return sum / series.length
    },
    // 获取所有链路指定方向的总流量统计值
    getTrafficTotal(direction, type) {
      let total = 0
      for (let i = 0; i < this.wanLinks.length; i += 1)
        total += this.getTrafficStat(direction, i, type)
      return total
    },
    // 格式化速率（字节/秒）为可读字符串，同时显示 bit/s 和 Byte/s
    formatTraffic(bytesPerSec) {
      const bytes = Math.max(0, Number(bytesPerSec) || 0)
      const bits = bytes * 8
      const kbit = bits / 1024
      const mbit = kbit / 1024
      const gbit = mbit / 1024
      const kby = bytes / 1024
      const mby = kby / 1024
      const gby = mby / 1024

      let biValue
      let biUnit
      if (gbit >= 1) {
        biValue = gbit
        biUnit = 'Gbit/s'
      } else if (mbit >= 1) {
        biValue = mbit
        biUnit = 'Mbit/s'
      } else {
        biValue = kbit
        biUnit = 'Kbit/s'
      }

      let byValue
      let byUnit
      if (gby >= 1) {
        byValue = gby
        byUnit = 'GB/s'
      } else if (mby >= 1) {
        byValue = mby
        byUnit = 'MB/s'
      } else {
        byValue = kby
        byUnit = 'KB/s'
      }

      return `${biValue.toFixed(2)} ${biUnit} (${byValue.toFixed(2)} ${byUnit})`
    },
    // 计算速率值及其单位（仅返回数值和单位对象）
    calcRate(bytesPerSec) {
      const bytes = Math.max(0, Number(bytesPerSec) || 0)
      const bits = bytes * 8
      const kbit = bits / 1024
      const mbit = kbit / 1024
      const gbit = mbit / 1024
      if (gbit >= 1)
        return { value: gbit, unit: 'Gbit/s' }
      if (mbit >= 1)
        return { value: mbit, unit: 'Mbit/s' }
      return { value: kbit, unit: 'Kbit/s' }
    },
    formatRateValue(bytesPerSec) {
      return this.calcRate(bytesPerSec).value.toFixed(2)
    },
    formatRateUnit(bytesPerSec) {
      return this.calcRate(bytesPerSec).unit
    },
    // 计算百分比（用于流量占比显示）
    formatPercent(value, total) {
      const v = Number(value)
      const t = Number(total)
      if (!(Number.isFinite(v) && Number.isFinite(t)) || t <= 0)
        return '-'
      const p = Math.round((v / t) * 100)
      return `${Math.min(100, Math.max(0, p))}%`
    },
    getInterfaceBytes(index, dir) {
      const link = this.wanLinks && this.wanLinks[index]
      const inter = link && link.status && link.status.interface
      const raw = dir === 'tx' ? (inter && inter.txBytes) : (inter && inter.rxBytes)
      const n = Number(raw)
      return Number.isFinite(n) ? n : null
    },
    getInterfaceBytesTotal(dir) {
      let total = 0
      let has = false
      for (let i = 0; i < this.wanLinks.length; i += 1) {
        const v = this.getInterfaceBytes(i, dir)
        if (v === null)
          continue
        total += v
        has = true
      }
      return has ? total : null
    },
    // 将字节数格式化为带单位的人类可读字符串（B, KB, MB, GB, TB）
    formatBytes(bytes) {
      const r = this.calcBytes(bytes)
      return r ? `${r.value} ${r.unit}` : '-'
    },
    calcBytes(bytes) {
      const n = Number(bytes)
      if (!Number.isFinite(n) || n < 0)
        return null
      const units = ['B', 'KB', 'MB', 'GB', 'TB']
      let v = n
      let u = 0
      while (v >= 1024 && u < units.length - 1) {
        v /= 1024
        u += 1
      }
      const digits = u === 0 ? 0 : 2
      return { value: v.toFixed(digits), unit: units[u] }
    },
    formatBytesValue(bytes) {
      const r = this.calcBytes(bytes)
      return r ? r.value : '-'
    },
    formatBytesUnit(bytes) {
      const r = this.calcBytes(bytes)
      return r ? r.unit : ''
    },
    // 判断SIM卡是否未插入(拔卡/未识别)
    isSimMissing(link) {
      if (!link)
        return false
      const status = String((link.sim && link.sim.status) || '').toLowerCase()
      if (status.includes('not inserted') || status.includes('sim removed'))
        return true
      const iccid = String((link.productInfo && link.productInfo.iccid) || '').trim()
      return iccid === '' || iccid === '-'
    },
    // 清除SIM相关展示字段(拔卡后避免残留运营商/频段/信号/小区信息)
    clearSimDisplayFields(link) {
      if (!link)
        return
      const productInfo = link.productInfo
      productInfo.iccid = ''
      productInfo.imsi = ''
      const sim = link.sim
      sim.operator = ''
      sim.country = ''
      sim.mcc = ''
      sim.mnc = ''
      link.freqInfo = { sysmode: '', class: [] }
      link.monsc = createEmptyMonsc()
      link.monnc = createEmptyMonnc()
      const status = link.status
      status.rat = ''
      status.nr = { rsrp: '', rsrq: '', sinr: '', band: '' }
      status.lte = { rsrp: '', rsrq: '', sinr: '', rssi: '', band: '' }
      status.hcsq = {
        sysmode: '',
        rsrp: '',
        rsrp_dbm: '',
        rsrq: '',
        rsrq_db: '',
        sinr: '',
        sinr_db: '',
        rssi: '',
        rssi_dbm: ''
      }
    },
    // 获取链路状态文本（组合 NR 和 LTE 注册状态）
    getStatusText(index) {
      const link = this.wanLinks[index]
      if (!link)
        return ''

      // 检查是否使能
      if (link.settings && !link.settings.enable)
        return '已禁用'

      // 检查模组是否被系统识别(未安装模组或模组未上电)
      if (link.moduleExist === false)
        return '模组不存在'

      // 检查是否插卡（SIM状态为未插卡/被移除, 或 ICCID 为空）
      if (this.isSimMissing(link))
        return '未插卡'

      // 检查信号强度是否无服务
      if ((link.status && link.status.hcsq && link.status.hcsq.sysmode) === 'NOSERVICE')
        return '无服务'

      // 检查RSRP信号强度, 将信号强度描述拼接到后面返回的信息中
      let rsrpLabel = ''
      const rsrp = this.getRsrpText(index)
      if (rsrp && rsrp !== '-') {
        const lvl = this.getRsrpLevel(index)
        const labels = { 4: '信号极好', 3: '信号良好', 2: '信号一般', 1: '信号差' }
        rsrpLabel = labels[lvl] || ''
      }

      // 有 IP 即为在线
      const ip = link.status && link.status.interface && link.status.interface.ip
      if (ip && ip !== '-' && ip !== '')
        return rsrpLabel ? '在线 ' + rsrpLabel : '在线'

      // 无 IP 时检查 SIM 卡状态
      const simStatus = link.sim && link.sim.status
      if (simStatus && simStatus !== '' && !simStatus.toLowerCase().includes('not'))
        return '拨号中...'

      // 离线时拼接 NR/LTE 注册状态
      let stat = '离线: '
      const nrStat = link.NR_5GCore && link.NR_5GCore.stat
      const csStat = link.CS && link.CS.stat
      if (nrStat && nrStat !== '')
        stat = stat + 'NR' + nrStat
      if (csStat && csStat !== '') {
        if (nrStat && nrStat !== '')
          stat = stat + ' | '
        stat = stat + 'LTE' + csStat
      }
      return stat
    },
    // 从UCI配置文件/etc/config/sim中查询配置
    getSimSettings(index) {
      const rpcIndex = this.getRpcIndex(index)
      if (rpcIndex === null)
        return Promise.resolve()
      return this.$oui.call('sim', 'getSimUciSettings', { ifname: rpcIndex }).then(result => {
        let data = result
        if (typeof result === 'string') {
          try {
            data = JSON.parse(result)
          } catch {
            return
          }
        }
        const settings = this.wanLinks[index].settings

        if (data.alias) settings.alias = data.alias
        if (data.enable) settings.enable = data.enable === '1' || data.enable === 'true' || data.enable === 1 || data.enable === true
        if (data.usb) settings.usb = data.usb
        if (data.node) settings.node = data.node
        if (data.interface && !String(data.interface).startsWith('/dev/')) settings.interface = data.interface
        if (data.band) settings.band = data.band
        if (data.nrBandLock !== undefined) settings.nrBandLock = data.nrBandLock
        if (data.lteBandLock !== undefined) settings.lteBandLock = data.lteBandLock
        if (data.pci) settings.pcid = data.pci
        if (data.nrPciLockEnable) settings.nrPciLockEnable = data.nrPciLockEnable
        // 从UCI列表重建 nr_pci.items
        const nrPciPcidList = Array.isArray(data.nrPciPcid) ? data.nrPciPcid : (data.nrPciPcid ? [data.nrPciPcid] : [])
        const nrPciBandList = Array.isArray(data.nrPciBand) ? data.nrPciBand : (data.nrPciBand ? [data.nrPciBand] : [])
        const nrPciFreqList = Array.isArray(data.nrPciFreq) ? data.nrPciFreq : (data.nrPciFreq ? [data.nrPciFreq] : [])
        const nrPciScsList = Array.isArray(data.nrPciScs) ? data.nrPciScs : (data.nrPciScs ? [data.nrPciScs] : [])
        if (nrPciPcidList.length) {
          settings.nr_pci = {
            enabled: data.nrPciLockEnable === 'locked',
            reSelEnabled: true,
            items: nrPciPcidList.map((pcid, i) => ({
              enabled: true,
              pcid: pcid || '',
              band: nrPciBandList[i] || '',
              freq: nrPciFreqList[i] || '',
              scs: nrPciScsList[i] || ''
            }))
          }
        }
        if (data.ltePciLockEnable) settings.ltePciLockEnable = data.ltePciLockEnable
        // 从UCI列表重建 lte_pci.items
        const ltePciPcidList = Array.isArray(data.ltePciPcid) ? data.ltePciPcid : (data.ltePciPcid ? [data.ltePciPcid] : [])
        const ltePciBandList = Array.isArray(data.ltePciBand) ? data.ltePciBand : (data.ltePciBand ? [data.ltePciBand] : [])
        const ltePciFreqList = Array.isArray(data.ltePciFreq) ? data.ltePciFreq : (data.ltePciFreq ? [data.ltePciFreq] : [])
        if (ltePciPcidList.length) {
          settings.lte_pci = {
            enabled: data.ltePciLockEnable === 'locked',
            reSelEnabled: true,
            items: ltePciPcidList.map((pcid, i) => ({
              enabled: true,
              pcid: pcid || '',
              band: ltePciBandList[i] || '',
              freq: ltePciFreqList[i] || ''
            }))
          }
        }
        if (data.net) settings.net = data.net
        if (data.apn) settings.apn = data.apn
        if (data.auth) settings.auth = data.auth
        if (data.user) settings.username = data.user
        if (data.passwd) settings.password = data.passwd
        if (data.dhcpRangeStart) settings.dhcpRanageStart = data.dhcpRangeStart
        if (data.dhcpRangeEnd) settings.dhcpRanageEnd = data.dhcpRangeEnd
        if (data.dhcpRangeMask) settings.dhcpRanageMask = data.dhcpRangeMask
        if (data.dhcpRangeGateway) settings.dhcpRanageGateway = data.dhcpRangeGateway
        // 自动优选小区配置: pciAutoSelect=1 表示启用自动优选小区
        if (data.pciAutoSelect !== undefined) settings.pciAutoSelect = data.pciAutoSelect
        if (data.pciAutoSelectTimeout !== undefined) settings.pciAutoSelectTimeout = data.pciAutoSelectTimeout
        if (data.pciAutoSelectCount !== undefined) settings.pciAutoSelectCount = data.pciAutoSelectCount
        if (data.pciAutoSelectExclude !== undefined) settings.pciAutoSelectExclude = data.pciAutoSelectExclude
        // 网络探测地址: detectionHosts 为已启用地址(tracker-sim 探测用), detectionHostsDisabled 为未启用地址
        if (data.detectionHosts !== undefined) settings.detectionHosts = data.detectionHosts
        if (data.detectionHostsDisabled !== undefined) settings.detectionHostsDisabled = data.detectionHostsDisabled
      })
    },
    // 从freqInfo中解析出频段信息
    getRealBandTypeText(index) {
      const link = this.wanLinks[index]
      const fi = link && link.freqInfo
      if (!fi)
        return '-'

      const sysmode = String(fi.sysmode ?? '').trim().toUpperCase()
      let isNr = false
      let isLte = false

      if (sysmode.includes('NR')) {
        isNr = true
      } else if (sysmode.includes('LTE')) {
        isLte = true
      } else if (sysmode === '7') {
        isNr = true
      } else if (sysmode === '3') {
        isLte = true
      }

      if (!isNr && !isLte) {
        const rat = String(link?.status?.rat ?? '').toUpperCase()
        if (rat.includes('LTE'))
          isLte = true
        else if (rat.includes('NR'))
          isNr = true
      }

      if (!isNr && !isLte)
        return '-'

      const list = Array.isArray(fi.class) ? fi.class : []
      const seen = new Set()
      const prefix = isNr ? 'n' : 'b'
      const bands = []

      for (const item of list) {
        const bandClass = item && item.band_class !== null && item.band_class !== undefined ? String(item.band_class).trim() : ''
        if (!bandClass)
          continue
        if (seen.has(bandClass))
          continue
        seen.add(bandClass)
        bands.push(prefix + bandClass)
      }

      return bands.join(' ')
    },
    // 获取当前链路的 RSRP 值（优先取 NR，若无则取 LTE）
    getRsrpText(index) {
      const link = this.wanLinks[index]
      if (!link || !link.status)
        return '-'

      const nr = link.status.nr && link.status.nr.rsrp !== null && link.status.nr.rsrp !== undefined ? String(link.status.nr.rsrp).trim() : ''
      const lte = link.status.lte && link.status.lte.rsrp !== null && link.status.lte.rsrp !== undefined ? String(link.status.lte.rsrp).trim() : ''

      const nrNum = Number(nr)
      const hasNr = nr !== '' && Number.isFinite(nrNum) && nrNum !== 0
      if (hasNr)
        return nr

      return lte !== '' ? lte : '-'
    },
    getRsrpLevel(index) {
      const text = this.getRsrpText(index)
      if (text === '-' || text === '')
        return 0
      const n = parseFloat(text)
      if (!Number.isFinite(n) || n >= 0)
        return 0
      if (n >= -80) return 4
      if (n >= -90) return 3
      if (n >= -100) return 2
      return 1
    },
    // SIM 配置保存成功: 立即刷新实时状态与模组锁状态;
    // 保存可能触发重新拨号及 tracker-sim 重启, 2 秒一次持续补刷 30 秒, 确保状态文件更新后尽快显示
    handleSimConfigSaved() {
      const index = this.selectedWanIndex
      if (index === null || index === undefined)
        return
      if (this._simSavedRefreshTimer) {
        clearInterval(this._simSavedRefreshTimer)
        this._simSavedRefreshTimer = null
      }
      const refresh = () => {
        if (this.currentView !== 'sim-config' || this.selectedWanIndex !== index)
          return false
        this.getModuleSettings(index)
        this.getSimOverview(index)
        return true
      }
      refresh()
      let ticks = 0
      this._simSavedRefreshTimer = setInterval(() => {
        ticks++
        if (!refresh() || ticks >= 15) {
          clearInterval(this._simSavedRefreshTimer)
          this._simSavedRefreshTimer = null
        }
      }, 2000)
    },
    // 切换到WAN配置页面
    editSubWan(wan, index) {
      this.selectedWan = wan
      this.selectedWanIndex = index
      this.currentView = wan && wan.kind === 'sim' ? 'sim-config' : 'wan-config'
      this.writeQuery(this.currentView, index)
      this.updateWanPortStatePolling()
    },
    // 返回主页面
    goBackToMain(payload) {
      this.currentView = 'main'
      this.selectedWan = null
      this.selectedWanIndex = null
      this.writeQuery('main')
      this.updateWanPortStatePolling()
      this.$nextTick(() => {
        if (this.$el) {
          this.$el.scrollIntoView({ block: 'start', behavior: 'instant' })
        }
      })
      if (payload && payload.refresh) {
        this.loading = true
        this.loadAvailWanLinks().then(() => {
          this.initTrafficSeries()
          const simPromises = this.wanLinks.map((_, index) => this.getSimSettings(index).catch(() => {}))
          Promise.all(simPromises).then(() => {
            this.loading = false
          })
          this.fetchWanPortStatesOnce()
          this.updatePolling()
        }).catch(() => this.loading = false)
      }
    }
  },
  created() {
    this.bootstrap().then(() => {
      this.restoreFromQuery()
    })
  },
  beforeUnmount() {
    this.stopWanPortStatePolling()
    this.disposeTrafficCharts()
    if (this._simSavedRefreshTimer) {
      clearInterval(this._simSavedRefreshTimer)
      this._simSavedRefreshTimer = null
    }
  }
}
</script>

<style scoped>
.wan-group + .wan-group {
  margin-top: var(--oui-space-4);
  padding-top: var(--oui-space-4);
  border-top: var(--oui-border);
}

.wan-group-header {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--oui-space-3);
  margin-bottom: var(--oui-space-2);
}

.wan-group-title {
  color: var(--oui-text-1);
  font-size: var(--oui-font-section);
  font-weight: 600;
}

.wan-table-scroll {
  overflow-x: auto;
}

.wan-table {
  min-width: 960px;
}

.wan-table-row {
  display: grid;
  column-gap: var(--oui-space-3);
  align-items: center;
  padding: var(--oui-space-3);
  border-bottom: 1px solid var(--el-border-color-extra-light);
  color: var(--oui-text-2);
  font-size: var(--oui-font-body);
}

.wan-table > .wan-table-row:last-child {
  border-bottom: 0;
}

.wan-table-row-sim {
  grid-template-columns:
    40px minmax(120px, 1.1fr) minmax(96px, 0.9fr) minmax(130px, 1.1fr)
    minmax(96px, 0.9fr) minmax(96px, 0.9fr) minmax(120px, 1fr) minmax(160px, 1.4fr) 18px;
}

.wan-table-row-port {
  grid-template-columns:
    40px minmax(140px, 1.2fr) minmax(120px, 1fr) minmax(120px, 1fr) minmax(160px, 1.4fr) 18px;
}

.wan-table-head {
  padding-top: var(--oui-space-2);
  padding-bottom: var(--oui-space-2);
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  font-weight: 500;
}

.wan-table-row-clickable {
  cursor: pointer;
  transition: background-color 0.2s;
}

.wan-table-row-clickable:hover {
  background-color: var(--el-fill-color-lighter);
}

.wan-cell-leading {
  display: flex;
  align-items: center;
  justify-content: center;
}

.wan-cell {
  min-width: 0;
  overflow: hidden;
  color: var(--oui-text-2);
  font-size: var(--oui-font-body);
  text-overflow: ellipsis;
  white-space: nowrap;
}

.wan-cell-name {
  color: var(--oui-text-1);
  font-weight: 500;
}

.sms-new-tag {
  display: inline-flex;
  align-items: center;
  height: 18px;
  margin-left: 6px;
  padding: 0 6px;
  border-radius: 9px;
  background: var(--el-color-danger-light-9);
  color: var(--el-color-danger);
  font-size: 11px;
  font-weight: 600;
  line-height: 18px;
  vertical-align: middle;
  white-space: nowrap;
}

.wan-signal-cell {
  display: flex;
  align-items: center;
  gap: var(--oui-space-1);
}

.wan-rsrp {
  color: var(--oui-text-2);
}

.wan-rsrp.is-weak {
  color: var(--el-color-danger);
}

.wan-status-cell {
  display: flex;
  align-items: center;
  min-width: 0;
}

.wan-status-cell .oui-status {
  min-width: 0;
  overflow: hidden;
  text-overflow: ellipsis;
}

.traffic-title {
  margin-bottom: var(--oui-space-2);
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  font-weight: 600;
}

.traffic-refresh-btn {
  height: 28px;
  padding: 0 var(--oui-space-3);
  border: var(--oui-border);
  border-radius: var(--oui-radius-sm);
  background: var(--el-bg-color);
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
  cursor: pointer;
}

.traffic-refresh-btn:hover {
  background: var(--el-fill-color-light);
  color: var(--oui-text-1);
}

.traffic-panes {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--oui-space-4);
}

.traffic-pane {
  min-width: 0;
}

.traffic-chart {
  width: 100%;
  overflow: hidden;
  border: var(--oui-border);
  border-radius: var(--oui-radius);
  background: transparent;
}

.traffic-echart {
  width: 100%;
  height: 240px;
}

.traffic-scale {
  margin-top: var(--oui-space-2);
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  text-align: right;
}

.traffic-legend {
  margin-top: var(--oui-space-5);
}

.traffic-legend-scroll {
  overflow-x: auto;
}

.traffic-legend-table {
  min-width: 760px;
  overflow: hidden;
  border: var(--oui-border);
  border-radius: var(--oui-radius);
}

.traffic-legend-row {
  display: grid;
  grid-template-columns: minmax(150px, 1.2fr) repeat(4, minmax(120px, 1fr));
  gap: var(--oui-space-3);
  align-items: center;
  padding: 10px var(--oui-space-4);
  border-top: 1px solid var(--el-border-color-extra-light);
  font-size: var(--oui-font-caption);
  line-height: 1.5;
}

.traffic-legend-row:first-child {
  border-top: 0;
}

.traffic-legend-head {
  background: var(--el-fill-color-light);
  color: var(--oui-text-3);
  font-weight: 500;
}

.traffic-legend-name {
  display: flex;
  align-items: center;
  gap: var(--oui-space-2);
  min-width: 0;
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  font-weight: 600;
}

.traffic-legend-head .traffic-legend-name {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  font-weight: 500;
}

.traffic-legend-dot {
  flex: none;
  width: 8px;
  height: 8px;
  border-radius: var(--oui-radius-full);
}

.traffic-legend-value {
  min-width: 0;
  overflow: hidden;
  color: var(--oui-text-1);
  text-overflow: ellipsis;
  white-space: nowrap;
}

.traffic-legend-pct {
  margin-left: 6px;
  color: var(--oui-text-3);
}

@media (max-width: 1024px) {
  .traffic-panes {
    grid-template-columns: 1fr;
  }
}

@media (max-width: 768px) {
  .traffic-svg {
    height: 200px;
  }
}

.wan-row-icon {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 28px;
  height: 28px;
  border-radius: var(--oui-radius);
  font-size: 17px;
}

.wan-row-icon.is-sim {
  background: var(--el-color-success-light-9);
  color: var(--el-color-success);
}

.wan-row-icon.is-wan {
  background: var(--el-color-info-light-9);
  color: var(--el-color-info);
}

.wan-arrow {
  color: var(--oui-text-3);
  font-size: var(--oui-font-section);
  text-align: center;
}

.wan-signal-icon {
  flex: none;
  color: var(--el-fill-color-dark);
  font-size: 15px;
}

.wan-signal-icon.is-active {
  color: var(--el-color-success);
}

.wan-signal-icon.is-weak {
  color: var(--el-color-danger);
}

.loading-overlay {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  min-height: 160px;
  padding: var(--oui-space-6) 0;
  color: var(--oui-text-3);
}

.loading-spinner {
  display: inline-block;
  width: 28px;
  height: 28px;
  border: 2px solid var(--el-border-color);
  border-top-color: var(--el-color-primary);
  border-radius: var(--oui-radius-full);
  animation: spin 0.8s linear infinite;
}

.loading-text {
  margin-top: var(--oui-space-3);
  font-size: var(--oui-font-caption);
}

@keyframes spin {
  from { transform: rotate(0deg); }
  to { transform: rotate(360deg); }
}

</style>

<i18n src="./locale.json"/>
