# SpotLite

在访达里按 ⌘F，输入文件名片段并回车。普通目录搜索当前层的可见文件，“最近使用”按访达当前列表搜索。结果面板随窗口移动和缩放，支持定位和打开文件。按 Esc 关闭面板。

## 构建

在安装了 Xcode 命令行工具的 Mac 上运行 `make`。生成的应用位于 `.build/SpotLite.app`，使用本地临时签名。构建完成后可用 `codesign --verify --strict .build/SpotLite.app` 复核。

## 本机部署

源码以仓库中的 `main.swift` 和 `Search.swift` 为准。安装位置为 `~/Applications/SpotLite.app`，应用包里的源码是构建时的副本。更新时先退出运行中的 SpotLite，再用构建产物替换应用并启动。macOS 可能要求重新授权控制访达和访问外置盘。

登录启动配置位于 `~/Library/LaunchAgents/local.spotlite.plist`。在新机器部署时，将 `local.spotlite.plist.in` 中的 `@APP_PATH@` 换成应用的绝对路径，保存到上述位置。登录时系统会通过 open -g 在后台启动应用。

## Calmmit

使用相邻的 `../calmmit` 工作树，也可以用 `CALMMIT_PATH` 指定本地路径。需要 Node.js。
运行 `make check` 检查脚本、配置、测试、构建和敏感信息。单独运行测试用 `make test`。
用 `node Scripts/calmmit.mjs commit -m "提交说明"` 执行检查并自动解析模型署名。本地提交默认关闭推送。
