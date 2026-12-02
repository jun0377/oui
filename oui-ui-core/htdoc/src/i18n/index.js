/* SPDX-License-Identifier: MIT */
/*
 * Author: Jianhui Zhao <zhaojh329@gmail.com>
 */

import { createI18n } from 'vue-i18n'

const i18n = createI18n({
  locale: 'en',
  fallbackLocale: 'en',
  silentTranslationWarn: true,
  silentFallbackWarn: true,
  messages: {
    'en': {
      UnsavedChangesTitle: 'Unsaved changes',
      UnsavedChangesMessage: 'You have unsaved changes. Do you want to leave and discard them?',
      UnsavedSwitchMessage: 'You have unsaved changes. Switch tab anyway? The changes will be kept.',
      UnsavedChangesLeave: 'Leave',
      UnsavedSwitchConfirm: 'Switch',
      UnsavedChangesStay: 'Stay'
    },
    'zh-CN': {
      UnsavedChangesTitle: '未保存的修改',
      UnsavedChangesMessage: '当前页面有未保存的修改，离开后将丢失，是否继续？',
      UnsavedSwitchMessage: '当前页面有未保存的修改，切换页签后将保留修改，是否继续？',
      UnsavedChangesLeave: '离开',
      UnsavedSwitchConfirm: '继续切换',
      UnsavedChangesStay: '留在本页'
    }
  }
})

// 当前仅支持 English / 简体中文; 浏览器语言或设备遗留语言统一归一化
export function normalizeLocale(locale) {
  if (!locale || locale === 'auto')
    locale = navigator.language || 'en'

  return String(locale).toLowerCase().startsWith('zh') ? 'zh-CN' : 'en'
}

export default i18n
