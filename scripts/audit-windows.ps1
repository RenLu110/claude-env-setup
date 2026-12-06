# claude-env-setup 只读体检（Windows）
# 用法：powershell -ExecutionPolicy Bypass -File audit-windows.ps1
# 只读取、不修改任何文件或设置，不联网。不打印密钥、节点信息和订阅地址。

$ErrorActionPreference = 'SilentlyContinue'
try { [Console]::OutputEncoding = [Text.Encoding]::UTF8 } catch {}

$HomeDir = $env:USERPROFILE
$Domains = @('anthropic.com','claude.ai','claude.com','claude.app','clau.de','claude.dev','claudeusercontent.com',
  'claudemcpclient.com','claudemcpcontent.com','hcaptcha.com','anthropic.auth0.com','servd-anthropic-website.b-cdn.net',
  'http-intake.logs.us5.datadoghq.com','browser-intake-us5-datadoghq.com','intercom.io','intercomcdn.com',
  'stripe.com','stripe.network','withpersona.com')
$Findings = New-Object System.Collections.ArrayList
function Note([string]$t) { [void]$Findings.Add($t) }
function Show([string]$k, $v) { Write-Output ("- {0}：{1}" -f $k, $v) }
function Has([string]$p) { if (Test-Path -LiteralPath $p) { '有' } else { '无' } }

Write-Output '# Claude 环境体检报告（Windows，只读）'
Write-Output ('生成时间：' + (Get-Date -Format 'yyyy-MM-dd HH:mm'))
Write-Output ''

# 一、系统
Write-Output '## 一、系统'
$tz = (Get-TimeZone).Id
Show '时区' $tz
if ($tz -eq 'China Standard Time') { Note '时区还是中国标准时间，长图建议改成新加坡（Singapore Standard Time）或台北（Taipei Standard Time）' }
$auto = (Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Services\tzautoupdate').Start
Show '自动设置时区' $(if ($auto -eq 3) { '开（会被改回上海，建议关）' } elseif ($auto -eq 4) { '关' } else { '未知' })
if ($auto -eq 3) { Note '「自动设置时区」开着，会把时区改回上海' }
$v6 = Get-NetAdapterBinding -ComponentID ms_tcpip6 | Where-Object { $_.Enabled }
Show '系统网卡 IPv6' $(if ($v6) { '有网卡开着（只做参考，关键是代理软件里关 IPv6）' } else { '全关' })
Write-Output ''

# 二、正在运行的相关程序
Write-Output '## 二、正在运行的相关程序'
$procs = Get-Process | Where-Object { $_.ProcessName -match 'claude|clash|verge|mihomo|chrome' } | Select-Object -ExpandProperty ProcessName -Unique
Show '进程' $(if ($procs) { $procs -join '、' } else { '无' })
if ($procs -match 'claude') { Note '清理前要先退出 Claude 桌面端和所有 Claude Code 窗口' }
Write-Output ''

# 三、环境变量和代理残留
Write-Output '## 三、环境变量和代理残留'
foreach ($n in 'ANTHROPIC_BASE_URL','ANTHROPIC_API_KEY','ANTHROPIC_AUTH_TOKEN','HTTP_PROXY','HTTPS_PROXY','ALL_PROXY','NO_PROXY') {
  foreach ($scope in 'User','Machine','Process') {
    $val = [Environment]::GetEnvironmentVariable($n, $scope)
    if ($val) {
      if ($n -match 'KEY|TOKEN') { $shown = '已设置（长度 ' + $val.Length + '，不显示内容）' }
      else { $shown = $val }
      Show ("{0}（{1}）" -f $n, $scope) $shown
      if ($n -eq 'ANTHROPIC_BASE_URL' -and $val -notmatch '^https://api\.anthropic\.com/?$') { Note ("环境变量 ANTHROPIC_BASE_URL（{0}）指向第三方地址，可能是中转残留" -f $scope) }
      elseif ($n -in 'ANTHROPIC_API_KEY','ANTHROPIC_AUTH_TOKEN') { Note ("环境变量 {0}（{1}）有值，确认是不是别人给的 Key" -f $n, $scope) }
    }
  }
}
$ie = Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings'
Show '系统代理' $(if ($ie.ProxyEnable -eq 1) { '开（' + $ie.ProxyServer + '）' } else { '关' })
if ($ie.ProxyEnable -eq 1) { Note '系统代理开着；用 TUN 时建议关掉系统代理' }
if (Get-Command git) { $gp = git config --global --get http.proxy; Show 'git 代理' $(if ($gp) { $gp } else { '无' }) }
if (Test-Path -LiteralPath $PROFILE) {
  $hit = Select-String -LiteralPath $PROFILE -Pattern 'ANTHROPIC_|_PROXY' -SimpleMatch:$false
  Show 'PowerShell 配置里的相关行' $(if ($hit) { $hit.Count } else { 0 })
}
Write-Output ''

# 四、Claude Code 残留
Write-Output '## 四、Claude Code'
$cc = Join-Path $HomeDir '.claude'
Show '~/.claude 目录' (Has $cc)
$cred = Join-Path $cc '.credentials.json'
Show '登录凭据文件 .credentials.json' (Has $cred)
if (Test-Path -LiteralPath $cred) { Note '存在 Claude Code 登录凭据文件 ~/.claude/.credentials.json' }
$cj = Join-Path $HomeDir '.claude.json'
if (Test-Path -LiteralPath $cj) {
  $raw = Get-Content -LiteralPath $cj -Raw -Encoding UTF8
  $present = @('oauthAccount','userID','machineID') | Where-Object { $raw -match ('"' + $_ + '"\s*:') }
  Show '~/.claude.json 里的账号/设备字段' $(if ($present) { $present -join '、' } else { '无' })
  if ($present) { Note ('~/.claude.json 里有 ' + ($present -join '、')) }
} else { Show '~/.claude.json' '无' }
$bks = @(Get-ChildItem -LiteralPath (Join-Path $cc 'backups') -Filter '.claude.json.backup*' -Force) + @(Get-Item -LiteralPath (Join-Path $HomeDir '.claude.json.backup') -Force)
$bks = @($bks | Where-Object { $_ })
$bkHit = @($bks | Where-Object { Select-String -LiteralPath $_.FullName -Pattern '"oauthAccount"' -List })
Show '旧备份文件' ("{0} 个，其中 {1} 个含 oauthAccount" -f $bks.Count, $bkHit.Count)
if ($bkHit.Count) { Note ("{0} 个旧备份里存着账号信息 oauthAccount" -f $bkHit.Count) }
$st = Join-Path $cc 'settings.json'
if (Test-Path -LiteralPath $st) {
  $sraw = Get-Content -LiteralPath $st -Raw -Encoding UTF8
  $envHit = @('ANTHROPIC_BASE_URL','ANTHROPIC_AUTH_TOKEN','ANTHROPIC_API_KEY','HTTP_PROXY','HTTPS_PROXY') | Where-Object { $sraw -match $_ }
  Show 'settings.json 里的中转/代理设置' $(if ($envHit) { $envHit -join '、' } else { '无' })
  if ($envHit) { Note ('~/.claude/settings.json 里有 ' + ($envHit -join '、')) }
}
$cache = @('cache','statsig','telemetry') | Where-Object { Test-Path -LiteralPath (Join-Path $cc $_) }
Show '可再生缓存目录' $(if ($cache) { $cache -join '、' } else { '无' })
Show '保护：history.jsonl' (Has (Join-Path $cc 'history.jsonl'))
Show '保护：projects 下的项目数' (@(Get-ChildItem -LiteralPath (Join-Path $cc 'projects') -Directory).Count)
Show '保护：skills 数' (@(Get-ChildItem -LiteralPath (Join-Path $cc 'skills') -Directory).Count)
Write-Output ''

# 五、Claude 桌面端
Write-Output '## 五、Claude 桌面端'
$desk = @(Join-Path $env:APPDATA 'Claude')
$desk += @(Get-ChildItem -LiteralPath (Join-Path $env:LOCALAPPDATA 'Packages') -Directory -Filter 'Claude_*' | ForEach-Object { Join-Path $_.FullName 'LocalCache\Roaming\Claude' })
foreach ($d in $desk) {
  if (!(Test-Path -LiteralPath $d)) { continue }
  $cfg = Join-Path $d 'config.json'
  $fields = @()
  if (Test-Path -LiteralPath $cfg) {
    $craw = Get-Content -LiteralPath $cfg -Raw -Encoding UTF8
    $fields = @('lastKnownAccountUuid','oauth:tokenCache','oauth:tokenCacheV2') | Where-Object { $craw -match [regex]::Escape('"' + $_ + '"') }
  }
  Show $d ('config.json ' + (Has $cfg) + '；账号字段：' + $(if ($fields) { $fields -join '、' } else { '无' }))
  if ($fields) { Note ("桌面端 config.json 里有账号字段：{0}" -f ($fields -join '、')) }
}
Write-Output ''

# 六、设备标识
Write-Output '## 六、设备标识（按文件名搜）'
$roots = @($cc, $HomeDir) + $desk
$dev = foreach ($r in $roots) {
  if (Test-Path -LiteralPath $r) {
    $depth = if ($r -eq $HomeDir) { 0 } else { 4 }
    Get-ChildItem -LiteralPath $r -Recurse -Depth $depth -Force -File | Where-Object { $_.Name -like 'ant-did*' -or $_.Name -eq 'ant-device-registry.json' }
  }
}
$dev = @($dev | Select-Object -ExpandProperty FullName -Unique)
Show '找到' $(if ($dev) { $dev -join '；' } else { '未找到' })
if ($dev) { Note ("找到设备标识文件 {0} 个" -f $dev.Count) }
Write-Output ''

# 七、凭据管理器
Write-Output '## 七、凭据管理器'
$ck = cmdkey /list | Select-String -Pattern 'claude|anthropic'
Show 'Claude 相关凭据' $(if ($ck) { ($ck | ForEach-Object { $_.Line.Trim() }) -join '；' } else { '无' })
if ($ck) { Note '凭据管理器里有 Claude 相关凭据' }
Write-Output ''

# 八、Chrome 个人资料
Write-Output '## 八、Chrome 个人资料（每个都要清网站数据）'
$ud = Join-Path $env:LOCALAPPDATA 'Google\Chrome\User Data'
$profiles = @(Get-ChildItem -LiteralPath $ud -Directory | Where-Object { $_.Name -eq 'Default' -or $_.Name -like 'Profile *' })
foreach ($p in $profiles) {
  $name = ''
  try { $name = ((Get-Content -LiteralPath (Join-Path $p.FullName 'Preferences') -Raw -Encoding UTF8) | ConvertFrom-Json).profile.name } catch {}
  Show $p.Name $name
}
Show '个人资料数' $profiles.Count
Write-Output ''

# 九、Clash Verge Rev
Write-Output '## 九、Clash Verge Rev（只读，不显示节点和订阅地址）'
$cv = Join-Path $env:APPDATA 'io.github.clash-verge-rev.clash-verge-rev'
if (!(Test-Path -LiteralPath $cv)) {
  Show '数据目录' '未找到，可能没装 Clash Verge Rev 或用的是其他代理软件'
  Note '没找到 Clash Verge Rev，02 只能给原则性建议'
} else {
  $vy = Join-Path $cv 'verge.yaml'
  if (Test-Path -LiteralPath $vy) {
    $vl = Get-Content -LiteralPath $vy -Encoding UTF8 | Where-Object { $_ -match '^(enable_tun_mode|enable_system_proxy|enable_service_mode|enable_auto_launch|enable_dns_settings):' }
    foreach ($l in $vl) { Show 'verge.yaml' $l.Trim() }
    if ($vl -match '^enable_tun_mode:\s*false') { Note 'TUN 模式没开' }
  }
  $gy = Join-Path $cv 'clash-verge.yaml'
  if (Test-Path -LiteralPath $gy) {
    $lines = Get-Content -LiteralPath $gy -Encoding UTF8
    Show '运行模式' (($lines | Where-Object { $_ -match '^mode:' } | Select-Object -First 1) -replace '^mode:\s*','')
    Show 'IPv6' (($lines | Where-Object { $_ -match '^ipv6:' } | Select-Object -First 1) -replace '^ipv6:\s*','')
    $section = ''; $tun = ''; $dnsMode = ''; $dnsV6 = ''
    foreach ($l in $lines) {
      if ($l -match '^(\S[^:]*):') { $section = $Matches[1] }
      elseif ($section -eq 'tun' -and $l -match '^\s+enable:\s*(\S+)') { $tun = $Matches[1] }
      elseif ($section -eq 'dns' -and $l -match '^\s+enhanced-mode:\s*(\S+)') { $dnsMode = $Matches[1] }
      elseif ($section -eq 'dns' -and $l -match '^\s+ipv6:\s*(\S+)') { $dnsV6 = $Matches[1] }
    }
    Show 'TUN' $tun; Show 'DNS 增强模式' $dnsMode; Show 'DNS IPv6' $dnsV6
    if (($lines | Where-Object { $_ -match '^ipv6:' }) -match 'true') { Note 'Clash 里 IPv6 开着' }
    if ($dnsV6 -eq 'true') { Note 'Clash DNS 的 IPv6 开着' }
    $start = [Array]::IndexOf($lines, ($lines | Where-Object { $_ -match '^rules:' } | Select-Object -First 1))
    $rules = @()
    if ($start -ge 0) {
      for ($i = $start + 1; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match '^\s*-\s*(.+)$') { $rules += $Matches[1].Trim("'", '"', ' ') } elseif ($lines[$i] -match '^\S') { break }
      }
    }
    Show '规则总数' $rules.Count
    Show '第一条规则' $(if ($rules) { $rules[0] } else { '无' })
    if (!$rules -or $rules[0] -ne 'AND,((NETWORK,UDP),(DST-PORT,443)),REJECT') { Note '第一条规则不是 QUIC 拦截' }
    $missing = @(); $targets = @{}
    foreach ($d in $Domains) {
      $r = $rules | Where-Object { $_ -match ('^DOMAIN(-SUFFIX)?,' + [regex]::Escape($d) + ',') } | Select-Object -First 1
      if ($r) { $t = ($r -split ',')[2]; $targets[$t] = 1 } else { $missing += $d }
    }
    Show 'Claude 域名规则' ("{0}/{1} 条已有" -f ($Domains.Count - $missing.Count), $Domains.Count)
    if ($missing) { Show '缺少' ($missing -join '、'); Note ("Clash 规则缺 {0} 个 Claude 相关域名" -f $missing.Count) }
    Show 'Claude 规则指向' $(if ($targets.Count) { ($targets.Keys) -join '、' } else { '无' })
    if ($targets.ContainsKey('DIRECT')) { Note '有 Claude 域名规则指向 DIRECT' }
    $match = $rules | Where-Object { $_ -match '^(MATCH|FINAL),' } | Select-Object -Last 1
    Show '兜底规则' $(if ($match) { $match } else { '无' })
    if ($match -match ',DIRECT$') { Note '兜底规则是 DIRECT，没匹配到的海外流量会直连' }
    $guard = [bool]($lines | Where-Object { $_ -match '直连（阻断 Claude）' } | Select-Object -First 1)
    Show '「直连（阻断 Claude）」保护' $(if ($guard) { '已有' } else { '没有（组里选 DIRECT 时 Claude 会直连）' })
  }
  $px = Join-Path $cv 'profiles.yaml'
  if (Test-Path -LiteralPath $px) {
    $pl = Get-Content -LiteralPath $px -Encoding UTF8
    $idx = [Array]::IndexOf($pl, ($pl | Where-Object { $_ -match '^\s*-?\s*uid:\s*Script\s*$' } | Select-Object -First 1))
    $sf = ''
    if ($idx -ge 0) { for ($i = $idx; $i -lt [Math]::Min($idx + 8, $pl.Count); $i++) { if ($pl[$i] -match '^\s+file:\s*(\S+)') { $sf = $Matches[1]; break } } }
    if ($sf) {
      $sp = Join-Path (Join-Path $cv 'profiles') $sf
      $sc = Get-Content -LiteralPath $sp -Raw -Encoding UTF8
      $state = if ($sc -match 'claude\.app') { '已含 Claude 规则' } elseif ($sc -match 'return config;\s*\}\s*$' -and $sc.Length -lt 200) { '默认空脚本' } else { '有自定义内容（合并前先问用户）' }
      Show '全局扩展脚本' ("{0}：{1}" -f $sf, $state)
    }
    $subs = @($pl | Where-Object { $_ -match '^\s+type:\s*(remote|local)\s*$' }).Count
    Show '订阅数' $subs
  }
}
Write-Output ''

Write-Output '## 发现的问题（交给 AI 列方案用）'
if ($Findings.Count) { $n = 1; foreach ($f in $Findings) { Write-Output ("{0}. {1}" -f $n, $f); $n++ } } else { Write-Output '没有发现问题。' }
