<template>
  <el-container class="oui-container">
    <el-aside :width="isCollapse ? '64px' : '224px'" class="layout-aside">
      <div class="aside-brand">
        <router-link to="/" class="aside-brand-link">
          <img class="aside-logo-img" :src="logoUrl" alt="">
          <span v-if="!isCollapse" class="aside-brand-text">
            <span class="aside-brand-name">元宇数科</span>
            <span class="aside-brand-sub">{{ $oui.state.hostname || 'MP-Router' }}</span>
          </span>
        </router-link>
      </div>

      <div v-if="!isCollapse" class="aside-search">
        <el-input
          v-model="menuKeyword"
          size="small"
          clearable
          :placeholder="$t('Search menu')"
        >
          <template #prefix>
            <el-icon><Search /></el-icon>
          </template>
        </el-input>
      </div>

      <el-scrollbar class="aside-scroll">
        <el-menu
          unique-opened
          router
          :default-active="selectedMenu"
          :collapse="isCollapse"
          :collapse-transition="false"
          class="aside-menu"
        >
          <el-menu-item index="/home">
            <el-icon><House /></el-icon>
            <template #title>{{ $t('Home') }}</template>
          </el-menu-item>
          <template v-for="menu in filteredMenus" :key="menu.path">
            <el-sub-menu v-if="menu.children && menu.children.length" :index="menu.path">
              <template #title>
                <el-icon v-if="menu.svg"><div v-html="renderSvg('svg', menu.svg)"></div></el-icon>
                <span>{{ $t('menus.' + menu.title) }}</span>
              </template>
              <el-menu-item v-for="submenu in menu.children" :key="submenu.path" :index="submenu.path">
                <template #title>{{ $t('menus.' + submenu.title) }}</template>
              </el-menu-item>
            </el-sub-menu>
            <el-menu-item v-else :index="menu.path">
              <el-icon v-if="menu.svg"><div v-html="renderSvg('svg', menu.svg)"></div></el-icon>
              <template #title>{{ $t('menus.' + menu.title) }}</template>
            </el-menu-item>
          </template>
        </el-menu>

        <el-empty
          v-if="menuKeyword && !filteredMenus.length"
          :image-size="48"
          :description="$t('No menu found')"
        />
      </el-scrollbar>
    </el-aside>

    <el-container class="layout-body">
      <el-header class="layout-header">
        <div class="layout-header-left">
          <el-button class="layout-icon-btn" text circle :aria-label="$t('Toggle sidebar')" @click="isCollapse = !isCollapse">
            <el-icon :size="18">
              <component :is="isCollapse ? 'Expand' : 'Fold'" />
            </el-icon>
          </el-button>
          <el-breadcrumb class="layout-breadcrumb" separator="/">
            <el-breadcrumb-item v-for="item in breadcrumb" :key="item.path">
              {{ item.title }}
            </el-breadcrumb-item>
          </el-breadcrumb>
        </div>

        <div class="layout-header-actions">
          <el-button class="layout-icon-btn" text circle :aria-label="$t('Refresh')" @click="refreshPage">
            <el-icon :size="17"><Refresh /></el-icon>
          </el-button>

          <el-dropdown trigger="click" @command="handleLocaleCommand">
            <el-button class="layout-icon-btn" text circle :aria-label="$t('Language')">
              <el-icon :size="17"><TranslateIcon /></el-icon>
            </el-button>
            <template #dropdown>
              <el-dropdown-menu>
                <el-dropdown-item
                  v-for="option in localeOptions"
                  :key="option.key"
                  :command="option.key"
                  :disabled="option.key === $oui.state.locale"
                >
                  {{ option.label }}
                </el-dropdown-item>
              </el-dropdown-menu>
            </template>
          </el-dropdown>

          <el-button
            class="layout-icon-btn"
            text
            circle
            :aria-label="$t('Theme')"
            @click="$oui.state.isDark = !$oui.state.isDark"
          >
            <el-icon :size="17">
              <component :is="$oui.state.isDark ? MoonIcon : SunnySharpIcon" />
            </el-icon>
          </el-button>

          <el-dropdown trigger="click" @command="handleUserAction">
            <el-button class="layout-icon-btn" text circle :aria-label="$t('User')">
              <el-icon :size="17"><User /></el-icon>
            </el-button>
            <template #dropdown>
              <el-dropdown-menu>
                <el-dropdown-item command="reboot">
                  <el-icon><RefreshRight /></el-icon>{{ $t('Reboot') }}
                </el-dropdown-item>
                <el-dropdown-item command="logout" divided>
                  <el-icon><SwitchButton /></el-icon>{{ $t('Logout') }}
                </el-dropdown-item>
              </el-dropdown-menu>
            </template>
          </el-dropdown>
        </div>
      </el-header>

      <el-main class="layout-content">
        <el-scrollbar>
          <router-view v-slot="{ Component }">
            <keep-alive include="ServerConfig">
              <component :is="Component" />
            </keep-alive>
          </router-view>
          <el-backtop target=".layout-content .el-scrollbar__wrap" />
        </el-scrollbar>
      </el-main>

      <el-footer class="layout-footer">
        <span>Copyright © {{ currentYear }} 元宇数科</span>
      </el-footer>
    </el-container>
  </el-container>
</template>

<script>
import { h } from 'vue'
import logoUrl from './logo.js'

import {
  Translate as TranslateIcon
} from '@vicons/carbon'

import {
  House,
  Refresh,
  RefreshRight,
  Search,
  SwitchButton,
  User
} from '@element-plus/icons-vue'

import {
  Moon as MoonIcon,
  SunnySharp as SunnySharpIcon
} from '@vicons/ionicons5'

export default {
  props: {
    menus: {
      type: Array,
      required: true
    }
  },
  components: {
    TranslateIcon
  },
  data() {
    return {
      selectedMenu: '',
      isCollapse: window.innerWidth < 768,
      menuKeyword: '',
      currentYear: new Date().getFullYear(),
      logoUrl,
      removeRouterGuard: null,
      // 管理平台地址未设置时的提醒弹窗实例
      mgmtAddrWarning: null,
      mgmtAddrChecking: false
    }
  },
  setup() {
    return {
      House,
      Refresh,
      RefreshRight,
      Search,
      SwitchButton,
      User,
      MoonIcon,
      SunnySharpIcon
    }
  },
  computed: {
    filteredMenus() {
      const visibleMenus = this.visibleMenus(this.menus)
      const keyword = this.menuKeyword.trim().toLowerCase()
      if (!keyword)
        return visibleMenus

      return this.filterMenus(visibleMenus, keyword)
    },
    pageTitle() {
      const path = this.$route.path

      if (path === '/' || path === '/home')
        return this.$t('Home')

      const findTitle = menus => {
        for (const menu of menus) {
          if (menu.path === path)
            return this.$t('menus.' + menu.title)

          if (Array.isArray(menu.children)) {
            const title = findTitle(menu.children)
            if (title)
              return title
          }
        }

        return ''
      }

      return findTitle(this.menus) || this.$oui.state.hostname || this.$t('Home')
    },
    breadcrumb() {
      const path = this.$route.path

      if (path === '/' || path === '/home')
        return [{ path: '/home', title: this.$t('Home') }]

      const walk = (menus, trail) => {
        for (const menu of menus) {
          const item = {
            path: menu.path,
            title: this.$t('menus.' + menu.title)
          }

          if (menu.path === path)
            return [...trail, item]

          if (Array.isArray(menu.children)) {
            const result = walk(menu.children, [...trail, item])
            if (result)
              return result
          }
        }

        return null
      }

      return walk(this.menus, []) || [{ path, title: this.pageTitle }]
    },
    localeOptions() {
      const titles = {
        'en': 'English',
        'zh-CN': '简体中文'
      }

      const options = this.$i18n.availableLocales.map(locale => {
        return {
          label: titles[locale] ?? locale,
          key: locale
        }
      })

      options.unshift({
        label: this.$t('Auto'),
        key: 'auto'
      })

      return options
    }
  },
  watch: {
    '$route.path': {
      immediate: true,
      handler(path) {
        this.selectedMenu = path
        // 进入管理平台设置页后不再提示
        if (path === '/management')
          this.closeMgmtAddrWarning()
      }
    }
  },
  created() {
    // 管理平台地址尚未设置时每 5 秒提示一次
    this.$timer.create('layoutCheckMgmtAddress', this.checkMgmtAddress, { repeat: true, immediate: true, time: 5000 })
  },
  mounted() {
    window.addEventListener('resize', this.handleResize)
    window.addEventListener('beforeunload', this.handleBeforeUnload)
    // 路由级未保存拦截: 配置页有修改时, 离开前统一确认
    this.removeRouterGuard = this.$router.beforeEach(async(to, from) => {
      if (to.path === from.path)
        return true
      if (!this.$oui.unsaved.dirty)
        return true
      return await this.$oui.confirmUnsaved()
    })
  },
  beforeUnmount() {
    window.removeEventListener('resize', this.handleResize)
    window.removeEventListener('beforeunload', this.handleBeforeUnload)
    if (this.removeRouterGuard)
      this.removeRouterGuard()
    this.closeMgmtAddrWarning()
  },
  methods: {
    closeMgmtAddrWarning() {
      if (this.mgmtAddrWarning) {
        try {
          this.mgmtAddrWarning.close()
        } catch {
          // 忽略已关闭的提示
        }
        this.mgmtAddrWarning = null
      }
    },
    buildMgmtAddrWarningMessage() {
      return h('span', null, [
        '管理平台地址尚未设置! ',
        h('a', {
          style: {
            color: 'var(--el-color-primary)',
            fontWeight: '600',
            cursor: 'pointer',
            marginLeft: '4px',
            textDecoration: 'underline'
          },
          onClick: (event) => {
            if (event && event.stopPropagation)
              event.stopPropagation()
            this.closeMgmtAddrWarning()
            if (this.$route.path !== '/management')
              this.$router.push('/management')
          }
        }, '去设置')
      ])
    },
    checkMgmtAddress() {
      if (this.mgmtAddrChecking)
        return
      this.mgmtAddrChecking = true
      this.$oui.call('mqtt', 'get_config').then(cfg => {
        this.mgmtAddrChecking = false
        const serverIp = String((cfg && cfg.server_ip) || '').trim()
        if (serverIp) {
          this.closeMgmtAddrWarning()
          return
        }
        // 已在管理平台设置页面时不再提示, 离开后仍未设置则继续提示
        if (this.$route.path === '/management') {
          this.closeMgmtAddrWarning()
          return
        }
        this.closeMgmtAddrWarning()
        this.mgmtAddrWarning = this.$message.warning({
          duration: 3000,
          showClose: true,
          message: this.buildMgmtAddrWarningMessage()
        })
      }).catch(() => {
        this.mgmtAddrChecking = false
      })
    },
    // 过滤隐藏菜单, 隐藏菜单仅用于注册路由, 不在侧栏展示
    visibleMenus(menus) {
      return menus.reduce((result, menu) => {
        if (menu.hidden)
          return result

        if (Array.isArray(menu.children)) {
          const children = this.visibleMenus(menu.children)
          if (!children.length)
            return result

          result.push({
            ...menu,
            children
          })
        } else {
          result.push(menu)
        }

        return result
      }, [])
    },
    filterMenus(menus, keyword) {
      return menus.reduce((result, menu) => {
        const title = String(this.$t(`menus.${menu.title}`) || '').toLowerCase()
        const rawTitle = String(menu.title || '').toLowerCase()
        const children = Array.isArray(menu.children) ? this.filterMenus(menu.children, keyword) : null
        const matched = title.includes(keyword) || rawTitle.includes(keyword)

        if (matched || (children && children.length)) {
          result.push({
            ...menu,
            children: matched && Array.isArray(menu.children) ? menu.children : children
          })
        }

        return result
      }, [])
    },
    handleResize() {
      if (window.innerWidth < 768)
        this.isCollapse = true
    },
    refreshPage() {
      window.location.reload()
    },
    async handleLocaleCommand(locale) {
      if (locale === this.$oui.state.locale)
        return

      await this.$oui.setLocale(locale)
    },
    handleBeforeUnload(event) {
      if (!this.$oui.unsaved.dirty)
        return
      event.preventDefault()
      event.returnValue = ''
    },
    renderSvg(el, opt) {
      const props = []
      const children = []

      Object.keys(opt).forEach(key => {
        if (key.startsWith('-')) {
          props.push(`${key.substring(1)}="${opt[key]}"`)
        } else {
          if (Array.isArray(opt[key]))
            opt[key].forEach(item => children.push(this.renderSvg(key, item)))
          else
            children.push(this.renderSvg(key, opt[key]))
        }
      })

      return `<${el} ${props.join(' ')}>${children.join(' ')}</${el}>`
    },
    async handleUserAction(command) {
      if (command === 'logout') {
        const canLeave = await this.$oui.confirmUnsaved()

        if (!canLeave)
          return

        this.$oui.logout()
        this.$router.push('/login')
      } else if (command === 'reboot') {
        try {
          await this.$confirm(this.$t('RebootConfirm'), this.$t('Reboot'), {
            type: 'warning'
          })
        } catch {
          return
        }

        const canLeave = await this.$oui.confirmUnsaved()

        if (!canLeave)
          return

        this.$oui.ubus('system', 'reboot').then(() => {
          const loading = this.$loading({
            lock: true,
            text: this.$t('Rebooting') + '...',
            background: 'rgba(0, 0, 0, 0.7)'
          })

          this.$oui.reconnect().then(() => {
            loading.close()
            this.$router.push('/login')
          })
        })
      }
    }
  }
}
</script>

<style scoped>
.oui-container {
  position: fixed;
  inset: 0;
  height: 100vh;
  background: var(--oui-page-bg);
  color: var(--oui-text-1);
}

.layout-aside {
  display: flex;
  flex-direction: column;
  box-sizing: border-box;
  padding: 0;
  overflow: hidden;
  border-right: var(--oui-border);
  background: var(--el-bg-color);
  transition: width 0.2s ease;
}

.aside-brand {
  display: flex;
  flex: 0 0 var(--oui-header-h);
  align-items: center;
  padding: 0 16px;
}

.aside-brand-link {
  display: flex;
  align-items: center;
  gap: 10px;
  min-width: 0;
  color: var(--oui-text-1);
  text-decoration: none;
}

.aside-logo-img {
  flex: none;
  height: 28px;
  width: auto;
  max-width: 68px;
  object-fit: contain;
}

html.dark .aside-logo-img {
  filter: brightness(1.35);
}

.aside-brand-text {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}

.aside-brand-name {
  overflow: hidden;
  color: var(--oui-text-1);
  font-size: 14px;
  font-weight: 600;
  line-height: 1.3;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.aside-brand-sub {
  overflow: hidden;
  color: var(--oui-text-3);
  font-size: 11px;
  line-height: 1.2;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.aside-search {
  padding: 0 12px 8px;
}

.aside-search :deep(.el-input__wrapper) {
  border-radius: var(--oui-radius);
  background: var(--el-fill-color-light);
  box-shadow: none;
}

.aside-scroll {
  flex: 1;
  min-height: 0;
}

.aside-menu {
  padding: 4px 0 8px;
  border-right: none;
  background: transparent;
}

:deep(.aside-menu .el-menu-item),
:deep(.aside-menu .el-sub-menu__title) {
  height: 40px;
  margin: 2px 8px;
  padding: 0 12px;
  border-radius: var(--oui-radius);
  color: var(--oui-text-2);
  font-size: var(--oui-font-body);
  font-weight: 500;
  line-height: 40px;
}

:deep(.aside-menu .el-menu-item:hover),
:deep(.aside-menu .el-sub-menu__title:hover) {
  background: var(--el-fill-color-light);
  color: var(--oui-text-1);
}

:deep(.aside-menu .el-menu-item.is-active),
:deep(.aside-menu .el-sub-menu.is-active > .el-sub-menu__title) {
  background: var(--el-fill-color-light);
  color: var(--el-color-primary);
  font-weight: 600;
}

:deep(.aside-menu .el-sub-menu .el-menu) {
  background: transparent;
}



:deep(.aside-menu .el-sub-menu .el-menu-item) {
  height: 36px;
  padding-left: 44px;
  font-size: var(--oui-font-caption);
  line-height: 36px;
}

:deep(.aside-menu .el-menu-item.is-active) {
  box-shadow: none;
}

:deep(.aside-menu .el-icon) {
  width: 18px;
  color: var(--oui-text-3);
  font-size: 18px;
}

:deep(.aside-menu .el-icon div) {
  display: flex;
}

:deep(.aside-menu .el-icon svg) {
  width: 17px;
  height: 17px;
  fill: currentColor;
}

:deep(.aside-menu .el-menu-item.is-active .el-icon),
:deep(.aside-menu .el-sub-menu.is-active > .el-sub-menu__title .el-icon) {
  color: var(--el-color-primary);
}

:deep(.aside-menu.el-menu--collapse) {
  width: 100%;
}

:deep(.aside-menu.el-menu--collapse .el-menu-item),
:deep(.aside-menu.el-menu--collapse .el-sub-menu__title) {
  justify-content: center;
  margin: 2px 6px;
  padding: 0;
}

:deep(.aside-menu.el-menu--collapse .el-icon) {
  margin-right: 0;
}

:deep(.aside-menu.el-menu--collapse .el-sub-menu__icon-arrow) {
  display: none;
}

.aside-empty {
  padding: 16px 20px;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

.layout-body {
  min-width: 0;
}

.layout-header {
  display: flex;
  height: var(--oui-header-h);
  align-items: center;
  justify-content: space-between;
  padding: 0 16px;
  border-bottom: var(--oui-border);
  background: var(--el-bg-color);
}

.layout-header-left {
  display: flex;
  min-width: 0;
  align-items: center;
  gap: 8px;
}

.layout-breadcrumb {
  min-width: 0;
  font-size: var(--oui-font-body);
}

.layout-breadcrumb :deep(.el-breadcrumb__inner) {
  color: var(--oui-text-3);
  font-weight: 500;
}

.layout-breadcrumb :deep(.el-breadcrumb__item:last-child .el-breadcrumb__inner) {
  color: var(--oui-text-1);
  font-weight: 600;
}

.layout-header-actions {
  display: flex;
  align-items: center;
  gap: 2px;
}

.layout-header-actions .el-button + .el-button {
  margin-left: 0;
}

.layout-icon-btn {
  color: var(--oui-text-2);
}

.layout-icon-btn:hover {
  color: var(--el-color-primary);
  background: var(--el-fill-color-light);
}

.layout-content {
  padding: var(--oui-page-pad);
  background: var(--oui-page-bg);
}

.layout-footer {
  display: flex;
  height: var(--oui-footer-h);
  align-items: center;
  justify-content: flex-start;
  padding: 0 16px;
  border-top: 1px solid var(--el-border-color-extra-light);
  background: var(--oui-page-bg);
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  line-height: 1;
}

@media (max-width: 768px) {
  .layout-footer {
    display: none;
  }

  .layout-breadcrumb {
    max-width: 40vw;
    overflow: hidden;
    white-space: nowrap;
  }
}

@media (max-width: 600px) {
  .layout-breadcrumb {
    display: none;
  }
}
</style>

<i18n src="./locale.json"/>
