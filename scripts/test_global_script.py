"""测试全局扩展脚本，不碰正在运行的 Clash。

用法：
  python test_global_script.py                       # 离线测试：清单一致性 + 几种典型订阅结构
  python test_global_script.py --profile 订阅.yaml    # 再用一份真实订阅文件试转换（只读，需要 PyYAML）
  python test_global_script.py --core <mihomo 路径>   # 再起一个隔离的 mihomo 内核实测（另开端口，不影响现有 Clash）

依赖：Node.js；--profile 需要 PyYAML。
"""
import argparse
import json
import socket
import socketserver
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

# 中文 Windows 下管道输出默认是 GBK，AI 读到会乱码；统一用 UTF-8。
sys.stdout.reconfigure(encoding="utf-8")
sys.stderr.reconfigure(encoding="utf-8")

HERE = Path(__file__).resolve().parent
SCRIPT = HERE / "clash-verge-global-script.js"
RUNNER = HERE / "run-script.js"
DOMAINS = HERE.parent / "rules" / "claude-domains.txt"
DIRECT_OPTION = "直连（阻断 Claude）"
QUIC = "AND,((NETWORK,UDP),(DST-PORT,443)),REJECT"


def transform(config):
    out = subprocess.run(["node", str(RUNNER), str(SCRIPT)], input=json.dumps(config).encode(),
                         capture_output=True, check=True)
    return json.loads(out.stdout)


def expected_rules():
    rules = []
    for line in DOMAINS.read_text(encoding="utf-8").splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        kind, domain = line.split(",", 1)
        rules.append(("DOMAIN-SUFFIX," if kind == "suffix" else "DOMAIN,") + domain)
    return rules


def check(name, ok):
    print(("通过  " if ok else "失败  ") + name)
    if not ok:
        raise SystemExit(1)


def offline():
    want = expected_rules()
    base = {
        "proxies": [{"name": "美国1", "type": "vless", "server": "example.com", "port": 443}],
        "rules": ["GEOIP,CN,DIRECT", "MATCH,节点选择"],
    }

    # 1. 常见结构：兜底指向一个手动选择组，组里带 DIRECT
    d = transform(dict(base, **{"proxy-groups": [{"name": "节点选择", "type": "select", "proxies": ["美国1", "DIRECT"]}]}))
    check("第一条是 QUIC 拦截", d["rules"][0] == QUIC)
    route = [r.rsplit(",", 1)[0] for r in d["rules"][1:1 + len(want)]]
    check("域名清单与 rules/claude-domains.txt 一致", sorted(route) == sorted(want) and len(route) == len(set(route)))
    check("Claude 跟随兜底组", all(r.endswith(",节点选择") for r in d["rules"][1:1 + len(want)]))
    group = d["proxy-groups"][0]
    check("组里的 DIRECT 改成「直连（阻断 Claude）」", "DIRECT" not in group["proxies"] and DIRECT_OPTION in group["proxies"])
    check("阻断分支里 Claude 拒绝、其余直连",
          d["sub-rules"]["claude-direct-check"][-1] == "MATCH,DIRECT"
          and all(r.endswith(",REJECT") for r in d["sub-rules"]["claude-direct-check"][:-1]))
    check("原有规则保留在后面", d["rules"][-2:] == base["rules"])

    # 2. 没有 MATCH，且有多个手动选择组：判断不了，Claude 一律拒绝
    d = transform({"proxies": base["proxies"], "rules": ["GEOIP,CN,DIRECT"],
                   "proxy-groups": [{"name": "A", "type": "select", "proxies": ["美国1"]},
                                    {"name": "B", "type": "select", "proxies": ["美国1"]}]})
    check("判断不了该走哪个组时，Claude 拒绝", all(r.endswith(",REJECT") for r in d["rules"][1:1 + len(want)]))

    # 3. 兜底组嵌套子组：子组里的 DIRECT 也要处理
    d = transform(dict(base, **{"proxy-groups": [
        {"name": "节点选择", "type": "select", "proxies": ["自动选择", "DIRECT"]},
        {"name": "自动选择", "type": "url-test", "proxies": ["美国1", "DIRECT"], "url": "http://www.gstatic.com/generate_204"}]}))
    check("嵌套子组里的 DIRECT 也被替换", all("DIRECT" not in g["proxies"] for g in d["proxy-groups"]))

    # 4. 重复运行不叠加
    d2 = transform(d)
    check("重复运行不会叠加出第二份规则", d2["rules"].count(QUIC) == 1)


def try_profile(path):
    import yaml
    d = transform(yaml.safe_load(Path(path).read_text(encoding="utf-8-sig")))
    tail = next((r for r in d["rules"] if r.upper().startswith(("MATCH,", "FINAL,"))), "")
    print("该订阅兜底规则：", tail or "（没有）")
    print("Claude 规则指向：", d["rules"][1].rsplit(",", 1)[1])
    print("Claude 规则数：", sum(1 for r in d["rules"] if r.endswith(",REJECT")) // 2 or len(expected_rules()))


class Origin(socketserver.BaseRequestHandler):
    def handle(self):
        self.request.settimeout(3)
        try:
            data = self.request.recv(4096)
            if data.startswith(b"CONNECT"):
                self.request.sendall(b"HTTP/1.1 200 Connection established\r\n\r\n")
                data = self.request.recv(4096)
            if data:
                self.request.sendall(b"OK")
        except OSError:
            pass


def free_port():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def probe(port, host, target):
    try:
        with socket.create_connection(("127.0.0.1", port), timeout=3) as s:
            s.sendall(f"CONNECT {host}:{target} HTTP/1.1\r\nHost: {host}:{target}\r\n\r\n".encode())
            head = b""
            while b"\r\n\r\n" not in head:
                chunk = s.recv(4096)
                if not chunk:
                    return False
                head += chunk
            if b" 200 " not in head.split(b"\r\n")[0]:
                return False
            s.sendall(b"probe")
            return s.recv(2) == b"OK"
    except OSError:
        return False


def live(core):
    """隔离实测：本机起一个假的上游，分别把组选成 DIRECT / 正常代理 / 掉线代理，看 Claude 和普通网站能不能通。"""
    with socketserver.ThreadingTCPServer(("127.0.0.1", 0), Origin) as server, tempfile.TemporaryDirectory() as tmp:
        server.daemon_threads = True
        threading.Thread(target=server.serve_forever, daemon=True).start()
        origin = server.server_address[1]
        expect = {"DIRECT": [False, True], "mock": [True, True], "offline": [False, False]}
        for selection, want in expect.items():
            port = free_port()
            cfg = transform({
                "mixed-port": port, "mode": "rule", "ipv6": False, "log-level": "warning",
                "hosts": {"claude.ai": "127.0.0.1", "ordinary.test": "127.0.0.1"},
                "proxies": [{"name": "mock", "type": "http", "server": "127.0.0.1", "port": origin},
                            {"name": "offline", "type": "http", "server": "127.0.0.1", "port": free_port()}],
                "proxy-groups": [{"name": "test", "type": "select", "proxies": [selection]}],
                "rules": ["MATCH,test"]})
            f = Path(tmp) / "config.yaml"
            f.write_text(json.dumps(cfg, ensure_ascii=False), encoding="utf-8")  # JSON 也是合法 YAML
            proc = subprocess.Popen([core, "-d", tmp, "-f", str(f)], stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
            try:
                for _ in range(80):
                    if proc.poll() is not None:
                        raise SystemExit("内核没起来，可能版本太旧不支持 rematch：\n" + proc.stdout.read().decode(errors="replace")[-1500:])
                    try:
                        with socket.create_connection(("127.0.0.1", port), timeout=.1):
                            break
                    except OSError:
                        time.sleep(.08)
                got = [probe(port, h, origin) for h in ("claude.ai", "ordinary.test")]
                label = {"DIRECT": "组选直连", "mock": "组选正常节点", "offline": "组选掉线节点"}[selection]
                check(f"{label}：Claude {'通' if want[0] else '断'}、普通网站 {'通' if want[1] else '断'}", got == want)
            finally:
                proc.terminate()
                proc.wait(timeout=5)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--profile")
    ap.add_argument("--core")
    a = ap.parse_args()
    offline()
    if a.profile:
        try_profile(a.profile)
    if a.core:
        live(a.core)
    print("全部完成")
