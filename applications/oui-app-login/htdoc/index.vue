<template>
  <div class="login-page" :style="{ '--login-bg-logo': `url(${logoBgUrl})` }">
    <div class="login-brand">
      <img class="login-logo-img" :src="logoUrl" alt="">
      <span class="login-brand-name">元宇数科</span>
    </div>

    <div class="login-showcase">
      <div class="login-showcase-title">MP-Router</div>
      <div class="login-showcase-sub">多链路聚合路由器管理后台</div>
    </div>

    <div class="login-main">
      <el-card class="login-card" shadow="never">
        <div class="login-card-head">
          <div class="login-card-title">{{ $t('Login title') }}</div>
        </div>
        <el-form ref="form" :model="formValue" :rules="rules" label-position="top" class="login-form">
          <el-form-item :label="$t('Username')" prop="username">
            <el-input v-model="formValue.username" prefix-icon="user" :placeholder="$t('Please enter username')" autocomplete="username" @keyup.enter="login" autofocus/>
          </el-form-item>
          <el-form-item :label="$t('Password')" prop="password">
            <el-input type="password" v-model="formValue.password" prefix-icon="lock" :placeholder="$t('Please enter password')" autocomplete="current-password" @keyup.enter="login" show-password/>
          </el-form-item>
          <div class="login-options">
            <el-checkbox v-model="remember">{{ $t('Remember username') }}</el-checkbox>
          </div>
          <el-form-item class="login-actions">
            <el-button type="primary" :loading="loading" @click="login" class="login-button">{{ $t('Login') }}</el-button>
          </el-form-item>
        </el-form>
      </el-card>
    </div>

    <div class="copyright">
      <p>Copyright © {{ currentYear }} 元宇数科</p>
    </div>
  </div>
</template>

<script>
import logoUrl from './logo.js'
import logoBgUrl from './logo-bg.js'

export default {
  data() {
    return {
      logoUrl,
      logoBgUrl,
      loading: false,
      remember: false,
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
  created() {
    const savedUsername = window.localStorage.getItem('oui_login_username') || ''
    if (savedUsername) {
      this.formValue.username = savedUsername
      this.remember = true
    }
  },
  methods: {
    login() {
      this.$refs.form.validate(async valid => {
        if (!valid)
          return

        this.loading = true

        try {
          await this.$oui.login(this.formValue.username, this.formValue.password)
          if (this.remember)
            window.localStorage.setItem('oui_login_username', this.formValue.username)
          else
            window.localStorage.removeItem('oui_login_username')
          this.$router.push('/')
        } catch {
          this.$message.error(this.$t('wrong username or password'))
        }

        this.loading = false
      })
    }
  }
}
</script>

<style scoped>
.login-page {
  --login-card-w: 380px;
  --login-layout-w: min(42vw, 460px);
  --login-gap: clamp(32px, 6vw, 96px);
  --login-bg-logo-w: min(78vw, 920px);
  position: fixed;
  inset: 0;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 24px 24px 24px calc(var(--login-layout-w) + var(--login-gap) + 24px);
  overflow: hidden;
  background: var(--oui-page-bg);
}

.login-page::before {
  content: '';
  position: absolute;
  inset: 0;
  z-index: 0;
  background-image: var(--login-bg-logo);
  background-repeat: no-repeat;
  /* Logo 放大作为整页背景水印, 登录框在背景之上居中偏右展示 */
  background-position: 38% 48%;
  background-size: var(--login-bg-logo-w) auto;
  opacity: 0.22;
  pointer-events: none;
}

html.dark .login-page::before {
  filter: brightness(1.5);
  opacity: 0.26;
}

.login-showcase {
  position: absolute;
  left: clamp(24px, 10vw, 140px);
  bottom: clamp(52px, 10vh, 96px);
  z-index: 1;
  display: flex;
  flex-direction: column;
  gap: 4px;
}

.login-showcase-title {
  color: var(--oui-text-1);
  font-size: 24px;
  font-weight: 600;
  letter-spacing: 0.01em;
  line-height: 1.2;
}

.login-showcase-sub {
  color: var(--oui-text-3);
  font-size: var(--oui-font-body);
  line-height: 1.5;
}

.login-main {
  position: relative;
  z-index: 1;
  display: flex;
  flex-direction: column;
  width: 100%;
  max-width: var(--login-card-w);
}

.login-brand {
  position: absolute;
  top: 24px;
  left: 24px;
  z-index: 1;
  display: flex;
  align-items: center;
  gap: 8px;
}

.login-logo-img {
  height: 30px;
  width: auto;
  object-fit: contain;
}

html.dark .login-logo-img {
  filter: brightness(1.35);
}

.login-brand-name {
  color: var(--oui-text-1);
  font-size: 16px;
  font-weight: 600;
  line-height: 1.4;
}

.login-card {
  overflow: hidden;
  border: var(--oui-border);
  border-top: 3px solid var(--oui-brand);
  border-radius: var(--oui-radius-card);
  background: var(--oui-card-bg);
  box-shadow: 0 6px 20px rgba(15, 23, 42, 0.06);
}

.login-card :deep(.el-card__body) {
  padding: 26px 24px 24px;
}

.login-card-head {
  display: flex;
  flex-direction: column;
  gap: 4px;
  margin-bottom: 20px;
}

.login-card-title {
  color: var(--oui-text-1);
  font-size: 18px;
  font-weight: 600;
  line-height: 1.4;
}

.login-form {
  width: 100%;
}

.login-form :deep(.el-form-item__label) {
  color: var(--oui-text-2);
  font-size: var(--oui-font-body);
  font-weight: 500;
}

.login-form :deep(.el-form-item.is-required:not(.is-no-asterisk) .el-form-item__label::before) {
  display: none;
}

.login-form :deep(.el-input__wrapper) {
  min-height: 38px;
}

.login-options {
  display: flex;
  align-items: center;
  justify-content: space-between;
  margin: -2px 0 14px;
}

.login-options :deep(.el-checkbox__label) {
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
}

.login-actions {
  margin-bottom: 0;
  margin-top: 0;
}

.login-button {
  width: 100%;
  height: 38px;
  font-weight: 500;
}

.copyright {
  position: absolute;
  left: 24px;
  bottom: 16px;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  text-align: left;
  z-index: 1;
}

.copyright p {
  margin: 0;
}

@media (max-width: 900px) {
  .login-showcase {
    display: none;
  }
}

@media (max-width: 768px) {
  .login-brand {
    top: 16px;
    left: 16px;
  }

  .copyright {
    left: 16px;
  }

  .login-page {
    justify-content: center;
    padding: 24px;
  }

  .login-page::before {
    background-position: center;
    background-size: 78vw auto;
    opacity: 0.18;
  }
}
</style>

<i18n src="./locale.json"/>
