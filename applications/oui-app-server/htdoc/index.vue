<template>
  <div class="oui-page">
    <div class="oui-page-header">
      <div class="oui-page-heading">
        <h1 class="oui-page-title">{{ $t('Mode') }}</h1>
        <div class="oui-page-desc">选择设备的工作模式，不同模式对应不同的链路转发策略。</div>
      </div>
    </div>

    <!-- 工作模式: 单卡模式 / 聚合模式 / 负载均衡 -->
    <div class="mode-toolbar">
      <div class="mode-switch" role="group">
        <el-button
          v-for="option in modeOptions"
          :key="option.value"
          class="mode-switch-btn"
          :class="{ 'is-active': workMode === option.value }"
          :disabled="!workModeReady"
          :aria-pressed="workMode === option.value"
          @click="selectWorkMode(option.value)"
        >
          {{ option.label }}
        </el-button>
      </div>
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
  display: inline-flex;
  flex-wrap: wrap;
  gap: 2px;
  padding: 2px;
  border: 1px solid var(--el-border-color);
  border-radius: var(--oui-radius);
  background: var(--el-fill-color-light);
}

.mode-switch :deep(.el-button) {
  height: 30px;
  margin: 0;
  padding: 0 14px;
  border: 0;
  border-radius: var(--oui-radius-sm);
  background: transparent;
  color: var(--el-text-color-regular);
  font-size: var(--oui-font-body);
  box-shadow: none;
}

.mode-switch :deep(.el-button:hover) {
  background: var(--el-fill-color);
  color: var(--el-text-color-primary);
}

.mode-switch :deep(.el-button.is-active) {
  background: var(--el-bg-color);
  color: var(--el-color-primary);
  font-weight: 600;
}
</style>

<i18n src="./locale.json"/>
