#!/usr/bin/env bash
# claude-env-setup 只读体检（macOS）
# 用法：bash audit-macos.sh
# 只读取、不修改任何文件或设置，不联网。不打印密钥、节点信息和订阅地址。
# 说明：v1 的 macOS 版本没有在真机上实测过，路径以 Claude / Clash Verge Rev 的默认安装为准。

set -u
H="$HOME"
DOMAINS="anthropic.com claude.ai claude.com claude.app clau.de claude.dev claudeusercontent.com claudemcpclient.com claudemcpcontent.com hcaptcha.com anthropic.auth0.com servd-anthropic-website.b-cdn.net http-intake.logs.us5.datadoghq.com browser-intake-us5-datadoghq.com intercom.io intercomcdn.com stripe.com stripe.network withpersona.com"
FINDINGS=()
note() { FINDINGS+=("$1"); }
show() { printf -- '- %s：%s\n' "$1" "$2"; }
has() { [ -e "$1" ] && echo 有 || echo 无; }

echo '# Claude 环境体检报告（macOS，只读）'
echo "生成时间：$(date '+%Y-%m-%d %H:%M')"
echo

echo '## 一、系统'
TZ_NOW=$(readlink /etc/localtime | sed 's#.*/zoneinfo/##')
show '时区' "$TZ_NOW"
case "$TZ_NOW" in Asia/Shanghai|Asia/Chongqing|Asia/Harbin|Asia/Urumqi|PRC) note '时区还是中国大陆，长图建议改成 Asia/Singapore 或 Asia/Taipei';; esac
AUTO=$(defaults read /Library/Preferences/com.apple.timezone.auto Active 2>/dev/null)
show '自动设置时区' "$([ "$AUTO" = 1 ] && echo '开（会被改回上海，建议关）' || echo '关或未知')"
[ "$AUTO" = 1 ] && note '「自动设置时区」开着，会把时区改回上海'
echo

echo '## 二、正在运行的相关程序'
PROCS=$(ps -axo comm= | grep -Ei 'claude|clash|verge|mihomo|chrome' | xargs -n1 basename 2>/dev/null | sort -u | tr '\n' ' ')
show '进程' "${PROCS:-无}"
echo "$PROCS" | grep -qi claude && note '清理前要先退出 Claude 桌面端和所有 Claude Code 窗口'
echo

echo '## 三、环境变量和代理残留'
for n in ANTHROPIC_BASE_URL ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN HTTP_PROXY HTTPS_PROXY ALL_PROXY NO_PROXY; do
  v="${!n:-}"
  [ -z "$v" ] && continue
  case "$n" in *KEY|*TOKEN) show "$n" "已设置（长度 ${#v}，不显示内容）"; note "环境变量 $n 有值，确认是不是别人给的 Key";;
    ANTHROPIC_BASE_URL) show "$n" "$v"; [ "$v" != "https://api.anthropic.com" ] && note 'ANTHROPIC_BASE_URL 指向第三方地址，可能是中转残留';;
    *) show "$n" "$v";; esac
done
for f in .zshrc .zprofile .bashrc .bash_profile; do
  [ -f "$H/$f" ] && c=$(grep -cE 'ANTHROPIC_|_PROXY' "$H/$f") && [ "$c" -gt 0 ] && { show "~/$f 里的相关行" "$c"; note "~/$f 里有 ANTHROPIC_ 或代理设置"; }
done
SP=$(scutil --proxy 2>/dev/null | awk '/HTTPEnable|HTTPSEnable|SOCKSEnable/ {print $1"="$3}' | tr '\n' ' ')
show '系统代理' "${SP:-未知}（用 TUN 时这三项应该都是 0）"
command -v git >/dev/null && show 'git 代理' "$(git config --global --get http.proxy || echo 无)"
echo

echo '## 四、Claude Code'
CC="$H/.claude"
show '~/.claude 目录' "$(has "$CC")"
show '登录凭据文件 .credentials.json' "$(has "$CC/.credentials.json")"
[ -e "$CC/.credentials.json" ] && note '存在 Claude Code 登录凭据文件 ~/.claude/.credentials.json'
if security find-generic-password -s 'Claude Code-credentials' >/dev/null 2>&1; then
  show '钥匙串 Claude Code-credentials' 有; note '钥匙串里有 Claude Code-credentials'
else show '钥匙串 Claude Code-credentials' 无; fi
if [ -f "$H/.claude.json" ]; then
  P=""; for k in oauthAccount userID machineID; do grep -q "\"$k\"[[:space:]]*:" "$H/.claude.json" && P="$P $k"; done
  show '~/.claude.json 里的账号/设备字段' "${P:-无}"
  [ -n "$P" ] && note "~/.claude.json 里有$P"
fi
BK=0; BKH=0
for f in "$CC"/backups/.claude.json.backup* "$H/.claude.json.backup"; do
  [ -f "$f" ] || continue; BK=$((BK+1)); grep -q '"oauthAccount"' "$f" && BKH=$((BKH+1))
done
show '旧备份文件' "$BK 个，其中 $BKH 个含 oauthAccount"
[ "$BKH" -gt 0 ] && note "$BKH 个旧备份里存着账号信息 oauthAccount"
[ -f "$CC/settings.json" ] && grep -qE 'ANTHROPIC_BASE_URL|ANTHROPIC_AUTH_TOKEN|ANTHROPIC_API_KEY|HTTPS?_PROXY' "$CC/settings.json" && { show 'settings.json 里的中转/代理设置' 有; note '~/.claude/settings.json 里有中转或代理设置'; }
show '保护：history.jsonl' "$(has "$CC/history.jsonl")"
show '保护：projects 下的项目数' "$(ls -1d "$CC"/projects/*/ 2>/dev/null | wc -l | tr -d ' ')"
echo

echo '## 五、Claude 桌面端'
D="$H/Library/Application Support/Claude"
if [ -d "$D" ]; then
  F=""; for k in lastKnownAccountUuid oauth:tokenCache oauth:tokenCacheV2; do grep -q "\"$k\"" "$D/config.json" 2>/dev/null && F="$F $k"; done
  show "$D" "config.json $(has "$D/config.json")；账号字段：${F:-无}"
  [ -n "$F" ] && note "桌面端 config.json 里有账号字段：$F"
else show '数据目录' 无; fi
echo

echo '## 六、设备标识（按文件名搜）'
DEV=$( { find "$CC" "$D" -maxdepth 4 \( -name 'ant-did*' -o -name 'ant-device-registry.json' \) 2>/dev/null; find "$H" -maxdepth 1 \( -name 'ant-did*' -o -name 'ant-device-registry.json' \) 2>/dev/null; } | sort -u | tr '\n' ';')
show '找到' "${DEV:-未找到}"
[ -n "$DEV" ] && note '找到设备标识文件'
echo

echo '## 七、Chrome 个人资料（每个都要清网站数据）'
UD="$H/Library/Application Support/Google/Chrome"
N=0
for p in "$UD"/Default "$UD"/Profile\ *; do [ -d "$p" ] && { show "$(basename "$p")" ''; N=$((N+1)); }; done
show '个人资料数' "$N"
echo

echo '## 八、Clash Verge Rev（只读，不显示节点和订阅地址）'
CV="$H/Library/Application Support/io.github.clash-verge-rev.clash-verge-rev"
if [ ! -d "$CV" ]; then
  show '数据目录' '未找到，可能没装 Clash Verge Rev 或用的是其他代理软件'; note '没找到 Clash Verge Rev，02 只能给原则性建议'
else
  grep -E '^(enable_tun_mode|enable_system_proxy|enable_service_mode|enable_auto_launch|enable_dns_settings):' "$CV/verge.yaml" 2>/dev/null | while read -r l; do show 'verge.yaml' "$l"; done
  G="$CV/clash-verge.yaml"
  if [ -f "$G" ]; then
    show '运行模式' "$(grep -m1 '^mode:' "$G" | sed 's/^mode:[[:space:]]*//')"
    IPV6=$(grep -m1 '^ipv6:' "$G" | sed 's/^ipv6:[[:space:]]*//'); show 'IPv6' "$IPV6"; [ "$IPV6" = true ] && note 'Clash 里 IPv6 开着'
    show 'TUN' "$(awk '/^tun:/{s=1;next} /^[^[:space:]]/{s=0} s&&/^[[:space:]]+enable:/{print $2;exit}' "$G")"
    show 'DNS 增强模式' "$(awk '/^dns:/{s=1;next} /^[^[:space:]]/{s=0} s&&/enhanced-mode:/{print $2;exit}' "$G")"
    RULES=$(awk '/^rules:/{s=1;next} /^[^[:space:]-]/{s=0} s&&/^[[:space:]]*-/{sub(/^[[:space:]]*-[[:space:]]*/,"");gsub(/"/,"");gsub(/\047/,"");print}' "$G")
    FIRST=$(echo "$RULES" | head -1); show '第一条规则' "${FIRST:-无}"
    [ "$FIRST" != 'AND,((NETWORK,UDP),(DST-PORT,443)),REJECT' ] && note '第一条规则不是 QUIC 拦截'
    MISS=""; HAVE=0
    for d in $DOMAINS; do echo "$RULES" | grep -qE "^DOMAIN(-SUFFIX)?,${d//./\\.}," && HAVE=$((HAVE+1)) || MISS="$MISS $d"; done
    show 'Claude 域名规则' "$HAVE/19 条已有"
    [ -n "$MISS" ] && { show '缺少' "$MISS"; note "Clash 规则缺少：$MISS"; }
    show 'Claude 规则指向' "$(echo "$RULES" | grep -m1 -E '^DOMAIN-SUFFIX,claude\.ai,' | cut -d, -f3)"
    M=$(echo "$RULES" | grep -E '^(MATCH|FINAL),' | tail -1); show '兜底规则' "${M:-无}"
    echo "$M" | grep -q ',DIRECT$' && note '兜底规则是 DIRECT，没匹配到的海外流量会直连'
    grep -q '直连（阻断 Claude）' "$G" && show '「直连（阻断 Claude）」保护' 已有 || show '「直连（阻断 Claude）」保护' '没有（组里选 DIRECT 时 Claude 会直连）'
  fi
fi
echo

echo '## 发现的问题（交给 AI 列方案用）'
if [ ${#FINDINGS[@]} -eq 0 ]; then echo '没有发现问题。'; else i=1; for f in "${FINDINGS[@]}"; do echo "$i. $f"; i=$((i+1)); done; fi
