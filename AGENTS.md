# Agent notes

## 在新 Mac 上安装 SpotLite

用户要求安装或更新时，直接执行以下流程。安装仅使用本仓库和 macOS 自带工具、Xcode 命令行工具。下方共享开发约定仅适用于修改代码，单独克隆本仓库即可安装。

1. 确认在目标用户的 Mac 图形登录会话中操作。检查 `xcrun --find swiftc` 和 `xcrun --sdk macosx --show-sdk-path`。缺少工具时运行 `xcode-select --install`，等用户完成系统安装后继续。
2. 在仓库根目录运行 `make install`。如果连 make 都不可用，先完成上一步。使用当前用户，避免 sudo。脚本会替换本机已安装的 SpotLite 并重启它。无需手工修改 plist、安装 Node.js 或克隆其他仓库。
3. 每次安装或更新后，主动按 README 核验签名、进程路径和登录启动项。有前台操作授权时，在访达中按 ⌘F 搜索已知文件，核对命中结果。系统权限弹窗由用户决定。报告实测结果，只有快捷键验证受阻时才说明阻塞原因和手动验证步骤。
4. 更新沿用同一命令。故障定位及卸载见 [README](README.md#安装)。

<!-- calmmit:agents:start sha256=999991842f72e6a33393720385570fa40538f51681837806ddaa2efc93322644 -->

## Calmmit 约定引用

开始任务前，请阅读并遵守 [Calmmit AGENTS.md](../calmmit/AGENTS.md) 中适用于本仓库的约定；业务命令使用本仓库已有的 Calmmit 入口。无法读取原文时请明确说明，不推测其内容。
<!-- calmmit:agents:end -->
