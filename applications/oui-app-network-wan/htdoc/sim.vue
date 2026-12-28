<template>
  <div class="oui-page sim-page">
    <div class="oui-page-header">
      <div class="oui-page-heading">
        <h1 class="oui-page-title">SIM 卡</h1>
        <div class="oui-page-desc">{{ settings.alias || '-' }} · {{ settings.interface || '-' }}</div>
      </div>
    </div>

    <el-tabs v-model="simTab" :before-leave="beforeTabLeave" class="sim-detail-tabs">
      <!-- Tab 1: 实时状态 -->
      <el-tab-pane label="实时状态" name="status" lazy>
        <div class="status-tab-content">
          <!-- 整体左右布局: 左侧连接状态/SIM信息/短信/驻留小区等, 右侧信号历史图表 + AT日志 -->
          <div class="status-content-grid">
            <div class="status-main-col">
              <!-- 连接状态概览: 状态/制式 + 信号强度 + 数据统计 + 地址信息 -->
              <section ref="statusOverviewCard" class="oui-section status-overview-card">
            <div class="oui-section-header">
              <span class="oui-section-title">{{ $t('连接状态') }}</span>
              <span class="status-update-text">
                <span class="oui-muted">{{ $t('状态更新时间') }}</span>
                {{ statusTimeText }}
              </span>
            </div>
            <div class="oui-section-body">
              <div class="status-overview-main">
                <div class="status-identity">
                  <el-tag size="large" effect="light" :type="getStatusClass()" class="status-state-tag">{{ getStatusText() }}</el-tag>
                  <div class="status-meta-list">
                    <div class="status-meta-item">
                      <span class="status-meta-label">{{ $t('网络接入技术') }}</span>
                      <span class="status-meta-value">{{ isNoService ? '无服务' : (status.rat || '-') }}</span>
                    </div>
                    <div class="status-meta-item">
                      <span class="status-meta-label">{{ $t('Real Band') }}</span>
                      <span class="status-meta-value">{{ getRealBandTypeText() || '-' }}</span>
                    </div>
                  </div>
                </div>

                <div class="signal-panels">
                  <template v-if="signalEmptyState">
                    <div class="signal-panel signal-panel-empty">
                      <div class="status-block-title">信号强度</div>
                      <div class="signal-empty">
                        <span class="signal-empty-icon">
                          <el-icon :size="16"><component :is="signalEmptyState.icon" /></el-icon>
                        </span>
                        <span class="signal-empty-text">
                          <span class="signal-empty-title">{{ signalEmptyState.title }}</span>
                          <span class="signal-empty-desc">{{ signalEmptyState.desc }}</span>
                        </span>
                      </div>
                    </div>
                  </template>
                  <template v-else>
                    <div v-if="nrSignalPanelVisible" class="signal-panel">
                      <div class="status-block-title">5G信号强度</div>
                      <div class="signal-metrics">
                        <div v-for="item in nrSignalItems" :key="item.key" class="signal-metric">
                          <div class="signal-metric-head">
                            <span class="signal-metric-name">{{ item.label }}<span class="signal-metric-desc">/{{ item.desc }}</span></span>
                            <span v-if="item.quality" class="signal-metric-quality" :class="'is-' + item.tone">{{ item.quality }}</span>
                          </div>
                          <span class="signal-metric-value">
                            <el-tag size="small" :type="getSignalColor(item.value, item.key)">{{ item.value || '-' }}</el-tag>
                            <span class="signal-metric-unit">{{ item.unit }}</span>
                          </span>
                        </div>
                      </div>
                    </div>

                    <div v-if="lteSignalPanelVisible" class="signal-panel">
                      <div class="status-block-title">LTE信号强度</div>
                      <div class="signal-metrics">
                        <div v-for="item in lteSignalItems" :key="item.key" class="signal-metric">
                          <div class="signal-metric-head">
                            <span class="signal-metric-name">{{ item.label }}<span class="signal-metric-desc">/{{ item.desc }}</span></span>
                            <span v-if="item.quality" class="signal-metric-quality" :class="'is-' + item.tone">{{ item.quality }}</span>
                          </div>
                          <span class="signal-metric-value">
                            <el-tag size="small" :type="getSignalColor(item.value, item.key)">{{ item.value || '-' }}</el-tag>
                            <span class="signal-metric-unit">{{ item.unit }}</span>
                          </span>
                        </div>
                      </div>
                    </div>
                  </template>
                </div>

                <div class="traffic-panel">
                  <div class="status-block-title">数据统计</div>
                  <div class="traffic-metrics">
                    <div class="traffic-metric">
                      <span class="traffic-metric-label">发送</span>
                      <span class="traffic-metric-value">{{ formatBytes(status.interface.txBytes) }}</span>
                    </div>
                    <div class="traffic-metric">
                      <span class="traffic-metric-label">接收</span>
                      <span class="traffic-metric-value">{{ formatBytes(status.interface.rxBytes) }}</span>
                    </div>
                  </div>
                </div>
              </div>

              <div class="status-address-row">
                <div class="status-address-item">
                  <span class="status-address-label">{{ $t('IP Address') }}</span>
                  <span class="status-address-value oui-mono">{{ status.interface.ip || '-' }}</span>
                </div>
                <div class="status-address-item">
                  <span class="status-address-label">{{ $t('Netmask') }}</span>
                  <span class="status-address-value oui-mono">{{ status.interface.mask || '-' }}</span>
                </div>
                <div class="status-address-item">
                  <span class="status-address-label">{{ $t('Gateway') }}</span>
                  <span class="status-address-value oui-mono">{{ status.interface.gateway || '-' }}</span>
                </div>
                <div class="status-address-item">
                  <span class="status-address-label">{{ $t('MAC') }}</span>
                  <span class="status-address-value oui-mono">{{ status.interface.mac || '-' }}</span>
                </div>
              </div>
            </div>
          </section>

              <!-- SIM卡状态 / 模组信息 -->
              <div ref="statusInfoPair" class="status-info-pair">
                <section class="oui-section">
                  <div class="oui-section-header">
                    <span class="oui-section-title">{{ $t('SIM卡状态') }}</span>
                  </div>
                  <div class="oui-section-body">
                    <div class="fact-grid">
                      <div class="fact-item">
                        <span class="fact-label">状态</span>
                        <span class="fact-value">{{ formatSimStatus(sim.status) }}</span>
                      </div>
                      <div class="fact-item">
                        <span class="fact-label">{{ $t('Operator') }}</span>
                        <span class="fact-value">{{ sim.mcc }}{{ sim.mnc }} {{ formatSimOperator(sim.operator) }}</span>
                      </div>
                      <div class="fact-item">
                        <span class="fact-label">{{ $t('IMSI') }}</span>
                        <span class="fact-value oui-mono">{{ productInfo.imsi || '-' }}</span>
                      </div>
                      <div class="fact-item">
                        <span class="fact-label">{{ $t('ICCID') }}</span>
                        <span class="fact-value oui-mono">{{ productInfo.iccid || '-' }}</span>
                      </div>
                    </div>
                  </div>
                </section>

                <section class="oui-section">
                  <div class="oui-section-header">
                    <span class="oui-section-title">{{ $t('模组信息') }}</span>
                  </div>
                  <div class="oui-section-body">
                    <div class="fact-grid">
                      <div class="fact-item">
                        <span class="fact-label">模组型号</span>
                        <span class="fact-value">{{ productInfo.product || '-' }}</span>
                      </div>
                      <div class="fact-item">
                        <span class="fact-label">{{ $t('模组版本') }}</span>
                        <span class="fact-value">{{ productInfo.revision || '-' }}</span>
                      </div>
                      <div class="fact-item">
                        <span class="fact-label">{{ $t('IMEI') }}</span>
                        <span class="fact-value oui-mono">{{ productInfo.imei || '-' }}</span>
                      </div>
                    </div>
                  </div>
                </section>
              </div>

              <!-- 短信卡片: 位于SIM卡状态/模组信息下方, 当前驻留小区上方 -->
              <section ref="smsCard" class="oui-section sms-card" @click="markSmsRead">
                <div class="oui-section-header">
                  <span class="oui-section-title">短信</span>
                  <span class="sms-card-head-right">
                    <el-tag v-if="smsUnread > 0" size="small" type="danger" effect="light" class="sms-new-tag">新短信 {{ smsUnread }}</el-tag>
                    <span v-if="smsMessages.length" class="sms-card-count">{{ smsMessages.length }} 条</span>
                  </span>
                </div>
                <div class="oui-section-body sms-body">
                  <div v-if="(smsLoading || smsPending) && !smsMessages.length" class="sms-empty-tip">加载中...</div>
                  <el-empty
                    v-else-if="!smsMessages.length"
                    class="sms-empty"
                    :image-size="42"
                    :description="smsError || '暂无短信'"
                  />
                  <div v-else class="sms-list">
                    <div
                      v-for="sms in smsMessages"
                      :key="sms.id"
                      class="sms-item"
                      :class="{ 'is-unread': !sms.read }"
                    >
                      <div class="sms-item-head">
                        <span class="sms-item-sender" :title="sms.sender || ''">{{ sms.sender || '未知号码' }}</span>
                        <span class="sms-item-time">{{ sms.time || '-' }}</span>
                      </div>
                      <div class="sms-item-content">{{ sms.content || '（空短信）' }}</div>
                    </div>
                  </div>
                </div>
              </section>

              <!-- 当前驻留小区: 点击卡片查看完整列表 -->
              <section
                class="oui-section resident-card"
                :class="{ 'is-clickable': !isNoService && monsc.cell.arfcn }"
                :title="!isNoService && monsc.cell.arfcn ? '点击查看完整列表' : undefined"
                @click="openPreferDialog('resident')"
              >
                <div class="oui-section-header">
                  <span class="oui-section-title">{{ $t('当前驻留小区') }}{{ isNoService ? '-无服务' : monsc.cell.type === 'nr' ? '-NR(5G)' : monsc.cell.type === 'lte' ? '-LTE' : '' }}</span>
                </div>
                <div class="oui-section-body">
                  <el-empty v-if="isNoService" description="无服务" :image-size="52" />
                  <el-empty v-else-if="!monsc.cell.arfcn" :description="$t('暂无数据')" :image-size="52" />
                  <div v-else class="fact-grid cell-facts">
                    <div class="fact-item">
                      <span class="fact-label">频段</span>
                      <span class="fact-value">{{ getCellBand(monsc.cell.type, monsc.cell.arfcn) }}</span>
                    </div>
                    <div class="fact-item">
                      <span class="fact-label">频点</span>
                      <span class="fact-value">{{ monsc.cell.arfcn || '-' }}</span>
                    </div>
                    <div v-if="monsc.cell.type === 'nr'" class="fact-item">
                      <span class="fact-label">SCS / kHz</span>
                      <span class="fact-value">{{ formatScsKhz(monsc.cell.scs) }}</span>
                    </div>
                    <div class="fact-item">
                      <span class="fact-label">小区标识</span>
                      <span class="fact-value">{{ monsc.cell.cell_id || '-' }}</span>
                    </div>
                    <div class="fact-item">
                      <span class="fact-label">PCI(十六进制)</span>
                      <span class="fact-value">{{ monsc.cell.pci || '-' }}</span>
                    </div>
                    <div class="fact-item">
                      <span class="fact-label">PCI(十进制)</span>
                      <span class="fact-value">{{ pciDecText(monsc.cell.pci) }}</span>
                    </div>
                    <div class="fact-item">
                      <span class="fact-label">TAC</span>
                      <span class="fact-value">{{ monsc.cell.tac || '-' }}</span>
                    </div>
                    <div class="fact-item">
                      <span class="fact-label">RSRP / dBm</span>
                      <span class="fact-value">
                        <el-tag size="small" :type="getSignalColor(monsc.cell.rsrp, 'rsrp')">{{ monsc.cell.rsrp || '-' }}</el-tag>
                      </span>
                    </div>
                    <div class="fact-item">
                      <span class="fact-label">RSRQ / dB</span>
                      <span class="fact-value">
                        <el-tag size="small" :type="getSignalColor(monsc.cell.rsrq, 'rsrq')">{{ monsc.cell.rsrq || '-' }}</el-tag>
                      </span>
                    </div>
                    <div v-if="monsc.cell.type === 'nr'" class="fact-item">
                      <span class="fact-label">SINR / dBm</span>
                      <span class="fact-value">
                        <el-tag size="small" :type="getSignalColor(monsc.cell.sinr, 'sinr')">{{ monsc.cell.sinr || '-' }}</el-tag>
                      </span>
                    </div>
                    <div v-if="monsc.cell.type === 'lte'" class="fact-item">
                      <span class="fact-label">RSSI / dBm</span>
                      <span class="fact-value">
                        <el-tag size="small" :type="getSignalColor(monsc.cell.rssi, 'rssi')">{{ monsc.cell.rssi || '-' }}</el-tag>
                      </span>
                    </div>
                  </div>
                </div>
              </section>

              <!-- 5G / LTE 锁频与锁小区状态 -->
              <div ref="statusLockGrid" class="status-card-grid">
                <section v-for="lock in lockStatusSections" :key="lock.key" class="oui-section lock-card">
                  <div class="oui-section-header">
                    <span class="oui-section-title">{{ $t(lock.title) }}</span>
                  </div>
                  <div class="oui-section-body">
                    <div class="lock-info-row">
                      <span class="lock-info-label">锁状态</span>
                      <span class="lock-info-value">{{ lock.statusText }}</span>
                    </div>
                    <el-alert
                      v-if="lock.applyError"
                      class="lock-apply-error"
                      type="error"
                      :closable="false"
                      show-icon
                      :title="lock.applyError"
                    />
                    <template v-if="!lock.unlocked">
                      <div v-if="lock.rows.length" class="lock-item-list">
                        <div v-for="(row, idx) in lock.rows" :key="idx" class="lock-item">
                          <el-tag size="small" class="lock-item-band">{{ row.band }}</el-tag>
                          <span class="lock-item-field">
                            <span class="lock-item-label">频点</span>
                            <span class="lock-item-value">{{ row.arfcn }}</span>
                          </span>
                          <span v-if="lock.isNr" class="lock-item-field">
                            <span class="lock-item-label">SCS</span>
                            <span class="lock-item-value">{{ row.scs || '-' }}</span>
                          </span>
                          <span class="lock-item-field">
                            <span class="lock-item-label">PCI</span>
                            <span class="lock-item-value">{{ row.pci }}</span>
                          </span>
                        </div>
                      </div>
                      <span v-else class="lock-empty-text">暂无锁定参数</span>
                    </template>
                    <span v-else class="lock-empty-text">当前未锁定频段或小区</span>
                  </div>
                </section>
              </div>
            </div>

            <!-- 右侧: 信号历史图表 + AT指令日志终端 -->
            <div class="status-side-col">
              <section
                ref="signalHistoryCard"
                class="oui-section signal-history-card"
                :class="{ 'is-expanded': signalHistoryExpanded, 'is-empty': !signalHistoryHasData }"
                :title="signalHistoryHasData ? (signalHistoryExpanded ? '双击还原' : '双击放大') : ''"
                @dblclick="signalHistoryHasData && toggleSignalHistoryExpand()"
              >
                <div v-if="signalHistoryHasData" class="oui-section-body signal-history-body">
                  <div class="signal-history-item">
                    <div class="signal-history-head">
                      <span class="signal-history-name">RSRP<span class="signal-history-desc">/信号强度</span></span>
                      <span class="signal-history-head-right">
                        <span v-if="signalHistoryLatest.rsrpTone !== 'unknown'" class="signal-history-quality" :class="'is-' + signalHistoryLatest.rsrpTone">{{ signalHistoryLatest.rsrpQuality }}</span>
                        <span class="signal-history-value">{{ signalHistoryLatest.rsrp }}</span>
                      </span>
                    </div>
                    <div ref="signalRsrpChart" class="signal-history-echart"></div>
                    <div class="signal-history-zones">
                      <span v-for="zone in signalZoneLegends.rsrp" :key="zone.name" class="signal-history-zone">
                        <i class="signal-history-zone-dot" :style="{ background: zone.dot }"></i>{{ zone.text }}
                      </span>
                    </div>
                  </div>
                  <div class="signal-history-item">
                    <div class="signal-history-head">
                      <span class="signal-history-name">RSRQ<span class="signal-history-desc">/信号接收质量</span></span>
                      <span class="signal-history-head-right">
                        <span v-if="signalHistoryLatest.rsrqTone !== 'unknown'" class="signal-history-quality" :class="'is-' + signalHistoryLatest.rsrqTone">{{ signalHistoryLatest.rsrqQuality }}</span>
                        <span class="signal-history-value">{{ signalHistoryLatest.rsrq }}</span>
                      </span>
                    </div>
                    <div ref="signalRsrqChart" class="signal-history-echart"></div>
                    <div class="signal-history-zones">
                      <span v-for="zone in signalZoneLegends.rsrq" :key="zone.name" class="signal-history-zone">
                        <i class="signal-history-zone-dot" :style="{ background: zone.dot }"></i>{{ zone.text }}
                      </span>
                    </div>
                  </div>
                  <div class="signal-history-item">
                    <div class="signal-history-head">
                      <span class="signal-history-name">SINR<span class="signal-history-desc">/信噪比</span></span>
                      <span class="signal-history-head-right">
                        <span v-if="signalHistoryLatest.sinrTone !== 'unknown'" class="signal-history-quality" :class="'is-' + signalHistoryLatest.sinrTone">{{ signalHistoryLatest.sinrQuality }}</span>
                        <span class="signal-history-value">{{ signalHistoryLatest.sinr }}</span>
                      </span>
                    </div>
                    <div ref="signalSinrChart" class="signal-history-echart"></div>
                    <div class="signal-history-zones">
                      <span v-for="zone in signalZoneLegends.sinr" :key="zone.name" class="signal-history-zone">
                        <i class="signal-history-zone-dot" :style="{ background: zone.dot }"></i>{{ zone.text }}
                      </span>
                    </div>
                  </div>
                </div>
                <div v-else class="signal-history-empty">
                  <span class="signal-history-empty-icon">
                    <el-icon :size="22"><TrendCharts /></el-icon>
                  </span>
                  <div class="signal-history-empty-title">{{ signalHistoryEmptyState.title }}</div>
                  <p class="signal-history-empty-desc">{{ signalHistoryEmptyState.desc }}</p>
                </div>
              </section>

              <section
                ref="atLogCard"
                class="oui-section at-log-card"
                :class="{ 'is-expanded': atLogExpanded }"
                @dblclick="toggleAtLogExpand"
              >
                <div class="oui-section-header">
                  <span class="oui-section-title">AT 指令日志</span>
                </div>
                <div class="at-log-body">
                  <div class="at-log-terminal" ref="atLogTerminal" @scroll="handleAtLogScroll">
                    <el-empty v-if="atLogs.length === 0" class="at-log-empty" :image-size="40" description="暂无AT指令日志" />
                    <div
                      v-for="(entry, idx) in atLogs"
                      :key="entry.seq || `gap-${idx}`"
                      v-show="!atLogErrorOnly || (entry.kind !== 'gap' && cleanAtLogRes(entry).indexOf('OK') === -1)"
                      class="at-log-entry"
                      :class="{ 'is-gap': entry.kind === 'gap' }"
                    >
                      <template v-if="entry.kind === 'gap'">
                        <div class="at-log-gap">{{ entry.message }}</div>
                      </template>
                      <template v-else>
                        <div class="at-log-entry-head">#{{ entry.seq }} {{ entry.ts || '-' }} {{ entry.tty || '-' }} : {{ entry.cmd }}</div>
                        <pre class="at-log-line at-log-res" :class="getAtLogResultClass(cleanAtLogRes(entry))">{{ cleanAtLogRes(entry) }}</pre>
                      </template>
                    </div>
                  </div>
                  <div class="at-log-actions" @dblclick.stop>
                    <span class="at-log-hint">双击放大</span>
                    <el-button v-if="atLogExpanded" size="small" @click.stop="closeAtLogExpand">关闭</el-button>
                    <el-button size="small" :type="atLogErrorOnly ? 'danger' : 'default'" @click.stop="atLogErrorOnly = !atLogErrorOnly">
                      {{ atLogErrorOnly ? '显示全部' : '只看错误' }}
                    </el-button>
                  </div>
                </div>
              </section>
            </div>
          </div>

          <!-- 双击放大时的遮罩, 点击退出放大 -->
          <div v-if="signalHistoryExpanded" class="signal-history-backdrop" @click="closeSignalHistoryExpand"></div>
          <div v-if="atLogExpanded" class="at-log-backdrop" @click="closeAtLogExpand"></div>

          <div class="oui-actionbar status-tab-actions">
            <el-button type="warning" @click="goBack">{{ $t('Back') }}</el-button>
          </div>
        </div>
      </el-tab-pane>

      <!-- Tab 2: 基本设置 -->
      <el-tab-pane label="基本设置" name="basic" lazy>
        <section class="oui-section">
          <div class="oui-section-header">
            <span class="oui-section-title">基本设置</span>
          </div>
          <div class="oui-section-body">
            <div class="basic-settings-grid">
            <el-form :model="settings" label-width="120px" class="config-form basic-form" label-align="left" label-position="left">
              <el-form-item :label="$t('Enable')">
                <el-switch
                  :model-value="settings.enable"
                  @update:model-value="handleEnableChange"
                  inline-prompt
                  :active-text="'开'"
                  :inactive-text="'关'"
                  class="wan-enable-switch"
                />
              </el-form-item>

              <el-form-item :label="$t('Network Access')">
                <el-select v-model="settings.net" :placeholder="$t('Select access type')" class="sim-full-width">
                  <el-option :label="$t('AUTO')" value="AUTO"/>
                  <el-option label="SA" value="SA"/>
                  <el-option label="NSA" value="NSA"/>
                  <el-option label="LTE" value="LTE"/>
                </el-select>
              </el-form-item>

              <el-form-item :label="$t('Authentication')">
                <el-select v-model="settings.auth" :placeholder="$t('Select auth type')" class="sim-full-width">
                  <el-option :label="$t('AUTO')" value="AUTO"/>
                  <el-option label="PAP" value="PAP"/>
                  <el-option label="CHAP" value="CHAP"/>
                  <el-option :label="$t('NONE')" value="none"/>
                </el-select>
              </el-form-item>

              <el-form-item :label="$t('USER')">
                <el-input v-model="settings.username" placeholder="请输入用户名"/>
              </el-form-item>

              <el-form-item :label="$t('PASSWD')">
                <el-input v-model="settings.password" placeholder="请输入密码"/>
              </el-form-item>

              <el-form-item label="APN">
                <el-input v-model="settings.apn" placeholder="请输入 APN"/>
              </el-form-item>
            </el-form>

            <div class="basic-detection-panel">
              <div class="basic-detection-title">网络探测</div>
              <div class="sim-detection-section">
                <div class="sim-detection-tip">勾选启用,任一地址可通即视为可上网</div>
                <div class="sim-detection-list">
                  <el-empty v-if="settings.detection_hosts.length === 0" class="sim-detection-empty" :image-size="40" description="暂无探测地址，请在下方添加" />
                  <div v-for="(entry, idx) in settings.detection_hosts" :key="entry.host" class="sim-detection-item">
                    <el-checkbox v-model="entry.enabled" class="sim-detection-check">
                      <span class="sim-detection-host">{{ entry.host }}</span>
                    </el-checkbox>
                    <el-button circle size="small" plain type="danger" aria-label="删除" title="删除该地址" @click="removeDetectionHost(idx)">
                      <el-icon><Minus /></el-icon>
                    </el-button>
                  </div>
                </div>
                <div class="sim-detection-add">
                  <el-input
                    v-model="detectionNewHost"
                    size="small"
                    placeholder="输入 IPv4 地址，如 223.5.5.5"
                    class="sim-detection-add-input"
                    @keyup.enter="addDetectionHost"
                  />
                  <el-button size="small" type="primary" plain @click="addDetectionHost">添加</el-button>
                </div>
              </div>
            </div>
            </div>

            <div class="oui-actionbar">
              <el-button type="warning" @click="goBack">{{ $t('Back') }}</el-button>
              <el-button type="danger" @click="resetConfig">{{ $t('Reset to Default') }}</el-button>
              <el-button type="primary" @click="saveConfig">{{ $t('Save Configuration') }}</el-button>
            </div>
          </div>
        </section>
      </el-tab-pane>

      <!-- Tab 3: 锁频段 -->
      <el-tab-pane label="频段设置" name="bandlock" lazy>
        <div class="pci-tab-grid band-settings-grid">
          <!-- 左栏: 频段锁定设置 -->
          <section class="oui-section">
            <div class="oui-section-header">
              <span class="oui-section-title">频段锁定设置</span>
            </div>
            <div class="oui-section-body">
              <div class="band-lock-form" :class="{ 'is-disabled': bandSettingsDisabled }">
                <!-- 锁 NR 频段: 频段列表首项为「解锁」 -->
                <div class="band-lock-row">
                  <span class="band-lock-title">锁 NR 频段</span>
                  <div class="band-lock-body">
                    <el-radio-group
                      v-model="settings.nrBand"
                      class="band-seg-group"
                      :disabled="bandSettingsDisabled"
                      @change="selectNRBandOption"
                    >
                      <el-radio-button
                        v-for="opt in getNRBandOptions()"
                        :key="opt"
                        :value="opt"
                      >
                        {{ opt === 'unlocked' ? '解锁' : opt }}
                      </el-radio-button>
                    </el-radio-group>
                  </div>
                </div>

                <!-- 锁 LTE 频段: 与 NR 同构 -->
                <div class="band-lock-row">
                  <span class="band-lock-title">锁 LTE 频段</span>
                  <div class="band-lock-body">
                    <el-radio-group
                      v-model="settings.lteBand"
                      class="band-seg-group"
                      :disabled="bandSettingsDisabled"
                      @change="selectLTEBandOption"
                    >
                      <el-radio-button
                        v-for="opt in getLTEBandOptions()"
                        :key="opt"
                        :value="opt"
                      >
                        {{ opt === 'unlocked' ? '解锁' : opt }}
                      </el-radio-button>
                    </el-radio-group>
                  </div>
                </div>
              </div>

              <div class="oui-actionbar">
                <el-button type="warning" @click="goBack">{{ $t('Back') }}</el-button>
                <el-button type="danger" :disabled="bandSettingsDisabled" @click="resetConfig">{{ $t('Reset to Default') }}</el-button>
                <el-button type="primary" :disabled="bandSettingsDisabled" @click="saveConfig">{{ $t('Save Configuration') }}</el-button>
              </div>
            </div>
          </section>

          <!-- 右栏: 锁频段/锁小区状态(5G与LTE上下排列) -->
          <div class="band-status-row">
            <section v-for="lock in lockStatusSections" :key="lock.key" class="oui-section lock-card band-lock-card">
              <div class="oui-section-header">
                <span class="oui-section-title">{{ $t(lock.title) }}</span>
              </div>
              <div class="oui-section-body">
                <div class="lock-info-row">
                  <span class="lock-info-label">锁状态</span>
                  <span class="lock-info-value">{{ lock.statusText }}</span>
                </div>
                <div class="lock-info-row">
                  <span class="lock-info-label">锁定频段</span>
                  <div class="lock-info-value lock-info-tags">
                    <template v-if="lock.bandList.length">
                      <el-tag v-for="band in lock.bandList" :key="band" size="small">{{ band }}</el-tag>
                    </template>
                    <span v-else class="lock-info-empty">{{ lock.unlocked ? '未锁定' : '暂无锁定频段' }}</span>
                  </div>
                </div>
                <el-alert
                  v-if="lock.applyError"
                  class="lock-apply-error"
                  type="error"
                  :closable="false"
                  show-icon
                  :title="lock.applyError"
                />
              </div>
            </section>
          </div>
        </div>
      </el-tab-pane>

      <!-- Tab 4: PCI小区设置(优选PCI小区 / 手动锁PCI小区) -->
      <el-tab-pane label="PCI小区设置" name="pcilock" lazy>
        <div class="pci-tab-grid pci-settings-grid">
          <section class="oui-section pci-config-card">
            <div class="oui-section-header">
              <span class="oui-section-title">PCI小区设置</span>
            </div>
            <div class="oui-section-body">
              <fieldset class="pci-lock-fieldset" :class="{ 'is-disabled': pciSettingsDisabled }" :disabled="pciSettingsDisabled">
              <el-form :model="settings" label-width="120px" class="config-form" label-align="left" label-position="left">
                <!-- for="" 让 Element 用 div 渲染标签, 避免 label[for] 指向 radio-group 容器 -->
                <el-form-item label="锁定方式" class="sim-lock-form-item" for="">
                  <el-radio-group v-model="settings.pci_mode" size="small">
                    <el-tooltip
                      content="按驻留稳定性自动优选小区<br/>探测完成后锁定最优小区并重新拨号"
                      raw-content
                      effect="light"
                      popper-class="sim-prefer-tip-popper"
                      placement="top"
                    >
                      <el-radio-button value="prefer">自动优选小区</el-radio-button>
                    </el-tooltip>
                    <el-radio-button value="manual">手动锁小区</el-radio-button>
                  </el-radio-group>
                </el-form-item>

                <!-- 手动锁PCI小区: 显示 NR/LTE PCI 锁定配置 -->
                <template v-if="settings.pci_mode === 'manual'">
                  <el-form-item label="锁 NR PCI" class="sim-lock-form-item">
                    <div class="sim-lock-section">
                      <div class="sim-lock-head">
                        <el-switch :model-value="settings.nr_pci.enabled" size="small" @change="handleNRPciToggle"/>
                        <span class="sim-lock-head-text">{{ settings.nr_pci.enabled ? '已启用锁定' : '未启用, 打开开关后配置锁定条目' }}</span>
                      </div>

                      <template v-if="settings.nr_pci.enabled">
                        <div class="sim-pci-table">
                          <div v-for="(entry, idx) in settings.nr_pci.items" :key="idx" class="sim-pci-entry-row">
                            <el-input v-model="entry.pcid" placeholder="PCID(十进制)" class="sim-pci-input" size="small" @change="handleNRPciInputChange(idx, 'pcid')"/>
                            <el-input v-model="entry.freq" placeholder="频点" class="sim-pci-input" size="small" @change="handleNRPciInputChange(idx, 'freq')"/>
                            <el-select v-model="entry.band" placeholder="频段" class="sim-pci-input" size="small" @change="handleNRPciInputChange(idx, 'band')">
                              <el-option label="n1" value="1"/>
                              <el-option label="n3" value="3"/>
                              <el-option label="n5" value="5"/>
                              <el-option label="n8" value="8"/>
                              <el-option label="n28" value="28"/>
                              <el-option label="n41" value="41"/>
                              <el-option label="n78" value="78"/>
                              <el-option label="n79" value="79"/>
                            </el-select>
                            <el-select v-model="entry.scs" placeholder="子载波间隔" class="sim-pci-input" size="small" @change="handleNRPciInputChange(idx, 'scs')">
                              <el-option
                                v-for="opt in getNrScsOptions(entry.band)"
                                :key="opt.value"
                                :label="opt.label"
                                :value="opt.value"
                              >
                                {{ opt.label }}<span v-if="opt.recommended">（推荐）</span>
                              </el-option>
                            </el-select>
                            <div class="sim-pci-actions">
                              <el-button circle size="small" plain type="danger" aria-label="删除" title="删除该条目" @click="removeNRPciEntry(idx)">
                                <el-icon><Minus /></el-icon>
                              </el-button>
                              <el-button
                                circle
                                size="small"
                                plain
                                type="primary"
                                class="sim-pci-add-btn"
                                :class="{ 'is-placeholder': idx !== settings.nr_pci.items.length - 1 }"
                                aria-label="添加条目"
                                title="添加条目"
                                @click="addNRPciEntry"
                              >
                                <el-icon><Plus /></el-icon>
                              </el-button>
                            </div>
                          </div>
                        </div>

                        <div class="sim-pci-foot">
                          <div class="sim-pci-foot-item">
                            <span class="sim-pci-foot-label">允许重选切换小区</span>
                            <el-switch v-model="settings.nr_pci.reSelEnabled" size="small"/>
                          </div>
                        </div>
                      </template>
                    </div>
                  </el-form-item>

                  <el-form-item label="锁 LTE PCI" class="sim-lock-form-item">
                    <div class="sim-lock-section">
                      <div class="sim-lock-head">
                        <el-switch :model-value="settings.lte_pci.enabled" size="small" @change="handleLtePciToggle"/>
                        <span class="sim-lock-head-text">{{ settings.lte_pci.enabled ? '已启用锁定' : '未启用, 打开开关后配置锁定条目' }}</span>
                      </div>

                      <template v-if="settings.lte_pci.enabled">
                        <div class="sim-pci-table is-lte">
                          <div v-for="(entry, idx) in settings.lte_pci.items" :key="idx" class="sim-pci-entry-row">
                            <el-input v-model="entry.pcid" placeholder="PCID" class="sim-pci-input" size="small" @change="handleLtePciInputChange(idx)"/>
                            <el-input v-model="entry.freq" placeholder="频点" class="sim-pci-input" size="small" @change="handleLtePciInputChange(idx)"/>
                            <el-select v-model="entry.band" placeholder="频段" class="sim-pci-input" size="small" @change="handleLtePciInputChange(idx)">
                              <el-option label="b1" value="1"/>
                              <el-option label="b3" value="3"/>
                              <el-option label="b5" value="5"/>
                              <el-option label="b8" value="8"/>
                              <el-option label="b34" value="34"/>
                              <el-option label="b39" value="39"/>
                              <el-option label="b40" value="40"/>
                              <el-option label="b41" value="41"/>
                            </el-select>
                            <div class="sim-pci-actions">
                              <el-button circle size="small" plain type="danger" aria-label="删除" title="删除该条目" @click="removeLtePciEntry(idx)">
                                <el-icon><Minus /></el-icon>
                              </el-button>
                              <el-button
                                circle
                                size="small"
                                plain
                                type="primary"
                                class="sim-pci-add-btn"
                                :class="{ 'is-placeholder': idx !== settings.lte_pci.items.length - 1 }"
                                aria-label="添加条目"
                                title="添加条目"
                                @click="addLtePciEntry"
                              >
                                <el-icon><Plus /></el-icon>
                              </el-button>
                            </div>
                          </div>
                        </div>

                        <div class="sim-pci-foot">
                          <div class="sim-pci-foot-item">
                            <span class="sim-pci-foot-label">允许重选切换小区</span>
                            <el-switch v-model="settings.lte_pci.reSelEnabled" size="small"/>
                          </div>
                        </div>
                      </template>
                    </div>
                  </el-form-item>
                </template>

                <!-- 优选PCI小区: 由模组按信号质量自动选优小区 -->
                <template v-else>
                  <el-form-item label="优选策略" class="sim-lock-form-item" for="">
                    <el-radio-group v-model="settings.pci_prefer.strategy" size="small">
                      <el-radio value="stability">按驻留稳定性</el-radio>
                    </el-radio-group>
                  </el-form-item>
                  <el-form-item label="探测时长" class="sim-lock-form-item">
                    <div class="sim-prefer-row">
                      <el-tooltip
                        content="探测时长(秒), 探测结束后按优选结果锁定小区"
                        effect="light"
                        popper-class="sim-prefer-tip-popper"
                        placement="top"
                      >
                        <el-input-number
                          v-model="settings.pci_prefer.timeout"
                          :min="30"
                          :max="300"
                          :step="30"
                          size="small"
                          controls-position="right"
                          class="sim-prefer-input"
                        />
                      </el-tooltip>
                      <span class="sim-prefer-hint">秒</span>
                    </div>
                  </el-form-item>
                  <el-form-item label="小区数量" class="sim-lock-form-item">
                    <div class="sim-prefer-row">
                      <el-tooltip
                        content="探测结束后按稳定性和信号强度优选锁定的小区数量(1-5)"
                        effect="light"
                        popper-class="sim-prefer-tip-popper"
                        placement="top"
                      >
                        <el-input-number
                          v-model="settings.pci_prefer.count"
                          :min="1"
                          :max="5"
                          :step="1"
                          size="small"
                          controls-position="right"
                          class="sim-prefer-input"
                        />
                      </el-tooltip>
                      <span class="sim-prefer-hint">个</span>
                    </div>
                  </el-form-item>
                  <el-form-item label="排除小区" class="sim-lock-form-item">
                    <div class="sim-prefer-col">
                      <div
                        v-for="(_pci, idx) in settings.pci_prefer.exclude_pcis"
                        :key="idx"
                        class="sim-prefer-row"
                      >
                        <el-tooltip
                          content="优选时忽略这些小区; 十进制 PCI(0-1007)"
                          effect="light"
                          popper-class="sim-prefer-tip-popper"
                          placement="top"
                        >
                          <el-input
                            v-model="settings.pci_prefer.exclude_pcis[idx]"
                            size="small"
                            placeholder="PCI(十进制)"
                            class="sim-prefer-input"
                            @change="handleExcludePciInputChange(idx)"
                          />
                        </el-tooltip>
                        <el-button
                          v-if="idx === settings.pci_prefer.exclude_pcis.length - 1"
                          size="small"
                          circle
                          type="primary"
                          class="sim-prefer-icon-btn"
                          @click="addExcludePciEntry"
                        >+</el-button>
                        <el-button
                          v-if="settings.pci_prefer.exclude_pcis.length > 1"
                          size="small"
                          circle
                          class="sim-prefer-icon-btn"
                          @click="removeExcludePciEntry(idx)"
                        >−</el-button>
                      </div>
                    </div>
                  </el-form-item>
                  <el-form-item class="sim-lock-form-item">
                    <div class="sim-prefer-row">
                      <el-tooltip
                        content="重新执行优先小区策略"
                        effect="light"
                        popper-class="sim-prefer-tip-popper"
                        placement="top"
                      >
                        <el-button size="small" type="primary" :disabled="pciSettingsDisabled" @click="handlePreferReselectNow">立即重选</el-button>
                      </el-tooltip>
                    </div>
                  </el-form-item>
                </template>
              </el-form>
              </fieldset>

              <div class="oui-actionbar">
                <el-button type="warning" @click="goBack">{{ $t('Back') }}</el-button>
                <el-button type="danger" :disabled="pciSettingsDisabled" @click="resetConfig">{{ $t('Reset to Default') }}</el-button>
                <el-button type="primary" :disabled="pciSettingsDisabled" @click="saveConfig">{{ $t('Save Configuration') }}</el-button>
              </div>
            </div>
          </section>

          <div class="pci-side-col">
            <section v-if="settings.pci_mode === 'prefer'" class="oui-section pci-status-card">
              <div class="oui-section-header">
                <span class="oui-section-title">优选小区状态</span>
              </div>
              <div class="oui-section-body">
                <div v-if="preferSelectedCells.length" class="pci-prefer-final">
                  <div class="pci-prefer-subtitle">
                    <span>最终选定小区</span>
                    <span v-if="preferDecisionText" class="pci-prefer-reason">{{ preferDecisionText }}</span>
                  </div>
                  <el-table
                    :data="preferSelectedCells"
                    class="pci-prefer-final-table is-clickable"
                    size="small"
                    title="点击展开查看完整列表"
                    @row-click="() => openPreferDialog('final')"
                  >
                    <el-table-column label="序号 / No." width="80">
                      <template #default="{ $index }">{{ $index + 1 }}</template>
                    </el-table-column>
                    <el-table-column label="制式 / RAT" prop="rat" min-width="80" />
                    <el-table-column label="频段 / Band" prop="band" min-width="80" />
                    <el-table-column label="频点 / ARFCN" prop="arfcn" min-width="100" />
                    <el-table-column label="物理小区 / PCI" prop="pci" min-width="100" />
                    <el-table-column label="稳定性 / Stability" prop="stability" min-width="100" />
                    <el-table-column label="信号强度 / RSRP" min-width="100">
                      <template #default="{ row }">
                        <el-tag size="small" :type="getSignalColor(row.rsrp, 'rsrp')">{{ row.rsrp }}</el-tag>
                      </template>
                    </el-table-column>
                  </el-table>
                </div>
                <div
                  class="pci-prefer-subtitle pci-prefer-probe-header"
                  v-loading="preferRunning"
                  :element-loading-text="'探测中(第' + preferRound + '轮)...'"
                >
                  <span>探测过程</span>
                  <span v-if="!preferSelectedCells.length && !preferRunning && preferDecisionText" class="pci-prefer-reason">{{ preferDecisionText }}</span>
                </div>
                <el-table
                  v-if="preferRoundResults.length"
                  :data="preferRoundRows"
                  class="pci-prefer-round-table is-clickable"
                  size="small"
                  title="点击展开查看完整列表"
                  :row-style="getPreferRowStyle"
                  @row-click="() => openPreferDialog('round')"
                >
                  <el-table-column label="轮次 / Round" width="100">
                    <template #default="{ row }">第{{ row.round }}轮</template>
                  </el-table-column>
                  <el-table-column label="制式 / RAT" min-width="80">
                    <template #default="{ row }">
                      <span v-if="row.empty" class="pci-prefer-empty-text">未探测到可用小区</span>
                      <template v-else>{{ row.rat }}</template>
                    </template>
                  </el-table-column>
                  <el-table-column label="频段 / Band" prop="band" min-width="80" />
                  <el-table-column label="频点 / ARFCN" prop="arfcn" min-width="100" />
                  <el-table-column label="物理小区 / PCI" prop="pci" min-width="100" />
                  <el-table-column label="信号强度 / RSRP" min-width="100">
                    <template #default="{ row }">
                      <el-tag v-if="!row.empty" size="small" :type="getSignalColor(row.rsrp, 'rsrp')">{{ row.rsrp }}</el-tag>
                    </template>
                  </el-table-column>
                </el-table>
              </div>
            </section>

            <section class="oui-section pci-resident-card">
              <div class="oui-section-header">
                <span class="oui-section-title">当前驻留小区信息{{ isNoService ? '-无服务' : monsc.cell.type === 'nr' ? '-NR(5G)' : monsc.cell.type === 'lte' ? '-LTE' : '' }}</span>
              </div>
              <div class="oui-section-body">
                <el-empty v-if="isNoService" description="无服务" :image-size="60" />
                <el-empty v-else-if="!monsc.cell.arfcn" :description="$t('暂无数据')" :image-size="60" />
                <el-table
                  v-else
                  :data="[monsc.cell]"
                  class="sim-cell-table"
                  size="small"
                  title="点击展开查看完整列表"
                  @row-click="() => openPreferDialog('resident')"
                >
                  <el-table-column label="频点 / ARFCN" prop="arfcn" min-width="100" />
                  <el-table-column label="频段 / Band" min-width="90">
                    <template #default="{ row }">{{ getCellBand(row.type, row.arfcn) }}</template>
                  </el-table-column>
                  <el-table-column v-if="monsc.cell.type === 'nr'" label="SCS / kHz" min-width="90">
                    <template #default="{ row }">{{ formatScsKhz(row.scs) }}</template>
                  </el-table-column>
                  <el-table-column label="小区标识 / Cell_ID" prop="cell_id" min-width="120" />
                  <el-table-column label="PCI(十六进制)" prop="pci" min-width="120" />
                  <el-table-column label="PCI(十进制)" min-width="110">
                    <template #default="{ row }">{{ pciDecText(row.pci) }}</template>
                  </el-table-column>
                  <el-table-column label="跟踪区码 / TAC" prop="tac" min-width="110" />
                  <el-table-column label="RSRP/dBm" min-width="100">
                    <template #default="{ row }">
                      <el-tag size="small" :type="getSignalColor(row.rsrp, 'rsrp')">{{ row.rsrp || '-' }}</el-tag>
                    </template>
                  </el-table-column>
                  <el-table-column label="RSRQ/dB" min-width="100">
                    <template #default="{ row }">
                      <el-tag size="small" :type="getSignalColor(row.rsrq, 'rsrq')">{{ row.rsrq || '-' }}</el-tag>
                    </template>
                  </el-table-column>
                  <el-table-column v-if="monsc.cell.type === 'nr'" label="SINR/dBm" min-width="100">
                    <template #default="{ row }">
                      <el-tag size="small" :type="getSignalColor(row.sinr, 'sinr')">{{ row.sinr || '-' }}</el-tag>
                    </template>
                  </el-table-column>
                  <el-table-column v-if="monsc.cell.type === 'lte'" label="RSSI/dBm" min-width="100">
                    <template #default="{ row }">
                      <el-tag size="small" :type="getSignalColor(row.rssi, 'rssi')">{{ row.rssi || '-' }}</el-tag>
                    </template>
                  </el-table-column>
                </el-table>
              </div>
            </section>

            <section class="oui-section pci-neighbor-card">
              <div class="oui-section-header">
                <span class="oui-section-title">相邻小区</span>
              </div>
              <div class="oui-section-body">
                <el-empty v-if="isNoService" description="无服务" :image-size="60" />
                <el-empty v-else-if="!sortedNeighborCells.length" description="相邻小区暂无数据" :image-size="60" />
                <el-table
                  v-else
                  :data="sortedNeighborCells"
                  class="pci-neighbor-table is-clickable"
                  size="small"
                  title="点击展开查看完整列表"
                  @row-click="() => openPreferDialog('neighbor')"
                >
                  <el-table-column label="制式 / RAT" prop="rat" min-width="70" />
                  <el-table-column label="频段 / Band" prop="band" min-width="70" />
                  <el-table-column label="频点 / ARFCN" prop="arfcn" min-width="100" />
                  <el-table-column label="PCI(十六进制)" prop="pciHex" min-width="110" />
                  <el-table-column label="PCI(十进制)" prop="pciDec" min-width="100" />
                  <el-table-column label="RSRP/dBm" min-width="100">
                    <template #default="{ row }">
                      <el-tag size="small" :type="getSignalColor(row.rsrp, 'rsrp')">{{ row.rsrp || '-' }}</el-tag>
                    </template>
                  </el-table-column>
                  <el-table-column label="RSRQ/dB" min-width="100">
                    <template #default="{ row }">
                      <el-tag size="small" :type="getSignalColor(row.rsrq, 'rsrq')">{{ row.rsrq || '-' }}</el-tag>
                    </template>
                  </el-table-column>
                  <el-table-column label="SINR/dBm" min-width="100">
                    <template #default="{ row }">
                      <el-tag v-if="row.rat === 'NR'" size="small" :type="getSignalColor(row.sinr, 'sinr')">{{ row.sinr || '-' }}</el-tag>
                      <span v-else>-</span>
                    </template>
                  </el-table-column>
                </el-table>
              </div>
            </section>
          </div>
        </div>
      </el-tab-pane>

      <!-- 短信 -->
      <el-tab-pane label="短信" name="sms" lazy>
        <div class="sms-tab-content">
          <section class="oui-section sms-send-card">
            <div class="oui-section-header">
              <span class="oui-section-title">发送短信</span>
              <span class="sms-card-head-right">
                <el-tag v-if="smsOperatorProfile && smsOperatorProfile.label" size="small" effect="plain" class="sms-operator-tag">{{ smsOperatorProfile.label }}</el-tag>
              </span>
            </div>
            <div class="oui-section-body">
              <el-form label-position="top" class="sms-send-form">
                <div class="sms-send-row">
                  <el-form-item label="接收号码" class="sms-number-field">
                    <el-input v-model="smsForm.number" :placeholder="smsNumberPlaceholder" maxlength="20" />
                  </el-form-item>
                  <el-form-item label="常用查询">
                    <div class="sms-quick-actions">
                      <el-button v-for="action in smsQuickActions" :key="action.code" size="small" @click="fillSmsQuery(action)">{{ action.title }}（{{ action.code }}）</el-button>
                      <span v-if="!smsQuickActions.length" class="sms-quick-empty">暂无快捷指令，可手动输入</span>
                    </div>
                  </el-form-item>
                </div>
                <el-form-item label="短信内容">
                  <el-input v-model="smsForm.content" type="textarea" :rows="4" maxlength="70" show-word-limit placeholder="输入要发送的短信内容（最多70字）" />
                </el-form-item>
                <div class="sms-send-tip">{{ smsSendTip }}</div>
                <div class="oui-actionbar sms-send-actions">
                  <el-button type="primary" :loading="smsSending" @click="sendSms">发送短信</el-button>
                </div>
              </el-form>
            </div>
          </section>

          <section class="oui-section sms-receive-card" @click="handleSmsReceiveCardClick">
            <div class="oui-section-header">
              <span class="oui-section-title">接收短信</span>
              <span class="sms-card-head-right">
                <el-tag v-if="smsUnread > 0" size="small" type="danger" effect="light" class="sms-new-tag">新短信 {{ smsUnread }}</el-tag>
                <span v-if="smsMessages.length" class="sms-card-count">{{ smsMessages.length }} 条</span>
              </span>
            </div>
            <div class="oui-section-body sms-body">
              <div v-if="(smsLoading || smsPending) && !smsMessages.length" class="sms-empty-tip">加载中...</div>
              <el-empty
                v-else-if="!smsMessages.length"
                class="sms-empty"
                :image-size="42"
                :description="smsError || '暂无短信'"
              />
              <div v-else class="sms-list">
                <div
                  v-for="sms in smsMessages"
                  :key="sms.id"
                  class="sms-item"
                  :class="{ 'is-unread': !sms.read, 'is-selected': smsDeleteMode && isSmsSelected(sms.id) }"
                  @click.stop="handleSmsItemClick(sms)"
                >
                  <div class="sms-item-head">
                    <span v-if="smsDeleteMode" class="sms-item-check" @click.stop>
                      <el-checkbox :model-value="isSmsSelected(sms.id)" @change="toggleSmsSelected(sms.id)" />
                    </span>
                    <span class="sms-item-sender" :title="sms.sender || ''">{{ sms.sender || '未知号码' }}</span>
                    <span class="sms-item-time">{{ sms.time || '-' }}</span>
                  </div>
                  <div class="sms-item-content">{{ sms.content || '（空短信）' }}</div>
                </div>
              </div>
            </div>
            <div class="sms-receive-footer" @click.stop>
              <template v-if="!smsDeleteMode">
                <el-button type="danger" :disabled="!smsMessages.length" @click="startSmsDelete">删除短信</el-button>
              </template>
              <template v-else>
                <el-checkbox
                  :model-value="smsAllSelected"
                  :indeterminate="smsSelectIndeterminate"
                  class="sms-select-all"
                  @change="toggleSmsSelectAll"
                >全选</el-checkbox>
                <span class="sms-selected-tip">已选 {{ smsSelectedIds.length }} 条</span>
                <el-button :disabled="smsDeleting" @click="cancelSmsDelete">取消</el-button>
                <el-button type="danger" :loading="smsDeleting" :disabled="!smsSelectedIds.length" @click="confirmDeleteSms">确定删除</el-button>
              </template>
            </div>
          </section>
        </div>
      </el-tab-pane>
    </el-tabs>

    <el-dialog
      v-model="preferDialogVisible"
      :title="preferDialogType === 'round' ? '探测过程' : (preferDialogType === 'neighbor' ? '相邻小区' : (preferDialogType === 'resident' ? '当前驻留小区信息' : '最终选定小区'))"
      width="min(960px, 94vw)"
      top="8vh"
      append-to-body
      destroy-on-close
    >
      <div v-if="preferDialogType === 'final' && preferSelectedCells.length" class="pci-prefer-dialog-body">
        <el-table :data="preferSelectedCells" size="small" max-height="60vh">
          <el-table-column label="序号 / No." width="80">
            <template #default="{ $index }">{{ $index + 1 }}</template>
          </el-table-column>
          <el-table-column label="制式 / RAT" prop="rat" min-width="80" />
          <el-table-column label="频段 / Band" prop="band" min-width="80" />
          <el-table-column label="频点 / ARFCN" prop="arfcn" min-width="100" />
          <el-table-column label="物理小区 / PCI" prop="pci" min-width="100" />
          <el-table-column label="稳定性 / Stability" prop="stability" min-width="100" />
          <el-table-column label="信号强度 / RSRP" min-width="100">
            <template #default="{ row }">
              <el-tag size="small" :type="getSignalColor(row.rsrp, 'rsrp')">{{ row.rsrp }}</el-tag>
            </template>
          </el-table-column>
        </el-table>
      </div>
      <div v-else-if="preferDialogType === 'round' && preferRoundResults.length" class="pci-prefer-dialog-body">
        <el-table :data="preferRoundRows" size="small" max-height="60vh" :row-style="getPreferRowStyle">
          <el-table-column label="轮次 / Round" width="100">
            <template #default="{ row }">第{{ row.round }}轮</template>
          </el-table-column>
          <el-table-column label="制式 / RAT" min-width="80">
            <template #default="{ row }">
              <span v-if="row.empty" class="pci-prefer-empty-text">未探测到可用小区</span>
              <template v-else>{{ row.rat }}</template>
            </template>
          </el-table-column>
          <el-table-column label="频段 / Band" prop="band" min-width="80" />
          <el-table-column label="频点 / ARFCN" prop="arfcn" min-width="100" />
          <el-table-column label="物理小区 / PCI" prop="pci" min-width="100" />
          <el-table-column label="信号强度 / RSRP" min-width="100">
            <template #default="{ row }">
              <el-tag v-if="!row.empty" size="small" :type="getSignalColor(row.rsrp, 'rsrp')">{{ row.rsrp }}</el-tag>
            </template>
          </el-table-column>
        </el-table>
      </div>
      <div v-else-if="preferDialogType === 'neighbor' && sortedNeighborCells.length" class="pci-prefer-dialog-body">
        <el-table :data="sortedNeighborCells" size="small" max-height="60vh">
          <el-table-column label="制式 / RAT" prop="rat" min-width="70" />
          <el-table-column label="频段 / Band" prop="band" min-width="70" />
          <el-table-column label="频点 / ARFCN" prop="arfcn" min-width="100" />
          <el-table-column label="PCI(十六进制)" prop="pciHex" min-width="110" />
          <el-table-column label="PCI(十进制)" prop="pciDec" min-width="100" />
          <el-table-column label="RSRP/dBm" min-width="100">
            <template #default="{ row }">
              <el-tag size="small" :type="getSignalColor(row.rsrp, 'rsrp')">{{ row.rsrp || '-' }}</el-tag>
            </template>
          </el-table-column>
          <el-table-column label="RSRQ/dB" min-width="100">
            <template #default="{ row }">
              <el-tag size="small" :type="getSignalColor(row.rsrq, 'rsrq')">{{ row.rsrq || '-' }}</el-tag>
            </template>
          </el-table-column>
          <el-table-column label="SINR/dBm" min-width="100">
            <template #default="{ row }">
              <el-tag v-if="row.rat === 'NR'" size="small" :type="getSignalColor(row.sinr, 'sinr')">{{ row.sinr || '-' }}</el-tag>
              <span v-else>-</span>
            </template>
          </el-table-column>
        </el-table>
      </div>
      <div v-else-if="preferDialogType === 'resident' && monsc.cell.arfcn" class="pci-prefer-dialog-body">
        <el-table :data="[monsc.cell]" size="small" max-height="60vh">
          <el-table-column label="频点 / ARFCN" prop="arfcn" min-width="100" />
          <el-table-column label="频段 / Band" min-width="90">
            <template #default="{ row }">{{ getCellBand(row.type, row.arfcn) }}</template>
          </el-table-column>
          <el-table-column v-if="monsc.cell.type === 'nr'" label="SCS / kHz" min-width="90">
            <template #default="{ row }">{{ formatScsKhz(row.scs) }}</template>
          </el-table-column>
          <el-table-column label="小区标识 / Cell_ID" prop="cell_id" min-width="120" />
          <el-table-column label="PCI(十六进制)" prop="pci" min-width="120" />
          <el-table-column label="PCI(十进制)" min-width="110">
            <template #default="{ row }">{{ pciDecText(row.pci) }}</template>
          </el-table-column>
          <el-table-column label="跟踪区码 / TAC" prop="tac" min-width="110" />
          <el-table-column label="RSRP/dBm" min-width="100">
            <template #default="{ row }">
              <el-tag size="small" :type="getSignalColor(row.rsrp, 'rsrp')">{{ row.rsrp || '-' }}</el-tag>
            </template>
          </el-table-column>
          <el-table-column label="RSRQ/dB" min-width="100">
            <template #default="{ row }">
              <el-tag size="small" :type="getSignalColor(row.rsrq, 'rsrq')">{{ row.rsrq || '-' }}</el-tag>
            </template>
          </el-table-column>
          <el-table-column v-if="monsc.cell.type === 'nr'" label="SINR/dBm" min-width="100">
            <template #default="{ row }">
              <el-tag size="small" :type="getSignalColor(row.sinr, 'sinr')">{{ row.sinr || '-' }}</el-tag>
            </template>
          </el-table-column>
          <el-table-column v-if="monsc.cell.type === 'lte'" label="RSSI/dBm" min-width="100">
            <template #default="{ row }">
              <el-tag size="small" :type="getSignalColor(row.rssi, 'rssi')">{{ row.rssi || '-' }}</el-tag>
            </template>
          </el-table-column>
        </el-table>
      </div>
    </el-dialog>
  </div>
</template>

<script>
import * as echarts from 'echarts/core'
import { LineChart } from 'echarts/charts'
import { GridComponent, MarkAreaComponent, MarkLineComponent, TooltipComponent } from 'echarts/components'
import { CanvasRenderer } from 'echarts/renderers'

echarts.use([LineChart, GridComponent, TooltipComponent, MarkAreaComponent, MarkLineComponent, CanvasRenderer])

// 信号历史三个图表共用游标的分组标识
const SIGNAL_CHART_GROUP = 'sim-signal-history'

function cssVarColor(name, fallback) {
  if (typeof window === 'undefined')
    return fallback
  const value = getComputedStyle(document.documentElement).getPropertyValue(name).trim()
  return value || fallback
}

// 信号指标合理范围与相邻点变化上限, 用于过滤异常采样点
const SIGNAL_RANGES = {
  rsrp: [-140, -30],
  rsrq: [-30, 10],
  sinr: [-25, 35],
  rssi: [-120, 0]
}
const SIGNAL_JUMP_LIMITS = {
  rsrp: 30,
  rsrq: 15,
  sinr: 20
}
function isSignalValueValid(metric, value) {
  if (value === null || value === undefined || value === '' || !Number.isFinite(Number(value)))
    return false
  const range = SIGNAL_RANGES[metric]
  if (!range)
    return false
  const num = Number(value)
  return num >= range[0] && num <= range[1]
}

// 图表质量区间: min/max 为指标数值范围, name 为易读等级
const SIGNAL_ZONES = {
  rsrp: [
    { name: '极差', min: -140, max: -110, color: 'rgba(245,108,108,0.22)', dot: '#f56c6c' },
    { name: '弱', min: -110, max: -100, color: 'rgba(250,140,22,0.20)', dot: '#fa8c16' },
    { name: '偏弱', min: -100, max: -90, color: 'rgba(230,162,60,0.18)', dot: '#e6a23c' },
    { name: '良', min: -90, max: -80, color: 'rgba(64,190,180,0.16)', dot: '#40beb4' },
    { name: '强', min: -80, max: -30, color: 'rgba(103,194,58,0.16)', dot: '#67c23a' }
  ],
  rsrq: [
    { name: '极差', min: -30, max: -20, color: 'rgba(245,108,108,0.22)', dot: '#f56c6c' },
    { name: '偏差', min: -20, max: -15, color: 'rgba(230,162,60,0.18)', dot: '#e6a23c' },
    { name: '正常', min: -15, max: -10, color: 'rgba(64,190,180,0.16)', dot: '#40beb4' },
    { name: '好', min: -10, max: 10, color: 'rgba(103,194,58,0.16)', dot: '#67c23a' }
  ],
  sinr: [
    { name: '差', min: -25, max: 0, color: 'rgba(245,108,108,0.22)', dot: '#f56c6c' },
    { name: '一般', min: 0, max: 13, color: 'rgba(230,162,60,0.18)', dot: '#e6a23c' },
    { name: '良', min: 13, max: 20, color: 'rgba(64,190,180,0.16)', dot: '#40beb4' },
    { name: '好', min: 20, max: 35, color: 'rgba(103,194,58,0.16)', dot: '#67c23a' }
  ]
}

function getSignalQuality(metric, value) {
  if (!isSignalValueValid(metric, value))
    return { label: '-', tone: 'unknown' }
  const num = Number(value)
  if (metric === 'rsrp') {
    if (num >= -80) return { label: '信号强', tone: 'excellent' }
    if (num >= -90) return { label: '信号良', tone: 'good' }
    if (num >= -100) return { label: '信号偏弱', tone: 'fair' }
    if (num >= -110) return { label: '信号弱', tone: 'weak' }
    return { label: '信号极差', tone: 'bad' }
  }
  if (metric === 'rsrq') {
    if (num >= -10) return { label: '好', tone: 'excellent' }
    if (num >= -15) return { label: '正常', tone: 'good' }
    if (num >= -20) return { label: '偏差', tone: 'fair' }
    return { label: '极差', tone: 'bad' }
  }
  if (metric === 'sinr') {
    if (num >= 20) return { label: '好', tone: 'excellent' }
    if (num >= 13) return { label: '良', tone: 'good' }
    if (num >= 0) return { label: '一般', tone: 'fair' }
    return { label: '差', tone: 'bad' }
  }
  if (metric === 'rssi') {
    if (num >= -75) return { label: '信号强', tone: 'excellent' }
    if (num >= -85) return { label: '信号良', tone: 'good' }
    if (num >= -95) return { label: '信号偏弱', tone: 'fair' }
    return { label: '信号弱', tone: 'weak' }
  }
  return { label: '-', tone: 'unknown' }
}

// 默认网络探测地址: 与 /etc/config/sim 中 detectionHosts 的出厂值一致
const DEFAULT_DETECTION_HOSTS = ['223.5.5.5', '223.6.6.6', '119.29.29.29', '180.76.76.76', '122.112.208.1']
// 探测地址只接受 IPv4: ping 目标由 tracker-sim 直接下发, 不做域名解析兜底
const IPV4_PATTERN = /^(25[0-5]|2[0-4]\d|1\d{2}|[1-9]?\d)(\.(25[0-5]|2[0-4]\d|1\d{2}|[1-9]?\d)){3}$/
// 探测地址条数上限(与其它列表类配置一致, 避免 UCI 无限膨胀)
const DETECTION_HOST_LIMIT = 20
// 详情页页签名, 当前页签会同步到 URL query(tab), 浏览器刷新后仍停留在原页签
const SIM_TABS = ['status', 'basic', 'bandlock', 'pcilock', 'sms']
// 小区频段白名单(与 PCI 小区设置可选频段一致), 每项为 [频段号, ARFCN 下限, ARFCN 上限]
const NR_BAND_ARFCN_RANGES = [
  [1, 422000, 432000],
  [3, 361000, 376000],
  [5, 173800, 178800],
  [8, 185000, 192000],
  [28, 151600, 160600],
  [41, 499200, 537999],
  [78, 620000, 653333],
  [79, 693334, 733333]
]
// 各 NR 频段国内现网推荐的 SSB 子载波间隔(仅作默认推荐值, 允许用户手动调整)
const NR_BAND_DEFAULT_SCS = {
  1: '0',
  3: '0',
  5: '0',
  8: '0',
  28: '0',
  41: '1',
  78: '1',
  79: '1'
}
const NR_SCS_OPTIONS = [
  { value: '0', label: '15KHz' },
  { value: '1', label: '30KHz' },
  { value: '2', label: '60KHz' },
  { value: '3', label: '120KHz' },
  { value: '4', label: '240KHz' }
]
const LTE_BAND_ARFCN_RANGES = [
  [1, 0, 599],
  [3, 1200, 1949],
  [5, 2400, 2649],
  [8, 3450, 3799],
  [34, 36200, 36349],
  [39, 38250, 38649],
  [40, 38650, 39649],
  [41, 39650, 41589]
]
// 根据 SIM 卡运营商调整发送短信卡片的默认号码与常用查询指令
const SMS_OPERATOR_PROFILES = {
  ctcc: {
    key: 'ctcc',
    label: '中国电信',
    number: '10001',
    quickActions: [
      { title: '查流量', code: '108' },
      { title: '查话费', code: '102' }
    ]
  },
  cmcc: {
    key: 'cmcc',
    label: '中国移动',
    number: '10086',
    quickActions: [
      { title: '查流量', code: 'CXLL' },
      { title: '查话费', code: 'YE' }
    ]
  },
  cucc: {
    key: 'cucc',
    label: '中国联通',
    number: '10010',
    quickActions: [
      { title: '查流量', code: 'CXLL' },
      { title: '查话费', code: 'CXYE' }
    ]
  },
  cbn: {
    key: 'cbn',
    label: '中国广电',
    number: '10099',
    quickActions: [
      { title: '查话费', code: 'CX' }
    ]
  },
  unknown: {
    key: 'unknown',
    label: '',
    number: '',
    quickActions: []
  }
}

export default {
  name: 'sim-settings',
  emits: ['go-back'],
  props: {
    wanData: {
      type: Object,
      required: true
    }
  },
  data() {
    return {
      status: {
        status: '',
        timestamp: '',
        routerTime: '',
        rat: '-',
        nr: { rsrp: '', rsrq: '', sinr: '', band: '' },
        lte: { rsrp: '', rsrq: '', sinr: '', rssi: '', band: '' },
        interface: { ip: '-', mask: '-', gateway: '-', mac: '-', rxBytes: '-', txBytes: '-' }
      },
      productInfo: {
        vendor: '',
        product: '',
        revision: '',
        imei: '',
        iccid: '',
        imsi: ''
      },
      sim: {
        operator: '',
        status: '',
        mcc: '',
        mnc: ''
      },
      freqInfo: {
        sysmode: '',
        class: []
      },
      // NR注册状态
      NR_5GCore: {
        stat: '',
        tac: '',
        ci: '',
        act: ''
      },
      CS: {
        stat: '',
        lac: '',
        ci: '',
        act: ''
      },
      // 驻留小区信息
      monsc: {
        rat: '',
        mcc: '',
        mnc: '',
        cell: { type: '', arfcn: '', scs: '', cell_id: '', pci: '', tac: '', rsrp: '', rsrq: '', sinr: '', rssi: '' }
      },
      // 相邻小区信息
      monnc: {
        gsm: [],
        wcdma: [],
        lte: [],
        nr: []
      },
      realSettings: {
        rat: '',
        pdp: { cid: '', pdp_type: '', apn: '', pdp_addr: '' },
        auth: { cid: '', auth_type: '', passwd: '', username: '', plmn: '' },
        nrfreqlock: { operatetype: '', forbid_flag: '', num: '', band: [], arfcn: [], scstype: [], pci: [] },
        ltefreqlock: { operatetype: '', forbid_flag: '', num: '', band: [], arfcn: [], pci: [] },
        // 最近一次锁频/锁小区配置应用结果(失败原因等)
        lockApply: null
      },
      settings: {
        index: '',
        enable: true,
        alias: '',
        name: '',
        interface: '',
        net: '',
        apn: '',
        nrBand: '',
        nrBandLockEnabled: false,
        nrBandUnLock: true,
        lteBand: '',
        lteBandLockEnabled: false,
        lteBandUnLock: true,
        nr_pci: { enabled: false, reSelEnabled: true, items: [{ enabled: false, pcid: '', band: '', freq: '', scs: '' }] },
        lte_pci: { enabled: false, reSelEnabled: true, items: [{ enabled: false, pcid: '', band: '', freq: '' }] },
        // PCI小区设置方式: prefer=优选PCI小区 / manual=手动锁PCI小区
        pci_mode: 'manual',
        // 优选PCI小区配置: 优选策略(rsrp=按信号强度 / stability=按驻留稳定性), 探测时长(秒), 优选小区数量(1-5), 排除的小区PCI(十进制)
        pci_prefer: { strategy: 'stability', timeout: 60, count: 2, exclude_pcis: [''] },
        // 网络探测地址: 勾选启用的地址会写入 UCI detectionHosts, 未勾选的写入 detectionHostsDisabled
        detection_hosts: [],
        auth: '',
        username: '',
        password: ''
      },
      // 网络探测地址: 新增条目的输入框
      detectionNewHost: '',
      settingsInitialized: false,
      atLogs: [],
      pendingAtLogs: [],
      atLogEnabled: false,
      atLogErrorOnly: false,
      atLogExpanded: false,
      atLogSeq: 0,
      maxLogEntries: 200,
      atLogLoading: false,
      atLogAutoFollow: true,
      atLogDrainTimer: null,
      smsMessages: [],
      smsUnread: 0,
      smsLoading: false,
      smsPending: false,
      smsRetryCount: 0,
      smsRetryTimer: null,
      smsError: '',
      smsForm: {
        number: '',
        content: ''
      },
      smsSending: false,
      smsDeleteMode: false,
      smsSelectedIds: [],
      smsDeleting: false,
      signalHistory: {
        samples: [],
        maxAge: 43200
      },
      signalHistoryExpanded: false,
      signalHistoryLoading: false,
      simTab: 'status',
      nowTick: 0,
      // 自动优选小区探测状态, 由后端 sim.getOverview 提供(剩余秒数/轮次/选优结果均由后端计算)
      pciAutoSelect: { enabled: false, running: false, remain: 0, round: 0, timeout: 0, count: 2, reason: '', nr: null, lte: null, cells: [], rounds: [] },
      // 路由器与浏览器时钟偏移(ms), 在 routerTime 更新时校准并冻结
      clockOffset: 0,
      // 模组是否被系统识别(未安装模组 / 未上电时为 false)
      moduleExist: true,
      // 已保存配置中的锁定状态: 频段锁与PCI锁/自动优选互斥, 用于禁用另一侧设置
      savedBandLockActive: false,
      savedPciLockActive: false,
      preferDialogVisible: false,
      preferDialogType: 'final',
      unsavedBaseline: '',
      unsavedReady: false
    }
  },
  created() {
    if (this.wanData)
      this.applyWanData(this.wanData)
    // 当前页签记录在 URL query 中, 浏览器刷新后回到原页签而不是实时状态
    this.simTab = this.parseTabQuery()
    this.$timer.create('sim-at-logs', () => this.fetchAtLogs(), { time: 1000, repeat: true, autostart: false })
    this.$timer.create('sim-sms-list', () => this.fetchSmsList(), { time: 15000, repeat: true, autostart: false })
    this.$timer.create('sim-signal-history', () => this.fetchSignalHistory(), { time: 30000, repeat: true, autostart: false })
    if (this.simTab === 'status' || this.simTab === 'sms') {
      this.$timer.start('sim-sms-list')
      this.fetchSmsList()
    }
    if (this.simTab === 'status') {
      this.$timer.start('sim-signal-history')
      this.fetchSignalHistory()
    }
    // 每秒刷新相对时间显示
    this.$timer.create('sim-time-ago', () => {
      this.nowTick++
    }, { time: 1000, repeat: true })
    // AT日志终端常驻实时状态页, 默认开启拉取
    this.atLogEnabled = true
    // 放大AT日志时支持 ESC 退出
    window.addEventListener('keydown', this.handleAtLogKeydown)
  },
  mounted() {
    this.setupStatusLayoutSync()
    this.setupSignalHistoryCharts()
  },
  beforeUnmount() {
    window.removeEventListener('keydown', this.handleAtLogKeydown)
    this.$timer.stop('sim-at-logs')
    this.$timer.stop('sim-sms-list')
    this.$timer.stop('sim-signal-history')
    this.disposeSignalHistoryCharts()
    if (this.smsRetryTimer) {
      clearTimeout(this.smsRetryTimer)
      this.smsRetryTimer = null
    }
    if (this.atLogDrainTimer) {
      clearTimeout(this.atLogDrainTimer)
      this.atLogDrainTimer = null
    }
    if (this._statusLayoutObserver) {
      this._statusLayoutObserver.disconnect()
      this._statusLayoutObserver = null
    }
    if (this._statusLayoutResizeHandler) {
      window.removeEventListener('resize', this._statusLayoutResizeHandler)
      this._statusLayoutResizeHandler = null
    }
  },
  watch: {
    // SIM 卡运营商变化或首次识别时, 自动套用对应的短信发送默认号码与快捷查询
    smsOperatorKey: {
      immediate: true,
      handler(newKey, oldKey) {
        const profile = SMS_OPERATOR_PROFILES[newKey] || SMS_OPERATOR_PROFILES.unknown
        if (oldKey === undefined) {
          this.smsForm.number = profile.number || ''
          return
        }
        if (newKey === oldKey)
          return
        const oldProfile = SMS_OPERATOR_PROFILES[oldKey]
        const oldCodes = oldProfile ? oldProfile.quickActions.map(action => action.code) : []
        const currentContent = String(this.smsForm.content || '').trim()
        this.smsForm.number = profile.number || ''
        if (!currentContent || oldCodes.includes(currentContent))
          this.smsForm.content = ''
      }
    },
    // 切换页签时同步到 URL, 刷新后由 created() 从 query 恢复; 保留 sub/idx 等其它参数
    simTab(val) {
      if (!SIM_TABS.includes(val))
        return
      this.$router.replace({ query: { ...this.$route.query, tab: val } }).catch(() => {})
      if (val === 'status' || val === 'sms') {
        this.$timer.start('sim-sms-list')
        this.fetchSmsList().then(() => {
          if (val === 'sms')
            this.markSmsRead()
        })
      } else {
        this.$timer.stop('sim-sms-list')
        if (this.smsRetryTimer) {
          clearTimeout(this.smsRetryTimer)
          this.smsRetryTimer = null
        }
      }
      if (val === 'status') {
        this.$timer.start('sim-signal-history')
        this.fetchSignalHistory()
        this.setupSignalHistoryCharts()
      } else {
        this.$timer.stop('sim-signal-history')
      }
      this.$nextTick(() => {
        this.setupStatusLayoutSync()
        // 频段锁与PCI锁/自动优选互斥: 允许进入被锁定的一侧页面, 但弹窗提示并禁用页面内所有设置
        if (val === 'bandlock' && this.bandSettingsDisabled)
          this.showBandSettingsLockedAlert()
        else if (val === 'pcilock' && this.pciSettingsDisabled)
          this.showPciSettingsLockedAlert()
      })
    },
    atLogEnabled(val) {
      if (val) {
        this.atLogSeq = 0
        this.atLogs = []
        this.pendingAtLogs = []
        this.atLogAutoFollow = true
        this.$timer.start('sim-at-logs')
        this.fetchAtLogs()
      } else {
        this.$timer.stop('sim-at-logs')
        this.atLogs = []
        this.pendingAtLogs = []
        this.atLogSeq = 0
        this.atLogLoading = false
        this.atLogAutoFollow = true
        this.atLogErrorOnly = false
        if (this.atLogDrainTimer) {
          clearTimeout(this.atLogDrainTimer)
          this.atLogDrainTimer = null
        }
      }
    },
    wanData: {
      handler(newVal, oldVal) {
        if (!newVal)
          return
        if (!oldVal || (oldVal.settings && newVal.settings && oldVal.settings.index !== newVal.settings.index))
          this.settingsInitialized = false
        this.applyWanData(newVal)
      },
      immediate: true,
      deep: true
    },
    settings: {
      deep: true,
      handler() {
        this.syncUnsaved()
      }
    },
    // 路由器当前时间更新时, 重新校准时钟偏移(冻结), 使相对时间每秒正常递增
    'status.routerTime'(val) {
      const routerMs = this.parseLocalTime(String(val))
      this.clockOffset = isNaN(routerMs) ? 0 : routerMs - Date.now()
    },
    // 信号历史数据有无变化时: 有数据后再初始化图表(空状态时图表容器未渲染), 无数据时销毁并退出放大态
    signalHistoryHasData(hasData) {
      if (hasData) {
        this.setupSignalHistoryCharts()
      } else {
        this.disposeSignalHistoryCharts()
        if (this.signalHistoryExpanded)
          this.closeSignalHistoryExpand()
      }
    }
  },
  computed: {
    // 当前 SIM 卡运营商类型(依据 ICCID/IMSI/PLMN/运营商名称综合判断)
    smsOperatorKey() {
      return this.detectSmsOperator()
    },
    smsOperatorProfile() {
      return SMS_OPERATOR_PROFILES[this.smsOperatorKey] || SMS_OPERATOR_PROFILES.unknown
    },
    smsQuickActions() {
      return this.smsOperatorProfile.quickActions || []
    },
    smsNumberPlaceholder() {
      const number = this.smsOperatorProfile.number
      return number ? `例如 ${number}` : '请输入接收号码'
    },
    smsSendTip() {
      const profile = this.smsOperatorProfile
      if (!profile || !profile.number)
        return '提示：未识别到运营商，请手动输入接收号码和短信内容；运营商回复会显示在右侧“接收短信”列表中。'
      const actions = (profile.quickActions || []).map(action => `发送 ${action.code} 可${action.title}`)
      const actionTip = actions.length ? `${actions.join('，')}；` : ''
      return `提示：当前识别为${profile.label}，向 ${profile.number} ${actionTip}运营商回复会显示在右侧“接收短信”列表中。`
    },
    smsAllSelected() {
      return this.smsMessages.length > 0 && this.smsSelectedIds.length === this.smsMessages.length
    },
    smsSelectIndeterminate() {
      return this.smsSelectedIds.length > 0 && this.smsSelectedIds.length < this.smsMessages.length
    },
    signalHistoryLatest() {
      const samples = Array.isArray(this.signalHistory.samples) ? this.signalHistory.samples : []
      const latest = key => {
        for (let i = samples.length - 1; i >= 0; i -= 1) {
          const v = samples[i] && samples[i][key]
          if (isSignalValueValid(key, v))
            return Number(v)
        }
        return null
      }
      const fmt = (value, unit) => (value === null ? '-' : `${value} ${unit}`)
      const rsrpValue = latest('rsrp')
      const rsrqValue = latest('rsrq')
      const sinrValue = latest('sinr')
      const rsrpQuality = getSignalQuality('rsrp', rsrpValue)
      const rsrqQuality = getSignalQuality('rsrq', rsrqValue)
      const sinrQuality = getSignalQuality('sinr', sinrValue)
      return {
        rsrp: fmt(rsrpValue, 'dBm'),
        rsrq: fmt(rsrqValue, 'dB'),
        sinr: fmt(sinrValue, 'dB'),
        rsrpQuality: rsrpQuality.label,
        rsrpTone: rsrpQuality.tone,
        rsrqQuality: rsrqQuality.label,
        rsrqTone: rsrqQuality.tone,
        sinrQuality: sinrQuality.label,
        sinrTone: sinrQuality.tone
      }
    },
    // 信号质量分区图例(从优到差展示)
    signalZoneLegends() {
      const build = metric => {
        const zones = SIGNAL_ZONES[metric] || []
        const list = zones.map((zone, idx) => {
          let range = `${zone.min}~${zone.max}`
          if (idx === 0)
            range = `< ${zone.max}`
          else if (idx === zones.length - 1)
            range = `≥ ${zone.min}`
          return { name: zone.name, dot: zone.dot, text: `${zone.name} ${range}` }
        })
        return list.reverse()
      }
      return {
        rsrp: build('rsrp'),
        rsrq: build('rsrq'),
        sinr: build('sinr')
      }
    },
    // 状态更新时间, 以相对时间(x秒前)显示, 每秒刷新
    statusTimeText() {
      this.nowTick
      return this.formatTimeAgo(this.status.timestamp)
    },
    statusRatUpper() {
      return String((this.status && this.status.rat) || '').trim().toUpperCase()
    },
    isNoService() {
      const sysmode = String((this.status && this.status.hcsq && this.status.hcsq.sysmode) || '').trim().toUpperCase()
      return sysmode === 'NOSERVICE' || this.statusRatUpper === 'NOSERVICE'
    },
    // 硬性不可用状态(已禁用/模组不存在/未插卡): 隐藏信号指标与历史图表, 展示空状态
    signalHardBlockedState() {
      if (!this.settings.enable) {
        return {
          key: 'disabled',
          icon: 'SwitchButton',
          title: '已禁用',
          desc: '开启蜂窝链路后自动显示信号指标',
          historyDesc: '开启蜂窝链路并连上网络后，将自动记录近 12 小时信号变化'
        }
      }
      if (this.moduleExist === false) {
        return {
          key: 'no-module',
          icon: 'Cpu',
          title: '模组不存在',
          desc: '未检测到蜂窝模组，请检查安装与供电',
          historyDesc: '安装蜂窝模组并连上网络后，将自动记录近 12 小时信号变化'
        }
      }
      if (this.isSimMissing()) {
        return {
          key: 'no-sim',
          icon: 'Cellphone',
          title: '未插卡',
          desc: '插入 SIM 卡后自动显示信号指标',
          historyDesc: '插入 SIM 卡并连上网络后，将自动记录近 12 小时信号变化'
        }
      }
      return null
    },
    signalBlockedState() {
      if (this.signalHardBlockedState)
        return this.signalHardBlockedState
      if (this.isNoService) {
        return {
          key: 'no-service',
          icon: 'InfoFilled',
          title: '无服务',
          desc: '当前未驻留网络，暂无可用的信号指标',
          historyDesc: '当前未驻留网络，连上网络后会自动记录近 12 小时信号变化'
        }
      }
      return null
    },
    // 5G/LTE 面板可见性: 按实际网络制式展示, LTE 下不再出现"5G信号强度"面板
    nrSignalPanelVisible() {
      if (this.signalBlockedState)
        return false
      const rat = this.statusRatUpper
      if (rat === 'NSA' || rat.indexOf('NR') !== -1 || rat === '7')
        return true
      if (rat.indexOf('LTE') !== -1 || rat === '3')
        return false
      return this.nrSignalItems.some(item => this.hasSignalMetricValue(item.value))
    },
    lteSignalPanelVisible() {
      if (this.signalBlockedState)
        return false
      const rat = this.statusRatUpper
      if (rat === 'NSA' || rat.indexOf('LTE') !== -1 || rat === '3')
        return true
      if (rat.indexOf('NR') !== -1 || rat === '7')
        return false
      return this.lteSignalItems.some(item => this.hasSignalMetricValue(item.value))
    },
    signalEmptyState() {
      if (this.signalBlockedState)
        return this.signalBlockedState
      if (!this.nrSignalPanelVisible && !this.lteSignalPanelVisible) {
        return {
          key: 'no-data',
          icon: 'InfoFilled',
          title: '暂无信号数据',
          desc: '等待模组上报信号指标'
        }
      }
      return null
    },
    // 信号历史图表是否有可展示数据: 硬性不可用时即使残留旧采样也展示空状态
    signalHistoryHasData() {
      if (this.signalHardBlockedState)
        return false
      const samples = Array.isArray(this.signalHistory.samples) ? this.signalHistory.samples : []
      return samples.some(item => item && ['rsrp', 'rsrq', 'sinr'].some(key => isSignalValueValid(key, item[key])))
    },
    signalHistoryEmptyState() {
      if (this.signalHistoryHasData)
        return null
      if (this.signalHardBlockedState) {
        return {
          key: this.signalHardBlockedState.key,
          title: this.signalHardBlockedState.title,
          desc: this.signalHardBlockedState.historyDesc
        }
      }
      if (this.isNoService) {
        return {
          key: 'no-service',
          title: '无服务',
          desc: '当前未驻留网络，连上网络后会自动记录近 12 小时信号变化'
        }
      }
      if (this.signalHistoryLoading) {
        return {
          key: 'loading',
          title: '加载中...',
          desc: '正在读取近 12 小时的信号历史数据'
        }
      }
      return {
        key: 'no-data',
        title: '暂无信号历史',
        desc: '信号每 30 秒采样一次，连上网络后即可查看 RSRP / RSRQ / SINR 趋势'
      }
    },
    // 实时状态页信号指标: 5G / LTE 指标项(标签、说明、单位、原始值、质量等级)
    nrSignalItems() {
      const nr = this.status.nr || {}
      const build = (key, label, desc, unit, value) => {
        const q = getSignalQuality(key, value)
        return {
          key,
          label,
          desc,
          unit,
          value,
          quality: q.tone === 'unknown' ? '' : q.label.replace(/^信号/, ''),
          tone: q.tone
        }
      }
      return [
        build('rsrp', 'RSRP', '信号强度', 'dBm', nr.rsrp),
        build('rsrq', 'RSRQ', '信号接收质量', 'dB', nr.rsrq),
        build('sinr', 'SINR', '信噪比', 'dB', nr.sinr)
      ]
    },
    lteSignalItems() {
      const lte = this.status.lte || {}
      const build = (key, label, desc, unit, value) => {
        const q = getSignalQuality(key, value)
        return {
          key,
          label,
          desc,
          unit,
          value,
          quality: q.tone === 'unknown' ? '' : q.label.replace(/^信号/, ''),
          tone: q.tone
        }
      }
      return [
        build('rsrp', 'RSRP', '信号强度', 'dBm', lte.rsrp),
        build('rsrq', 'RSRQ', '信号接收质量', 'dB', lte.rsrq),
        build('rssi', 'RSSI', '接收信号强度', 'dBm', lte.rssi),
        build('sinr', 'SINR', '信噪比', 'dB', lte.sinr)
      ]
    },
    // 相邻小区: NR/LTE 合并为一个列表, 按 RSRP 从强到弱排序
    sortedNeighborCells() {
      const build = (cells, rat, type) => (cells || []).map(cell => {
        const dec = parseInt(cell.pci, 16)
        return {
          rat,
          band: this.getCellBand(type, cell.arfcn),
          arfcn: cell.arfcn || '-',
          pciHex: cell.pci || '-',
          pciDec: Number.isNaN(dec) ? '-' : String(dec),
          rsrp: cell.rsrp || '',
          rsrq: cell.rsrq || '',
          sinr: rat === 'NR' ? (cell.sinr || '') : ''
        }
      })
      const list = [
        ...build(this.monnc.nr, 'NR', 'nr'),
        ...build(this.monnc.lte, 'LTE', 'lte')
      ]
      return list.sort((a, b) => {
        const va = parseFloat(a.rsrp)
        const vb = parseFloat(b.rsrp)
        if (isNaN(va) && isNaN(vb)) return 0
        if (isNaN(va)) return 1
        if (isNaN(vb)) return -1
        return vb - va
      })
    },
    // 频段设置页是否禁用(已设置锁PCI或自动优选小区时不允许设置频段)
    bandSettingsDisabled() {
      return this.savedPciLockActive || this.pciAutoSelect.enabled === true
    },
    // PCI小区设置页是否禁用(已设置锁频段时不允许设置PCI)
    pciSettingsDisabled() {
      return this.savedBandLockActive
    },
    // 优选PCI小区: 状态文案(后端未开启自动优选时为未开启)
    preferStatusText() {
      if (this.pciAutoSelect.enabled !== true)
        return '未开启'
      return this.preferRunning ? '优选策略执行中' : '执行完毕'
    },
    // 优选PCI小区: 是否正在探测, 由后端探测状态给出
    preferRunning() {
      if (this.settings.pci_mode !== 'prefer')
        return false
      return this.pciAutoSelect.running === true
    },
    // 优选PCI小区: 剩余探测秒数(由后端探测文件中的开始时间与超时时间推算)
    preferRemainSeconds() {
      if (this.settings.pci_mode !== 'prefer')
        return 0
      return Math.max(0, Number(this.pciAutoSelect.remain) || 0)
    },
    // 优选PCI小区: 已探测轮次(由后端探测文件统计)
    preferRound() {
      return Math.max(1, Number(this.pciAutoSelect.round) || 0)
    },
    // 优选PCI小区: 决策原因, 只保留轮数与优选数量(具体小区由最终选定小区表格展示)
    preferDecisionText() {
      const reason = this.pciAutoSelect.reason || ''
      return reason.replace(/\(共\d+个\):.*$/, '').trim()
    },
    // 优选PCI小区: 最终选定的小区列表(用于最终结果表格展示)
    preferSelectedCells() {
      if (this.preferRunning)
        return []
      let rawCells = Array.isArray(this.pciAutoSelect.cells) ? this.pciAutoSelect.cells : []
      // 兼容旧版结果文件: 没有 cells 数组时回退到 nr/lte 单小区字段
      if (!rawCells.length) {
        rawCells = []
        ;['nr', 'lte'].forEach(rat => {
          const cell = this.pciAutoSelect[rat]
          if (cell && cell.pci !== undefined && cell.pci !== null && cell.pci !== '')
            rawCells.push({ ...cell, rat: rat.toUpperCase() })
        })
      }
      const totalRounds = Number(this.pciAutoSelect.round) || (Array.isArray(this.pciAutoSelect.rounds) ? this.pciAutoSelect.rounds.length : 0)
      return rawCells.map(cell => {
        const rat = String(cell.rat || '').toUpperCase() === 'LTE' ? 'LTE' : 'NR'
        const type = rat === 'LTE' ? 'lte' : 'nr'
        const arfcn = cell.arfcn !== undefined && cell.arfcn !== null && cell.arfcn !== '' ? String(cell.arfcn) : '-'
        const pci = cell.pci !== undefined && cell.pci !== null && cell.pci !== '' ? String(cell.pci) : '-'
        const rsrp = cell.rsrp !== undefined && cell.rsrp !== null && cell.rsrp !== '' ? String(cell.rsrp) : '-'
        const rawBand = cell.band !== undefined && cell.band !== null && String(cell.band) !== '' ? String(cell.band) : ''
        const band = rawBand ? `${rat === 'LTE' ? 'b' : 'n'}${rawBand}` : this.getCellBand(type, arfcn)
        const hasCount = cell.count !== undefined && cell.count !== null && cell.count !== '' && Number.isFinite(Number(cell.count))
        const stability = hasCount && totalRounds > 0 ? `${Number(cell.count)}/${totalRounds}` : '-'
        return { rat, band, arfcn, pci, rsrp, stability }
      })
    },
    // 优选PCI小区: 每轮探测结果列表(每完成一轮输出一组, 小区按 RSRP 从强到弱排序)
    preferRoundResults() {
      const rounds = Array.isArray(this.pciAutoSelect.rounds) ? this.pciAutoSelect.rounds : []
      return rounds.map((item, idx) => {
        const nr = Array.isArray(item.nr) ? item.nr : []
        const lte = Array.isArray(item.lte) ? item.lte : []
        const cells = [
          ...nr.map(cell => ({ type: 'nr', cell })),
          ...lte.map(cell => ({ type: 'lte', cell }))
        ].sort((a, b) => {
          const va = parseFloat(a.cell && a.cell.rsrp)
          const vb = parseFloat(b.cell && b.cell.rsrp)
          const aOk = Number.isFinite(va)
          const bOk = Number.isFinite(vb)
          if (aOk && bOk && va !== vb)
            return vb - va
          if (aOk !== bOk)
            return aOk ? -1 : 1
          return 0
        })
        const roundNo = Number(item.round) || (idx + 1)
        return {
          round: roundNo,
          toneStyle: this.getRoundToneStyle(roundNo),
          cells: cells.map(entry => {
            const cell = entry.cell || {}
            const arfcn = cell.arfcn !== undefined && cell.arfcn !== null && cell.arfcn !== '' ? String(cell.arfcn) : '-'
            const pci = cell.pci !== undefined && cell.pci !== null && cell.pci !== '' ? String(cell.pci) : '-'
            const rsrp = cell.rsrp !== undefined && cell.rsrp !== null && cell.rsrp !== '' ? String(cell.rsrp) : '-'
            return {
              rat: entry.type === 'nr' ? 'NR' : 'LTE',
              band: this.getCellBand(entry.type, arfcn),
              arfcn,
              pci,
              rsrp
            }
          })
        }
      })
    },
    // 优选PCI小区: 将每轮探测结果拍平为 el-table 行数据
    preferRoundRows() {
      const rows = []
      for (const item of this.preferRoundResults) {
        if (!item.cells || !item.cells.length) {
          rows.push({ round: item.round, empty: true, toneStyle: item.toneStyle })
          continue
        }
        for (const cell of item.cells)
          rows.push({ round: item.round, ...cell, empty: false, toneStyle: item.toneStyle })
      }
      return rows
    },
    // 5G/LTE 锁频/锁小区状态: 实时状态与频段设置两个页签共用同一份展示数据
    lockStatusSections() {
      const nr = this.realSettings.nrfreqlock || {}
      const lte = this.realSettings.ltefreqlock || {}
      const isUnlocked = type => String(type ?? '0').trim() === '0'
      const buildRows = (lock, isNr) => {
        const bands = Array.isArray(lock.band) ? lock.band : []
        const arfcns = Array.isArray(lock.arfcn) ? lock.arfcn : []
        const scsList = Array.isArray(lock.scstype) ? lock.scstype : []
        const pcis = Array.isArray(lock.pci) ? lock.pci : []
        const num = Math.max(Number(lock.num) || 0, bands.length, arfcns.length, isNr ? scsList.length : 0, pcis.length)
        const pick = (list, index) => {
          const value = list[index]
          return value === undefined || value === null || String(value).trim() === '' ? '' : String(value).trim()
        }
        const rows = []
        for (let i = 0; i < num; i++) {
          const rawBand = pick(bands, i)
          let band = '-'
          if (rawBand) {
            const cleaned = rawBand.replace(/^[nNbB]/, '')
            band = cleaned ? `${isNr ? 'n' : 'b'}${cleaned}` : '-'
          }
          const scsRaw = isNr ? pick(scsList, i) : ''
          rows.push({
            band,
            arfcn: pick(arfcns, i) || '-',
            scs: isNr ? this.formatScsKhz(scsRaw) : '',
            pci: pick(pcis, i) || '-'
          })
        }
        return rows
      }
      const apply = this.realSettings.lockApply
      const applyFailed = !!(apply && apply.ok === false && apply.error)
      const errorRat = apply && apply.rat ? String(apply.rat) : 'both'
      const errorFor = isNr => {
        if (!applyFailed || !(errorRat === 'both' || errorRat === (isNr ? 'nr' : 'lte')))
          return ''
        const error = String(apply.error)
        // 未插 SIM 卡属于预期场景, 不在锁频状态卡片中提示
        return error === '无SIM卡' ? '' : error
      }
      const bandTextOf = rows => {
        const bands = rows.map(row => row.band).filter(band => band && band !== '-')
        return Array.from(new Set(bands)).join(', ')
      }
      const nrRows = buildRows(nr, true)
      const lteRows = buildRows(lte, false)
      const nrBandText = bandTextOf(nrRows)
      const lteBandText = bandTextOf(lteRows)
      return [
        {
          key: 'nr',
          title: '5G锁频/锁小区状态',
          isNr: true,
          statusText: this.getFreqLockTypeText(nr.operatetype),
          unlocked: isUnlocked(nr.operatetype),
          bandText: nrBandText,
          bandList: nrBandText ? nrBandText.split(', ') : [],
          applyError: errorFor(true),
          rows: nrRows
        },
        {
          key: 'lte',
          title: 'LTE锁频/锁小区状态',
          isNr: false,
          statusText: this.getFreqLockTypeText(lte.operatetype),
          unlocked: isUnlocked(lte.operatetype),
          bandText: lteBandText,
          bandList: lteBandText ? lteBandText.split(', ') : [],
          applyError: errorFor(false),
          rows: lteRows
        }
      ]
    }
  },
  methods: {
    // 已设置锁PCI/自动优选后进入频段设置页的提示弹窗
    showBandSettingsLockedAlert() {
      const message = (this.pciAutoSelect.enabled === true || this.settings.pci_mode === 'prefer')
        ? '已开启自动优选小区，不允许进行频段设置!'
        : '已设置锁PCI小区，不允许进行频段设置!'
      this.$alert(
        message,
        '无法进行频段设置',
        { type: 'warning', confirmButtonText: '知道了' }
      ).catch(() => {})
    },
    // 已设置锁频段后进入PCI小区设置页的提示弹窗
    showPciSettingsLockedAlert() {
      this.$alert(
        '已设置锁频段，不允许进行PCI小区设置!',
        '无法进行PCI小区设置',
        { type: 'warning', confirmButtonText: '知道了' }
      ).catch(() => {})
    },
    // 优选小区状态: 点击表格弹出展开窗口
    openPreferDialog(type) {
      if (type === 'round' && !this.preferRoundResults.length)
        return
      if (type === 'final' && !this.preferSelectedCells.length)
        return
      if (type === 'neighbor' && !this.sortedNeighborCells.length)
        return
      if (type === 'resident' && !(this.monsc && this.monsc.cell && this.monsc.cell.arfcn))
        return
      this.preferDialogType = type
      this.preferDialogVisible = true
    },
    // 实时状态页: 右侧图表卡片高度 = 左侧 连接状态卡片 + SIM卡状态/模组信息卡片 高度之和
    setupStatusLayoutSync() {
      this.$nextTick(() => {
        this.syncSignalHistoryHeight()
        if (this._statusLayoutObserver) {
          this._statusLayoutObserver.disconnect()
          this._statusLayoutObserver = null
        }
        if (typeof ResizeObserver !== 'undefined') {
          this._statusLayoutObserver = new ResizeObserver(() => this.syncSignalHistoryHeight())
          if (this.$refs.statusOverviewCard)
            this._statusLayoutObserver.observe(this.$refs.statusOverviewCard)
          if (this.$refs.statusInfoPair)
            this._statusLayoutObserver.observe(this.$refs.statusInfoPair)
        }
        if (this._statusLayoutResizeHandler)
          window.removeEventListener('resize', this._statusLayoutResizeHandler)
        this._statusLayoutResizeHandler = () => this.syncSignalHistoryHeight()
        window.addEventListener('resize', this._statusLayoutResizeHandler)
      })
    },
    syncSignalHistoryHeight() {
      const chartCard = this.$refs.signalHistoryCard
      const overviewCard = this.$refs.statusOverviewCard
      const infoPair = this.$refs.statusInfoPair
      if (!chartCard || !overviewCard || !infoPair)
        return
      // 放大状态下由全屏样式控制高度, 同时清除内联高度避免覆盖
      if (this.signalHistoryExpanded) {
        chartCard.style.height = ''
        return
      }
      // 窄屏单列布局下恢复自适应高度
      if (typeof window !== 'undefined' && window.innerWidth <= 1280) {
        chartCard.style.height = ''
        return
      }
      const mainCol = overviewCard.parentElement
      const gap = mainCol ? parseFloat(window.getComputedStyle(mainCol).rowGap) || 0 : 0
      const height = Math.round(overviewCard.getBoundingClientRect().height + infoPair.getBoundingClientRect().height + gap)
      if (height > 0)
        chartCard.style.height = `${height}px`
    },
    setupSignalHistoryCharts() {
      this.$nextTick(() => {
        if (this.simTab !== 'status')
          return
        const refs = {
          rsrp: this.$refs.signalRsrpChart,
          rsrq: this.$refs.signalRsrqChart,
          sinr: this.$refs.signalSinrChart
        }
        if (!refs.rsrp || !refs.rsrq || !refs.sinr)
          return
        if (!this._signalCharts)
          this._signalCharts = {}
        Object.keys(refs).forEach(metric => {
          if (!this._signalCharts[metric])
            this._signalCharts[metric] = echarts.init(refs[metric])
          if (this._signalCharts[metric])
            this._signalCharts[metric].group = SIGNAL_CHART_GROUP
        })
        echarts.connect(SIGNAL_CHART_GROUP)
        Object.values(this._signalCharts).forEach(chart => chart && chart.resize())
        this.renderSignalHistoryCharts()
        if (!this._signalResizeObserver && typeof ResizeObserver !== 'undefined') {
          this._signalResizeObserver = new ResizeObserver(() => {
            if (this._signalCharts)
              Object.values(this._signalCharts).forEach(chart => chart && chart.resize())
          })
          this._signalResizeObserver.observe(refs.rsrp)
        }
      })
    },
    // 三个指标共用同一条时间轴数据(缺失指标填 null), 保证游标和横轴位置完全对齐
    buildSignalHistoryData() {
      const samples = Array.isArray(this.signalHistory.samples) ? this.signalHistory.samples : []
      const metrics = ['rsrp', 'rsrq', 'sinr']
      const rows = []
      samples.forEach(item => {
        if (!item)
          return
        const ts = Number(item.t) * 1000
        if (!Number.isFinite(ts))
          return
        const row = { ts }
        let hasValue = false
        metrics.forEach(key => {
          const value = isSignalValueValid(key, item[key]) ? Number(item[key]) : null
          row[key] = value
          if (value !== null)
            hasValue = true
        })
        if (hasValue)
          rows.push(row)
      })
      rows.sort((a, b) => a.ts - b.ts)
      const result = {}
      metrics.forEach(metric => {
        const limit = SIGNAL_JUMP_LIMITS[metric]
        // 去除孤立尖刺: 当前点与前后相邻点都相差过大, 而前后两点彼此接近时视为异常点
        const validRows = rows.filter(row => row[metric] !== null)
        const spikes = new Set()
        validRows.forEach((row, idx, arr) => {
          if (idx === 0 || idx === arr.length - 1)
            return
          const prev = arr[idx - 1][metric]
          const next = arr[idx + 1][metric]
          const value = row[metric]
          const isolatedSpike = Math.abs(value - prev) > limit &&
            Math.abs(value - next) > limit &&
            Math.abs(prev - next) <= limit
          if (isolatedSpike)
            spikes.add(row)
        })
        result[metric] = rows.map(row => [
          row.ts,
          row[metric] !== null && !spikes.has(row) ? row[metric] : null
        ])
      })
      return result
    },
    renderSignalHistoryCharts() {
      if (!this._signalCharts)
        return
      const dataMap = this.buildSignalHistoryData()
      ;['rsrp', 'rsrq', 'sinr'].forEach(metric => {
        const chart = this._signalCharts[metric]
        if (chart)
          chart.setOption(this.buildSignalHistoryOption(metric, dataMap[metric] || []), { notMerge: true })
      })
    },
    buildSignalHistoryOption(metric, data) {
      const meta = {
        rsrp: { name: 'RSRP', unit: 'dBm', color: '#2563eb' },
        rsrq: { name: 'RSRQ', unit: 'dB', color: '#7c3aed' },
        sinr: { name: 'SINR', unit: 'dB', color: '#0f766e' }
      }[metric]
      const zones = SIGNAL_ZONES[metric] || []
      const splitData = zones.slice(0, -1).map((zone, idx) => ({
        name: `${zone.name}/${zones[idx + 1].name}`,
        yAxis: zone.max
      }))
      const textColor = cssVarColor('--el-text-color-secondary', '#6b7280')
      const splitColor = cssVarColor('--el-border-color-lighter', '#ebeef5')
      const timeSpan = data.length > 1 ? data[data.length - 1][0] - data[0][0] : 0
      const showSeconds = timeSpan > 0 && timeSpan < 5 * 60 * 1000
      const minInterval = timeSpan > 0 ? Math.max(1000, Math.floor(timeSpan / 4 / 1000) * 1000) : 0
      return {
        animation: false,
        grid: { left: 34, right: 8, top: 4, bottom: 20 },
        tooltip: {
          trigger: 'axis',
          axisPointer: {
            type: 'line',
            snap: true,
            lineStyle: { color: textColor, width: 1, type: 'solid' },
            label: { show: false }
          },
          backgroundColor: cssVarColor('--el-bg-color-overlay', '#ffffff'),
          borderColor: cssVarColor('--el-border-color-light', '#e4e7ed'),
          textStyle: { color: cssVarColor('--el-text-color-primary', '#303133'), fontSize: 12 },
          formatter: params => {
            if (!params || !params.length)
              return ''
            const p = params[0]
            const ts = Array.isArray(p.value) ? p.value[0] : p.axisValue
            const val = Array.isArray(p.value) ? p.value[1] : p.value
            const date = new Date(ts)
            const pad = n => String(n).padStart(2, '0')
            const timeText = `${pad(date.getHours())}:${pad(date.getMinutes())}:${pad(date.getSeconds())}`
            const display = val === null || val === undefined ? '-' : val
            const quality = getSignalQuality(metric, val)
            const qualityText = quality.tone !== 'unknown' ? `（${quality.label}）` : ''
            return `${timeText}　${meta.name}: ${display} ${meta.unit}${qualityText}`
          }
        },
        xAxis: {
          type: 'time',
          boundaryGap: false,
          minInterval,
          splitNumber: 4,
          axisLine: { show: false },
          axisTick: { show: false },
          splitLine: { show: false },
          axisLabel: {
            color: textColor,
            fontSize: 10,
            hideOverlap: true,
            formatter: value => {
              const d = new Date(value)
              const pad = n => String(n).padStart(2, '0')
              const hm = `${pad(d.getHours())}:${pad(d.getMinutes())}`
              return showSeconds ? `${hm}:${pad(d.getSeconds())}` : hm
            }
          }
        },
        yAxis: {
          type: 'value',
          scale: true,
          splitNumber: 3,
          axisLine: { show: false },
          axisTick: { show: false },
          axisLabel: { color: textColor, fontSize: 10 },
          splitLine: { show: false }
        },
        series: [{
          name: meta.name,
          type: 'line',
          data,
          smooth: 0.25,
          showSymbol: false,
          connectNulls: false,
          lineStyle: { width: 1.5, color: meta.color },
          itemStyle: { color: meta.color },
          markArea: {
            silent: true,
            data: zones.map(zone => [
              { yAxis: zone.min, itemStyle: { color: zone.color } },
              { yAxis: zone.max }
            ])
          },
          markLine: {
            silent: true,
            symbol: 'none',
            lineStyle: { color: textColor, type: 'dashed', width: 1, opacity: 0.6 },
            label: { show: false },
            data: splitData
          }
        }]
      }
    },
    async fetchSignalHistory() {
      if (this.signalHistoryLoading)
        return
      const ifname = this.settings.ifname || this.settings.alias
      if (!ifname)
        return
      this.signalHistoryLoading = true
      try {
        const raw = await this.$oui.call('sim', 'getSignalHistory', { ifname })
        let result = raw
        if (typeof raw === 'string') {
          try {
            result = JSON.parse(raw)
          } catch {
            result = null
          }
        }
        if (!result || typeof result !== 'object' || !Array.isArray(result.samples))
          return
        const maxAge = Number(result.max_age) || 43200
        const cutoff = Math.floor(Date.now() / 1000) - maxAge
        const toNum = v => (v === null || v === undefined || v === '' || !Number.isFinite(Number(v)) ? null : Number(v))
        this.signalHistory.maxAge = maxAge
        this.signalHistory.samples = result.samples
          .filter(item => item && Number(item.t) >= cutoff)
          .map(item => {
            const sanitize = key => {
              const v = toNum(item[key])
              return isSignalValueValid(key, v) ? v : null
            }
            return {
              t: Number(item.t),
              rsrp: sanitize('rsrp'),
              rsrq: sanitize('rsrq'),
              sinr: sanitize('sinr')
            }
          })
          .filter(item => Number.isFinite(item.t))
          .sort((a, b) => a.t - b.t)
        this.renderSignalHistoryCharts()
      } catch (err) {
        console.warn('获取信号历史失败:', err)
      } finally {
        this.signalHistoryLoading = false
      }
    },
    disposeSignalHistoryCharts() {
      if (this._signalResizeObserver) {
        this._signalResizeObserver.disconnect()
        this._signalResizeObserver = null
      }
      if (this._signalCharts) {
        Object.values(this._signalCharts).forEach(chart => chart && chart.dispose())
        this._signalCharts = null
      }
      echarts.disconnect(SIGNAL_CHART_GROUP)
    },
    async fetchSmsList() {
      if (this.smsLoading)
        return
      const ifname = this.settings.ifname || this.settings.alias
      if (!ifname)
        return
      this.smsLoading = true
      try {
        const raw = await this.$oui.call('sim', 'getSmsList', { ifname })
        let result = raw
        if (typeof raw === 'string') {
          try {
            result = JSON.parse(raw)
          } catch {
            result = null
          }
        }
        if (!result || typeof result !== 'object')
          return
        if (result.available === false) {
          this.smsPending = false
          this.smsError = result.error || '短信读取失败'
          return
        }
        if (result.loading) {
          this.smsPending = true
          if (this.smsRetryCount < 4) {
            this.smsRetryCount += 1
            if (this.smsRetryTimer)
              clearTimeout(this.smsRetryTimer)
            this.smsRetryTimer = setTimeout(() => {
              this.smsRetryTimer = null
              this.fetchSmsList()
            }, 1800)
          } else {
            this.smsRetryCount = 0
            this.smsPending = false
            this.smsError = '短信读取超时'
          }
          return
        }
        this.smsPending = false
        this.smsRetryCount = 0
        this.smsError = ''
        this.smsUnread = Number(result.unread) || 0
        if (Array.isArray(result.messages)) {
          this.smsMessages = result.messages
          if (this.smsSelectedIds.length) {
            const validIds = new Set(result.messages.map(item => item.id))
            this.smsSelectedIds = this.smsSelectedIds.filter(id => validIds.has(id))
          }
          if (!this.smsMessages.length && this.smsDeleteMode) {
            this.smsDeleteMode = false
            this.smsSelectedIds = []
          }
        }
      } catch (err) {
        this.smsError = '短信读取失败'
        console.warn('获取短信失败:', err)
      } finally {
        this.smsLoading = false
      }
    },
    async markSmsRead() {
      if (!this.smsUnread || this._smsMarking)
        return
      const ifname = this.settings.ifname || this.settings.alias
      if (!ifname)
        return
      this._smsMarking = true
      try {
        const result = await this.$oui.call('sim', 'markSmsRead', { ifname })
        if (!result || result.ok !== false) {
          this.smsUnread = 0
          this.smsMessages = this.smsMessages.map(item => ({ ...item, read: true }))
        }
      } catch {
        // 标记已读失败时保持提示, 下次轮询继续显示
      } finally {
        this._smsMarking = false
      }
    },
    handleSmsReceiveCardClick() {
      if (!this.smsDeleteMode)
        this.markSmsRead()
    },
    handleSmsItemClick(sms) {
      if (this.smsDeleteMode) {
        this.toggleSmsSelected(sms.id)
      } else {
        this.markSmsRead()
      }
    },
    isSmsSelected(id) {
      return this.smsSelectedIds.includes(id)
    },
    startSmsDelete() {
      if (!this.smsMessages.length)
        return
      this.smsSelectedIds = []
      this.smsDeleteMode = true
    },
    cancelSmsDelete() {
      if (this.smsDeleting)
        return
      this.smsDeleteMode = false
      this.smsSelectedIds = []
    },
    toggleSmsSelected(id) {
      if (!id)
        return
      const idx = this.smsSelectedIds.indexOf(id)
      if (idx >= 0)
        this.smsSelectedIds.splice(idx, 1)
      else
        this.smsSelectedIds.push(id)
    },
    toggleSmsSelectAll(checked) {
      if (checked)
        this.smsSelectedIds = this.smsMessages.map(item => item.id).filter(Boolean)
      else
        this.smsSelectedIds = []
    },
    async confirmDeleteSms() {
      if (this.smsDeleting)
        return
      const ids = this.smsSelectedIds.slice()
      if (!ids.length)
        return
      const ifname = this.settings.ifname || this.settings.alias
      if (!ifname) {
        this.$message.warning('未获取到 SIM 卡接口')
        return
      }
      this.smsDeleting = true
      try {
        const raw = await this.$oui.call('sim', 'deleteSms', { ifname, ids })
        let result = raw
        if (typeof raw === 'string') {
          try {
            result = JSON.parse(raw)
          } catch {
            result = null
          }
        }
        if (result && result.ok) {
          const deleted = Number(result.deleted) || ids.length
          this.smsMessages = this.smsMessages.filter(item => !ids.includes(item.id))
          this.smsSelectedIds = []
          this.smsDeleteMode = false
          this.$message.success(`已删除 ${deleted} 条短信`)
          await this.fetchSmsList()
        } else {
          this.$message.error((result && result.error) || '删除短信失败')
        }
      } catch (err) {
        this.$message.error('删除短信失败')
        console.warn('删除短信失败:', err)
      } finally {
        this.smsDeleting = false
      }
    },
    // 根据 SIM 卡 ICCID/IMSI/PLMN 及运营商名称识别运营商
    detectSmsOperator() {
      const iccid = String((this.productInfo && this.productInfo.iccid) || '').replace(/\D/g, '')
      const imsi = String((this.productInfo && this.productInfo.imsi) || '').replace(/\D/g, '')
      const mcc = String((this.sim && this.sim.mcc) || '').trim()
      const mncRaw = String((this.sim && this.sim.mnc) || '').replace(/\D/g, '')
      const mnc = mncRaw === '' ? '' : String(parseInt(mncRaw, 10))
      const iccidPrefix = iccid.slice(0, 6)
      if (['898603', '898611'].includes(iccidPrefix))
        return 'ctcc'
      if (['898600', '898602', '898604', '898607'].includes(iccidPrefix))
        return 'cmcc'
      if (['898601', '898606', '898609'].includes(iccidPrefix))
        return 'cucc'
      if (iccidPrefix === '898615')
        return 'cbn'
      const imsiPrefix = imsi.slice(0, 5)
      if (['46003', '46005', '46011', '46012'].includes(imsiPrefix))
        return 'ctcc'
      if (['46000', '46002', '46004', '46007', '46008'].includes(imsiPrefix))
        return 'cmcc'
      if (['46001', '46006', '46009', '46010'].includes(imsiPrefix))
        return 'cucc'
      if (imsiPrefix === '46015')
        return 'cbn'
      if (mcc === '460') {
        if (['3', '5', '11', '12'].includes(mnc))
          return 'ctcc'
        if (['0', '2', '4', '7', '8'].includes(mnc))
          return 'cmcc'
        if (['1', '6', '9', '10'].includes(mnc))
          return 'cucc'
        if (mnc === '15')
          return 'cbn'
      }
      const text = String((this.sim && this.sim.operator) || '').toLowerCase()
      if (text.includes('电信') || text.includes('telecom') || text.includes('ctcc'))
        return 'ctcc'
      if (text.includes('移动') || text.includes('mobile') || text.includes('cmcc'))
        return 'cmcc'
      if (text.includes('联通') || text.includes('unicom') || text.includes('cucc'))
        return 'cucc'
      if (text.includes('广电') || text.includes('broadnet') || text.includes('cbn'))
        return 'cbn'
      return 'unknown'
    },
    fillSmsQuery(action) {
      const profile = this.smsOperatorProfile
      const code = action && action.code !== undefined ? action.code : String(action || '')
      if (profile && profile.number)
        this.smsForm.number = profile.number
      this.smsForm.content = code
    },
    async sendSms() {
      if (this.smsSending)
        return
      const number = String(this.smsForm.number || '').trim()
      const content = String(this.smsForm.content || '')
      if (!/^\+?\d+$/.test(number)) {
        this.$message.warning('请输入正确的接收号码')
        return
      }
      if (!content.trim()) {
        this.$message.warning('请输入短信内容')
        return
      }
      const ifname = this.settings.ifname || this.settings.alias
      if (!ifname) {
        this.$message.warning('未获取到 SIM 卡接口')
        return
      }
      this.smsSending = true
      try {
        const raw = await this.$oui.call('sim', 'sendSms', { ifname, number, content })
        let result = raw
        if (typeof raw === 'string') {
          try {
            result = JSON.parse(raw)
          } catch {
            result = null
          }
        }
        if (result && result.ok) {
          this.$message.success('短信已发送')
          setTimeout(() => this.fetchSmsList(), 8000)
        } else {
          this.$message.error((result && result.error) || '短信发送失败')
        }
      } catch (err) {
        this.$message.error('短信发送失败')
        console.warn('发送短信失败:', err)
      } finally {
        this.smsSending = false
      }
    },
    formatBytes(bytes) {
      const n = Number(bytes)
      if (!Number.isFinite(n) || n < 0)
        return '-'
      if (n >= 1024 * 1024 * 1024)
        return `${(n / 1024 / 1024 / 1024).toFixed(2)} GB`
      if (n >= 1024 * 1024)
        return `${(n / 1024 / 1024).toFixed(2)} MB`
      if (n >= 1024)
        return `${(n / 1024).toFixed(2)} KB`
      return `${n} B`
    },
    // 物理小区ID: 十六进制转十进制显示
    pciDecText(pci) {
      const value = parseInt(pci, 16)
      return Number.isNaN(value) ? '-' : String(value)
    },
    // 优选PCI小区: 按轮次生成颜色(黄金角分配色相, 保证每轮颜色不同)
    // 优选轮次表格行背景色(el-table row-style 回调)
    getPreferRowStyle({ row }) {
      const tone = row && row.toneStyle
      return tone ? { backgroundColor: tone['--round-bg'] } : {}
    },
    getRoundToneStyle(round) {
      const n = Math.max(1, Number(round) || 1)
      const hue = Math.round((210 + (n - 1) * 137.508) % 360)
      return {
        '--round-accent': `hsl(${hue}, 68%, 42%)`,
        '--round-bg': `hsl(${hue}, 78%, 96%)`
      }
    },
    // 子载波间隔编号 -> kHz 文本(0:15kHz 1:30kHz 2:60kHz 3:120kHz 4:240kHz)
    formatScsKhz(scs) {
      const value = String(scs === undefined || scs === null ? '' : scs).trim()
      if (value === '')
        return '-'
      const map = { '0': '15kHz', '1': '30kHz', '2': '60kHz', '3': '120kHz', '4': '240kHz' }
      return map[value] || value
    },
    // 按设备支持的频段白名单, 根据 ARFCN 计算频段; 不支持的频段返回 '-'
    getCellBand(type, arfcn) {
      const rat = String(type || '').toLowerCase()
      const raw = arfcn === null || arfcn === undefined ? '' : String(arfcn).trim()
      if (!raw)
        return '-'
      const n = Number(raw)
      if (!Number.isFinite(n))
        return '-'
      const ranges = rat === 'nr'
        ? NR_BAND_ARFCN_RANGES
        : (rat === 'lte' ? LTE_BAND_ARFCN_RANGES : [])
      const match = ranges.find(([, min, max]) => n >= min && n <= max)
      if (!match)
        return '-'
      return `${rat === 'nr' ? 'n' : 'b'}${match[0]}`
    },
    // 信号值强度对应的 el-tag type
    getSignalColor(val, type) {
      const v = parseFloat(val)
      if (!Number.isFinite(v)) return 'info'
      if (type === 'rsrp') {
        if (v >= -90) return 'success'
        if (v >= -100) return 'warning'
        return 'danger'
      }
      if (type === 'rsrq') {
        if (v >= -15) return 'success'
        if (v >= -20) return 'warning'
        return 'danger'
      }
      if (type === 'sinr') {
        if (v >= 13) return 'success'
        if (v >= 0) return 'warning'
        return 'danger'
      }
      if (type === 'rssi') {
        if (v >= -75) return 'success'
        if (v >= -85) return 'warning'
        return 'danger'
      }
      return 'info'
    },
    // sim卡状态可读性优化
    hasSignalMetricValue(value) {
      const text = String(value ?? '').trim()
      return text !== '' && text !== '-'
    },
    formatSimStatus(status) {
      const raw = String(status ?? '').trim()
      if (!raw)
        return '-'
      if (/[\u4e00-\u9fa5]/.test(raw))
        return raw

      const normalized = raw.toLowerCase()
      const mappings = [
        { match: ['not inserted', 'sim removed'], text: '未插卡' },
        { match: ['puk locked'], text: '卡被锁' },
        { match: ['initializing'], text: '初始化中' },
        { match: ['network service available'], text: '初始化成功,可接入网络' },
        { match: ['pbm and sms access'], text: '初始化成功,可拨打电话' }
      ]

      for (const item of mappings) {
        if (item.match.some(keyword => normalized.includes(keyword)))
          return item.text
      }

      return raw
    },
    // 运营商信息高可读性
    formatSimOperator(operator) {
      const raw = String(operator ?? '').trim()
      if (!raw)
        return '-'
      if (/[\u4e00-\u9fa5]/.test(raw))
        return raw

      const normalized = raw.toLowerCase()
      const mappings = [
        { match: ['china mobile', 'cmcc'], text: '中国移动' },
        { match: ['china unicom', 'cucc', 'unicom'], text: '中国联通' },
        { match: ['china telecom', 'ctcc', 'telecom'], text: '中国电信' },
        { match: ['broadnet', 'cbn'], text: '中国广电' }
      ]

      for (const item of mappings) {
        if (item.match.some(keyword => normalized.includes(keyword)))
          return item.text
      }

      return raw
    },
    getFreqLockTypeText(type) {
      const map = { '0': '解锁状态', '1': '锁频点+锁频段', '2': '锁小区', '3': '锁频段' }
      return map[type] || type
    },
    getRealBandTypeText() {
      const fi = this.freqInfo
      if (!fi)
        return ''
      const sysmode = String(fi.sysmode ?? '').trim().toUpperCase()
      let isNr = false
      let isLte = false
      if (sysmode.includes('NR')) isNr = true
      else if (sysmode.includes('LTE')) isLte = true
      else if (sysmode === '7') isNr = true
      else if (sysmode === '3') isLte = true
      if (!isNr && !isLte) {
        const rat = String(this.status?.rat ?? '').toUpperCase()
        if (rat.includes('LTE')) isLte = true
        else if (rat.includes('NR')) isNr = true
      }
      const list = Array.isArray(fi.class) ? fi.class : []
      const seen = new Set()
      const prefix = isNr ? 'n' : 'b'
      const bands = []
      for (const item of list) {
        const bandClass = item && item.band_class !== null ? String(item.band_class).trim() : ''
        if (!bandClass || seen.has(bandClass))
          continue
        seen.add(bandClass)
        bands.push(prefix + bandClass)
      }
      return bands.join(' ')
    },
    getNRBandOptions() {
      return ['unlocked', 'n1', 'n3', 'n5', 'n8', 'n28', 'n41', 'n78', 'n79']
    },
    getLTEBandOptions() {
      return ['unlocked', 'b1', 'b3', 'b5', 'b8', 'b34', 'b38', 'b39', 'b40', 'b41']
    },
    applyWanData(data) {
      if (!data)
        return
      this.status = data.status
      this.productInfo = data.productInfo
      // 模组是否被系统识别(父级通过 sim.getOverview 同步到 wanData)
      if (typeof data.moduleExist === 'boolean')
        this.moduleExist = data.moduleExist
      this.sim = data.sim
      this.freqInfo = data.freqInfo
      this.NR_5GCore = data.NR_5GCore
      this.CS = data.CS
      this.monsc = data.monsc
      this.monnc = data.monnc
      // 自动优选小区探测状态(父级通过 sim.getOverview 同步到 wanData)
      this.pciAutoSelect = data.pciAutoSelect || { enabled: false, running: false, remain: 0, round: 0, timeout: 0, count: 2, reason: '', nr: null, lte: null, cells: [], rounds: [] }
      if (data.realSettings) {
        if (data.realSettings.lockApply === undefined)
          data.realSettings.lockApply = null
        this.realSettings = data.realSettings
      }
      if (!this.settingsInitialized) {
        this.settings.index = data.settings.index
        this.settings.enable = typeof data.settings.enable === 'boolean' ? data.settings.enable : true
        this.settings.ifname = data.settings.ifname
        this.settings.alias = data.settings.alias
        this.settings.interface = data.settings.interface
        this.settings.net = String(data.settings.net || '').toUpperCase()
        this.settings.apn = data.settings.apn
        this.settings.band = data.settings.band || data.settings.settingsBand || ''
        this.settings.auth = data.settings.auth
        this.settings.username = data.settings.username
        this.settings.password = data.settings.password
        // 网络探测地址: 合并已启用(detectionHosts)与未启用(detectionHostsDisabled)两组
        this.settings.detection_hosts = this.buildDetectionHosts(data.settings)
        const bandTokens = String(this.settings.band || '').split(',').map(item => item.trim()).filter(Boolean)
        const nrStoredBand = bandTokens.find(item => item.toLowerCase().startsWith('n')) || ''
        const lteStoredBand = bandTokens.find(item => item.toLowerCase().startsWith('b')) || ''
        // 频段锁定状态以 UCI 配置(nrBandLock/lteBandLock)为准;
        // 不能用模组 NRFREQLOCK/LTEFREQLOCK 回读的 band 判断, 因为锁 PCI 时回读也会带频段, 会误判为已锁频段
        const nrBandLock = data.settings.nrBandLock !== undefined ? data.settings.nrBandLock : nrStoredBand
        const lteBandLock = data.settings.lteBandLock !== undefined ? data.settings.lteBandLock : lteStoredBand
        // 上报的频段可能是纯数字(如 41), 统一成选项形式(n41)才能命中频段选择项
        const toBandOption = (prefix, raw) => {
          const value = String(raw === null || raw === undefined ? '' : raw).trim().toLowerCase()
          if (!value || value === 'unlocked' || value === 'none')
            return value
          return value.startsWith(prefix) ? value : prefix + value
        }
        this.settings.nrBand = toBandOption('n', nrBandLock)
        this.settings.lteBand = toBandOption('b', lteBandLock)
        this.settings.nrBandUnLock = (this.settings.nrBand === 'unlocked' || this.settings.nrBand === 'none' || this.settings.nrBand === '')
        this.settings.lteBandUnLock = (this.settings.lteBand === 'unlocked' || this.settings.lteBand === 'none' || this.settings.lteBand === '')
        this.settings.nrBandLockEnabled = !this.settings.nrBandUnLock
        this.settings.lteBandLockEnabled = !this.settings.lteBandUnLock
        if (this.settings.nrBandUnLock)
          this.settings.nrBand = 'unlocked'
        if (this.settings.lteBandUnLock)
          this.settings.lteBand = 'unlocked'
        this.settings.pci = data.settings.pcid || data.settings.settingsPCI
        this.settings.pciUnlock = (this.settings.pci === 'none' || this.settings.pci === '')
        if (data.settings.nr_pci) {
          this.settings.nr_pci = data.settings.nr_pci
        }
        if (data.settings.lte_pci) {
          this.settings.lte_pci = data.settings.lte_pci
        }
        // PCI小区设置方式: UCI pciAutoSelect=1 表示自动优选小区
        const autoSelect = data.settings.pciAutoSelect
        this.settings.pci_mode = (autoSelect === '1' || autoSelect === 'true' || autoSelect === 1 || autoSelect === true) ? 'prefer' : 'manual'
        this.settings.pci_prefer.strategy = 'stability'
        const preferTimeout = Number(data.settings.pciAutoSelectTimeout)
        this.settings.pci_prefer.timeout = Number.isFinite(preferTimeout) && preferTimeout > 0 ? Math.floor(preferTimeout) : 60
        const preferCount = Number(data.settings.pciAutoSelectCount)
        this.settings.pci_prefer.count = Number.isFinite(preferCount) && preferCount >= 1 ? Math.min(5, Math.floor(preferCount)) : 2
        // 排除列表: UCI中的000为占位符, 过滤后为空时保留一个空输入框
        const excludeRaw = data.settings.pciAutoSelectExclude
        const excludeList = (Array.isArray(excludeRaw) ? excludeRaw : (excludeRaw === undefined || excludeRaw === null ? [] : [excludeRaw]))
          .map(item => String(item).trim())
          .filter(item => item !== '' && item !== '000')
        this.settings.pci_prefer.exclude_pcis = excludeList.length ? excludeList : ['']
        // 已保存配置的锁定类型(用于互斥禁用另一侧设置页)
        this.savedBandLockActive = !this.settings.nrBandUnLock || !this.settings.lteBandUnLock
        this.savedPciLockActive = this.settings.pci_mode === 'prefer'
          || !!(this.settings.nr_pci && this.settings.nr_pci.enabled)
          || !!(this.settings.lte_pci && this.settings.lte_pci.enabled)
        this.settingsInitialized = true
        this.$nextTick(() => this.resetUnsavedBaseline())
      }
    },
    getSettingsSnapshot() {
      return JSON.stringify(this.settings)
    },
    resetUnsavedBaseline() {
      this.unsavedBaseline = this.getSettingsSnapshot()
      this.unsavedReady = true
      this.$oui.setUnsaved(false)
    },
    syncUnsaved() {
      if (!this.unsavedReady)
        return
      this.$oui.setUnsaved(this.getSettingsSnapshot() !== this.unsavedBaseline)
    },
    async beforeTabLeave(activeName, oldActiveName) {
      if (activeName === oldActiveName)
        return true
      // 提示一次未保存修改; 用户确认切换后忽略未保存状态, 后续切换不再重复提示
      return await this.$oui.confirmUnsaved()
    },
    // 从 URL query 读取当前页签, 缺失或非法时回落到实时状态
    parseTabQuery() {
      const tab = String(this.$route.query.tab || '')
      return SIM_TABS.includes(tab) ? tab : 'status'
    },
    async goBack() {
      const canLeave = await this.$oui.confirmUnsaved()

      if (!canLeave)
        return

      this.resetUnsavedBaseline()
      this.$emit('go-back', { refresh: true })
    },
    isAtLogNearBottom() {
      const el = this.$refs.atLogTerminal
      if (!el)
        return true
      const threshold = 24
      return el.scrollTop + el.clientHeight >= el.scrollHeight - threshold
    },
    scrollAtLogToBottom() {
      this.$nextTick(() => {
        requestAnimationFrame(() => {
          const el = this.$refs.atLogTerminal
          if (el)
            el.scrollTop = el.scrollHeight
        })
      })
    },
    handleAtLogScroll() {
      this.atLogAutoFollow = this.isAtLogNearBottom()
    },
    // 双击日志区域在"内嵌/放大"之间切换
    toggleAtLogExpand() {
      this.atLogExpanded = !this.atLogExpanded
      if (this.atLogExpanded)
        this.scrollAtLogToBottom()
    },
    closeAtLogExpand() {
      this.atLogExpanded = false
    },
    // 双击图表卡片在"内嵌/放大"之间切换
    setSignalHistoryExpanded(expanded) {
      if (this.signalHistoryExpanded === expanded)
        return
      this.signalHistoryExpanded = expanded
      this.$nextTick(() => {
        this.syncSignalHistoryHeight()
        requestAnimationFrame(() => {
          if (this._signalCharts)
            Object.values(this._signalCharts).forEach(chart => chart && chart.resize())
        })
      })
    },
    toggleSignalHistoryExpand() {
      this.setSignalHistoryExpanded(!this.signalHistoryExpanded)
    },
    closeSignalHistoryExpand() {
      this.setSignalHistoryExpanded(false)
    },
    handleAtLogKeydown(e) {
      if (e.key !== 'Escape')
        return
      if (this.signalHistoryExpanded)
        this.closeSignalHistoryExpand()
      if (this.atLogExpanded)
        this.atLogExpanded = false
    },
    normalizeAtLogResponse(result) {
      if (!result)
        return null
      if (typeof result === 'string') {
        try {
          return JSON.parse(result)
        } catch {
          return null
        }
      }
      return result
    },
    cleanAtLogRes(entry) {
      if (!entry || !entry.res) return ''
      const cmd = String(entry.cmd || '')
      const lines = String(entry.res).split('\n')
      // 跳过首行如果它等于 AT 指令（回显）
      const start = lines[0] && lines[0].trim() === cmd.trim() ? 1 : 0
      return lines.slice(start).filter(l => l !== '').join('\n')
    },
    getAtLogDrainDelay() {
      const pending = this.pendingAtLogs.length
      if (this.atLogs.length === 0)
        return 12
      if (pending > 40)
        return 12
      if (pending > 20)
        return 20
      if (pending > 8)
        return 35
      return 70
    },
    scheduleAtLogDrain() {
      if (!this.atLogEnabled || this.atLogDrainTimer || this.pendingAtLogs.length === 0)
        return
      this.atLogDrainTimer = setTimeout(() => {
        this.atLogDrainTimer = null
        this.drainAtLogEntry()
      }, this.getAtLogDrainDelay())
    },
    drainAtLogEntry() {
      if (!this.atLogEnabled || this.pendingAtLogs.length === 0)
        return
      const shouldFollow = this.atLogAutoFollow || this.isAtLogNearBottom() || this.atLogs.length === 0
      // cold start: dump all pending at once to jump to end
      if (this.atLogs.length === 0 && this.pendingAtLogs.length > 10) {
        this.atLogs.push(...this.pendingAtLogs.splice(0))
      } else {
        const nextEntry = this.pendingAtLogs.shift()
        this.atLogs.push(nextEntry)
      }
      this.trimAtLogs()
      if (shouldFollow)
        this.scrollAtLogToBottom()
      if (this.pendingAtLogs.length > 0)
        this.scheduleAtLogDrain()
    },
    enqueueAtLogs(entries) {
      if (!Array.isArray(entries) || entries.length === 0)
        return
      this.pendingAtLogs.push(...entries)
      this.scheduleAtLogDrain()
    },
    getAtLogResultClass(res) {
      const text = String(res ?? '')
      if (text.includes('+CME ERROR:') || /(^|\n)ERROR(\n|$)/.test(text))
        return 'is-err'
      if (/(^|\n)OK(\n|$)/.test(text))
        return 'is-ok'
      return ''
    },
    appendAtLogGapNotice(earliestSeq) {
      const message = earliestSeq > 0
        ? `日志存在缺口，当前仅保留 seq >= ${earliestSeq} 的 AT 指令记录`
        : '日志存在缺口，部分较早的 AT 指令记录已不可用'
      const last = this.pendingAtLogs[this.pendingAtLogs.length - 1] || this.atLogs[this.atLogs.length - 1]
      if (last && last.kind === 'gap' && last.message === message)
        return
      this.enqueueAtLogs([{
        kind: 'gap',
        seq: `gap-${Date.now()}-${earliestSeq}`,
        message
      }])
    },
    trimAtLogs() {
      if (this.atLogs.length > this.maxLogEntries)
        this.atLogs.splice(0, this.atLogs.length - this.maxLogEntries)
    },
    fetchAtLogs() {
      if (!this.atLogEnabled || this.atLogLoading) return
      const ifname = this.settings.ifname || this.settings.alias
      if (!ifname) return
      this.atLogLoading = true
      const afterSeq = this.atLogSeq
      const limit = afterSeq > 0 ? 80 : this.maxLogEntries
      let shouldContinue = false
      this.$oui.call('sim', 'getAtLogs', { ifname, after_seq: afterSeq, limit }).then(raw => {
        const result = this.normalizeAtLogResponse(raw)
        if (!result)
          return

        if (result.gap && afterSeq > 0)
          this.appendAtLogGapNotice(Number(result.earliest_seq) || 0)

        const entries = Array.isArray(result.entries) ? result.entries : []
        if (entries.length > 0) {
          this.atLogSeq = Number(result.next_seq) || this.atLogSeq
          this.enqueueAtLogs(entries)
        }

        shouldContinue = Boolean(result.has_more) && this.atLogEnabled
      }).catch(() => {
      }).finally(() => {
        this.atLogLoading = false
        if (shouldContinue)
          this.fetchAtLogs()
      })
    },
    // 网络探测地址: UCI 里可能是字符串(单条含空格)或列表, 统一摊平成地址数组
    normalizeDetectionHosts(raw) {
      const items = Array.isArray(raw) ? raw : (raw === undefined || raw === null || raw === '' ? [] : [raw])
      return items.reduce((list, item) => list.concat(String(item).split(/\s+/)), []).filter(Boolean)
    },
    // 网络探测地址: 由 UCI 的已启用/未启用两组地址还原成带勾选状态的列表
    buildDetectionHosts(settings) {
      const enabled = this.normalizeDetectionHosts(settings.detectionHosts)
      const disabled = this.normalizeDetectionHosts(settings.detectionHostsDisabled)
      const seen = new Set()
      const list = []
      const push = (host, flag) => {
        if (seen.has(host))
          return
        seen.add(host)
        list.push({ host, enabled: flag })
      }
      enabled.forEach(host => push(host, true))
      disabled.forEach(host => push(host, false))
      // 两项都未配置过(如老固件)时给出厂默认地址
      if (list.length === 0 && settings.detectionHosts === undefined && settings.detectionHostsDisabled === undefined)
        DEFAULT_DETECTION_HOSTS.forEach(host => push(host, true))
      return list
    },
    // 网络探测地址: IPv4 格式校验, 并排除不能作为探测目标的保留地址
    // 0.0.0.0/8、127.0.0.0/8(回环)、224.0.0.0/4(组播)、240.0.0.0/4(保留/广播) 都 ping 不通
    isValidDetectionHost(host) {
      if (!IPV4_PATTERN.test(host))
        return false
      const first = Number(host.split('.')[0])
      return first !== 0 && first !== 127 && first < 224
    },
    // 网络探测地址: 新增一条(默认勾选)
    addDetectionHost() {
      const host = String(this.detectionNewHost || '').trim()
      if (!host) {
        this.$message.warning('请输入探测地址')
        return
      }
      if (!this.isValidDetectionHost(host)) {
        this.$message.warning('请输入合法的 IPv4 地址, 且不能为 0.0.0.0、127.x、组播或广播地址')
        return
      }
      if (this.settings.detection_hosts.some(entry => String(entry.host).trim() === host)) {
        this.$message.warning('该地址已存在')
        return
      }
      if (this.settings.detection_hosts.length >= DETECTION_HOST_LIMIT) {
        this.$message.warning(`最多允许 ${DETECTION_HOST_LIMIT} 个探测地址`)
        return
      }
      this.settings.detection_hosts.push({ host, enabled: true })
      this.detectionNewHost = ''
    },
    // 网络探测地址: 删除一条
    removeDetectionHost(idx) {
      this.settings.detection_hosts.splice(idx, 1)
    },
    addNRPciEntry() {
      if (this.settings.nr_pci.items.length >= 20) {
        this.$message.warning('最多允许20个条目')
        return
      }
      this.settings.nr_pci.items.push({ enabled: false, pcid: '', band: '', freq: '', scs: '' })
    },
    removeNRPciEntry(idx) {
      if (this.settings.nr_pci.items.length > 1) {
        this.settings.nr_pci.items.splice(idx, 1)
      } else {
        this.$message.warning('无法删除唯一的条目')
      }
    },
    // 链路使能
    handleEnableChange(enabled) {
      if (!enabled) {
        this.$confirm('关闭后将断开蜂窝链路，是否确认关闭？', '提示', {
          confirmButtonText: '确认',
          cancelButtonText: '取消',
          type: 'warning'
        }).then(() => {
          this.applyEnableChange(false)
        }).catch(() => {
          // 用户取消，开关保持原状
        })
      } else {
        this.applyEnableChange(true)
      }
    },
    applyEnableChange(enabled) {
      this.settings.enable = enabled
      if (!enabled) {
        if (this.status && this.status.interface) {
          this.status.interface.ip = ''
          this.status.interface.mask = ''
          this.status.interface.gateway = ''
        }
        this.status.rat = ''
        if (this.freqInfo) {
          this.freqInfo.class = []
        }
      }

      // console.log('handleEnableChange called, enabled:', enabled, 'settings:', JSON.stringify(this.settings))

      this.$oui.call('sim', 'changeSimEnable', this.settings).then((response) => {
        if (response === 0)
          this.$message[enabled ? 'success' : 'warning'](enabled ? '已开启' : '已关闭')
        else
          this.$message.error('设置失败')
      }).catch(() => {
        this.$message.error('设置失败')
      })
    },
    // 判断SIM卡是否未插入(拔卡/未识别)
    isSimMissing() {
      const status = String((this.sim && this.sim.status) || '').toLowerCase()
      if (status.includes('not inserted') || status.includes('sim removed'))
        return true
      const iccid = String((this.productInfo && this.productInfo.iccid) || '').trim()
      return iccid === '' || iccid === '-'
    },
    // 当前状态字符串
    getStatusText() {
      if (!this.settings.enable)
        return '已禁用'
      // 模组是否被系统识别(未安装模组或模组未上电)
      if (this.moduleExist === false)
        return '模组不存在'
      // SIM卡是否未插入(拔卡/被移除)
      if (this.isSimMissing())
        return '未插卡'
      if (this.isNoService)
        return '无服务'
      // 判断是否有IP,有IP则返回'在线'
      if (this.status && this.status.interface && this.status.interface.ip)
        return '在线'
      if (!this.NR_5GCore.stat && !this.CS.stat)
        return '离线'
      let stat = ''
      if (this.NR_5GCore.stat !== '')
        stat = stat + 'NR' + this.NR_5GCore.stat
      if (this.CS.stat !== '') {
        if (stat !== '')
          stat = stat + ' | '
        stat = stat + 'LTE' + this.CS.stat
      }
      return stat
    },
    // 当前状态对应的 el-tag type
    getStatusClass() {
      const text = this.getStatusText()
      if (text === '已禁用')
        return 'info'
      if (text === '模组不存在')
        return 'danger'
      if (text === '无服务')
        return 'warning'
      if (text === '在线')
        return 'success'
      if (text === '离线')
        return 'danger'
      return 'info'
    },
    // 将本地格式时间字符串解析为时间戳(毫秒), 按浏览器本地时区解释
    parseLocalTime(str) {
      const full = str.match(/^(\d{4})-(\d{2})-(\d{2})[ T](\d{2}):(\d{2}):(\d{2})/)
      if (full) {
        const [, y, mo, d, h, mi, s] = full
        return new Date(+y, +mo - 1, +d, +h, +mi, +s).getTime()
      }
      // 仅时间格式: HH:MM:SS (视为当天)
      const parts = str.split(':').map(Number)
      if (parts.length === 3 && !parts.some(n => isNaN(n))) {
        const now = new Date()
        const base = new Date(now.getFullYear(), now.getMonth(), now.getDate()).getTime()
        return base + (parts[0] * 3600 + parts[1] * 60 + parts[2]) * 1000
      }
      return NaN
    },
    // 将 "YYYY-MM-DD HH:MM:SS" 或 "HH:MM:SS" 格式的时间戳转为 "x秒前"
    // 时钟偏移在 routerTime 更新时由 watcher 校准并冻结, 保证每秒正常递增
    formatTimeAgo(ts) {
      if (!ts)
        return '-'
      const text = String(ts).trim()
      let tsMs = this.parseLocalTime(text)
      if (isNaN(tsMs))
        return text
      // 纯时间格式跨天时往前推一天
      if (tsMs > Date.now() + this.clockOffset)
        tsMs -= 24 * 3600 * 1000
      const diffSec = Math.max(0, Math.floor((Date.now() + this.clockOffset - tsMs) / 1000))
      return `${diffSec}秒前`
    },
    // 保存配置
    saveConfig() {
      if (this.simTab === 'bandlock' && this.bandSettingsDisabled)
        return
      if (this.simTab === 'pcilock' && this.pciSettingsDisabled)
        return
      if (!this.settings.interface) {
        this.$message.error('The network interface must be specified!')
        return
      }
      // 网络探测地址: 保存前整体校验, 兼容从历史 UCI 读到的非法/重复条目
      const detectionHosts = []
      const seenHosts = new Set()
      for (const entry of this.settings.detection_hosts) {
        const host = String(entry.host || '').trim()
        if (!host) {
          this.$message.error('存在空的网络探测地址, 请删除后重新填写')
          return
        }
        if (!this.isValidDetectionHost(host)) {
          this.$message.error(`网络探测地址不合法: ${host}`)
          return
        }
        if (seenHosts.has(host)) {
          this.$message.error(`网络探测地址重复: ${host}`)
          return
        }
        if (detectionHosts.length >= DETECTION_HOST_LIMIT) {
          this.$message.error(`网络探测地址最多 ${DETECTION_HOST_LIMIT} 个`)
          return
        }
        seenHosts.add(host)
        detectionHosts.push({ host, enabled: !!entry.enabled })
      }
      // 至少要启用一个, 否则 tracker-sim 退回全局默认地址
      if (!detectionHosts.some(entry => entry.enabled)) {
        this.$message.error('请至少启用一个网络探测地址')
        return
      }
      // 频段锁与PCI锁/自动优选互斥:
      // 设置锁频段时自动解锁所有PCI; 设置锁PCI或自动优选时自动解锁所有频段
      let nrBand = this.settings.nrBand
      let lteBand = this.settings.lteBand
      const hasBandLock = !!(nrBand && nrBand !== 'unlocked' && nrBand !== 'none')
        || !!(lteBand && lteBand !== 'unlocked' && lteBand !== 'none')
      let pciMode = this.settings.pci_mode
      let nrPciEnabled = !!(this.settings.nr_pci && this.settings.nr_pci.enabled)
      let ltePciEnabled = !!(this.settings.lte_pci && this.settings.lte_pci.enabled)
      const hasPciLock = pciMode === 'prefer' || (pciMode === 'manual' && (nrPciEnabled || ltePciEnabled))
      if (hasBandLock) {
        pciMode = 'manual'
        this.settings.pci_mode = 'manual'
        this.settings.nr_pci.enabled = false
        this.handleNRPciUnlock()
        this.settings.lte_pci.enabled = false
        this.handleLtePciUnlock()
        nrPciEnabled = false
        ltePciEnabled = false
      } else if (hasPciLock) {
        nrBand = 'unlocked'
        lteBand = 'unlocked'
        this.settings.nrBand = 'unlocked'
        this.settings.nrBandUnLock = true
        this.settings.nrBandLockEnabled = false
        this.settings.lteBand = 'unlocked'
        this.settings.lteBandUnLock = true
        this.settings.lteBandLockEnabled = false
      }
      const finalBandActive = !!(nrBand && nrBand !== 'unlocked' && nrBand !== 'none')
        || !!(lteBand && lteBand !== 'unlocked' && lteBand !== 'none')
      // 优选PCI小区模式下由模组自动选优, 不做手动锁定的参数校验
      const isManualPciMode = pciMode !== 'prefer'
      const nrPciEntries = isManualPciMode && nrPciEnabled ? this.settings.nr_pci.items.filter(e => e.enabled) : []
      for (const e of nrPciEntries) {
        if (!e.pcid || !e.band || !e.freq || e.scs === '') {
          this.$message.error('请完整填写NR PCI锁定参数: PCID/频段/频点/子载波间隔')
          return
        }
      }
      const ltePciEntries = isManualPciMode && ltePciEnabled ? this.settings.lte_pci.items.filter(e => e.enabled) : []
      for (const e of ltePciEntries) {
        if (!e.pcid || !e.band || !e.freq) {
          this.$message.error('请完整填写LTE PCI锁定参数: PCID/频段/频点')
          return
        }
      }
      if (!this.settings.pciUnlock && ('none' === this.settings.pci || '' === this.settings.pci)) {
        this.$message.error('请设置小区PCID 或 解锁小区!')
        return
      }
      const finalPciActive = pciMode === 'prefer' || (pciMode === 'manual' && (nrPciEnabled || ltePciEnabled))
      const payload = {
        ...this.settings,
        nrBand,
        lteBand,
        pci_mode: pciMode,
        nr_pci: {
          ...this.settings.nr_pci,
          enabled: isManualPciMode && nrPciEnabled,
          items: nrPciEntries.map(e => ({
            enabled: true,
            pcid: String(e.pcid),
            band: String(e.band),
            freq: String(e.freq),
            scs: String(e.scs)
          }))
        },
        lte_pci: {
          ...this.settings.lte_pci,
          enabled: isManualPciMode && ltePciEnabled,
          items: ltePciEntries.map(e => ({
            enabled: true,
            pcid: String(e.pcid),
            band: String(e.band),
            freq: String(e.freq)
          }))
        },
        // 网络探测地址: 使用校验并去空白后的列表
        detection_hosts: detectionHosts
      }
      // 频段设置保存时先立即更新状态卡片, AT指令执行结果返回后再用真实结果覆盖
      const lockBeforeSave = {
        nr: { ...this.realSettings.nrfreqlock },
        lte: { ...this.realSettings.ltefreqlock },
        lockApply: this.realSettings.lockApply
      }
      if (this.simTab === 'bandlock') {
        this.realSettings.nrfreqlock = this.buildBandLockSnapshot('n', nrBand)
        this.realSettings.ltefreqlock = this.buildBandLockSnapshot('b', lteBand)
        this.realSettings.lockApply = null
      }
      const restoreLockBeforeSave = () => {
        this.realSettings.nrfreqlock = lockBeforeSave.nr
        this.realSettings.ltefreqlock = lockBeforeSave.lte
        this.realSettings.lockApply = lockBeforeSave.lockApply
      }
      this.$oui.call('sim', 'changeSimSettings', payload).then((response) => {
        if (response && response.code === 0) {
          const applyResult = response.lockApply || null
          if (applyResult) {
            if (applyResult.ok === false)
              restoreLockBeforeSave()
            this.applyLockApplyResult(applyResult)
          }
          this.savedBandLockActive = finalBandActive
          this.savedPciLockActive = finalPciActive
          this.resetUnsavedBaseline()
          if (applyResult && applyResult.ok === false && applyResult.error !== '无SIM卡')
            this.$message.warning(`配置已保存，但锁频设置未生效: ${applyResult.error || '未知错误'}`)
          else
            this.$message.success('设置成功')
          this.$emit('saved')
        } else {
          restoreLockBeforeSave()
          this.$message.error((response && response.msg) || '设置失败')
        }
      }).catch(() => {
        restoreLockBeforeSave()
        this.$message.error('设置失败')
      })
    },
    // 生成锁频段状态快照(用于保存后立即更新状态卡片)
    buildBandLockSnapshot(prefix, value) {
      const isNr = prefix === 'n'
      const raw = String(value === null || value === undefined ? '' : value).trim().toLowerCase()
      if (!raw || raw === 'unlocked' || raw === 'none') {
        return isNr
          ? { operatetype: '0', forbid_flag: '0', num: '0', band: [], arfcn: [], scstype: [], pci: [] }
          : { operatetype: '0', forbid_flag: '0', num: '0', band: [], arfcn: [], pci: [] }
      }
      const bands = raw.split(',')
        .map(item => item.trim().replace(/^[nNbB]/, ''))
        .filter(Boolean)
      const snapshot = {
        operatetype: '3',
        forbid_flag: '0',
        num: String(bands.length),
        band: bands,
        arfcn: [],
        pci: []
      }
      if (isNr)
        snapshot.scstype = []
      return snapshot
    },
    // 应用锁频/锁小区配置结果: 成功时立即更新状态卡片, 失败时记录原因供状态卡片显示
    applyLockApplyResult(result) {
      if (!result || typeof result !== 'object')
        return
      this.realSettings.lockApply = result
      if (result.ok === true) {
        if (result.nr && typeof result.nr === 'object')
          this.realSettings.nrfreqlock = { ...this.realSettings.nrfreqlock, ...result.nr }
        if (result.lte && typeof result.lte === 'object')
          this.realSettings.ltefreqlock = { ...this.realSettings.ltefreqlock, ...result.lte }
      }
    },
    resetConfig() {
      this.$confirm(this.$t('Are you sure to reset to default configuration?'), this.$t('Confirm Reset'), { type: 'warning' }).then(() => {
        this.settings.enable = true
        this.settings.net = 'AUTO'
        this.settings.auth = 'none'
        this.settings.username = 'user'
        this.settings.password = 'passwd'
        this.settings.apn = 'cmnet'
        this.settings.nrBand = 'unlocked'
        this.settings.nrBandUnLock = true
        this.settings.nrBandLockEnabled = false
        this.settings.lteBand = 'unlocked'
        this.settings.lteBandUnLock = true
        this.settings.lteBandLockEnabled = false
        this.settings.nr_pci = { enabled: false, reSelEnabled: true, items: [{ enabled: false, pcid: '', band: '', freq: '', scs: '' }] }
        this.settings.lte_pci = { enabled: false, reSelEnabled: true, items: [{ enabled: false, pcid: '', band: '', freq: '' }] }
        this.settings.pci_mode = 'manual'
        this.settings.pci_prefer = { strategy: 'stability', timeout: 60, count: 2, exclude_pcis: [''] }
        this.settings.detection_hosts = DEFAULT_DETECTION_HOSTS.map(host => ({ host, enabled: true }))
        this.$oui.call('sim', 'changeSimSettings', this.settings).then((response) => {
          if (response && response.code === 0) {
            if (response.lockApply)
              this.applyLockApplyResult(response.lockApply)
            this.$oui.call('sim', 'changeSimEnable', this.settings).then((res) => {
              if (res === 0) {
                this.savedBandLockActive = false
                this.savedPciLockActive = false
                this.resetUnsavedBaseline()
                this.$message.success(this.$t('Configuration reset successfully'))
              }
            })
          }
        })
      })
    },
    // 优选PCI小区: 立即重选, 由后端复位探测结果并重新探测优选, 期间会重新拨号, 需二次确认
    handlePreferReselectNow() {
      this.$confirm('立即重选将重新执行一轮优选探测, 期间会重新拨号并短暂断网, 是否继续？', '立即重选', {
        confirmButtonText: '确认',
        cancelButtonText: '取消',
        type: 'warning'
      }).then(() => {
        const ifname = this.settings.ifname || this.settings.alias
        if (!ifname) {
          this.$message.error('立即重选失败')
          return
        }
        this.$oui.call('sim', 'pciAutoSelectReselect', { ifname }).then((res) => {
          if (res === 0)
            this.$message.success('已触发立即重选')
          else
            this.$message.error('立即重选失败')
        }).catch(() => {
          this.$message.error('立即重选失败')
        })
      }).catch(() => {
        // 用户取消, 不改变当前优选状态
      })
    },
    // 优选PCI小区: 排除小区列表的增删与校验
    addExcludePciEntry() {
      this.settings.pci_prefer.exclude_pcis.push('')
    },
    removeExcludePciEntry(idx) {
      this.settings.pci_prefer.exclude_pcis.splice(idx, 1)
    },
    // 仅接受 0-1007 的十进制 PCI, 自动去重
    handleExcludePciInputChange(idx) {
      const list = this.settings.pci_prefer.exclude_pcis
      const digits = String(list[idx] === undefined || list[idx] === null ? '' : list[idx]).replace(/\D/g, '')
      if (digits === '') {
        list[idx] = ''
        return
      }
      const pcid = parseInt(digits, 10)
      if (pcid > 1007) {
        this.$message.warning('PCI 范围为 0-1007, 请重新输入')
        list[idx] = ''
        return
      }
      if (list.some((item, i) => i !== idx && String(item) === String(pcid))) {
        this.$message.warning('该 PCI 已存在, 请勿重复添加')
        list[idx] = ''
        return
      }
      list[idx] = String(pcid)
    },
    handleNRPciToggle() {
      if (this.settings.nr_pci.enabled) {
        this.handleNRPciUnlock()
      } else {
        this.settings.nr_pci.enabled = true
      }
    },
    handleNRPciUnlock() {
      this.settings.nr_pci.enabled = false
      this.settings.nr_pci.items.forEach(e => {
        e.enabled = false
        e.pcid = ''
        e.band = ''
        e.freq = ''
        e.scs = ''
      })
    },
    // 获取 NR 频段推荐 SCS(0=15KHz, 1=30KHz...), 无推荐值时返回空
    getNrRecommendedScs(band) {
      const key = String(band === null || band === undefined ? '' : band).replace(/^n/i, '')
      return NR_BAND_DEFAULT_SCS[key] || ''
    },
    // 按 NR-ARFCN 在支持频段白名单中匹配频段号, 匹配不到返回空
    getNrBandByArfcn(arfcn) {
      const raw = arfcn === null || arfcn === undefined ? '' : String(arfcn).trim()
      if (!raw)
        return ''
      const n = Number(raw)
      if (!Number.isFinite(n))
        return ''
      const match = NR_BAND_ARFCN_RANGES.find(([, min, max]) => n >= min && n <= max)
      return match ? String(match[0]) : ''
    },
    getNrScsOptions(band) {
      const recommended = this.getNrRecommendedScs(band)
      return NR_SCS_OPTIONS.map(opt => ({
        value: opt.value,
        label: opt.label,
        recommended: opt.value === recommended
      }))
    },
    handleNRPciInputChange(idx, field) {
      this.settings.nr_pci.enabled = true
      const entry = this.settings.nr_pci.items[idx]
      if (!entry)
        return
      entry.enabled = true
      // 输入频点后按白名单自动匹配频段, 并同步带出该频段推荐 SCS
      if (field === 'freq') {
        const matchedBand = this.getNrBandByArfcn(entry.freq)
        if (matchedBand !== '') {
          entry.band = matchedBand
          const recommended = this.getNrRecommendedScs(matchedBand)
          if (recommended !== '')
            entry.scs = recommended
        }
      }
      // 选择频段时自动带出推荐 SCS; 填写 PCID 且 SCS 为空时也自动补齐, 之后仍可手动切换
      if (field === 'band' || (field === 'pcid' && !entry.scs)) {
        const recommended = this.getNrRecommendedScs(entry.band)
        if (recommended !== '')
          entry.scs = recommended
      }
    },
    handleLtePciToggle() {
      if (this.settings.lte_pci.enabled) {
        this.handleLtePciUnlock()
      } else {
        this.settings.lte_pci.enabled = true
      }
    },
    handleLtePciUnlock() {
      this.settings.lte_pci.enabled = false
      this.settings.lte_pci.items.forEach(e => {
        e.enabled = false
        e.pcid = ''
        e.band = ''
        e.freq = ''
      })
    },
    handleLtePciInputChange(idx) {
      this.settings.lte_pci.enabled = true
      this.settings.lte_pci.items[idx].enabled = true
    },
    addLtePciEntry() {
      if (this.settings.lte_pci.items.length >= 20) {
        this.$message.warning('最多允许20个条目')
        return
      }
      this.settings.lte_pci.items.push({ enabled: false, pcid: '', band: '', freq: '' })
    },
    removeLtePciEntry(idx) {
      if (this.settings.lte_pci.items.length > 1) {
        this.settings.lte_pci.items.splice(idx, 1)
      } else {
        this.$message.warning('无法删除唯一的条目')
      }
    },
    selectNRBandOption(value) {
      if (this.bandSettingsDisabled)
        return
      if (value === 'unlocked') {
        this.settings.nrBand = 'unlocked'
        this.settings.nrBandUnLock = true
        this.settings.nrBandLockEnabled = false
        return
      }
      this.settings.nrBand = value
      this.settings.nrBandUnLock = false
      this.settings.nrBandLockEnabled = true
    },
    selectLTEBandOption(value) {
      if (this.bandSettingsDisabled)
        return
      if (value === 'unlocked') {
        this.settings.lteBand = 'unlocked'
        this.settings.lteBandUnLock = true
        this.settings.lteBandLockEnabled = false
        return
      }
      this.settings.lteBand = value
      this.settings.lteBandUnLock = false
      this.settings.lteBandLockEnabled = true
    }
  }
}
</script>

<style scoped>
/* --------------------------------------------------------------------------
   布局
   -------------------------------------------------------------------------- */

/* 实时状态页: 顶部连接概览 + 下方左信息卡(驻留/锁频)右 AT 日志两栏 */
.status-tab-content {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-4);
  min-width: 0;
}

/* 实时状态页卡片标题栏紧凑化, 减少竖直方向占用 */
.status-tab-content .oui-section-header {
  min-height: 0;
  padding: 5px var(--oui-space-4);
}

.status-tab-content .oui-section-title {
  font-size: 13px;
  line-height: 1.3;
}

.status-update-text {
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
  white-space: nowrap;
}

.status-overview-card {
  min-width: 0;
}

.status-overview-card .oui-section-body {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-4);
}

.status-overview-main {
  display: grid;
  grid-template-columns: minmax(150px, 0.8fr) minmax(0, 1.45fr) minmax(130px, 0.6fr);
  gap: var(--oui-space-4);
  align-items: stretch;
  min-width: 0;
}

.signal-history-card {
  display: flex;
  flex-direction: column;
  min-width: 0;
  cursor: zoom-in;
}

.signal-history-card .oui-section-header {
  flex: 0 0 auto;
}

.signal-history-body {
  display: grid;
  flex: 1 1 auto;
  grid-template-rows: repeat(3, minmax(0, 1fr));
  gap: 6px;
  min-height: 0;
  padding: 8px var(--oui-space-4);
}

.signal-history-item {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
  min-height: 0;
}

.signal-history-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--oui-space-2);
  min-width: 0;
}

.signal-history-name {
  display: inline-flex;
  align-items: baseline;
  gap: 0;
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
  font-weight: 600;
  line-height: 1.4;
  white-space: nowrap;
}

.signal-history-desc {
  color: var(--oui-text-3);
  font-size: calc(var(--oui-font-caption) - 1px);
  font-weight: 400;
}

.signal-history-head-right {
  display: inline-flex;
  flex: 0 0 auto;
  align-items: center;
  gap: 6px;
}

.signal-history-quality {
  display: inline-flex;
  align-items: center;
  padding: 1px 7px;
  border-radius: 10px;
  font-size: calc(var(--oui-font-caption) - 1px);
  font-weight: 500;
  line-height: 1.5;
  white-space: nowrap;
}

.signal-history-quality.is-excellent {
  background: rgba(103, 194, 58, 0.14);
  color: #3a8f1f;
}

.signal-history-quality.is-good {
  background: rgba(64, 190, 180, 0.14);
  color: #247a80;
}

.signal-history-quality.is-fair {
  background: rgba(230, 162, 60, 0.16);
  color: #b88214;
}

.signal-history-quality.is-weak {
  background: rgba(250, 140, 22, 0.16);
  color: #c45a0e;
}

.signal-history-quality.is-bad {
  background: rgba(245, 108, 108, 0.16);
  color: #c0392b;
}

.signal-history-value {
  color: var(--oui-text-1);
  font-size: var(--oui-font-caption);
  font-variant-numeric: tabular-nums;
  line-height: 1.4;
  white-space: nowrap;
}

.signal-history-echart {
  flex: 1 1 auto;
  width: 100%;
  height: auto;
  min-height: 86px;
}

.signal-history-zones {
  display: flex;
  flex-wrap: wrap;
  gap: 2px 8px;
  margin-top: 1px;
  color: var(--oui-text-3);
  font-size: 10px;
  line-height: 1.4;
}

.signal-history-zone {
  display: inline-flex;
  align-items: center;
  gap: 3px;
  white-space: nowrap;
}

.signal-history-zone-dot {
  display: inline-block;
  flex: 0 0 auto;
  width: 6px;
  height: 6px;
  border-radius: 50%;
}

.signal-history-card.is-empty {
  cursor: default;
}

.signal-history-empty {
  display: flex;
  flex: 1 1 auto;
  flex-direction: column;
  align-items: center;
  justify-content: center;
  gap: var(--oui-space-2);
  min-height: 180px;
  padding: var(--oui-space-5) var(--oui-space-4);
  text-align: center;
}

.signal-history-empty-icon {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  width: 44px;
  height: 44px;
  border-radius: 50%;
  background: var(--el-fill-color-light);
  color: var(--oui-text-3);
}

.signal-history-empty-title {
  color: var(--oui-text-2);
  font-size: var(--oui-font-body);
  font-weight: 600;
  line-height: 1.5;
}

.signal-history-empty-desc {
  max-width: 300px;
  margin: 0;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  line-height: 1.6;
}

.status-identity {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-3);
  min-width: 0;
  padding-right: var(--oui-space-4);
  border-right: var(--oui-border);
}

.status-state-tag {
  align-self: flex-start;
  font-size: var(--oui-font-section);
  font-weight: 600;
}

.status-meta-list {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-2);
}

.status-meta-item {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: var(--oui-space-3);
  min-width: 0;
}

.status-meta-label {
  flex: 0 0 auto;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

.status-meta-value {
  min-width: 0;
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  font-weight: 600;
  text-align: right;
  overflow-wrap: anywhere;
}

.status-block-title {
  margin-bottom: var(--oui-space-2);
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
  font-weight: 600;
  line-height: 1.4;
}

.signal-panels {
  display: flex;
  flex-wrap: wrap;
  gap: var(--oui-space-3) var(--oui-space-4);
  min-width: 0;
}

.signal-panel {
  flex: 1 1 280px;
  min-width: 0;
}

.signal-panel-empty {
  flex: 1 1 100%;
}

.signal-metrics {
  display: grid;
  grid-template-columns: repeat(auto-fit, minmax(156px, 1fr));
  gap: var(--oui-space-2);
}

.signal-metric {
  display: flex;
  flex-direction: column;
  gap: 2px;
  box-sizing: border-box;
  min-width: 0;
  padding: 6px 10px;
  border-radius: var(--oui-radius);
  background: var(--el-fill-color-light);
}

.signal-metric-head {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: 4px;
  min-width: 0;
}

.signal-metric-name {
  display: inline-flex;
  align-items: baseline;
  min-width: 0;
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
  font-weight: 600;
  line-height: 1.3;
  white-space: nowrap;
}

.signal-metric-desc {
  color: var(--oui-text-3);
  font-size: 10px;
  font-weight: 400;
  line-height: 1.3;
  white-space: nowrap;
}

.signal-metric-value {
  display: flex;
  align-items: center;
  gap: 4px;
  min-width: 0;
  white-space: nowrap;
}

.signal-metric-unit {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  line-height: 1.3;
}

.signal-metric-quality {
  font-size: 10px;
  font-weight: 600;
  line-height: 1.3;
  white-space: nowrap;
}

.signal-metric-quality.is-excellent {
  color: #3a8f1f;
}

.signal-metric-quality.is-good {
  color: #247a80;
}

.signal-metric-quality.is-fair {
  color: #b88214;
}

.signal-metric-quality.is-weak {
  color: #c45a0e;
}

.signal-metric-quality.is-bad {
  color: #c0392b;
}

.signal-empty {
  display: flex;
  align-items: center;
  gap: var(--oui-space-3);
  min-width: 0;
  padding: var(--oui-space-3);
  border-radius: var(--oui-radius);
  background: var(--el-fill-color-light);
}

.signal-empty-icon {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  flex: none;
  width: 32px;
  height: 32px;
  border-radius: 50%;
  background: var(--el-fill-color);
  color: var(--oui-text-3);
}

.signal-empty-text {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}

.signal-empty-title {
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
  font-weight: 600;
  line-height: 1.4;
}

.signal-empty-desc {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  line-height: 1.5;
}

.traffic-panel {
  min-width: 0;
  padding-left: var(--oui-space-4);
  border-left: var(--oui-border);
}

.traffic-metrics {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--oui-space-2);
  max-width: 320px;
}

.traffic-metric {
  display: flex;
  flex-direction: column;
  gap: 3px;
  min-width: 0;
  padding: var(--oui-space-2) 10px;
  border-radius: var(--oui-radius);
  background: var(--el-fill-color-light);
}

.traffic-metric-label {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  line-height: 1.3;
}

.traffic-metric-value {
  color: var(--oui-text-1);
  font-size: var(--oui-font-caption);
  font-weight: 600;
  font-variant-numeric: tabular-nums;
  line-height: 1.4;
  overflow-wrap: anywhere;
}

.status-address-row {
  display: grid;
  grid-template-columns: repeat(4, minmax(0, 1fr));
  gap: var(--oui-space-3) var(--oui-space-4);
  padding-top: var(--oui-space-3);
  border-top: var(--oui-border);
}

.status-address-item {
  display: flex;
  flex-direction: column;
  gap: 2px;
  min-width: 0;
}

.status-address-label {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  line-height: 1.4;
}

.status-address-value {
  color: var(--oui-text-1);
  font-size: 13px;
  font-weight: 500;
  line-height: 1.5;
  overflow-wrap: anywhere;
}

.status-content-grid {
  display: grid;
  grid-template-columns: minmax(0, 1.7fr) minmax(0, 1fr);
  gap: var(--oui-space-4);
  align-items: stretch;
  min-width: 0;
}

.status-main-col,
.status-side-col {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-4);
  min-width: 0;
}

.status-side-col {
  min-height: 0;
}

.status-info-pair {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--oui-space-4);
  align-items: stretch;
  min-width: 0;
}

.status-info-pair .fact-grid {
  grid-template-columns: repeat(2, minmax(0, 1fr));
}

.status-card-grid {
  display: grid;
  flex: 1 1 auto;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  grid-auto-rows: minmax(0, 1fr);
  gap: var(--oui-space-4);
  align-items: stretch;
  align-content: stretch;
  min-width: 0;
}

.lock-card .oui-section-body {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-2);
}

.lock-card .lock-apply-error {
  margin-bottom: 0;
}

.lock-info-row {
  display: flex;
  align-items: center;
  gap: var(--oui-space-3);
  min-width: 0;
}

.lock-info-label {
  flex: 0 0 56px;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

.lock-info-value {
  min-width: 0;
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  font-weight: 500;
  overflow-wrap: anywhere;
}

.lock-info-tags {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: 6px;
}

.lock-info-empty {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

.lock-item-list {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-2);
  max-height: 148px;
  overflow-y: auto;
}

.lock-item {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: var(--oui-space-2) var(--oui-space-3);
  padding: 6px 8px;
  border: var(--oui-border);
  border-radius: var(--oui-radius);
  background: var(--el-fill-color-lighter);
}

.lock-item-band {
  flex: 0 0 auto;
  font-weight: 600;
}

.lock-item-field {
  display: inline-flex;
  align-items: baseline;
  gap: 4px;
  min-width: 0;
}

.lock-item-label {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

.lock-item-value {
  color: var(--oui-text-1);
  font-size: var(--oui-font-caption);
  font-weight: 500;
  font-variant-numeric: tabular-nums;
}

.lock-empty-text {
  display: block;
  padding: var(--oui-space-2) 0;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

/* 通用键值网格: SIM/模组信息、当前驻留小区 */
.fact-grid {
  display: grid;
  grid-template-columns: repeat(auto-fill, minmax(140px, 1fr));
  gap: var(--oui-space-3) var(--oui-space-4);
  min-width: 0;
}

.fact-item {
  display: flex;
  flex-direction: column;
  gap: 3px;
  min-width: 0;
}

.fact-label {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  line-height: 1.4;
}

.fact-value {
  display: flex;
  align-items: center;
  flex-wrap: wrap;
  gap: 4px;
  min-width: 0;
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  font-weight: 600;
  line-height: 1.5;
  overflow-wrap: anywhere;
  font-variant-numeric: tabular-nums;
}

.fact-value.oui-mono {
  font-size: var(--oui-font-mono);
  font-weight: 500;
}

.fact-sub {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  font-weight: 400;
}

.resident-card :deep(.el-empty) {
  padding: var(--oui-space-4) 0;
}

.resident-card.is-clickable {
  cursor: pointer;
  transition: border-color 0.15s ease;
}

.resident-card.is-clickable:hover {
  border-color: var(--el-color-primary-light-5);
}

/* 实时状态页当前驻留小区: 指标单行排列, 文本不换行 */
.resident-card .oui-section-title {
  white-space: nowrap;
}

.resident-card .fact-grid.cell-facts {
  display: flex;
  flex-wrap: nowrap;
  align-items: flex-start;
  gap: var(--oui-space-2);
  overflow-x: auto;
}

.resident-card .cell-facts .fact-item {
  flex: 1 0 auto;
  min-width: 0;
}

.resident-card .cell-facts .fact-label,
.resident-card .cell-facts .fact-value,
.resident-card .cell-facts .fact-sub {
  flex-wrap: nowrap;
  white-space: nowrap;
  overflow-wrap: normal;
  word-break: keep-all;
}

/* PCI小区设置页当前驻留小区: 使用表格布局共享列宽, 表头与数据列居中对齐, 文本不换行 */
.pci-resident-card .sim-cell-table,
.resident-dialog-scroll .sim-cell-table {
  display: table;
  width: max-content;
  min-width: 100%;
  border-collapse: collapse;
}

.pci-resident-card .table-row,
.resident-dialog-scroll .table-row {
  display: table-row;
}

.pci-resident-card .table-cell,
.resident-dialog-scroll .table-cell {
  display: table-cell;
  min-width: 64px;
  padding: var(--oui-space-2) var(--oui-space-1);
  text-align: center;
  vertical-align: middle;
  white-space: nowrap;
  overflow-wrap: normal;
  word-break: keep-all;
}

.pci-resident-card .header-row .table-cell,
.resident-dialog-scroll .header-row .table-cell {
  border-bottom: var(--oui-border-strong);
}

.status-tab-actions {
  margin-top: 0;
}

/* 频段设置: 左配置 / 右锁频状态 两栏布局 */
.pci-tab-grid {
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(0, 1fr);
  gap: var(--oui-space-4);
  align-items: stretch;
}

.pci-side-col {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-4);
  min-width: 0;
}

/* PCI小区设置页: 配置与状态信息上下布局 */
.pci-settings-grid {
  grid-template-columns: minmax(0, 1fr);
  align-items: start;
}

/* 频段设置右列: 5G/LTE 两张锁频状态卡上下排列, 高度与左侧配置卡片协调 */
.band-status-row {
  display: grid;
  grid-template-columns: minmax(0, 1fr);
  grid-auto-rows: minmax(0, 1fr);
  gap: var(--oui-space-4);
  align-items: stretch;
  height: 100%;
  min-width: 0;
}

.band-lock-card {
  display: flex;
  flex-direction: column;
  min-width: 0;
}

.band-lock-card .oui-section-body {
  display: flex;
  flex: 1 1 auto;
  flex-direction: column;
  justify-content: center;
  gap: var(--oui-space-2);
}

/* --------------------------------------------------------------------------
   页签
   -------------------------------------------------------------------------- */

.sim-detail-tabs :deep(.el-tabs__header) {
  margin-bottom: var(--oui-space-4);
}

.sim-detail-tabs :deep(.el-tabs__item) {
  font-size: var(--oui-font-body);
}

.sim-detail-tabs :deep(.el-tabs__item.is-active) {
  font-weight: 600;
}

/* 锁频/锁小区配置应用失败原因 */
.lock-apply-error {
  margin-bottom: var(--oui-space-2);
  color: var(--el-color-danger);
  font-size: var(--oui-font-caption);
  font-weight: 500;
  line-height: 1.5;
  overflow-wrap: anywhere;
}

/* --------------------------------------------------------------------------
   小区信息表格 (div 表格, 统一表头/表体)
   -------------------------------------------------------------------------- */

.table-scroll {
  min-width: 0;
  overflow-x: auto;
}

.neighbor-box {
  min-width: 0;
  margin: 0;
  padding: var(--oui-space-1) var(--oui-space-2) var(--oui-space-2);
  border: 1px dashed var(--el-border-color);
  border-radius: var(--oui-radius);
}

.neighbor-box-title {
  padding: 0 var(--oui-space-2);
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
  font-weight: 500;
}

.sim-cell-table {
  min-width: 0;
}

.table-row {
  display: flex;
  align-items: center;
  gap: var(--oui-space-2);
}

.header-row {
  padding: var(--oui-space-2) var(--oui-space-1);
  border-bottom: var(--oui-border-strong);
}

.table-cell {
  flex: 1 1 0;
  min-width: 64px;
  padding: var(--oui-space-2) var(--oui-space-1);
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
  text-align: center;
}

.header-row .table-cell {
  color: var(--oui-text-3);
  font-weight: 500;
}

.cell-zh {
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
  font-weight: 500;
  line-height: 1.4;
}

.cell-en {
  margin-top: 2px;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  font-weight: 400;
  line-height: 1.3;
}

/* 数值单元格内的补充值, 如 PCI 的十进制: DF (223) */
.cell-sub {
  margin-left: 2px;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  font-weight: 400;
}

.table-row:not(.header-row) .table-cell {
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  font-weight: 500;
}

.table-row:not(.header-row):hover,
.table-row:not(.header-row):hover .table-cell {
  background-color: var(--el-fill-color-light);
}

.no-data {
  padding: var(--oui-space-5);
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  text-align: center;
}

/* --------------------------------------------------------------------------
   表单 / 操作栏
   -------------------------------------------------------------------------- */

.config-form {
  padding: 0;
}

:deep(.config-form .el-form-item) {
  margin-bottom: var(--oui-space-4);
}

:deep(.config-form .el-form-item:last-child) {
  margin-bottom: 0;
}

:deep(.config-form .el-form-item__label) {
  padding-bottom: 0;
  line-height: 32px;
}

:deep(.config-form .el-form-item__content) {
  min-height: 32px;
  align-items: center;
}

:deep(.basic-form .el-input),
:deep(.basic-form .el-select) {
  width: 100%;
  max-width: 360px;
}

.sim-full-width {
  width: 100%;
  max-width: 360px;
}

.oui-actionbar :deep(.el-button + .el-button) {
  margin-left: 0;
}

/* 基本设置页: 左侧配置表单, 右侧网络探测 */
.basic-settings-grid {
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(0, 1fr);
  gap: var(--oui-space-5);
  align-items: start;
}

.basic-detection-panel {
  min-width: 0;
}

.basic-detection-title {
  margin-bottom: var(--oui-space-2);
  color: var(--oui-text-2);
  font-size: var(--oui-font-body);
  font-weight: 500;
  line-height: 32px;
}

/* --------------------------------------------------------------------------
   网络探测地址
   -------------------------------------------------------------------------- */

.sim-detection-section {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-3);
  box-sizing: border-box;
  width: 100%;
  max-width: 360px;
  padding: var(--oui-space-3);
  border: var(--oui-border);
  border-radius: var(--oui-radius);
  background: var(--el-fill-color-lighter);
}

.basic-detection-panel .sim-detection-section {
  max-width: none;
}

.sim-detection-tip {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  line-height: 1.5;
}

.sim-detection-list {
  display: flex;
  flex-direction: column;
  gap: 2px;
  max-height: 240px;
  overflow-y: auto;
}

.sim-detection-item {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--oui-space-3);
  padding: 2px var(--oui-space-1);
  border-radius: var(--oui-radius-sm);
}

.sim-detection-item:hover {
  background: var(--el-fill-color-light);
}

.sim-detection-check {
  flex: 1;
  min-width: 0;
  margin-right: 0;
}

.sim-detection-host {
  color: var(--oui-text-1);
  font-size: var(--oui-font-caption);
}

.sim-detection-empty {
  padding: var(--oui-space-1);
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

.sim-detection-add {
  display: flex;
  align-items: center;
  gap: var(--oui-space-2);
}

:deep(.sim-detection-add .el-input) {
  width: auto;
  flex: 1 1 auto;
  max-width: none;
}

/* --------------------------------------------------------------------------
   优选小区
   -------------------------------------------------------------------------- */

.sim-prefer-row {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--oui-space-2);
  width: 100%;
}

.sim-prefer-input {
  width: 160px;
}

.sim-prefer-col {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-2);
  width: 100%;
}

.sim-prefer-icon-btn {
  flex: 0 0 auto;
}

.sim-prefer-hint {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

.pci-prefer-status-group {
  display: inline-flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--oui-space-2);
  min-width: 0;
}

.pci-prefer-probe-header {
  position: relative;
}

.pci-prefer-probe-header.is-loading {
  min-height: 64px;
  align-items: center;
}

.pci-prefer-subtitle {
  display: flex;
  flex-wrap: wrap;
  align-items: baseline;
  justify-content: space-between;
  gap: var(--oui-space-2);
  margin-top: var(--oui-space-3);
  color: var(--oui-text-2);
  font-size: var(--oui-font-body);
}

.pci-prefer-reason {
  color: var(--el-color-success);
  font-size: var(--oui-font-caption);
  font-weight: 500;
}

.pci-prefer-results {
  margin-top: var(--oui-space-2);
  border: var(--oui-border);
  border-radius: var(--oui-radius);
  overflow: hidden;
  font-size: var(--oui-font-caption);
}

.pci-prefer-results-head,
.pci-prefer-result-row {
  display: grid;
  grid-template-columns: minmax(40px, .75fr) minmax(32px, .55fr) minmax(36px, .65fr) minmax(52px, 1fr) minmax(42px, .75fr) minmax(64px, 1.15fr);
  align-items: center;
  gap: 2px;
  padding: 6px var(--oui-space-2);
  text-align: center;
}

.pci-prefer-final-head,
.pci-prefer-result-row.pci-prefer-final-row {
  grid-template-columns: minmax(24px, .4fr) minmax(28px, .45fr) minmax(32px, .55fr) minmax(46px, .8fr) minmax(38px, .65fr) minmax(32px, .55fr) minmax(56px, .95fr);
}

.pci-neighbor-head,
.pci-prefer-result-row.pci-neighbor-row {
  grid-template-columns: minmax(32px, .5fr) minmax(32px, .5fr) minmax(44px, .7fr) minmax(48px, .8fr) minmax(48px, .8fr) minmax(58px, 1fr) minmax(54px, .85fr) minmax(58px, .95fr);
}

.pci-neighbor-table .pci-prefer-results-head,
.pci-neighbor-table .pci-prefer-result-row {
  min-width: 458px;
}

.pci-prefer-results-scroll {
  max-height: 238px;
  overflow-y: auto;
}

.pci-prefer-final-scroll {
  max-height: none;
  overflow-y: visible;
}

.pci-prefer-round-table .pci-prefer-results-scroll {
  max-height: 150px;
}

.pci-prefer-results-head {
  position: sticky;
  top: 0;
  z-index: 1;
  background: var(--el-fill-color-light);
  border-bottom: var(--oui-border);
}

.pci-prefer-results-head .cell-en {
  margin-top: 0;
}

.pci-prefer-result-row {
  --round-accent: transparent;
  --round-bg: transparent;
  border-bottom: var(--oui-border);
  background: var(--round-bg);
  box-shadow: inset 3px 0 0 var(--round-accent);
  color: var(--oui-text-1);
}

.pci-prefer-result-row:last-child {
  border-bottom: none;
}

.pci-prefer-result-row:hover {
  filter: brightness(.97);
}

.pci-prefer-round-row .pr-col:first-child {
  color: var(--round-accent);
  font-weight: 600;
}

.pci-prefer-results .pr-col {
  min-width: 0;
  overflow-wrap: anywhere;
}

.pci-prefer-empty-text {
  grid-column: 2 / -1;
  color: var(--oui-text-3);
  text-align: left;
}

.pci-neighbor-table {
  margin-top: 0;
}

.pci-neighbor-scroll {
  max-height: 112px;
  overflow-x: auto;
  overflow-y: auto;
}

.resident-cell-scroll {
  cursor: zoom-in;
}

.is-clickable {
  cursor: zoom-in;
}

.pci-prefer-results.is-clickable {
  cursor: zoom-in;
  transition: border-color .15s ease;
}

.pci-prefer-results.is-clickable:hover {
  border-color: var(--el-color-primary-light-5);
}

/* 点击表格后的展开弹窗 */
.pci-prefer-dialog-body {
  max-height: 70vh;
  overflow-y: auto;
}

.pci-prefer-dialog-body .pci-prefer-results {
  margin-top: 0;
}

.pci-prefer-dialog-body .pci-prefer-results-scroll {
  max-height: none;
  overflow-y: visible;
}

/* --------------------------------------------------------------------------
   锁频段
   -------------------------------------------------------------------------- */

.band-lock-form {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-3);
  width: 100%;
  min-width: 0;
}

.band-lock-form.is-disabled {
  opacity: .55;
}

.band-lock-form.is-disabled .band-lock-title {
  color: var(--oui-text-3);
}

.band-lock-row {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-3);
  box-sizing: border-box;
  padding: var(--oui-space-3);
  border: var(--oui-border);
  border-radius: var(--oui-radius);
  background: var(--el-fill-color-lighter);
}

.band-lock-title {
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  font-weight: 600;
}

.band-lock-body {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--oui-space-2);
  min-width: 0;
}

.band-seg-group {
  flex-wrap: wrap;
  max-width: 100%;
}

/* --------------------------------------------------------------------------
   锁 PCI 小区
   -------------------------------------------------------------------------- */

/* 已设置锁频段时, 禁用整个PCI小区设置表单 */
.pci-lock-fieldset {
  min-width: 0;
  margin: 0;
  padding: 0;
  border: 0;
}

.pci-lock-fieldset.is-disabled {
  opacity: .55;
  pointer-events: none;
}

.pci-lock-fieldset.is-disabled :deep(.el-form-item__label) {
  color: var(--oui-text-3);
}

.sim-lock-form-item,
.sim-lock-form-item :deep(.el-form-item__content) {
  width: 100%;
}

.sim-lock-section {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-3);
  box-sizing: border-box;
  width: 100%;
  padding: var(--oui-space-3);
  border: var(--oui-border);
  border-radius: var(--oui-radius);
  background: var(--el-fill-color-lighter);
}

.sim-lock-head {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  gap: var(--oui-space-2);
}

.sim-lock-head-text {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

.sim-pci-table {
  display: flex;
  flex-direction: column;
  width: 100%;
  min-width: 0;
}

/* 列宽: NR 为5列(含子载波间隔), LTE 为4列, 末列为圆形加减按钮 */
.sim-pci-table:not(.is-lte) {
  --pci-cols: minmax(0, 1fr) minmax(0, 1fr) minmax(0, 0.9fr) minmax(0, 1.1fr) auto;
}

.sim-pci-table.is-lte {
  --pci-cols: minmax(0, 1fr) minmax(0, 1fr) minmax(0, 0.9fr) auto;
}

.sim-pci-entry-row {
  display: grid;
  grid-template-columns: var(--pci-cols);
  align-items: center;
  column-gap: var(--oui-space-3);
  width: 100%;
  min-width: 0;
  padding: var(--oui-space-2) 0;
  border-bottom: var(--oui-border);
}

.sim-pci-entry-row:last-child {
  padding-bottom: 0;
  border-bottom: 0;
}

.sim-pci-input {
  width: 100%;
  min-width: 0;
  max-width: 100%;
}

.sim-pci-actions {
  display: flex;
  align-items: center;
  justify-content: flex-end;
  gap: var(--oui-space-2);
}

/* 加号只在最后一行可见; 其余行占位隐藏, 保证每行输入框宽度一致 */
.sim-pci-add-btn.is-placeholder {
  visibility: hidden;
}

.sim-pci-foot {
  display: flex;
  flex-wrap: wrap;
  align-items: center;
  justify-content: flex-end;
  gap: var(--oui-space-3);
}

.sim-pci-foot-item {
  display: flex;
  align-items: center;
  gap: var(--oui-space-2);
}

.sim-pci-foot-label {
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
}

/* --------------------------------------------------------------------------
   Element Plus 微调
   -------------------------------------------------------------------------- */

:deep(.wan-enable-switch.el-switch:not(.is-checked) .el-switch__inner .is-text),
:deep(.wan-enable-switch:not(.is-checked) .el-switch__inner .is-text) {
  color: var(--el-color-danger);
}

:deep(.btn-disabled-warning.is-disabled) {
  background-color: var(--el-color-warning-light-7);
  border-color: var(--el-color-warning-light-5);
  color: var(--el-color-warning);
  opacity: 1;
}

/* --------------------------------------------------------------------------
   短信卡片: 位于 AT 日志上方, 高度与左侧 SIM卡状态/模组信息保持一致
   -------------------------------------------------------------------------- */

.sms-card {
  display: flex;
  flex: 0 0 auto;
  flex-direction: column;
  height: 124px;
  max-height: 124px;
  min-height: 0;
  padding: 0;
  overflow: hidden;
}

.sms-card .sms-body {
  padding: 8px var(--oui-space-4) 10px;
}

.sms-card .sms-list {
  overflow-y: auto;
  padding-right: 4px;
}

.sms-card .sms-item {
  flex: 0 0 auto;
  padding: 6px 10px;
}

.sms-card > .oui-section-header {
  flex: 0 0 auto;
}

.sms-card-head-right {
  display: flex;
  align-items: center;
  gap: 8px;
}

.sms-new-tag {
  border-radius: 10px;
}

.sms-card-count {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  white-space: nowrap;
}

.sms-tab-content {
  --sms-card-height: 414px;
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--oui-space-4);
  align-items: stretch;
  max-width: 1200px;
}

.sms-send-card,
.sms-receive-card {
  display: flex;
  flex-direction: column;
  min-width: 0;
  height: var(--sms-card-height);
  max-height: var(--sms-card-height);
}

.sms-send-card > .oui-section-body,
.sms-receive-card > .sms-body {
  flex: 1 1 auto;
  min-height: 0;
}

.sms-send-card > .oui-section-body {
  overflow-y: auto;
}

.sms-receive-card .sms-body {
  max-height: none;
}

.sms-receive-footer {
  display: flex;
  flex: 0 0 auto;
  align-items: center;
  justify-content: flex-end;
  gap: var(--oui-space-2);
  padding: 0 var(--oui-space-4) var(--oui-space-4);
}

.sms-receive-footer .sms-select-all {
  margin-right: auto;
}

.sms-receive-footer :deep(.el-button + .el-button) {
  margin-left: 0;
}

.sms-selected-tip {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  white-space: nowrap;
}

.sms-operator-tag {
  border-radius: 10px;
}

.sms-quick-empty {
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

.sms-send-row {
  display: grid;
  grid-template-columns: minmax(180px, 240px) minmax(0, 1fr);
  gap: var(--oui-space-4);
  align-items: start;
}

.sms-send-row :deep(.el-form-item) {
  margin-bottom: var(--oui-space-3);
}

.sms-quick-actions {
  display: flex;
  flex-wrap: wrap;
  gap: var(--oui-space-2);
  min-height: 32px;
  align-items: center;
}

.sms-quick-actions :deep(.el-button + .el-button) {
  margin-left: 0;
}

.sms-send-tip {
  margin-bottom: var(--oui-space-3);
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  line-height: 1.6;
}

.sms-send-actions {
  margin-top: 0;
}

.sms-body {
  display: flex;
  flex: 1 1 auto;
  flex-direction: column;
  min-height: 0;
  padding: var(--oui-space-3) var(--oui-space-4);
  overflow: hidden;
}

.sms-list {
  display: flex;
  flex: 1 1 auto;
  flex-direction: column;
  gap: var(--oui-space-2);
  min-height: 0;
  padding-right: 4px;
  overflow-y: auto;
}

.sms-item {
  padding: var(--oui-space-2) var(--oui-space-3);
  border: 1px solid var(--el-border-color-lighter);
  border-radius: var(--oui-radius-sm);
  background: var(--el-fill-color-lighter);
}

.sms-item.is-unread {
  border-color: var(--el-color-primary-light-5);
  background: var(--el-color-primary-light-9);
}

.sms-item.is-selected {
  border-color: var(--el-color-danger-light-5);
  background: var(--el-color-danger-light-9);
}

.sms-item-check {
  display: inline-flex;
  flex: 0 0 auto;
  align-items: center;
  align-self: center;
  margin-right: 4px;
}

.sms-item-check :deep(.el-checkbox) {
  height: auto;
}

.sms-item-head {
  display: flex;
  align-items: baseline;
  justify-content: space-between;
  gap: var(--oui-space-2);
  min-width: 0;
}

.sms-item-sender {
  flex: 1 1 auto;
  min-width: 0;
  overflow: hidden;
  color: var(--oui-text-1);
  font-size: var(--oui-font-caption);
  font-weight: 600;
  text-overflow: ellipsis;
  white-space: nowrap;
}

.sms-item-time {
  flex: 0 0 auto;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  white-space: nowrap;
}

.sms-item-content {
  margin-top: 4px;
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
  line-height: 1.5;
  white-space: pre-wrap;
  word-break: break-word;
}

.sms-card .sms-item-content {
  display: -webkit-box;
  min-height: 3em;
  overflow: hidden;
  white-space: normal;
  -webkit-box-orient: vertical;
  -webkit-line-clamp: 2;
}

.sms-empty-tip {
  padding: var(--oui-space-4) 0;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  text-align: center;
}

.sms-empty {
  padding: var(--oui-space-2) 0;
}

/* --------------------------------------------------------------------------
   AT 日志终端: 固定深色配色, 不随主题变化
   -------------------------------------------------------------------------- */

.at-log-card {
  --term-bg: #1e1e1e;
  --term-fg: #cbd5e1;
  --term-dim: #94a3b8;
  --term-res-bg: rgba(255, 255, 255, 0.04);
  --term-divider: rgba(255, 255, 255, 0.06);
  --term-line: rgba(255, 255, 255, 0.12);
  display: flex;
  flex: 1 1 auto;
  flex-direction: column;
  min-height: 360px;
  padding: 0;
  cursor: zoom-in;
}

.at-log-card > .oui-section-header {
  flex: 0 0 auto;
}

.at-log-hint {
  flex: 0 0 auto;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  white-space: nowrap;
}

.at-log-body {
  display: flex;
  flex: 1 1 auto;
  flex-direction: column;
  gap: var(--oui-space-3);
  min-height: 0;
  padding: var(--oui-space-3) var(--oui-space-4) var(--oui-space-4);
}

.at-log-terminal {
  flex: 1 1 auto;
  height: 300px;
  min-height: 0;
  padding: var(--oui-space-3);
  border-radius: var(--oui-radius-sm);
  background: var(--term-bg);
  overflow-y: auto;
  font-family: 'SFMono-Regular', 'Consolas', 'Monaco', 'Courier New', monospace;
  font-size: var(--oui-font-mono);
  line-height: 1.6;
  color: var(--term-fg);
}

.at-log-empty {
  padding: var(--oui-space-5) 0;
  color: var(--term-dim);
  text-align: center;
}

.at-log-entry {
  padding: var(--oui-space-2) 0;
  border-bottom: 1px solid var(--term-divider);
}

.at-log-entry:last-child {
  border-bottom: 0;
}

.at-log-entry-head {
  display: flex;
  align-items: center;
  gap: var(--oui-space-2);
  margin-bottom: var(--oui-space-1);
  color: var(--term-dim);
  font-size: var(--oui-font-mono);
}

.at-log-line {
  color: var(--term-dim);
  word-break: break-all;
  white-space: pre-wrap;
}

.at-log-res {
  margin: 0;
  padding: var(--oui-space-2);
  border-radius: var(--oui-radius-sm);
  font: inherit;
  color: var(--term-fg);
  background: var(--term-res-bg);
}

.at-log-res.is-ok {
  color: var(--el-color-success-light-3);
}

.at-log-res.is-err {
  color: var(--el-color-danger-light-3);
}

.at-log-gap {
  padding: var(--oui-space-2);
  border: 1px solid var(--term-line);
  border-radius: var(--oui-radius-sm);
  color: var(--el-color-warning-light-3);
  background: var(--term-res-bg);
}

.at-log-actions {
  display: flex;
  align-items: center;
  justify-content: flex-end;
  gap: var(--oui-space-2);
}

.at-log-actions :deep(.el-button + .el-button) {
  margin-left: 0;
}

/* 双击放大图表/AT日志: 遮罩 + 卡片铺满视口 */
.at-log-backdrop,
.signal-history-backdrop {
  position: fixed;
  top: 0;
  right: 0;
  bottom: 0;
  left: 0;
  z-index: 2000;
  background: var(--el-overlay-color-lighter);
}

.signal-history-card.is-expanded {
  position: fixed;
  top: 4vh;
  right: 4vw;
  bottom: 4vh;
  left: 4vw;
  z-index: 2001;
  height: auto !important;
  min-height: 0;
  margin: 0;
  cursor: default;
  box-shadow: var(--oui-shadow-pop);
}

.signal-history-card.is-expanded .signal-history-body {
  gap: var(--oui-space-4);
  padding: var(--oui-space-4);
}

.at-log-card.is-expanded {
  position: fixed;
  top: 4vh;
  right: 4vw;
  bottom: 4vh;
  left: 4vw;
  z-index: 2001;
  height: auto;
  min-height: 0;
  margin: 0;
  cursor: default;
  box-shadow: var(--oui-shadow-pop);
}

.at-log-card.is-expanded .at-log-terminal {
  flex: 1 1 auto;
  height: auto;
  min-height: 0;
}

/* --------------------------------------------------------------------------
   响应式
   -------------------------------------------------------------------------- */

@media (max-width: 1280px) {
  .pci-tab-grid,
  .status-content-grid {
    grid-template-columns: minmax(0, 1fr);
  }

  .band-status-row {
    grid-template-columns: repeat(2, minmax(0, 1fr));
    grid-auto-rows: auto;
    height: auto;
  }

  .at-log-card {
    flex: none;
  }

  .sim-pci-table:not(.is-lte),
  .sim-pci-table.is-lte {
    --pci-cols: repeat(2, minmax(0, 1fr));
  }

  .sim-pci-actions {
    grid-column: 1 / -1;
    justify-content: flex-start;
  }
}

@media (max-width: 1024px) {
  .status-overview-main {
    grid-template-columns: minmax(0, 1fr);
  }

  .sms-tab-content {
    grid-template-columns: minmax(0, 1fr);
    max-width: none;
  }

  .status-identity {
    padding-right: 0;
    padding-bottom: var(--oui-space-3);
    border-right: 0;
    border-bottom: var(--oui-border);
  }

  .traffic-panel {
    padding-top: var(--oui-space-3);
    padding-left: 0;
    border-top: var(--oui-border);
    border-left: 0;
  }

  .status-address-row {
    grid-template-columns: repeat(2, minmax(0, 1fr));
  }
}

@media (max-width: 768px) {
  .status-card-grid,
  .status-info-pair,
  .band-status-row,
  .basic-settings-grid {
    grid-template-columns: minmax(0, 1fr);
  }

  .sim-prefer-input {
    width: 100%;
  }

  .sim-pci-table:not(.is-lte),
  .sim-pci-table.is-lte {
    --pci-cols: 1fr;
  }

  .sim-pci-foot {
    flex-direction: column;
    align-items: stretch;
  }

  .sim-pci-foot-item {
    justify-content: space-between;
  }
}
</style>

<style>
/* 优选PCI小区提示弹层: 弹层挂载在 body 上, scoped 样式命中不到, 故单独用全局样式块 */
.sim-prefer-tip-popper.el-popper.is-light {
  background: var(--el-bg-color-overlay);
  border: 1px solid var(--el-color-danger);
  color: var(--el-color-danger);
}

.sim-prefer-tip-popper.el-popper.is-light .el-popper__arrow::before {
  background: var(--el-bg-color-overlay);
  border-color: var(--el-color-danger);
}
</style>

<i18n src="./locale.json"/>
