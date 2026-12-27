import { defineConfig, loadEnv } from 'vite'
import vue from '@vitejs/plugin-vue'
import viteCompression from 'vite-plugin-compression'
import vueI18n from '@intlify/unplugin-vue-i18n/vite'

const env = loadEnv('', process.cwd())

export default defineConfig({
  define: {
    'process.env.NODE_ENV': JSON.stringify('production')
  },
  plugins: [
    vue(),
    viteCompression({
      deleteOriginFile: true
    }),
    vueI18n({
      compositionOnly: false
    })
  ],
  build: {
    cssCodeSplit: true,
    lib: {
      formats: ['umd'],
      entry: 'index.vue',
      name: 'oui-com-' + env.VITE_APP_NAME,
      fileName: env.VITE_APP_NAME
    },
    rollupOptions: {
      external: ['vue', 'element-plus', '@element-plus/icons-vue'],
      output: {
        globals: {
          vue: 'Vue',
          'element-plus': 'ElementPlus',
          '@element-plus/icons-vue': 'ElementPlusIconsVue'
        }
      }
    }
  }
})
