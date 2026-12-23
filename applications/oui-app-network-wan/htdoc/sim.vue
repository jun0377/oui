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
          <section class="oui-section">
            <div class="oui-section-header">
              <span class="oui-section-title">{{ $t('连接状态') }}</span>
            </div>
            <div class="oui-section-body">
              <div class="status-info">
                <div class="status-item">
                  <span class="status-label">状态 :</span>
                  <span class="status-value"><span :class="getStatusClass()">{{ getStatusText() }}</span></span>
                </div>

                <div class="status-item">
                  <span class="status-label">{{ $t('状态更新时间') }}:</span>
                  <span class="status-value">{{ statusTimeText }}</span>
                </div>

                <div class="status-item">
                  <span class="status-label">{{ $t('网络接入技术') }}:</span>
                  <span class="status-value">{{ status.rat === 'NOSERVICE' ? '无服务' : status.rat }}</span>
                </div>

                <div class="status-item">
                  <span class="status-label">{{ $t('Real Band') }}:</span>
                  <span class="status-value">{{ getRealBandTypeText() }}</span>
                </div>

                <div class="signal-row signal-row-right" v-if="String(status.rat).toUpperCase() !== 'LTE'">
                  <div class="signal-title">5G信号强度:</div>
                  <template v-if="isNoService">
                    <span class="status-value">无服务</span>
                  </template>
                  <template v-else>
                    <div class="signal-item">
                      <span class="status-label">rsrp:</span>
                      <span class="signal-badge" :class="getSignalColor(status.nr.rsrp, 'rsrp')">{{ status.nr.rsrp || '-' }}</span>
                    </div>
                    <div class="signal-item">
                      <span class="status-label">rsrq:</span>
                      <span class="signal-badge" :class="getSignalColor(status.nr.rsrq, 'rsrq')">{{ status.nr.rsrq || '-' }}</span>
                    </div>
                    <div class="signal-item">
                      <span class="status-label">sinr:</span>
                      <span class="signal-badge" :class="getSignalColor(status.nr.sinr, 'sinr')">{{ status.nr.sinr || '-' }}</span>
                    </div>
                  </template>
                </div>

                <div class="signal-row signal-row-right" v-if="['NSA', 'LTE'].includes(String(status.rat).toUpperCase())">
                  <div class="signal-title">LTE信号:</div>
                  <template v-if="isNoService">
                    <span class="status-value">无服务</span>
                  </template>
                  <template v-else>
                    <div class="signal-item">
                      <span class="status-label">rsrp:</span>
                      <span class="signal-badge" :class="getSignalColor(status.lte.rsrp, 'rsrp')">{{ status.lte.rsrp || '-' }}</span>
                    </div>
                    <div class="signal-item">
                      <span class="status-label">rsrq:</span>
                      <span class="signal-badge" :class="getSignalColor(status.lte.rsrq, 'rsrq')">{{ status.lte.rsrq || '-' }}</span>
                    </div>
                    <div class="signal-item">
                      <span class="status-label">rssi:</span>
                      <span class="signal-badge" :class="getSignalColor(status.lte.rssi, 'rssi')">{{ status.lte.rssi || '-' }}</span>
                    </div>
                    <div class="signal-item">
                      <span class="status-label">sinr:</span>
                      <span class="signal-badge" :class="getSignalColor(status.lte.sinr, 'sinr')">{{ status.lte.sinr || '-' }}</span>
                    </div>
                  </template>
                </div>

                <div class="signal-row signal-row-right">
                  <div class="signal-title">数据统计:</div>
                  <div class="signal-item">
                    <span class="status-label">发送:</span>
                    <span class="status-value">{{ formatBytes(status.interface.txBytes) }}</span>
                  </div>
                  <div class="signal-item">
                    <span class="status-label">接收:</span>
                    <span class="status-value">{{ formatBytes(status.interface.rxBytes) }}</span>
                  </div>
                </div>

                <div class="status-item">
                  <span class="status-label">{{ $t('IP Address') }}:</span>
                  <span class="status-value">{{ status.interface.ip }}</span>
                </div>

                <div class="status-item">
                  <span class="status-label">{{ $t('Netmask') }}:</span>
                  <span class="status-value">{{ status.interface.mask }}</span>
                </div>

                <div class="status-item">
                  <span class="status-label">{{ $t('Gateway') }}:</span>
                  <span class="status-value">{{ status.interface.gateway }}</span>
                </div>

                <div class="status-item">
                  <span class="status-label">{{ $t('MAC') }}:</span>
                  <span class="status-value">{{ status.interface.mac }}</span>
                </div>
              </div>
            </div>
          </section>

          <div class="status-side-col">
            <section class="oui-section">
              <div class="oui-section-header">
                <span class="oui-section-title">{{ $t('SIM卡状态') }}</span>
              </div>
              <div class="oui-section-body">
                <div class="status-info">
                  <div class="status-item">
                    <span class="status-label">状态:</span>
                    <span class="status-value">{{ formatSimStatus(sim.status) }}</span>
                  </div>
                  <div class="status-item">
                    <span class="status-label">{{ $t('Operator') }}:</span>
                    <span class="status-value">{{ sim.mcc }}{{ sim.mnc }} {{ formatSimOperator(sim.operator) }}</span>
                  </div>
                  <div class="status-item">
                    <span class="status-label">{{ $t('IMSI') }}:</span>
                    <span class="status-value">{{ productInfo.imsi }}</span>
                  </div>
                  <div class="status-item">
                    <span class="status-label">{{ $t('ICCID') }}:</span>
                    <span class="status-value">{{ productInfo.iccid }}</span>
                  </div>
                </div>
              </div>
            </section>

            <section class="oui-section">
              <div class="oui-section-header">
                <span class="oui-section-title">{{ $t('模组信息') }}</span>
              </div>
              <div class="oui-section-body">
                <div class="status-info">
                  <div class="status-item">
                    <span class="status-label">模组型号:</span>
                    <span class="status-value">{{ productInfo.product }}</span>
                  </div>
                  <div class="status-item">
                    <span class="status-label">{{ $t('模组版本') }}:</span>
                    <span class="status-value">{{ productInfo.revision }}</span>
                  </div>
                  <div class="status-item">
                    <span class="status-label">{{ $t('IMEI') }}:</span>
                    <span class="status-value">{{ productInfo.imei }}</span>
                  </div>
                </div>
              </div>
            </section>

            <section class="oui-section resident-card">
              <div class="oui-section-header">
                <span class="oui-section-title">{{ $t('当前驻留小区') }}{{ isNoService ? '-无服务' : monsc.cell.type === 'nr' ? '-NR(5G)' : monsc.cell.type === 'lte' ? '-LTE' : '' }}</span>
              </div>
              <div class="oui-section-body">
                <div class="status-table">
                  <div class="no-data" v-if="isNoService">
                    无服务
                  </div>
                  <div class="no-data" v-else-if="!monsc.cell.arfcn">
                    {{ $t('暂无数据') }}
                  </div>
                  <div class="table-scroll" v-if="monsc.cell.arfcn">
                    <div class="sim-cell-table">
                      <div class="table-row header-row">
                        <div class="table-cell"><div class="cell-zh">频点</div><div class="cell-en">ARFCN</div></div>
                        <div class="table-cell"><div class="cell-zh">频段</div><div class="cell-en">Band</div></div>
                        <div class="table-cell" v-if="monsc.cell.type === 'nr'"><div class="cell-zh">子载波间隔</div><div class="cell-en">SCS</div></div>
                        <div class="table-cell"><div class="cell-zh">小区标识</div><div class="cell-en">Cell_ID</div></div>
                        <div class="table-cell"><div class="cell-zh">物理小区ID</div><div class="cell-en">PCI</div></div>
                        <div class="table-cell"><div class="cell-zh">跟踪区码</div><div class="cell-en">TAC</div></div>
                        <div class="table-cell"><div class="cell-zh">信号强度</div><div class="cell-en">RSRP/dBm</div></div>
                        <div class="table-cell"><div class="cell-zh">信号质量</div><div class="cell-en">RSRQ/dB</div></div>
                        <div class="table-cell" v-if="monsc.cell.type === 'nr'"><div class="cell-zh">信噪比</div><div class="cell-en">SINR/dBm</div></div>
                        <div class="table-cell" v-if="monsc.cell.type === 'lte'"><div class="cell-zh">接收信号强度</div><div class="cell-en">RSSI/dBm</div></div>
                      </div>
                      <div class="table-row">
                        <div class="table-cell">{{ monsc.cell.arfcn }}</div>
                        <div class="table-cell">{{ getCellBand(monsc.cell.type, monsc.cell.arfcn) }}</div>
                        <div class="table-cell" v-if="monsc.cell.type === 'nr'">{{ monsc.cell.scs }}</div>
                        <div class="table-cell">{{ monsc.cell.cell_id }}</div>
                        <div class="table-cell">{{ monsc.cell.pci }}<span class="cell-sub">({{ parseInt(monsc.cell.pci, 16) || '-' }})</span></div>
                        <div class="table-cell">{{ monsc.cell.tac }}</div>
                        <div class="table-cell"><span class="signal-badge" :class="getSignalColor(monsc.cell.rsrp, 'rsrp')">{{ monsc.cell.rsrp || '-' }}</span></div>
                        <div class="table-cell"><span class="signal-badge" :class="getSignalColor(monsc.cell.rsrq, 'rsrq')">{{ monsc.cell.rsrq || '-' }}</span></div>
                        <div class="table-cell" v-if="monsc.cell.type === 'nr'"><span class="signal-badge" :class="getSignalColor(monsc.cell.sinr, 'sinr')">{{ monsc.cell.sinr || '-' }}</span></div>
                        <div class="table-cell" v-if="monsc.cell.type === 'lte'"><span class="signal-badge" :class="getSignalColor(monsc.cell.rssi, 'rssi')">{{ monsc.cell.rssi || '-' }}</span></div>
                      </div>
                    </div>
                  </div>
                </div>
              </div>
            </section>
          </div>

          <div class="status-card-grid">
            <section v-for="lock in lockStatusSections" :key="lock.key" class="oui-section">
              <div class="oui-section-header">
                <span class="oui-section-title">{{ $t(lock.title) }}</span>
              </div>
              <div class="oui-section-body">
                <div class="status-info">
                  <div v-for="item in lock.items" :key="item.label" class="status-item">
                    <span class="status-label">{{ item.label }}:</span>
                    <span class="status-value">{{ item.value }}</span>
                  </div>
                </div>
              </div>
            </section>
          </div>

          <!-- 双击放大时的遮罩, 点击退出放大 -->
          <div v-if="atLogExpanded" class="at-log-backdrop" @click="closeAtLogExpand"></div>

          <!-- AT日志终端: 置于实时状态页右下角, 双击可放大查看 -->
          <section
            class="oui-section at-log-card"
            :class="{ 'is-expanded': atLogExpanded }"
            @dblclick="toggleAtLogExpand"
          >
            <div class="at-log-terminal" ref="atLogTerminal" @scroll="handleAtLogScroll">
              <div v-if="atLogs.length === 0" class="at-log-empty">暂无AT指令日志</div>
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
            <div v-if="!atLogExpanded" class="at-log-hint">双击放大</div>
            <div class="at-log-actions" @dblclick.stop>
              <el-button v-if="atLogExpanded" size="small" @click.stop="closeAtLogExpand">关闭</el-button>
              <el-button size="small" :type="atLogErrorOnly ? 'danger' : 'default'" @click.stop="atLogErrorOnly = !atLogErrorOnly">
                {{ atLogErrorOnly ? '显示全部' : '只看错误' }}
              </el-button>
            </div>
          </section>

          <div class="oui-actionbar status-tab-actions">
            <el-button text @click="goBack">{{ $t('Back') }}</el-button>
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
              <el-form-item label="网络探测" class="sim-detection-form-item">
                <div class="sim-detection-section">
                  <div class="sim-detection-tip">勾选启用,任一地址可通即视为可上网</div>
                  <div class="sim-detection-list">
                    <div v-if="settings.detection_hosts.length === 0" class="sim-detection-empty">暂无探测地址，请在下方添加</div>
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
              </el-form-item>
            </el-form>

            <div class="oui-actionbar">
              <el-button text @click="goBack">{{ $t('Back') }}</el-button>
              <el-button @click="resetConfig" class="btn-disabled-warning">{{ $t('Reset to Default') }}</el-button>
              <el-button type="primary" @click="saveConfig">{{ $t('Save Configuration') }}</el-button>
            </div>
          </div>
        </section>
      </el-tab-pane>

      <!-- Tab 3: 锁频段 -->
      <el-tab-pane label="频段设置" name="bandlock" lazy>
        <div class="pci-tab-grid">
          <!-- 左栏: 频段锁定设置 -->
          <section class="oui-section">
            <div class="oui-section-header">
              <span class="oui-section-title">频段锁定设置</span>
            </div>
            <div class="oui-section-body">
              <div class="band-lock-form">
                <!-- 锁 NR 频段: 频段列表首项为「解锁」 -->
                <div class="band-lock-row">
                  <span class="band-lock-title">锁 NR 频段</span>
                  <div class="band-lock-body">
                    <el-radio-group
                      v-model="settings.nrBand"
                      class="band-seg-group"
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
                <el-button text @click="goBack">{{ $t('Back') }}</el-button>
                <el-button @click="resetConfig" class="btn-disabled-warning">{{ $t('Reset to Default') }}</el-button>
                <el-button type="primary" @click="saveConfig">{{ $t('Save Configuration') }}</el-button>
              </div>
            </div>
          </section>

          <!-- 右栏: 锁频段/锁小区状态(5G与LTE并排一行) -->
          <div class="band-status-row">
            <section v-for="lock in lockStatusSections" :key="lock.key" class="oui-section">
              <div class="oui-section-header">
                <span class="oui-section-title">{{ $t(lock.title) }}</span>
              </div>
              <div class="oui-section-body">
                <div class="status-info">
                  <div v-for="item in lock.items" :key="item.label" class="status-item">
                    <span class="status-label">{{ item.label }}:</span>
                    <span class="status-value">{{ item.value }}</span>
                  </div>
                </div>
              </div>
            </section>
          </div>
        </div>
      </el-tab-pane>

      <!-- Tab 4: PCI小区设置(优选PCI小区 / 手动锁PCI小区) -->
      <el-tab-pane label="PCI小区设置" name="pcilock" lazy>
        <div class="pci-tab-grid">
          <section class="oui-section">
            <div class="oui-section-header">
              <span class="oui-section-title">PCI小区设置</span>
            </div>
            <div class="oui-section-body">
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
                  <el-form-item label="超时时间" class="sim-lock-form-item">
                    <div class="sim-prefer-row">
                      <el-tooltip
                        content="探测时长(秒), 超时后按最优小区锁定"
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
                        <el-button size="small" type="primary" @click="handlePreferReselectNow">立即重选</el-button>
                      </el-tooltip>
                    </div>
                  </el-form-item>
                </template>
              </el-form>

              <div class="oui-actionbar">
                <el-button text @click="goBack">{{ $t('Back') }}</el-button>
                <el-button @click="resetConfig" class="btn-disabled-warning">{{ $t('Reset to Default') }}</el-button>
                <el-button type="primary" @click="saveConfig">{{ $t('Save Configuration') }}</el-button>
              </div>
            </div>
          </section>

          <div class="pci-side-col">
            <section v-if="settings.pci_mode === 'prefer'" class="oui-section">
              <div class="oui-section-header">
                <span class="oui-section-title">优选小区状态</span>
              </div>
              <div class="oui-section-body">
                <div class="status-info">
                  <div class="status-item">
                    <span class="pci-prefer-status-group">
                      <span class="status-label">优选状态</span>
                      <span class="status-badge" :class="preferRunning ? 'status-badge-running' : (pciAutoSelect.enabled ? 'status-badge-done' : 'status-badge-disabled')">
                        {{ preferStatusText }}
                        <span v-if="preferRunning">剩余 {{ preferRemainSeconds }} 秒</span>
                      </span>
                    </span>
                  </div>
                  <div class="pci-prefer-subtitle">
                    <span>探测结果</span>
                    <span v-if="!preferRunning && preferDecisionText" class="pci-prefer-reason">{{ preferDecisionText }}</span>
                  </div>
                </div>
              </div>
            </section>

            <section class="oui-section">
              <div class="oui-section-header">
                <span class="oui-section-title">当前驻留小区信息{{ isNoService ? '-无服务' : monsc.cell.type === 'nr' ? '-NR(5G)' : monsc.cell.type === 'lte' ? '-LTE' : '' }}</span>
              </div>
              <div class="oui-section-body">
                <div
                  class="status-table"
                  v-loading="preferRunning"
                  :element-loading-text="'探测中(第' + preferRound + '轮)...'"
                >
                  <div class="no-data" v-if="isNoService">
                    无服务
                  </div>
                  <div class="no-data" v-else-if="!monsc.cell.arfcn">
                    {{ $t('暂无数据') }}
                  </div>
                  <div class="table-scroll" v-if="monsc.cell.arfcn">
                    <div class="sim-cell-table">
                      <div class="table-row header-row">
                        <div class="table-cell"><div class="cell-zh">频点</div><div class="cell-en">ARFCN</div></div>
                        <div class="table-cell"><div class="cell-zh">频段</div><div class="cell-en">Band</div></div>
                        <div class="table-cell" v-if="monsc.cell.type === 'nr'"><div class="cell-zh">子载波间隔</div><div class="cell-en">SCS</div></div>
                        <div class="table-cell"><div class="cell-zh">小区标识</div><div class="cell-en">Cell_ID</div></div>
                        <div class="table-cell"><div class="cell-zh">物理小区ID</div><div class="cell-en">PCI</div></div>
                        <div class="table-cell"><div class="cell-zh">跟踪区码</div><div class="cell-en">TAC</div></div>
                        <div class="table-cell"><div class="cell-zh">信号强度</div><div class="cell-en">RSRP/dBm</div></div>
                        <div class="table-cell"><div class="cell-zh">信号质量</div><div class="cell-en">RSRQ/dB</div></div>
                        <div class="table-cell" v-if="monsc.cell.type === 'nr'"><div class="cell-zh">信噪比</div><div class="cell-en">SINR/dBm</div></div>
                        <div class="table-cell" v-if="monsc.cell.type === 'lte'"><div class="cell-zh">接收信号强度</div><div class="cell-en">RSSI/dBm</div></div>
                      </div>
                      <div class="table-row">
                        <div class="table-cell">{{ monsc.cell.arfcn }}</div>
                        <div class="table-cell">{{ getCellBand(monsc.cell.type, monsc.cell.arfcn) }}</div>
                        <div class="table-cell" v-if="monsc.cell.type === 'nr'">{{ monsc.cell.scs }}</div>
                        <div class="table-cell">{{ monsc.cell.cell_id }}</div>
                        <div class="table-cell">{{ monsc.cell.pci }}<span class="cell-sub">({{ parseInt(monsc.cell.pci, 16) || '-' }})</span></div>
                        <div class="table-cell">{{ monsc.cell.tac }}</div>
                        <div class="table-cell"><span class="signal-badge" :class="getSignalColor(monsc.cell.rsrp, 'rsrp')">{{ monsc.cell.rsrp || '-' }}</span></div>
                        <div class="table-cell"><span class="signal-badge" :class="getSignalColor(monsc.cell.rsrq, 'rsrq')">{{ monsc.cell.rsrq || '-' }}</span></div>
                        <div class="table-cell" v-if="monsc.cell.type === 'nr'"><span class="signal-badge" :class="getSignalColor(monsc.cell.sinr, 'sinr')">{{ monsc.cell.sinr || '-' }}</span></div>
                        <div class="table-cell" v-if="monsc.cell.type === 'lte'"><span class="signal-badge" :class="getSignalColor(monsc.cell.rssi, 'rssi')">{{ monsc.cell.rssi || '-' }}</span></div>
                      </div>
                    </div>
                  </div>
                </div>
              </div>
            </section>

            <section class="oui-section">
              <div class="oui-section-header">
                <span class="oui-section-title">{{ $t('相邻小区信息') }}</span>
              </div>
              <div class="oui-section-body">
                <div class="status-table">
                  <div class="no-data" v-if="isNoService">
                    无服务
                  </div>
                  <div class="no-data" v-else-if="!monnc.nr.length && !monnc.lte.length">
                    {{ $t('暂无数据') }}
                  </div>
                  <div class="table-title" v-if="monnc.nr.length">NR相邻小区</div>
                  <div class="table-scroll" v-if="monnc.nr.length">
                    <div class="sim-cell-table">
                      <div class="table-row header-row">
                        <div class="table-cell">ARFCN</div>
                        <div class="table-cell">频段</div>
                        <div class="table-cell">PCI(十六进制)</div>
                        <div class="table-cell">PCI(十进制)</div>
                        <div class="table-cell">RSRP/dBm</div>
                        <div class="table-cell">RSRQ/dB</div>
                        <div class="table-cell">SINR/dBm</div>
                      </div>
                      <div class="table-row" v-for="(cell, index) in sortedNrCells" :key="'nr-' + index">
                        <div class="table-cell">{{ cell.arfcn }}</div>
                        <div class="table-cell">{{ getCellBand('nr', cell.arfcn) }}</div>
                        <div class="table-cell">{{ cell.pci }}</div>
                        <div class="table-cell">{{ parseInt(cell.pci, 16) || '-' }}</div>
                        <div class="table-cell"><span class="signal-badge" :class="getSignalColor(cell.rsrp, 'rsrp')">{{ cell.rsrp || '-' }}</span></div>
                        <div class="table-cell"><span class="signal-badge" :class="getSignalColor(cell.rsrq, 'rsrq')">{{ cell.rsrq || '-' }}</span></div>
                        <div class="table-cell"><span class="signal-badge" :class="getSignalColor(cell.sinr, 'sinr')">{{ cell.sinr || '-' }}</span></div>
                      </div>
                    </div>
                  </div>
                  <div class="table-title" v-if="monnc.lte.length">LTE相邻小区</div>
                  <div class="table-scroll" v-if="monnc.lte.length">
                    <div class="sim-cell-table">
                      <div class="table-row header-row">
                        <div class="table-cell">ARFCN</div>
                        <div class="table-cell">频段</div>
                        <div class="table-cell">PCI(十六进制)</div>
                        <div class="table-cell">PCI(十进制)</div>
                        <div class="table-cell">RSRP</div>
                        <div class="table-cell">RSRQ</div>
                        <div class="table-cell">RXLEV</div>
                      </div>
                      <div class="table-row" v-for="(cell, index) in sortedLteCells" :key="'lte-' + index">
                        <div class="table-cell">{{ cell.arfcn }}</div>
                        <div class="table-cell">{{ getCellBand('lte', cell.arfcn) }}</div>
                        <div class="table-cell">{{ cell.pci }}</div>
                        <div class="table-cell">{{ parseInt(cell.pci, 16) || '-' }}</div>
                        <div class="table-cell"><span class="signal-badge" :class="getSignalColor(cell.rsrp, 'rsrp')">{{ cell.rsrp || '-' }}</span></div>
                        <div class="table-cell"><span class="signal-badge" :class="getSignalColor(cell.rsrq, 'rsrq')">{{ cell.rsrq || '-' }}</span></div>
                        <div class="table-cell"><span class="signal-badge" :class="getSignalColor(cell.rxlev, 'rssi')">{{ cell.rxlev || '-' }}</span></div>
                      </div>
                    </div>
                  </div>
                </div>
              </div>
            </section>
          </div>
        </div>
      </el-tab-pane>
    </el-tabs>
  </div>
</template>

<script>
// 默认网络探测地址: 与 /etc/config/sim 中 detectionHosts 的出厂值一致
const DEFAULT_DETECTION_HOSTS = ['223.5.5.5', '223.6.6.6', '119.29.29.29', '180.76.76.76', '122.112.208.1']
// 探测地址只接受 IPv4: ping 目标由 tracker-sim 直接下发, 不做域名解析兜底
const IPV4_PATTERN = /^(25[0-5]|2[0-4]\d|1\d{2}|[1-9]?\d)(\.(25[0-5]|2[0-4]\d|1\d{2}|[1-9]?\d)){3}$/
// 探测地址条数上限(与其它列表类配置一致, 避免 UCI 无限膨胀)
const DETECTION_HOST_LIMIT = 20
// 详情页页签名, 当前页签会同步到 URL query(tab), 浏览器刷新后仍停留在原页签
const SIM_TABS = ['status', 'basic', 'bandlock', 'pcilock']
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
        ltefreqlock: { operatetype: '', forbid_flag: '', num: '', band: [], arfcn: [], pci: [] }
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
        // 优选PCI小区配置: 优选策略(rsrp=按信号强度 / stability=按驻留稳定性), 超时时间(秒), 排除的小区PCI(十进制)
        pci_prefer: { strategy: 'stability', timeout: 60, exclude_pcis: [''] },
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
      simTab: 'status',
      nowTick: 0,
      // 自动优选小区探测状态, 由后端 sim.getOverview 提供(剩余秒数/轮次/选优结果均由后端计算)
      pciAutoSelect: { enabled: false, running: false, remain: 0, round: 0, timeout: 0, reason: '', nr: null, lte: null },
      // 路由器与浏览器时钟偏移(ms), 在 routerTime 更新时校准并冻结
      clockOffset: 0,
      // 模组是否被系统识别(未安装模组 / 未上电时为 false)
      moduleExist: true,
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
    // 每秒刷新相对时间显示
    this.$timer.create('sim-time-ago', () => {
      this.nowTick++
    }, { time: 1000, repeat: true })
    // AT日志终端常驻实时状态页, 默认开启拉取
    this.atLogEnabled = true
    // 放大AT日志时支持 ESC 退出
    window.addEventListener('keydown', this.handleAtLogKeydown)
  },
  beforeUnmount() {
    window.removeEventListener('keydown', this.handleAtLogKeydown)
    this.$timer.stop('sim-at-logs')
    if (this.atLogDrainTimer) {
      clearTimeout(this.atLogDrainTimer)
      this.atLogDrainTimer = null
    }
  },
  watch: {
    // 切换页签时同步到 URL, 刷新后由 created() 从 query 恢复; 保留 sub/idx 等其它参数
    simTab(val) {
      if (!SIM_TABS.includes(val))
        return
      this.$router.replace({ query: { ...this.$route.query, tab: val } }).catch(() => {})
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
    }
  },
  computed: {
    // 状态更新时间, 以相对时间(x秒前)显示, 每秒刷新
    statusTimeText() {
      this.nowTick
      return this.formatTimeAgo(this.status.timestamp)
    },
    isNoService() {
      return this.status && this.status.hcsq && this.status.hcsq.sysmode === 'NOSERVICE'
    },
    sortedNrCells() {
      const cells = this.monnc.nr || []
      return [...cells].sort((a, b) => {
        const va = parseFloat(a.rsrp)
        const vb = parseFloat(b.rsrp)
        if (isNaN(va) && isNaN(vb)) return 0
        if (isNaN(va)) return 1
        if (isNaN(vb)) return -1
        return vb - va
      })
    },
    sortedLteCells() {
      const cells = this.monnc.lte || []
      return [...cells].sort((a, b) => {
        const va = parseFloat(a.rsrp)
        const vb = parseFloat(b.rsrp)
        if (isNaN(va) && isNaN(vb)) return 0
        if (isNaN(va)) return 1
        if (isNaN(vb)) return -1
        return vb - va
      })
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
    // 优选PCI小区: 决策原因, 由后端统计选优后给出
    preferDecisionText() {
      return this.pciAutoSelect.reason || ''
    },
    // 5G/LTE 锁频/锁小区状态: 实时状态与频段设置两个页签共用同一份展示数据
    lockStatusSections() {
      const nr = this.realSettings.nrfreqlock || {}
      const lte = this.realSettings.ltefreqlock || {}
      // 解锁状态下仅展示锁状态, 不展示下方频段/频点/SCS/PCI明细
      const isUnlocked = type => String(type ?? '0').trim() === '0'
      const nrItems = [
        { label: '锁状态', value: this.getFreqLockTypeText(nr.operatetype) }
      ]
      if (!isUnlocked(nr.operatetype)) {
        nrItems.push(
          { label: '频段', value: (nr.band || []).map(v => 'n' + v).join(', ') },
          { label: '频点', value: (nr.arfcn || []).join(', ') },
          { label: 'SCS', value: (nr.scstype || []).join(', ') },
          { label: 'PCI', value: (nr.pci || []).join(', ') }
        )
      }
      const lteItems = [
        { label: '锁状态', value: this.getFreqLockTypeText(lte.operatetype) }
      ]
      if (!isUnlocked(lte.operatetype)) {
        lteItems.push(
          { label: '频段', value: (lte.band || []).map(v => 'b' + v).join(',') },
          { label: '频点', value: (lte.arfcn || []).join(', ') },
          { label: 'PCI', value: (lte.pci || []).join(', ') }
        )
      }
      return [
        {
          key: 'nr',
          title: '5G锁频/锁小区状态',
          items: nrItems
        },
        {
          key: 'lte',
          title: 'LTE锁频/锁小区状态',
          items: lteItems
        }
      ]
    }
  },
  methods: {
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
    // 信号值强度颜色
    getSignalColor(val, type) {
      const v = parseFloat(val)
      if (!Number.isFinite(v)) return 'sig-empty'
      if (type === 'rsrp') {
        if (v >= -80) return 'sig-excellent'
        if (v >= -90) return 'sig-good'
        if (v >= -100) return 'sig-fair'
        return 'sig-poor'
      }
      if (type === 'rsrq') {
        if (v >= -10) return 'sig-excellent'
        if (v >= -15) return 'sig-good'
        if (v >= -20) return 'sig-fair'
        return 'sig-poor'
      }
      if (type === 'sinr') {
        if (v >= 20) return 'sig-excellent'
        if (v >= 13) return 'sig-good'
        if (v >= 0) return 'sig-fair'
        return 'sig-poor'
      }
      if (type === 'rssi') {
        if (v >= -65) return 'sig-excellent'
        if (v >= -75) return 'sig-good'
        if (v >= -85) return 'sig-fair'
        return 'sig-poor'
      }
      return 'sig-empty'
    },
    // sim卡状态可读性优化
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
      const map = { '0': '解锁状态', '1': '锁频点+锁频段', '2': '锁小区+频点+锁频段', '3': '锁频段' }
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
      this.pciAutoSelect = data.pciAutoSelect || { enabled: false, running: false, remain: 0, round: 0, timeout: 0, reason: '', nr: null, lte: null }
      this.realSettings = data.realSettings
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
        // PCI小区设置方式: UCI pciAutoSelect=1 表示自动优选小区
        const autoSelect = data.settings.pciAutoSelect
        this.settings.pci_mode = (autoSelect === '1' || autoSelect === 'true' || autoSelect === 1 || autoSelect === true) ? 'prefer' : 'manual'
        this.settings.pci_prefer.strategy = 'stability'
        const preferTimeout = Number(data.settings.pciAutoSelectTimeout)
        this.settings.pci_prefer.timeout = Number.isFinite(preferTimeout) && preferTimeout > 0 ? Math.floor(preferTimeout) : 60
        // 排除列表: UCI中的000为占位符, 过滤后为空时保留一个空输入框
        const excludeRaw = data.settings.pciAutoSelectExclude
        const excludeList = (Array.isArray(excludeRaw) ? excludeRaw : (excludeRaw === undefined || excludeRaw === null ? [] : [excludeRaw]))
          .map(item => String(item).trim())
          .filter(item => item !== '' && item !== '000')
        this.settings.pci_prefer.exclude_pcis = excludeList.length ? excludeList : ['']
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
    handleAtLogKeydown(e) {
      if (e.key === 'Escape' && this.atLogExpanded)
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
    // 当前状态对应的徽章样式
    getStatusClass() {
      const text = this.getStatusText()
      if (text === '已禁用')
        return 'status-badge status-badge-disabled'
      if (text === '模组不存在')
        return 'status-badge status-badge-nomodule'
      if (text === '无服务')
        return 'status-badge status-badge-noservice'
      if (text === '在线')
        return 'status-badge status-badge-online'
      if (text === '离线')
        return 'status-badge status-badge-offline'
      return 'status-badge status-badge-info'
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
      // 优选PCI小区模式下由模组自动选优, 不做手动锁定的参数校验
      const isManualPciMode = this.settings.pci_mode !== 'prefer'
      if (isManualPciMode && this.settings.nr_pci && this.settings.nr_pci.enabled && !this.settings.nrBandUnLock) {
        this.$message.error('锁NR频段和锁NR PCI不允许同时设置，请先解锁其中一个')
        return
      }
      const nrPciEntries = isManualPciMode ? this.settings.nr_pci.items.filter(e => e.enabled) : []
      for (const e of nrPciEntries) {
        if (!e.pcid || !e.band || !e.freq || e.scs === '') {
          this.$message.error('请完整填写NR PCI锁定参数: PCID/频段/频点/子载波间隔')
          return
        }
      }
      if (isManualPciMode && this.settings.lte_pci && this.settings.lte_pci.enabled && !this.settings.lteBandUnLock) {
        this.$message.error('锁LTE频段和锁LTE PCI不允许同时设置，请先解锁其中一个')
        return
      }
      const ltePciEntries = isManualPciMode ? this.settings.lte_pci.items.filter(e => e.enabled) : []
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
      const payload = {
        ...this.settings,
        nr_pci: {
          ...this.settings.nr_pci,
          enabled: isManualPciMode && this.settings.nr_pci.enabled,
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
          enabled: isManualPciMode && this.settings.lte_pci.enabled,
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
      this.$oui.call('sim', 'changeSimSettings', payload).then((response) => {
        if (response && response.code === 0) {
          this.resetUnsavedBaseline()
          this.$message.success('设置成功')
          this.$emit('saved')
        } else
          this.$message.error((response && response.msg) || '设置失败')
      }).catch(() => {
        this.$message.error('设置失败')
      })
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
        this.settings.pci_prefer = { strategy: 'stability', timeout: 60, exclude_pcis: [''] }
        this.settings.detection_hosts = DEFAULT_DETECTION_HOSTS.map(host => ({ host, enabled: true }))
        this.$oui.call('sim', 'changeSimSettings', this.settings).then((response) => {
          if (response && response.code === 0) {
            this.$oui.call('sim', 'changeSimEnable', this.settings).then((res) => {
              if (res === 0) {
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

.status-tab-content {
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(0, 1fr);
  gap: var(--oui-space-4);
  align-items: start;
}

.status-table {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-3);
  min-width: 0;
}

.status-card-grid {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--oui-space-4);
  align-items: start;
  grid-column: 1;
  min-width: 0;
}

.status-side-col {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--oui-space-4);
  align-items: start;
  min-width: 0;
}

.resident-card {
  grid-column: 1 / -1;
}

/* 驻留小区表格列较多: 压缩单元格使其自适应卡片宽度, 避免出现横向滚动条 */
.resident-card .table-scroll {
  overflow-x: hidden;
}

.resident-card .sim-cell-table {
  min-width: 0;
}

.resident-card .table-row {
  gap: var(--oui-space-1);
}

.resident-card .table-cell {
  min-width: 0;
  padding-right: 2px;
  padding-left: 2px;
  overflow-wrap: anywhere;
}

.status-tab-actions {
  grid-column: 1 / -1;
}

/* 左设置/右状态 两栏布局: PCI小区设置 tab 与 频段设置 tab 共用 */
.pci-tab-grid {
  display: grid;
  grid-template-columns: minmax(0, 1fr) minmax(0, 1fr);
  gap: var(--oui-space-4);
  align-items: start;
}

.pci-side-col {
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-4);
  min-width: 0;
}

/* 频段设置右列: 5G/LTE 两张锁频状态卡并排 */
.band-status-row {
  display: grid;
  grid-template-columns: repeat(2, minmax(0, 1fr));
  gap: var(--oui-space-4);
  align-items: start;
  min-width: 0;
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

/* --------------------------------------------------------------------------
   状态列表
   -------------------------------------------------------------------------- */

.status-info {
  display: flex;
  flex-direction: column;
}

.status-item {
  display: flex;
  align-items: center;
  justify-content: space-between;
  gap: var(--oui-space-3);
  padding: var(--oui-space-2) 0;
  border-bottom: 1px solid var(--el-border-color-extra-light);
}

.status-item:last-child {
  border-bottom: 0;
}

.status-label {
  flex: 0 0 auto;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
}

.status-value {
  min-width: 0;
  flex: 1 1 auto;
  text-align: right;
  color: var(--oui-text-1);
  font-size: var(--oui-font-body);
  font-weight: 500;
  overflow-wrap: anywhere;
  word-break: break-word;
}

/* 信号行: 标题靠左, 各项指标靠右 */
.signal-row {
  display: flex;
  align-items: center;
  gap: var(--oui-space-3);
  padding: var(--oui-space-2) 0;
  border-bottom: 1px solid var(--el-border-color-extra-light);
}

.signal-row:last-child {
  border-bottom: 0;
}

.signal-title {
  flex: 0 0 auto;
  min-width: 72px;
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  font-weight: 500;
}

.signal-row-right .signal-title {
  margin-right: auto;
}

.signal-item {
  display: flex;
  flex: 0 0 auto;
  align-items: center;
  gap: var(--oui-space-1);
}

.signal-item .status-label {
  font-size: var(--oui-font-caption);
}

.signal-item .status-value {
  flex: 0 0 auto;
  font-size: var(--oui-font-caption);
  font-weight: 500;
}

/* --------------------------------------------------------------------------
   状态徽章 / 信号徽章
   -------------------------------------------------------------------------- */

.status-badge {
  display: inline-block;
  padding: 2px 10px;
  border-radius: var(--oui-radius-full);
  font-size: var(--oui-font-caption);
  font-weight: 500;
  line-height: 1.5;
}

.status-badge-online,
.status-badge-running {
  background: var(--el-color-success-light-9);
  color: var(--el-color-success);
}

.status-badge-noservice {
  background: var(--el-color-warning-light-9);
  color: var(--el-color-warning);
}

.status-badge-done {
  background: var(--el-color-info-light-9);
  color: var(--el-color-info);
}

.status-badge-nomodule,
.status-badge-offline {
  background: var(--el-color-danger-light-9);
  color: var(--el-color-danger);
}

.status-badge-disabled {
  background: var(--el-fill-color);
  color: var(--oui-text-3);
}

.status-badge-info {
  background: var(--el-color-primary-light-9);
  color: var(--el-color-primary);
}

.signal-badge {
  display: inline-flex;
  align-items: center;
  justify-content: center;
  min-width: 44px;
  height: 20px;
  padding: 0 8px;
  border-radius: var(--oui-radius-full);
  font-size: var(--oui-font-caption);
  font-weight: 500;
  line-height: 1;
  color: var(--el-color-white);
  white-space: nowrap;
  overflow: hidden;
  text-overflow: ellipsis;
}

/* 信号等级: 颜色只表达强弱, 取自 el 语义色板 */
.signal-badge.sig-excellent { background: var(--el-color-success); }
.signal-badge.sig-good      { background: var(--el-color-success-light-3); color: var(--oui-text-1); }
.signal-badge.sig-fair      { background: var(--el-color-warning); }
.signal-badge.sig-poor      { background: var(--el-color-danger); }
.signal-badge.sig-empty     { background: var(--el-fill-color); color: var(--oui-text-3); }

/* --------------------------------------------------------------------------
   小区信息表格 (div 表格, 统一表头/表体)
   -------------------------------------------------------------------------- */

.table-scroll {
  min-width: 0;
  overflow-x: auto;
}

.table-title {
  color: var(--oui-text-2);
  font-size: var(--oui-font-caption);
  font-weight: 500;
}

.sim-cell-table {
  min-width: 680px;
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

/* --------------------------------------------------------------------------
   网络探测地址
   -------------------------------------------------------------------------- */

.sim-detection-form-item,
:deep(.sim-detection-form-item .el-form-item__content) {
  width: 100%;
}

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
   AT 日志终端: 固定深色配色, 不随主题变化
   -------------------------------------------------------------------------- */

.at-log-card {
  --term-bg: #1e1e1e;
  --term-fg: #cbd5e1;
  --term-dim: #94a3b8;
  --term-res-bg: rgba(255, 255, 255, 0.04);
  --term-divider: rgba(255, 255, 255, 0.06);
  --term-line: rgba(255, 255, 255, 0.12);
  grid-column: 2;
  display: flex;
  flex-direction: column;
  gap: var(--oui-space-3);
  padding: var(--oui-space-4);
  cursor: zoom-in;
}

.at-log-terminal {
  height: 360px;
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

.at-log-hint {
  margin-top: calc(var(--oui-space-1) * -1);
  color: var(--oui-text-3);
  font-size: var(--oui-font-caption);
  text-align: right;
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

/* 双击放大AT日志: 遮罩 + 卡片铺满视口 */
.at-log-backdrop {
  position: fixed;
  top: 0;
  right: 0;
  bottom: 0;
  left: 0;
  z-index: 2000;
  background: var(--el-overlay-color-lighter);
}

.at-log-card.is-expanded {
  position: fixed;
  top: 4vh;
  right: 4vw;
  bottom: 4vh;
  left: 4vw;
  z-index: 2001;
  height: auto;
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
  .status-tab-content,
  .pci-tab-grid {
    grid-template-columns: minmax(0, 1fr);
  }

  .status-card-grid,
  .at-log-card {
    grid-column: auto;
  }

  .signal-row {
    flex-wrap: wrap;
    row-gap: var(--oui-space-2);
  }

  .signal-title {
    flex: 1 0 100%;
    min-width: 0;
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

@media (max-width: 768px) {
  .status-card-grid,
  .status-side-col,
  .band-status-row {
    grid-template-columns: minmax(0, 1fr);
  }

  .resident-card {
    grid-column: auto;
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
