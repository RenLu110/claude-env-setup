# 更新记录

## v1.0（2026-12-06）

- 第一版。对应《Claude 上手流程图》11.12 新政策优化版的第 01、02 步。
- 只读体检脚本：Windows（已实测）、macOS（未实测）。
- Clash Verge Rev 全局扩展脚本：QUIC 拦截、19 个 Claude 相关域名跟随当前代理组、DIRECT 改为「直连（阻断 Claude）」、判断不了时一律拒绝。
- 域名清单依据 Claude Code 官方网络清单核对，不收录 IP 段兜底（官方 IP 段是 Anthropic 出站用的，兜不全）、NTP 规则（NTP 不携带时区）和 datadog / sift 这类关键词规则（会误伤其他软件）。
