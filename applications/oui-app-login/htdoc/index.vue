<template>
  <div class="login-page">
    <aside class="login-panel">
      <div class="panel-brand">
        <img class="panel-logo" :src="logoUrl" alt="">
        <span class="panel-brand-name">元宇数科</span>
      </div>

      <div class="panel-main">
        <div class="panel-heading">
          <div class="panel-title">MP-Router</div>
          <p class="panel-sub">{{ $t('Login panel subtitle') }}</p>
        </div>

        <ul class="panel-features">
          <li class="panel-feature">
            <span class="panel-feature-icon"><el-icon :size="16"><Connection /></el-icon></span>
            <span>{{ $t('Login feature aggregate') }}</span>
          </li>
          <li class="panel-feature">
            <span class="panel-feature-icon"><el-icon :size="16"><Switch /></el-icon></span>
            <span>{{ $t('Login feature failover') }}</span>
          </li>
          <li class="panel-feature">
            <span class="panel-feature-icon"><el-icon :size="16"><Monitor /></el-icon></span>
            <span>{{ $t('Login feature manage') }}</span>
          </li>
        </ul>
      </div>

      <svg class="panel-art" viewBox="0 0 520 360" fill="none" aria-hidden="true">
        <g class="art-links">
          <path d="M24 48 C180 48 196 180 340 180"/>
          <path d="M24 108 C160 108 204 180 340 180"/>
          <path d="M24 252 C160 252 204 180 340 180"/>
          <path d="M24 312 C180 312 196 180 340 180"/>
          <path class="art-out" d="M340 180 L512 180"/>
        </g>
        <g class="art-flows">
          <path d="M24 48 C180 48 196 180 340 180"/>
          <path d="M24 108 C160 108 204 180 340 180"/>
          <path d="M24 252 C160 252 204 180 340 180"/>
          <path d="M24 312 C180 312 196 180 340 180"/>
          <path d="M340 180 L512 180"/>
        </g>
        <g class="art-nodes">
          <circle class="art-ring" cx="340" cy="180" r="52"/>
          <circle class="art-ring art-ring-inner" cx="340" cy="180" r="28"/>
          <circle class="art-dot art-dot-main" cx="340" cy="180" r="5"/>
          <circle class="art-dot" cx="24" cy="48" r="3.5"/>
          <circle class="art-dot" cx="24" cy="108" r="3.5"/>
          <circle class="art-dot" cx="24" cy="252" r="3.5"/>
          <circle class="art-dot" cx="24" cy="312" r="3.5"/>
          <circle class="art-dot" cx="512" cy="180" r="3.5"/>
        </g>
      </svg>

      <div class="panel-foot">Copyright © {{ currentYear }} 元宇数科</div>
    </aside>

    <main class="login-main">
      <div class="login-mobile-brand">
        <img class="login-mobile-logo" :src="logoUrl" alt="">
        <span class="login-mobile-name">元宇数科</span>
        <span class="login-mobile-product">MP-Router</span>
      </div>

      <section class="login-card" :class="{ 'is-shaking': shake }" @animationend="shake = false">
        <div class="login-card-head">
          <h1 class="login-card-title">{{ $t('Login title') }}</h1>
          <p class="login-card-desc">{{ $t('Login subtitle') }}</p>
        </div>

        <el-form ref="form" :model="formValue" :rules="rules" label-position="top" class="login-form">
          <el-form-item :label="$t('Username')" prop="username">
            <el-input
              ref="usernameInput"
              v-model="formValue.username"
              prefix-icon="user"
              :placeholder="$t('Login username placeholder')"
              autocomplete="username"
              @keyup.enter="login"
            />
          </el-form-item>

          <el-form-item :label="$t('Password')" prop="password">
            <el-input
              type="password"
              v-model="formValue.password"
              prefix-icon="lock"
              :placeholder="$t('Login password placeholder')"
              autocomplete="current-password"
              show-password
              @keyup.enter="login"
            />
          </el-form-item>

          <div class="login-options">
            <el-checkbox v-model="remember">{{ $t('Remember username') }}</el-checkbox>
          </div>

          <div v-if="loginError" class="login-error" role="alert">
            <el-icon :size="15"><WarningFilled /></el-icon>
            <span>{{ loginError }}</span>
          </div>

          <el-form-item class="login-actions">
            <el-button type="primary" :loading="loading" class="login-button" @click="login">
              {{ loading ? $t('Logging in') : $t('Login') }}
            </el-button>
          </el-form-item>
        </el-form>
      </section>

      <div class="login-mobile-foot">Copyright © {{ currentYear }} 元宇数科</div>
    </main>
  </div>
</template>

<script>
import logoUrl from './logo.js'

export default {
  data() {
    return {
      logoUrl,
      isDesktop: window.matchMedia('(min-width: 961px)').matches,
      loading: false,
      remember: false,
      loginError: '',
      shake: false,
      currentYear: new Date().getFullYear(),
      formValue: {
        username: '',
        password: ''
      },
      rules: {
        username: {
          required: true,
          trigger: 'blur',
          message: () => this.$t('Please enter username')
        },
        password: {
          required: true,
          trigger: 'blur',
          message: () => this.$t('Please enter password')
        }
      }
    }
  },
  watch: {
    'formValue.username'() {
      this.loginError = ''
    },
    'formValue.password'() {
      this.loginError = ''
    }
  },
  created() {
    const savedUsername = window.localStorage.getItem('oui_login_username') || ''
    if (savedUsername) {
      this.formValue.username = savedUsername
      this.remember = true
    }
  },
  mounted() {
    // 仅桌面端自动聚焦, 避免移动端首屏弹出软键盘
    if (this.isDesktop && this.$refs.usernameInput)
      this.$refs.usernameInput.focus()
  },
  methods: {
    login() {
      if (this.loading)
        return

      this.$refs.form.validate(async valid => {
        if (!valid)
          return

        this.loading = true
        this.loginError = ''

        try {
          await this.$oui.login(this.formValue.username, this.formValue.password)
          if (this.remember)
            window.localStorage.setItem('oui_login_username', this.formValue.username)
          else
            window.localStorage.removeItem('oui_login_username')
          this.$router.push('/')
        } catch {
          this.loginError = this.$t('wrong username or password')
          this.$message.error(this.loginError)
          this.shake = false
          this.$nextTick(() => {
            this.shake = true
          })
        }

        this.loading = false
      })
    }
  }
}
</script>

<style scoped>
.login-page {
  display: grid;
  grid-template-columns: clamp(420px, 42vw, 560px) minmax(0, 1fr);
  min-height: 100vh;
  min-height: 100dvh;
  background: var(--oui-page-bg);
}

/* 左侧品牌面板 */
.login-panel {
  position: relative;
  display: flex;
  flex-direction: column;
  min-width: 0;
  padding: 40px clamp(32px, 4vw, 56px) 32px;
  overflow: hidden;
  color: var(--oui-login-panel-text);
  background: linear-gradient(160deg, var(--oui-login-panel-bg) 0%, var(--oui-login-panel-bg-deep) 100%);
}

.panel-brand,
.panel-main,
.panel-foot {
  position: relative;
  z-index: 1;
}

.panel-brand {
  display: flex;
  flex: none;
  align-items: center;
  gap: 12px;
}

.panel-logo {
  height: 34px;
  width: auto;
  filter: brightness(0) invert(1);
}

.panel-brand-name {
  font-size: 18px;
  font-weight: 600;
  letter-spacing: 0.04em;
  line-height: 1.4;
}

.panel-main {
  display: flex;
  flex: 1;
  flex-direction: column;
  justify-content: center;
  gap: 32px;
  max-width: 380px;
  padding: 40px 0;
}

.panel-title {
  font-size: 32px;
  font-weight: 600;
  letter-spacing: 0.01em;
  line-height: 1.25;
}

.panel-sub {
  margin: 8px 0 0;
  color: var(--oui-login-panel-text-muted);
  font-size: 15px;
  line-height: 1.6;
}

.panel-features {
  display: flex;
  flex-direction: column;
  gap: 16px;
  margin: 0;
  padding: 0;
  list-style: none;
}

.panel-feature {
  display: flex;
  align-items: center;
  gap: 12px;
  color: var(--oui-login-panel-text-muted);
  font-size: var(--oui-font-body);
  line-height: 1.5;
}

.panel-feature-icon {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  flex: none;
  width: 32px;
  height: 32px;
  border: 1px solid var(--oui-login-panel-border);
  border-radius: var(--oui-radius);
  background: rgba(255, 255, 255, 0.08);
  color: var(--oui-login-panel-text);
}

.panel-foot {
  flex: none;
  color: var(--oui-login-panel-text-muted);
  font-size: var(--oui-font-caption);
  line-height: 1.5;
  opacity: 0.75;
}

/* 多链路汇聚线稿 */
.panel-art {
  position: absolute;
  right: -16%;
  bottom: -110px;
  z-index: 0;
  width: 112%;
  height: auto;
  color: var(--oui-login-panel-text);
  pointer-events: none;
}

.panel-art .art-links path {
  stroke: currentColor;
  stroke-opacity: 0.12;
  stroke-width: 1.2;
  stroke-linecap: round;
}

.panel-art .art-links .art-out {
  stroke-opacity: 0.2;
  stroke-width: 1.4;
}

.panel-art .art-flows path {
  stroke: currentColor;
  stroke-opacity: 0.32;
  stroke-width: 1.2;
  stroke-linecap: round;
  stroke-dasharray: 4 16;
  animation: panel-flow 8s linear infinite;
}

.panel-art .art-flows path:nth-child(1) {
  animation-delay: -1s;
}

.panel-art .art-flows path:nth-child(2) {
  animation-delay: -3s;
}

.panel-art .art-flows path:nth-child(3) {
  animation-delay: -5s;
}

.panel-art .art-flows path:nth-child(4) {
  animation-delay: -7s;
}

.panel-art .art-flows path:nth-child(5) {
  animation-delay: -2s;
}

.panel-art .art-ring {
  stroke: currentColor;
  stroke-opacity: 0.12;
  stroke-width: 1;
}

.panel-art .art-ring-inner {
  stroke-opacity: 0.2;
}

.panel-art .art-dot {
  fill: currentColor;
  fill-opacity: 0.34;
}

.panel-art .art-dot-main {
  fill-opacity: 0.55;
}

/* 右侧登录区 */
.login-main {
  display: flex;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: var(--oui-space-5);
  min-width: 0;
  padding: 40px var(--oui-space-5);
}

.login-mobile-brand {
  display: none;
  align-items: center;
  gap: 10px;
}

.login-mobile-logo {
  height: 28px;
  width: auto;
}

html.dark .login-mobile-logo {
  filter: brightness(1.35);
}

.login-mobile-name {
  color: var(--oui-text-1);
  font-size: 16px;
  font-weight: 600;
  line-height: 1.4;
}

.login-mobile-product {
  padding-left: 10px;
  border-left: 1px solid var(--el-border-color);
  color: var(--oui-text-3);
  font-size: var(--oui-font-body);
  line-height: 1.4;
}

.login-mobile-foot {
  display: none;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  line-height: 1.5;
  text-align: center;
}

.login-card {
  box-sizing: border-box;
  width: 100%;
  max-width: 400px;
  padding: var(--oui-space-6);
  border: var(--oui-border);
  border-radius: var(--oui-radius-lg);
  background: var(--oui-card-bg);
  box-shadow: var(--oui-shadow-card);
}

.login-card.is-shaking {
  animation: login-shake 0.36s ease;
}

.login-card-head {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-2);
  margin-bottom: var(--oui-space-6);
}

.login-card-title {
  margin: 0;
  color: var(--oui-text-1);
  font-size: 20px;
  font-weight: 600;
  line-height: 1.4;
}

.login-card-desc {
  margin: 0;
  color: var(--oui-text-3);
  font-size: var(--oui-font-body);
  line-height: 1.5;
}

.login-form :deep(.el-form-item) {
  margin-bottom: var(--oui-space-4);
}

.login-form :deep(.el-form-item.is-error) {
  margin-bottom: var(--oui-space-5);
}

.login-form :deep(.el-form-item__label) {
  margin-bottom: var(--oui-space-2);
  color: var(--oui-text-2);
  font-size: var(--oui-font-body);
  font-weight: 500;
  line-height: 1.4;
}

.login-form :deep(.el-form-item.is-required:not(.is-no-asterisk) .el-form-item__label::before) {
  display: none;
}

.login-form :deep(.el-input__wrapper) {
  --el-input-inner-height: 42px;
  min-height: 44px;
  padding: 1px 12px;
  border-radius: var(--oui-radius);
  box-shadow: 0 0 0 1px var(--el-border-color) inset;
  transition: box-shadow 0.15s ease;
}

.login-form :deep(.el-input__wrapper:hover) {
  box-shadow: 0 0 0 1px var(--el-border-color-darker) inset;
}

.login-form :deep(.el-input__wrapper.is-focus) {
  box-shadow: 0 0 0 1px var(--el-color-primary) inset, 0 0 0 3px var(--el-color-primary-light-8);
}

.login-form :deep(.el-form-item.is-error .el-input__wrapper) {
  box-shadow: 0 0 0 1px var(--el-color-danger) inset;
}

.login-form :deep(.el-form-item.is-error .el-input__wrapper.is-focus) {
  box-shadow: 0 0 0 1px var(--el-color-danger) inset, 0 0 0 3px var(--el-color-danger-light-8);
}

.login-form :deep(.el-input__inner) {
  font-size: var(--oui-font-body);
}

.login-form :deep(.el-input__inner:-webkit-autofill) {
  -webkit-text-fill-color: var(--el-text-color-regular);
  box-shadow: 0 0 0 1000px var(--el-bg-color) inset;
  transition: background-color 9999s ease-out;
}

.login-form :deep(.el-input__prefix-inner .el-icon) {
  font-size: 16px;
  color: var(--oui-text-3);
}

.login-options {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: space-between;
  gap: var(--oui-space-2) var(--oui-space-3);
  margin: -2px 0 var(--oui-space-4);
}

.login-options :deep(.el-checkbox) {
  height: auto;
}

.login-options :deep(.el-checkbox__label) {
  color: var(--oui-text-2);
  font-size: var(--oui-font-body);
}

.login-help {
  margin-left: auto;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  line-height: 1.5;
  text-align: right;
}

.login-error {
  display: flex;
  align-items: center;
  gap: var(--oui-space-2);
  margin-bottom: var(--oui-space-4);
  padding: var(--oui-space-2) var(--oui-space-3);
  border-radius: var(--oui-radius);
  background: var(--el-color-danger-light-9);
  color: var(--el-color-danger);
  font-size: var(--oui-font-caption);
  line-height: 1.5;
}

.login-error .el-icon {
  flex: none;
}

.login-actions {
  margin-bottom: 0;
}

.login-button {
  width: 100%;
  height: 44px;
  border-radius: var(--oui-radius);
  font-size: 15px;
  font-weight: 500;
  letter-spacing: 0.02em;
}

.login-button.el-button--primary:not(.is-disabled):hover,
.login-button.el-button--primary:not(.is-disabled):focus {
  border-color: var(--el-color-primary-dark-2);
  background-color: var(--el-color-primary-dark-2);
}

.login-button:active {
  transform: translateY(1px);
}

.login-button:focus-visible {
  outline: 2px solid var(--el-color-primary);
  outline-offset: 2px;
}

@keyframes login-shake {
  0%, 100% {
    transform: translateX(0);
  }

  20% {
    transform: translateX(-4px);
  }

  40% {
    transform: translateX(4px);
  }

  60% {
    transform: translateX(-2px);
  }

  80% {
    transform: translateX(2px);
  }
}

@keyframes panel-flow {
  from {
    stroke-dashoffset: 0;
  }

  to {
    stroke-dashoffset: -40;
  }
}

@media (prefers-reduced-motion: reduce) {
  .login-card.is-shaking {
    animation: none;
  }

  .panel-art .art-flows {
    display: none;
  }
}

@media (max-width: 960px) {
  .login-page {
    display: block;
  }

  .login-panel {
    display: none;
  }

  .login-main {
    min-height: 100vh;
    min-height: 100dvh;
    padding: 32px var(--oui-space-5);
  }

  .login-mobile-brand {
    display: flex;
  }

  .login-mobile-foot {
    display: block;
  }
}

@media (max-width: 480px) {
  .login-main {
    gap: var(--oui-space-4);
    padding: var(--oui-space-5) var(--oui-space-4);
  }

  .login-card {
    padding: var(--oui-space-5);
  }
}
</style>

<i18n src="./locale.json"/>
