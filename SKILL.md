---
name: claude-env-setup
description: Claude 国内使用环境的「清理 + 网络配置」一键处理：定向清理旧 Claude 账号残留（凭据、账号字段、设备标识、中转残留），把 Clash Verge Rev 配成 Claude 相关域名只走代理、节点断了也不回落直连，拦截 QUIC，检查 DNS / IPv6 / 时区，最后逐项验收。用户说「按长图 01、02 帮我配置电脑」「清理 Claude 环境」「配置 Claude 分流」「Claude 防封环境」，或点名 claude-env-setup 时使用。
---

# Claude 国内环境配置（claude-env-setup）

配套《Claude 上手流程图》长图的第 01 步（双清旧账号痕迹）和第 02 步（网络环境）。长图讲为什么，本 skill 负责动手。

## 先确认谁来执行

1. **Codex、WorkBuddy，或没有登录 Claude 的普通终端**：可以完整执行。
2. **正在运行、已登录 Claude 账号的 Claude Code**：只做第 1 阶段的只读体检，然后停下，请用户换 Codex 来执行清理和改 Clash。原因有两个：
   - 它清理自己的登录信息时，退出前可能把内存里的旧状态写回去，等于白清；
   - 改 Clash 要重载配置，代理会中断一两秒，它这时发出的请求会从国内网络直连出去。
3. 你自己也靠这台电脑的代理联网。重载 Clash 时你可能会断线，所以所有会让代理中断的操作，都放到最后一次做完，或者写成命令请用户点击执行。

## 铁律（每一条都不能跳）

1. **先只读体检，再动手。** 体检阶段不改任何文件、不改任何设置。
2. **一次问完，等用户确认。** 把要改的东西列成清单，用户回复「确认」后才执行。清单之外的东西不碰。
3. **先备份。** 备份目录：`~/claude-env-backup/<日期时间>/`。备份没完成，不改任何东西。删除一律改成「移到备份目录」，不真删。
4. **不碰密码和验证码。** 需要管理员权限的操作（比如安装 Clash Verge 服务模式），写成一条命令交给用户自己运行、自己输密码。
5. **保护清单永远不动**：对话历史（`history.jsonl`、`projects`、`sessions`、`file-history`）、Skills、插件、Hooks、MCP 配置、权限配置、项目代码和 Git 数据、其他应用和网站的数据。
6. **不改订阅文件本身。** Clash 改动写进 Clash Verge 的全局扩展脚本，订阅更新不会冲掉。
7. **改 Clash 前先校验。** 用 `scripts/test_global_script.py` 离线验证，有条件再用 Clash 核心的 `-t` 校验配置，通过了才应用。
8. **结束时给还原方法**：备份位置、还原步骤，写进最终报告。
9. **不做本 skill 范围以外的事**：不买 IP、不注册账号、不付款订阅、不处理手机端、不评价节点该买哪家。

## 流程

### 第 0 阶段：确认范围

问用户三件事（能自己查到的先查，不要问）：

1. 这次做 01（清理）、02（网络），还是两个都做；
2. 这台电脑以前登录过别的 Claude 账号、被封过吗（决定 01 要不要做全）；
3. 用的代理软件是不是 Clash Verge Rev。不是的话，02 只按 `references/02-network-clash-verge.md` 末尾的「其他代理软件」给原则性建议，不动手改。

### 第 1 阶段：只读体检

- Windows：`powershell -ExecutionPolicy Bypass -File scripts/audit-windows.ps1`
- macOS：`bash scripts/audit-macos.sh`

脚本只读、不联网，输出一份体检报告。读完报告，按下面两份细则判断哪些要处理：

- 清理：`references/01-cleanup.md`
- 网络：`references/02-network-clash-verge.md`

### 第 2 阶段：出方案，等确认

把要做的事列成编号清单，每条写清：改什么、为什么、怎么还原。明确写出「不会动的东西」。用户回复确认后再继续。

### 第 3 阶段：备份

按清单把所有要动的文件复制到备份目录，核对文件数和大小，写一份 `restore` 说明（Windows 写 `restore.ps1`，macOS 写 `restore.sh`）。

### 第 4 阶段：执行 01 清理

照 `references/01-cleanup.md` 做。开始前确认 Claude 桌面端、Claude Code 都已退出。

### 第 5 阶段：执行 02 网络

照 `references/02-network-clash-verge.md` 做。域名清单以 `rules/claude-domains.txt` 为准，全局扩展脚本用 `scripts/clash-verge-global-script.js`。

### 第 6 阶段：验收

照 `references/03-verify.md` 逐项测，每项写「通过 / 不通过 / 没法测（原因）」。不能凭配置文件推断「应该生效了」，要看实际连接。

### 第 7 阶段：汇报

最终报告包含：

1. 体检发现了什么；
2. 实际改了什么（逐条）；
3. 验收结果表；
4. 备份位置和还原方法；
5. 没做的事和原因，以及需要用户自己做的事（比如在浏览器里清网站数据、重新登录 Claude）。

## 文件说明

| 文件 | 用途 |
|---|---|
| `rules/claude-domains.txt` | Claude 相关域名清单，唯一真源 |
| `references/01-cleanup.md` | 清理细则：分系统路径、要清的字段、保护清单 |
| `references/02-network-clash-verge.md` | Clash Verge Rev 配置细则 |
| `references/03-verify.md` | 验收清单和测试方法 |
| `scripts/audit-windows.ps1` / `audit-macos.sh` | 只读体检 |
| `scripts/clash-verge-global-script.js` | Clash Verge 全局扩展脚本 |
| `scripts/test_global_script.py` | 离线测试全局脚本；可选用 Clash 核心做隔离实测 |
