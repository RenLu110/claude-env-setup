# 02 网络细则：Clash Verge Rev

目标：Claude 相关的所有请求，只从用户当前选中的代理节点出去；节点断了就断，绝不回落到国内直连。

## 一、先检查基础设置（只读，发现问题列进方案）

| 项目 | 要求 | 在哪看 |
|---|---|---|
| 运行模式 | 规则模式（rule），不是全局、不是直连 | Clash Verge 首页；生成配置里的 `mode` |
| TUN 模式 | 开启 | 设置 → 系统设置 → 虚拟网卡模式；生成配置里的 `tun.enable` |
| 服务模式（Windows） | 已安装，TUN 才稳定 | 设置里「服务模式」。没装的话，安装要管理员权限，写成步骤交给用户点 |
| 系统代理 | 关闭（TUN 已经接管全部流量） | 设置 → 系统代理 |
| IPv6 | 关闭 | 设置 → Clash 设置 → IPv6；生成配置里的 `ipv6` 和 `dns.ipv6` |
| DNS | 增强模式用 `fake-ip`；检测页的 DNS 出口不能是中国 | 生成配置里的 `dns.enhanced-mode`；Clash Verge 的「DNS 覆写」开关会覆盖订阅里的 DNS 设置，注意它的实际内容 |
| 兜底规则 | 订阅规则最后一条 `MATCH` 要指向代理组，不能是 `DIRECT` | 生成配置里 `rules` 的最后一条 |
| 节点选择 | 不开自动测速切换、负载均衡；Claude 走的组不要选 DIRECT | 代理页 |

Clash Verge Rev 的数据目录：

- Windows：`%APPDATA%\io.github.clash-verge-rev.clash-verge-rev\`
- macOS：`~/Library/Application Support/io.github.clash-verge-rev.clash-verge-rev/`

其中 `clash-verge.yaml` 是实际运行的生成配置（只读参考，不要改它，改了会被覆盖），`profiles.yaml` 是订阅索引，`profiles/` 下是订阅文件、各订阅的规则扩展和全局扩展脚本。

**生成配置里有节点密码和订阅地址，读的时候只看上表这些字段，不要把节点信息、订阅链接打印给用户或写进报告。**

## 二、核心做法：全局扩展脚本

把 `scripts/clash-verge-global-script.js` 的内容放进 Clash Verge Rev 的**全局扩展脚本**。它对所有订阅生效，以后新加订阅、订阅更新都不用重配。

它做的事：

1. 第一条规则拦截 QUIC（UDP 443），让浏览器和客户端退回 TCP。原因：很多「静态住宅 IP」线路只把 TCP 转到住宅 IP，UDP 从线路服务器直接出去，会形成第二个出口。
2. `rules/claude-domains.txt` 里的 19 个域名，统一指向「当前订阅兜底规则（MATCH）指向的那个代理组」。用户在这个组里选哪个节点，Claude 就走哪个。
3. 把这个组（含嵌套子组）里的 `DIRECT` 改名为「直连（阻断 Claude）」：选它时普通网站照常直连，Claude 被阻断。
4. 判断不了该走哪个组时，Claude 全部拒绝。宁可断网，不能裸奔。

### 应用步骤

1. **找到全局扩展脚本文件**：读 `profiles.yaml`，找 `uid` 为 `Script` 的那一项，它的 `file` 字段就是全局扩展脚本（通常是 `profiles/Script.js`）。用户也可以在界面「订阅」页右上角找到「全局扩展脚本」直接编辑。
2. **确认它是空的或只有默认内容**（默认内容是一个原样返回 `config` 的 `main` 函数）。如果用户以前写过别的脚本，停下来问用户怎么合并，不要覆盖。
3. **离线测试**：`python scripts/test_global_script.py`，全部通过再继续。有 PyYAML 时，再用用户当前订阅文件跑一次 `--profile <订阅文件>`，确认 Claude 规则指向的组是对的。
4. **备份后写入**：把脚本内容写进全局扩展脚本文件（UTF-8）。
5. **清理旧规则**：各订阅的规则扩展文件里，如果以前手动加过 Claude 域名规则（比如 `DOMAIN-SUFFIX,claude.ai,某个组`），这些旧规则会和新规则重复。只删这些精确的旧行，备份后再删，其余规则不动。
6. **重载**：请用户在 Clash Verge 的「订阅」页重新点一下当前订阅（或重启 Clash Verge）。你自己也靠代理联网，重载时可能断一下，提前告诉用户。
7. **验收**：见 `03-verify.md`。

### 内核太旧时

脚本用到 mihomo 内核的 `rematch` 出站和 `sub-rules`。如果重载后订阅报错、配置加载失败：

1. 先恢复备份，保证用户能正常上网；
2. 请用户把 Clash Verge Rev 升级到最新版后重试；
3. 仍不行时退一步：在脚本里不做第 3 点（不加「直连（阻断 Claude）」），改为提醒用户「Claude 走的组永远别选 DIRECT」。这种情况在报告里写清楚。

## 三、保护的边界（必须告诉用户）

1. **节点掉线**：Claude 请求直接失败，不会回落直连。这一点规则能管住。
2. **Clash 整个退出、TUN 没开**：系统会恢复直连，规则管不到。用户要养成习惯：用 Claude 前确认 Clash 开着、TUN 开着，可以把 Clash Verge 设成开机自启。
3. **固定 IP**：规则能固定 Claude 走哪个组，但出口 IP 固不固定，取决于节点本身。换节点就换出口。

## 四、其他代理软件

本版只对 Clash Verge Rev 动手。其他软件按同样的原则给用户建议，不自动修改：

1. 第一条拦截 UDP 443；
2. Claude 域名清单写在所有规则最前面，指向代理；
3. 最后的兜底规则走代理，不是直连；
4. 开 TUN（虚拟网卡），关 IPv6，DNS 走代理；
5. Claude 走的策略组里不要选直连。
