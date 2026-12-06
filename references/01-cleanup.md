# 01 清理细则：定向清掉旧账号痕迹

目标：让这台电脑看起来像从没登录过旧账号，同时不丢用户自己的对话、配置和项目。

清本地数据**不能解封**，也不能保证消除服务端已有的关联。做之前跟用户说清楚这一点。

## 开始前

1. 退出 Claude 桌面端、Claude Code（所有终端窗口）、Chrome。还在运行的程序会把内存里的旧状态写回文件。
2. 确认备份已完成（见 SKILL.md 第 3 阶段）。
3. 下文的 `~` 指用户目录：Windows 上是 `C:\Users\<用户名>`（`%USERPROFILE%`），macOS 上是 `/Users/<用户名>`。

## 一、Claude Code（命令行）

| 对象 | 位置 | 怎么处理 |
|---|---|---|
| 登录凭据文件 | `~/.claude/.credentials.json` | 整个文件移到备份目录 |
| 钥匙串里的凭据（macOS） | 钥匙串里名为 `Claude Code-credentials` 的项目 | 写成命令交给用户执行：`security delete-generic-password -s "Claude Code-credentials"` |
| 凭据管理器（Windows） | 「凭据管理器 → Windows 凭据」里含 Claude / Anthropic 的项 | 列出名字给用户看，用户确认后用 `cmdkey /delete:<名字>` 删除 |
| 账号和设备字段 | `~/.claude.json` | **只删这几个字段**：`oauthAccount`、`userID`、`machineID`。其余字段（项目、MCP、设置）原样保留。改完校验 JSON 能正常解析 |
| 旧备份里的账号 | `~/.claude/backups/.claude.json.backup.*`，以及 `~/.claude.json.backup` | 每个文件里同样只删 `oauthAccount`、`userID`、`machineID` |
| 可再生的缓存（可选） | `~/.claude/cache`、`~/.claude/statsig`、`~/.claude/telemetry`、`~/.claude/stats-cache.json`；macOS 另有 `~/Library/Caches/claude-cli-nodejs`，Windows 另有 `%LOCALAPPDATA%\claude-cli-nodejs` | 移到备份目录，程序下次运行会重建 |

## 二、Claude 桌面端

数据目录：

- macOS：`~/Library/Application Support/Claude/`
- Windows 普通安装：`%APPDATA%\Claude\`
- Windows 应用商店版：`%LOCALAPPDATA%\Packages\Claude_*\LocalCache\Roaming\Claude\`（商店版的位置因版本而异，以体检脚本找到的为准）

| 对象 | 怎么处理 |
|---|---|
| `config.json` 里的 `lastKnownAccountUuid`、`oauth:tokenCache`、`oauth:tokenCacheV2` | 只删这几个字段，其余保留 |
| `config.json.journal` | 移到备份目录 |
| 桌面端自己的 Cookie、Local Storage | 最省事的办法：用户在桌面端里退出登录。不要直接改它的 Cookie 数据库 |
| 缓存（可选）：`Cache`、`Code Cache`、`GPUCache` 等目录，日志 `logs`、崩溃报告 `Crashpad` | 移到备份目录 |

## 三、设备标识

文件名：`ant-did`、`ant-device-registry.json`。不同版本、不同系统存放位置不一样，**按文件名在 `~/.claude`、`~/.claude.json` 同级目录和桌面端数据目录里搜**，找到再处理，找不到就在报告里写「未找到」，不要猜路径。

找到后移到备份目录。程序重启后会生成新的标识。

## 四、浏览器

Chrome 的 Cookie 数据库是加密的，不要直接改文件。请用户按下面的步骤手动做，你在旁边给出逐步指引：

1. 先列出这台电脑上所有 Chrome 个人资料（体检报告里有），**每一个资料都要做一遍**。
2. 在每个资料里打开 `chrome://settings/content/all`。
3. 搜索并删除这些网站的数据：`claude.ai`、`claude.com`、`anthropic.com`。
4. 以前做过 KYC 身份验证的，再搜 `withpersona.com` 删除。
5. 装过 Claude 浏览器扩展的：在扩展管理页移除后重新安装，扩展自己的存储就清掉了。
6. 以后建一个单独的 Chrome 个人资料，只用来登录 Claude。

## 五、中转和代理残留

以前用过第三方中转站或别人的配置，常见残留：

| 位置 | 查什么 |
|---|---|
| 环境变量（用户级、系统级） | `ANTHROPIC_BASE_URL`、`ANTHROPIC_API_KEY`、`ANTHROPIC_AUTH_TOKEN`、`HTTP_PROXY`、`HTTPS_PROXY`、`ALL_PROXY` |
| Shell 配置（macOS） | `~/.zshrc`、`~/.bashrc`、`~/.bash_profile`、`~/.zprofile` 里设置上面变量的行 |
| PowerShell 配置（Windows） | `$PROFILE` 指向的文件 |
| Claude Code 设置 | `~/.claude/settings.json` 的 `env` 里写死的中转地址或代理 |
| Git / npm | `git config --global --get http.proxy`、`npm config get proxy` |

处理原则：中转地址（`ANTHROPIC_BASE_URL` 指向第三方）和别人给的 Key 要删；用户自己有意设置的代理，问清楚再动。环境变量里的值在报告里只显示前几位，不要整串打印 Key。

## 六、保护清单（一律不动）

- 对话历史：`~/.claude/history.jsonl`、`~/.claude/projects/`、会话记录、`file-history`
- 桌面端会话：`claude-code-sessions`、`local-agent-mode-sessions`
- `~/.claude/CLAUDE.md`、Skills、插件、Hooks、Commands、Agents
- MCP 配置、权限配置（`settings.json` 里除了中转残留以外的部分）
- 项目代码、Git 数据
- 其他应用和其他网站的数据

## 七、复查

再跑一遍体检脚本，确认：

1. 凭据文件、钥匙串或凭据管理器里的 Claude 凭据都没了；
2. `~/.claude.json` 和所有备份里都没有 `oauthAccount`、`userID`、`machineID`；
3. 设备标识文件已移走；
4. 环境变量里没有中转残留；
5. 保护清单里的东西都还在（对比清理前后的文件数）。

之后请用户重新登录 Claude。新的设备标识会在首次运行时生成。
