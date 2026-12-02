<template>
  <div class="notfound">
    <div class="notfound-code">404</div>
    <div class="notfound-title">Page not found</div>
    <div class="notfound-desc">The page you are looking for does not exist or has been moved.</div>
    <el-button type="primary" @click="$router.push('/home')">Back to home</el-button>
  </div>
</template>

<style scoped>
.notfound {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: var(--oui-space-3);
  min-height: 60vh;
  padding: var(--oui-space-6);
  text-align: center;
}

.notfound-code {
  color: var(--el-color-primary);
  font-size: 48px;
  font-weight: 700;
  line-height: 1;
}

.notfound-title {
  color: var(--oui-text-1);
  font-size: var(--oui-font-page-title);
  font-weight: 600;
}

.notfound-desc {
  max-width: 420px;
  color: var(--oui-text-3);
  font-size: var(--oui-font-body);
  line-height: 1.6;
}
</style>
