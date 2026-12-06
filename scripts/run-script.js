// 离线运行全局扩展脚本：node run-script.js <脚本.js> < 配置.json > 结果.json
// 只做转换，不连接、不修改 Clash。
const fs = require("fs");
const vm = require("vm");
const script = fs.readFileSync(process.argv[2], "utf8");
const config = JSON.parse(fs.readFileSync(0, "utf8"));
const context = { config };
vm.runInNewContext(script + "\nresult = main(config, 'validation');", context);
process.stdout.write(JSON.stringify(context.result));
