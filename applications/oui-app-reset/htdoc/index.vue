<template>
  <div class="oui-page">
    <div class="oui-page-header">
      <div class="oui-page-heading">
        <h1 class="oui-page-title">{{ $t('Reset to defaults') }}</h1>
        <div class="oui-page-desc">{{ $t('Reset summary') }}</div>
      </div>
    </div>

    <div class="reset-danger">
      <div class="reset-danger-head">
        <el-icon><WarningFilled /></el-icon>
        <span>{{ $t('Danger zone') }}</span>
      </div>
      <div class="reset-danger-body">
        <p class="reset-danger-text">{{ $t('Reset description') }}</p>
        <el-button type="danger" @click="doReset">{{ $t('Perform reset') }}</el-button>
      </div>
    </div>
  </div>
</template>

<script>
export default {
  methods: {
    doReset() {
      this.$confirm(this.$t('ResettConfirm') + '?', this.$t('Reset to defaults'), {
        type: 'warning'
      }).then(() => {
        this.$oui.call('system', 'reset').then(() => {
          const loading = this.$loading({
            lock: true,
            text: this.$t('Resetting') + '...',
            background: 'rgba(0, 0, 0, 0.7)'
          })

          this.$oui.reconnect().then(() => {
            loading.close()
            // 设备已重启, 整页刷新以重新加载前端资源与状态
            this.$router.replace('/login').finally(() => window.location.reload())
          })
        })
      })
    }
  }
}
</script>

<style scoped>
.reset-danger {
  border: 1px solid var(--el-color-danger-light-7);
  border-radius: var(--oui-radius-card);
  background: var(--el-color-danger-light-9);
  overflow: hidden;
}

.reset-danger-head {
  display: flex;
  align-items: center;
  gap: var(--oui-space-2);
  padding: var(--oui-space-3) var(--oui-space-4);
  border-bottom: 1px solid var(--el-color-danger-light-7);
  color: var(--el-color-danger);
  font-size: var(--oui-font-section);
  font-weight: 600;
}

.reset-danger-body {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--oui-space-4);
  padding: var(--oui-space-4);
}

.reset-danger-text {
  margin: 0;
  color: var(--oui-text-2);
  font-size: var(--oui-font-body);
  line-height: 1.6;
}

@media (max-width: 768px) {
  .reset-danger-body {
    flex-direction: column;
    align-items: flex-start;
  }
}
</style>

<i18n src="./locale.json"/>
