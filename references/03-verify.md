# 验收清单

每一项写「通过 / 不通过 / 没法测（原因）」。只看配置文件不算验收，要看实际连接或实际页面。

## 01 清理

| # | 检查 | 怎么测 | 通过标准 |
|---|---|---|---|
| 1 | 登录凭据已清 | 再跑一次体检脚本 | 凭据文件不存在；钥匙串 / 凭据管理器里没有 Claude 相关项 |
| 2 | 账号和设备字段已清 | 体检脚本 | `~/.claude.json` 和所有备份里没有 `oauthAccount`、`userID`、`machineID` |
| 3 | 设备标识已移走 | 体检脚本 | 找不到 `ant-did`、`ant-device-registry.json`（重新登录后会生成新的，正常） |
| 4 | 中转残留已清 | 体检脚本 | 环境变量里没有指向第三方的 `ANTHROPIC_BASE_URL` 等 |
| 5 | 保护清单完好 | 对比清理前后 | `history.jsonl`、`projects/`、Skills、MCP 配置等文件数和大小不变 |
| 6 | 浏览器 | 请用户确认 | 每个 Chrome 资料都删过 claude.ai / claude.com / anthropic.com（做过 KYC 的还有 withpersona.com）的网站数据 |

## 02 网络

| # | 检查 | 怎么测 | 通过标准 |
|---|---|---|---|
| 1 | 基础设置 | 读生成配置 `clash-verge.yaml`（只看字段，不打印节点） | `mode: rule`；`tun.enable: true`；`ipv6: false` |
| 2 | 规则顺序 | 读生成配置的 `rules` | 第 1 条是 `AND,((NETWORK,UDP),(DST-PORT,443)),REJECT`；接着 19 条 Claude 域名规则，指向一个代理组 |
| 3 | 实际连接 | 用户正常打开 claude.ai，或用 Claude Code 发一句话；然后在 Clash Verge「连接」页搜 `claude`、`anthropic` | 命中第 2 条里的规则，链路是代理节点，不是 DIRECT |
| 4 | 选直连时阻断（可选） | 请用户把该组临时切到「直连（阻断 Claude）」，打开 claude.ai，再随便打开一个国内网站；测完切回 | claude.ai 打不开，国内网站正常 |
| 5 | 隔离实测（可选） | `python scripts/test_global_script.py --core <Clash Verge 安装目录下的 verge-mihomo 可执行文件>` | 三项都通过。它另起一个临时内核，不影响正在运行的 Clash |
| 6 | 检测站 | 浏览器打开 `https://ip.net.coffee/claude/` | Claude 出口 IP 不是中国大陆、香港、澳门；DNS 出口不是中国；WebRTC 无泄露 |

关于检测站的几条正常提示：

- 「时区不一致」：如果用户按长图把电脑时区设成新加坡或台北、出口在美国，这条提示是预期的取舍，不用处理。
- 「语言不一致」：中文系统都会这样，不用处理。
- 「中国出口 IP」一栏有值：说明国内网站在走直连，这是分流的正常结果。

## 报告模板

```
## 验收结果
| 项目 | 结果 | 说明 |
|---|---|---|
| 01-1 登录凭据已清 | 通过 | |
| ... | | |

## 改了什么
1. ...

## 备份和还原
备份位置：~/claude-env-backup/<日期时间>/
还原方法：...

## 需要你自己做的事
1. 在每个 Chrome 资料里删除 Claude 相关网站数据（步骤见上）
2. 重新登录 Claude
3. 以后用 Claude 前，确认 Clash 和 TUN 都开着
```
