// 服务器控制指令的描述目录: 只根据 action + params 生成"服务器做了什么"的文案
// 不参与执行结果展示; 新增指令时在这里补一条, 未登记的指令会自动降级展示

// params 字段中文名
const FIELD_LABELS = {
  alias: '别名',
  enable: '启用状态',
  net: '入网方式',
  apn: 'APN',
  auth: '鉴权方式',
  user: '用户名',
  passwd: 'SIM 鉴权密码',
  clear_passwd: '清除密码',
  ssid: 'SSID',
  encryption: '加密方式',
  channel: '信道',
  hidden: '隐藏 SSID',
  disabled: '禁用 WIFI',
  mode: '工作模式',
  ip: '服务器 IP',
  port: '端口',
  transport: '传输协议'
}

// 工作模式编码 -> 中文词条
const MODE_LABELS = {
  single: '单卡模式',
  aggregate: '聚合模式',
  balance: '负载均衡模式'
}

// 传输协议编码 -> 展示文案
const PROTOCOL_LABELS = {
  tcp: 'TCP',
  udp: 'UDP',
  both: 'TCP&UDP'
}

// 布尔字段: [true 文案, false 文案]
const BOOL_FIELDS = {
  enable: ['启用', '禁用'],
  hidden: ['隐藏', '显示'],
  disabled: ['禁用', '启用']
}

function parseParams(raw) {
  if (!raw) {
    return null
  }
  try {
    const obj = JSON.parse(raw)
    return obj && typeof obj === 'object' ? obj : null
  } catch {
    return null
  }
}

function toBool(value) {
  if (value === true || value === 'true' || value === 1 || value === '1') {
    return true
  }
  if (value === false || value === 'false' || value === 0 || value === '0') {
    return false
  }
  return null
}

function formatValue(key, value, t) {
  if (key === 'mode') {
    return t(MODE_LABELS[value] || String(value))
  }
  if (key === 'transport') {
    return String(value).toUpperCase()
  }
  const boolLabels = BOOL_FIELDS[key]
  if (boolLabels) {
    const flag = toBool(value)
    if (flag !== null) {
      return t(flag ? boolLabels[0] : boolLabels[1])
    }
  }
  return String(value)
}

// 把 params 拼成 "禁用、入网方式=auto、APN=cmnet" 形式, 字段全部展示
function formatFields(params, t) {
  if (!params) {
    return '—'
  }
  const entries = []
  Object.keys(params).forEach((key) => {
    // 接口名与别名已合并到指令描述的名称部分
    if (key === 'name' || key === 'alias') {
      return
    }
    // 启用状态只显示结果, 不带字段名
    if (key === 'enable') {
      const flag = toBool(params[key])
      if (flag !== null) {
        entries.push(t(flag ? '启用' : '禁用'))
      }
      return
    }
    if (key === 'clear_passwd') {
      if (toBool(params[key]) === true) {
        entries.push(t('清除密码'))
      }
      return
    }
    const label = FIELD_LABELS[key] ? t(FIELD_LABELS[key]) : key
    entries.push(`${label}=${formatValue(key, params[key], t)}`)
  })
  return entries.length ? entries.join('、') : '—'
}

function describeMode(params, t) {
  const modeKey = params && params.mode
  const mode = MODE_LABELS[modeKey] ? t(MODE_LABELS[modeKey]) : (modeKey || '—')

  // 单卡模式: 补上出口链路
  if (modeKey === 'single' && params && params.channel) {
    return t('切换工作模式为「{mode}」，链路 {channel}', {
      mode,
      channel: String(params.channel).toUpperCase()
    })
  }

  // 只有聚合模式且带服务器参数时才追加地址信息
  if (modeKey === 'aggregate' && params && (params.ip || params.port)) {
    const addr = [params.ip, params.port]
      .filter((value) => value !== undefined && value !== null && value !== '')
      .join(':')
    const transport = params.transport ? String(params.transport).toUpperCase() : ''
    if (addr && transport) {
      return t('切换工作模式为「{mode}」，服务器 {addr}，{transport}', { mode, addr, transport })
    }
    if (addr) {
      return t('切换工作模式为「{mode}」，服务器 {addr}', { mode, addr })
    }
  }
  return t('切换工作模式为「{mode}」', { mode })
}

function isFalseFlag(value) {
  return value === false || value === 'false' || value === 0 || value === '0'
}

function toList(value) {
  if (Array.isArray(value)) {
    return value.filter((item) => item !== undefined && item !== null && item !== '')
  }
  if (value === undefined || value === null || value === '') {
    return []
  }
  return [value]
}

// 组网配置下发指令: 展示关键参数(密钥字段已在设备端/上报时脱敏, 不参与展示)
function describeRelayNet(params, t) {
  if (!params) {
    return t('下发组网配置')
  }
  const ip = params.ipv4 || '—'
  if (isFalseFlag(params.enabled)) {
    return t('关闭组网，组网 IP {ip}', { ip })
  }
  const parts = [t('组网 IP={ip}', { ip })]
  if (params.protocol) {
    const protocol = PROTOCOL_LABELS[params.protocol] || params.protocol
    parts.push(t('协议={protocol}', { protocol }))
  }
  const proxy = toList(params.proxy_networks)
  if (proxy.length) {
    parts.push(t('子网网段={proxy}', { proxy: proxy.join(', ') }))
  }
  return t('组网配置：{status} {fields}', {
    status: t('允许组网'),
    fields: parts.join('、')
  })
}

// item: { action, params, cmd_id, ... }, t: this.$t
export function describeCommand(item, t) {
  const action = (item && item.action) || ''
  const params = parseParams(item && item.params)

  switch (action) {
  case 'relayNet_set':
    return describeRelayNet(params, t)
  case 'set_name':
    return t('修改设备名称为「{name}」', { name: (params && params.name) || '—' })
  case 'set_mode':
    return describeMode(params, t)
  case 'set_sim': {
    // 接口名与别名合并展示, 如 sim1(5G-1)
    const name = (params && params.name) || '—'
    const alias = params && params.alias
    return t('修改 SIM {name} 配置：{fields}', {
      name: alias ? `${name}(${alias})` : name,
      fields: formatFields(params, t)
    })
  }
  case 'set_wifi':
    return t('修改 WIFI {name}：{fields}', {
      name: (params && params.name) || '—',
      fields: formatFields(params, t)
    })
  case 'set_dhcp': {
    const range = params && params.start && params.end ? `${params.start} - ${params.end}` : '—'
    return t('修改 DHCP 地址池：网关 {gw}，掩码 {mask}，地址池 {range}', {
      gw: (params && params.gw) || '—',
      mask: (params && params.mask) || '—',
      range
    })
  }
  case 'announcement_set': {
    // 设备端控制历史会截断过长的参数, 解析不到时只展示通用描述
    const count = params && Array.isArray(params.items) ? params.items.length : null
    if (count === null) {
      return t('同步服务器公告')
    }
    return t('同步服务器公告（{count} 条）', { count })
  }
  case 'reboot':
    return t('重启设备')
  case 'ping':
    return t('探测设备连通性')
  default:
    return t('执行指令「{action}」', { action: action || '—' })
  }
}

// 悬停提示: 保留原始 action/params/cmd_id, 便于排查
export function buildRawCommandText(item) {
  const lines = []
  if (item && item.action) {
    lines.push(`action: ${item.action}`)
  }
  if (item && item.params) {
    lines.push(`params: ${item.params}`)
  }
  if (item && item.cmd_id) {
    lines.push(`cmd_id: ${item.cmd_id}`)
  }
  return lines.join('\n')
}
