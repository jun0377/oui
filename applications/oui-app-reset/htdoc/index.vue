<template>
  <div class="oui-page">
    <div class="oui-page-header">
      <div class="oui-page-heading">
        <h1 class="oui-page-title">{{ $t('Reset to defaults') }}</h1>
      </div>
    </div>

    <div class="reset-danger">
      <el-alert
        type="error"
        :closable="false"
        show-icon
        :title="$t('Danger zone')"
        :description="$t('Reset description')"
      />
      <div class="oui-actionbar">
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
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-4);
}
</style>

<i18n src="./locale.json"/>
