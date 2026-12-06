// claude-env-setup · Clash Verge Rev 全局扩展脚本
// 放在 Clash Verge Rev「订阅 → 全局扩展脚本」里，所有订阅共用，订阅更新不会冲掉。
//
// 效果：
// 1. 第一条拦截 QUIC（UDP 443），网页请求只走 TCP。
// 2. Claude 相关域名跟随「当前订阅兜底规则（MATCH）指向的代理组」，你在这个组里选哪个节点，Claude 就走哪个。
// 3. 组里的 DIRECT 改名为「直连（阻断 Claude）」：选它时普通网站照常直连，Claude 被阻断。
// 4. 节点连不上时 Claude 直接失败，不会回落到后面的直连规则。
// 5. 判断不了该走哪个组时（比如订阅没有 MATCH、组结构看不懂），Claude 一律 REJECT，宁可断网。
//
// 域名清单与 rules/claude-domains.txt 保持一致。
// 依赖 mihomo 内核的 rematch 出站和 sub-rules；内核太旧不认识时，配置会加载失败，见 references/02。

function main(config, profileName) {
  const SUFFIXES = [
    "anthropic.com", "claude.ai", "claude.com", "claude.app", "clau.de", "claude.dev",
    "claudeusercontent.com", "claudemcpclient.com", "claudemcpcontent.com",
    "hcaptcha.com",
    "intercom.io", "intercomcdn.com", "stripe.com", "stripe.network", "withpersona.com"
  ];
  const EXACT = [
    "anthropic.auth0.com", "servd-anthropic-website.b-cdn.net",
    "http-intake.logs.us5.datadoghq.com", "browser-intake-us5-datadoghq.com"
  ];
  const domains = SUFFIXES.map(d => "DOMAIN-SUFFIX," + d)
    .concat(EXACT.map(d => "DOMAIN," + d));

  const groupList = config["proxy-groups"] || [];
  const groups = new Map(groupList.map(g => [g.name, g]));
  const proxies = config.proxies || [];
  const nodes = new Map(proxies.map(p => [p.name, p]));
  const rules = config.rules || [];

  // 找 Claude 要跟随的组：优先用兜底规则（MATCH / FINAL）指向的组；没有时，订阅里只有一个手动选择组就用它。
  const tail = rules.find(r => /^(?:MATCH|FINAL),/i.test(r));
  const selectors = groupList.filter(g => g.type === "select");
  const target = tail && groups.has(tail.split(",")[1].trim())
    ? tail.split(",")[1].trim() : selectors.length === 1 ? selectors[0].name : "";

  const directOption = "直连（阻断 Claude）";
  const branch = "claude-direct-check";
  const seen = new Set();
  let needsGuard = false;
  let safe = true;

  // 把目标组（以及它嵌套的子组）里的 DIRECT 换成「直连（阻断 Claude）」，并让空组回落到 REJECT。
  function protect(name) {
    if (seen.has(name)) return;
    seen.add(name);
    const group = groups.get(name);
    if (!group) return;
    const dynamic = (group.use && group.use.length) || group["include-all"] ||
        group["include-all-proxies"] || group["include-all-providers"];
    if (dynamic) {
      const excluded = (group["exclude-type"] || "").split("|").filter(Boolean);
      group["exclude-type"] = [...new Set(excluded.concat(["Direct", "Pass", "Compatible"]))].join("|");
      // 订阅商提供的 rematch 出站可能把流量再导回直连，一并排除。
      for (const provider of Object.values(config["proxy-providers"] || {})) {
        const exclusions = (provider["exclude-type"] || "").split("|").filter(Boolean);
        provider["exclude-type"] = [...new Set(exclusions.concat(["Direct", "Pass", "Compatible", "Rematch"]))].join("|");
      }
      if ((group["include-all"] || group["include-all-proxies"]) &&
          proxies.some(node => node.type === "rematch")) safe = false;
    }
    group["empty-fallback"] = "REJECT";
    const entries = group.proxies || [];
    if (!entries.length && !dynamic) safe = false;
    if (group["default-selected"] === "DIRECT") group["default-selected"] = directOption;
    group.proxies = entries.map(entry => {
      const node = nodes.get(entry);
      if (entry === "DIRECT" || node && node.type === "direct") {
        needsGuard = true;
        return directOption;
      }
      if (entry === "PASS" || entry === "COMPATIBLE" || entry === "GLOBAL" ||
          node && ["rematch", "pass"].includes(node.type)) safe = false;
      if (!groups.has(entry) && !node && !["REJECT", "REJECT-DROP"].includes(entry)) safe = false;
      protect(entry);
      return entry;
    });
  }

  const available = groups.has(target) && !nodes.has(directOption) &&
    !groups.has(directOption) && !(config["sub-rules"] || {})[branch];
  if (available) protect(target);

  // 「直连（阻断 Claude）」：重新匹配一遍，Claude 域名拒绝，其余直连。
  if (needsGuard) {
    config.proxies = proxies.concat([{
      name: directOption, type: "rematch", "target-sub-rule": branch
    }]);
    config["sub-rules"] = Object.assign({}, config["sub-rules"], {
      [branch]: domains.map(rule => rule + ",REJECT").concat(["MATCH,DIRECT"])
    });
  }

  const action = available && safe ? target : "REJECT";
  const quic = "AND,((NETWORK,UDP),(DST-PORT,443)),REJECT";
  const route = domains.map(rule => rule + "," + action);
  // 选中的出站不支持 UDP 时，Claude 的 UDP 请求会继续往下匹配；这里再挡一次，避免落到后面的直连规则。
  const guard = action === "REJECT" ? [] : domains.map(rule => rule + ",REJECT");
  config.rules = [quic].concat(route, guard, rules.filter(rule => rule !== quic));
  return config;
}
