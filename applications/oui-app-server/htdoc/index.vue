<template>
  <div class="oui-page">
    <div class="oui-page-header">
      <div class="oui-page-heading">
        <h1 class="oui-page-title">{{ $t('Mode') }}</h1>
      </div>
    </div>

    <!-- 工作模式: 单卡模式 / 聚合模式 / 负载均衡 -->
    <div class="mode-toolbar">
      <el-radio-group
        :model-value="workMode"
        :disabled="!workModeReady"
        class="mode-switch"
        @change="selectWorkMode"
      >
        <el-radio-button
          v-for="option in modeOptions"
          :key="option.value"
          :value="option.value"
        >
          {{ option.label }}
        </el-radio-button>
      </el-radio-group>
    </div>

    <!-- 单卡模式 -->
    <ModeSingle v-if="workModeReady && workMode === 'single'" :page-active="pageActive" />
    <!-- 负载均衡模式 -->
    <ModeBalance v-if="workModeReady && workMode === 'balance'" :page-active="pageActive" />
    <!-- 聚合模式 -->
    <ModeAggregate
      v-if="workModeReady && workMode === 'aggregate'"
      :page-active="pageActive"
    />
  </div>
</template>


<script>
import ModeAggregate from './ModeAggregate.vue'
import ModeBalance from './ModeBalance.vue'
import ModeSingle from './ModeSingle.vue'

export default {
  name: 'ServerConfig',
  components: {
    ModeAggregate,
    ModeBalance,
    ModeSingle
  },
  data() {
    return {
      workMode: '',
      workModeReady: false,
      pageActive: false,
      stopped: true
    }
  },
  computed: {
    modeOptions() {
      return [
        { label: this.$t('单卡模式'), value: 'single' },
        { label: this.$t('聚合模式'), value: 'aggregate' },
        { label: this.$t('负载均衡'), value: 'balance' }
      ]
    }
  },
  created() {
  },
  mounted() {
    this.runAfterFirstFrame(() => {
      this.startAll()
    })
  },
  activated() {
    if (!this.stopped)
      return
    this.runAfterFirstFrame(() => {
      this.startAll()
    })
  },
  deactivated() {
    this.stopAll()
  },
  beforeUnmount() {
    this.stopAll()
  },
  beforeRouteLeave(to, from, next) {
    this.stopAll()
    next()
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
      this.stopped = false
      this.workModeReady = false
      this.workMode = ''
      this.pageActive = true
      this.fetchWorkMode().finally(() => {
        if (this.stopped)
          return
        this.workModeReady = true
      })
    },
    stopAll() {
      this.stopped = true
      this.pageActive = false
    },
    // 把后端返回的工作模组字段归一化处理
    normalizeWorkMode(rawMode) {
      const mode = String(rawMode || '').trim().toLowerCase()
      if (mode === 'single' || mode === 'aggregate' || mode === 'balance')
        return mode
      if (mode.includes('agg'))
        return 'aggregate'
      if (mode.includes('bal') || mode.includes('load'))
        return 'balance'
      return 'single'
    },
    // 获取工作模式
    fetchWorkMode() {
      return this.$oui.call('mode', 'getMode').then((mode) => {
        if (this.stopped)
          return
        const normalized = this.normalizeWorkMode(mode)
        this.workMode = normalized
      })
    },
    // 设置工作模式
    async selectWorkMode(value) {
      if (!this.workModeReady || this.workMode === value)
        return

      const canLeave = await this.$oui.confirmUnsaved()

      if (!canLeave)
        return

      this.workMode = value
      this.handleWorkModeChange()
    },
    handleWorkModeChange() {
      return
    }
  }
}

</script>

<style scoped>
.mode-toolbar {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
}

.mode-switch {
  flex-wrap: wrap;
}
</style>

<i18n src="./locale.json"/>
