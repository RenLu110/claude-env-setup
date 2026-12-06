# claude-env-setup · Claude 国内环境配置

让 AI 帮你把电脑收拾成适合长期稳定使用 Claude 的状态：

1. **清理旧账号痕迹**：定向清掉旧的登录凭据、账号字段、设备标识和中转残留，对话历史、Skills、MCP 配置一律保留。
2. **配置网络**：把 Clash Verge Rev 配成 Claude 相关域名只走你当前选中的代理节点，节点断了就断，不会回落到国内直连；拦截 QUIC，检查 DNS、IPv6 和时区。

配套《Claude 上手流程图》长图：长图讲为什么，这个 skill 负责动手。

> 以下是社区实战经验，官方没有背书。全部做到也不能保证 100% 不被封，但能把风险降到最低。清理本地数据不能解封已被封的账号。

## 怎么用

### 方式一：Codex（推荐）

1. 把这个仓库下载到本地（或 `git clone`）。
2. 把 `claude-env-setup` 文件夹复制到 Codex 的 skills 目录：
   - Windows：`C:\Users\<你的用户名>\.codex\skills\`
   - macOS：`~/.codex/skills/`
3. 新开一个 Codex 对话，说：

```
用 claude-env-setup 帮我检查并配置这台电脑的 Claude 使用环境，先做只读体检，列出要改的清单等我确认。
```

### 方式二：WorkBuddy 或其他 AI

把 `SKILL.md` 和 `references/` 里三个文件的内容整段发给它，再发上面那句话。脚本文件需要它能读到本地文件夹。

### 关于 Claude Code

已经登录 Claude 账号的 Claude Code **不适合执行清理和改网络**：它清理自己的登录信息时可能把旧状态写回去，改 Clash 重载时代理中断的那一两秒会从国内网络直连出去。用它只做只读体检，执行交给 Codex。

## 它会做什么、不会做什么

会做：

1. 先只读体检，出一份报告；
2. 列出要改的清单，**等你确认后**才动手；
3. 改之前把所有要动的文件备份到 `~/claude-env-backup/<日期时间>/`；
4. 清理和配置完逐项验收，给你一份报告和还原方法。

不会做：

1. 不会要你的密码、验证码。需要管理员权限的步骤，它会写好命令让你自己运行；
2. 不会删除对话历史、Skills、插件、MCP 配置、项目代码；
3. 不改订阅文件本身，Clash 的改动写在全局扩展脚本里；
4. 不帮你买 IP、注册账号、付款订阅，也不处理手机端。

## 支持范围（v1）

| 项目 | 支持情况 |
|---|---|
| Windows 10 / 11 | 已在真机实测只读体检和全局脚本 |
| macOS | 脚本已写好，**未在真机实测** |
| 代理软件 | Clash Verge Rev 会自动配置；其他软件只给原则性建议 |
| AI | Codex 直接装；WorkBuddy 等按方式二 |

## 目录

```
claude-env-setup/
├── SKILL.md                         总流程和铁律
├── rules/claude-domains.txt         Claude 相关域名清单（唯一真源）
├── references/
│   ├── 01-cleanup.md                清理细则
│   ├── 02-network-clash-verge.md    Clash Verge Rev 配置细则
│   └── 03-verify.md                 验收清单
└── scripts/
    ├── audit-windows.ps1            只读体检（Windows）
    ├── audit-macos.sh               只读体检（macOS）
    ├── clash-verge-global-script.js Clash Verge 全局扩展脚本
    ├── run-script.js                离线运行全局脚本
    └── test_global_script.py        离线测试；可选隔离实测
```

## 域名清单的依据

- Claude Code 官方网络清单：https://code.claude.com/docs/en/network-config
- Claude 桌面端网络清单：https://code.claude.com/docs/en/desktop
- 社区整理（逐条核对后取舍）：https://ip.net.coffee/claude/site.html

配完可以用 https://ip.net.coffee/claude/ 自查出口 IP、DNS 和 WebRTC。

## 作者

任麓 · 圆心AI

## 许可

MIT，见 [LICENSE](LICENSE)。
