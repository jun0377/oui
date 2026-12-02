<template>
  <div class="oui-page">
    <div class="oui-page-header">
      <div class="oui-page-heading">
        <h1 class="oui-page-title">中继组网</h1>
        <div class="oui-page-desc">查看中继服务器配置、连接状态与流量统计</div>
      </div>
    </div>

    <div class="sdwan-grid">
      <section class="oui-section">
        <div class="oui-section-header">
          <span class="oui-section-title">{{ $t('设置') }}</span>
        </div>
        <div class="oui-section-body">
          <el-form class="sdwan-settings-form" label-position="top">
            <el-form-item :label="$t('中继服务器')">
              <el-tooltip :content="$t('暂不开放,和服务器IP相同')" placement="top">
                <el-input :placeholder="$t('中继服务器IP')" v-model="settings.remote_ip" disabled />
              </el-tooltip>
            </el-form-item>

            <el-form-item :label="$t('中继服务器端口')">
              <el-tooltip :content="$t('暂不支持手动设置,后续版本完善')" placement="top">
                <el-input :placeholder="$t('中继节点端口')" v-model="settings.remote_port" disabled></el-input>
              </el-tooltip>
            </el-form-item>
          </el-form>

          <div class="oui-actionbar">
            <el-button>
              {{ $t('恢复默认') }}
            </el-button>
            <el-button type="primary">
              {{ $t('保存 & 应用') }}
            </el-button>
          </div>
        </div>
      </section>

      <section class="oui-section">
        <div class="oui-section-header">
          <span class="oui-section-title">连接状态</span>
        </div>
        <div class="oui-section-body sdwan-status-grid">
          <div class="oui-metric">
            <div class="oui-metric-label">{{ $t('组网状态') }}</div>
            <div class="oui-metric-value">{{ status.connected || '--' }}</div>
          </div>

          <div class="oui-metric">
            <div class="oui-metric-label">{{ $t('RTT') }} (ms)</div>
            <div class="oui-metric-value">{{ status.rtt }}</div>
          </div>

          <div class="oui-metric">
            <div class="oui-metric-label">{{ $t('上行流量') }} (MB)</div>
            <div class="oui-metric-value">{{ status.tx_MB }}</div>
          </div>

          <div class="oui-metric">
            <div class="oui-metric-label">{{ $t('下行流量') }} (MB)</div>
            <div class="oui-metric-value">{{ status.rx_MB }}</div>
          </div>
        </div>
      </section>
    </div>
  </div>
</template>

<script>

export default {
  data() {
    return {
      settings: {
        remote_ip: '',
        remote_port: 0
      },
      status: {
        // openvpnDead - 进程未启动
        // openvpnBroken - 未连接
        // openvpnNormal - 正常
        // openvpnUnknownStatus - 用于调试
        connected: '',
        rtt: 0,
        tx_MB: 0,
        rx_MB: 0
      },
      refreshSettingsTimer: null,
      refreshStatusTimer: null
    }
  },
  created() {
    this.refreshSettings()
    this.refreshStatus()

    this.refreshSettingsTimer = setInterval(() => {
      console.log('Get Settings...')
      this.refreshSettings()
    }, 10000)

    this.refreshStatusTimer = setInterval(() => {
      console.log('Get Status...')
      this.refreshStatus()
    }, 3000)
  },
  beforeUnmount() {
    if (this.refreshSettingsTimer) {
      clearInterval(this.refreshSettingsTimer)
    }

    if (this.refreshStatusTimer) {
      clearInterval(this.refreshStatusTimer)
    }
  },
  methods: {
    refreshSettings() {
      this.fetchSettingsRemoteIP()
      this.fetchSettingsRemotePort()
      this.fetchSettingsTransBytes()
      console.log(this.settings)
    },
    fetchSettingsRemoteIP() {
      // console.log('fetch remote ip')
      this.$oui.call('sdwan', 'getRemoteIP').then(ip => {
        if (Array.isArray(ip))
          this.settings.remote_ip = ip[0] || ''
        else if (typeof ip === 'string')
          this.settings.remote_ip = ip
        else
          this.settings.remote_ip = ''
      }).catch(() => {
        this.settings.remote_ip = ''
      })
    },
    fetchSettingsRemotePort() {
      // console.log('fetch remote port')
      this.$oui.call('sdwan', 'getRemotePort').then(port => {
        this.settings.remote_port = Number(port)
        // console.log('fetchSettingsRemotePort: ', this.settings.remote_port)
      })
    },
    fetchSettingsTransBytes() {
      // console.log('fetch trans data bytes')
      this.$oui.call('sdwan', 'getTransBytes').then(bytes => {
        this.status.tx_MB = (bytes.tx_bytes / 1024 / 1024).toFixed(2)
        this.status.rx_MB = (bytes.rx_bytes / 1024 / 1024).toFixed(2)
        // console.log('fetchSettingsTransBytes tx_MB: ', this.status.tx_bytes)
        // console.log('fetchSettingsTransBytes rx_MB: ', this.status.rx_bytes)
      })
    },
    refreshStatus() {
      this.fetchStatusConnectStatus()
      this.fetchStatusRTT()
      console.log(this.status)
    },
    fetchStatusConnectStatus() {
      this.$oui.call('sdwan', 'getStatusConnectStatus').then(status => {
        switch (status) {
        case 'openvpnDead' :
          this.status.connected = '未启动'
          break
        case 'openvpnBroken':
          this.status.connected = '连接断开'
          break
        case 'openvpnNormal':
          this.status.connected = '正常'
          break
        default:
          this.status.connected = '未知状态'
        }
      })
    },
    fetchStatusRTT() {
      this.$oui.call('sdwan', 'getStatusRTT').then(rtt_ms => {
        this.status.rtt = rtt_ms.toFixed(2)
      })
    }
  }



}

</script>

<style scoped>
.sdwan-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--oui-space-4);
  align-items: start;
}

.sdwan-status-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--oui-space-5) var(--oui-space-4);
}

@media (max-width: 1024px) {
  .sdwan-grid {
    grid-template-columns: 1fr;
  }
}

@media (max-width: 768px) {
  .sdwan-status-grid {
    grid-template-columns: 1fr;
  }
}
</style>

<i18n src="./locale.json"/>
