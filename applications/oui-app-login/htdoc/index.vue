<template>
  <div class="login-page">
    <div class="login-bg"></div>

    <div class="login-main">
      <div class="login-brand">
        <span class="login-logo">M</span>
        <span class="login-brand-name">{{ $oui.state.hostname || 'MP-Router' }}</span>
      </div>

      <el-card class="login-card" shadow="never">
        <el-form ref="form" :model="formValue" :rules="rules" label-position="top" size="large" class="login-form">
          <el-form-item :label="$t('Username')" prop="username">
            <el-input v-model="formValue.username" prefix-icon="user" :placeholder="$t('Please enter username')" @keyup.enter="login" autofocus/>
          </el-form-item>
          <el-form-item :label="$t('Password')" prop="password">
            <el-input type="password" v-model="formValue.password" prefix-icon="lock" :placeholder="$t('Please enter password')" @keyup.enter="login" show-password/>
          </el-form-item>
          <el-form-item class="login-actions">
            <el-button type="primary" :loading="loading" @click="login" class="login-button">{{ $t('Login') }}</el-button>
          </el-form-item>
        </el-form>
      </el-card>
    </div>

    <div class="copyright">
      <p>Copyright © {{ currentYear }} Powered by 青青子衿</p>
    </div>
  </div>
</template>

<script>
export default {
  data() {
    return {
      loading: false,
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
        }
      }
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
  position: fixed;
  inset: 0;
  display: flex;
  align-items: center;
  justify-content: center;
  padding: 24px;
  overflow: hidden;
  background: var(--oui-page-bg);
}

.login-bg {
  position: absolute;
  inset: 0;
  background-image: radial-gradient(circle, var(--el-border-color) 1px, transparent 1px);
  background-size: 24px 24px;
  opacity: 0.55;
  pointer-events: none;
}

.login-main {
  position: relative;
  z-index: 1;
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-5);
  width: 100%;
  max-width: 400px;
}

.login-brand {
  display: flex;
  align-items: center;
  justify-content: center;
  gap: 10px;
}

.login-logo {
  display: flex;
  align-items: center;
  justify-content: center;
  width: 36px;
  height: 36px;
  border-radius: var(--oui-radius);
  background: var(--oui-brand);
  color: #fff;
  font-size: 18px;
  font-weight: 700;
}

.login-brand-name {
  color: var(--oui-text-1);
  font-size: 18px;
  font-weight: 600;
}

.login-card {
  border: var(--oui-border);
  border-radius: var(--oui-radius-card);
  background: var(--oui-card-bg);
  box-shadow: none;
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

.login-actions {
  margin-bottom: 0;
  margin-top: var(--oui-space-5);
}

.login-button {
  width: 100%;
  font-weight: 600;
}

.copyright {
  position: absolute;
  left: 0;
  right: 0;
  bottom: 16px;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  text-align: center;
  z-index: 1;
}

.copyright p {
  margin: 0;
}
</style>

<i18n src="./locale.json"/>
