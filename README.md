# <img src="assets/brand/logo.png" width="48" height="48" alt="" align="absmiddle"> Spotlite

Ever searched for a file you can see right in front of you, only for Finder to come up empty? We built Spotlite after repeated Spotlight index rebuilds still missed files on an external drive. Press ⌘F in Finder to search filenames directly in the current folder, without relying on Spotlight’s index.

在访达里按 ⌘F，输入名称或路径片段并回车。普通目录递归搜索文件和文件夹，包括隐藏项，跳过应用等包的内部内容。回车时优先打开已有路径，支持绝对路径、`~/` 和相对当前目录的路径（如 `资料/报告.pdf`）。单层文件夹名加上 `/` 即可直接前往。路径不存在时继续按路径片段搜索，“最近使用” 按访达当前列表搜索。结果面板随窗口移动和缩放，支持定位和打开文件或文件夹。按 Esc 关闭面板。

## 安装

在 Mac 上登录要使用 Spotlite 的账户。首次安装需要 Xcode 命令行工具，若还没装，先执行 `xcode-select --install` 并等安装完成。

```sh
git clone https://github.com/cloydlau/spotlite.git
cd spotlite
make install
```

已经克隆过的用户直接在仓库根目录运行 `make install`。也可以把下面这句话发给 AI：

> 帮我安装 Spotlite。

安装会编译并本地签名，将应用放进 `~/Applications/Spotlite.app`，生成并加载 `~/Library/LaunchAgents/local.spotlite.plist`，立即在后台启动。全程使用当前账户。更新时再次运行 `make install` 会退出旧进程并替换应用，当前搜索面板会关闭。

### 首次使用和验证

在访达中打开一个文件夹，按 ⌘F，输入一个已知文件名片段并回车。确认面板列出预期文件。第一次使用或重新签名后，macOS 可能会请求控制访达、访问外置盘等权限，请在系统弹窗中允许所需访问。若曾拒绝，可在「系统设置 → 隐私与安全性 → 自动化」中检查 Spotlite 对访达的权限，在「文件与文件夹」中检查外置盘访问权限。

Spotlite 在后台运行，程序坞中没有常驻图标。用下面三条命令分别核对应用签名、进程路径和登录启动项：

```sh
codesign --verify --strict "$HOME/Applications/Spotlite.app"
pgrep -fl '/Spotlite.app/Contents/MacOS/Spotlite$'
launchctl print "gui/$(id -u)/local.spotlite"
```

签名验证成功时通常没有输出。登录任务通过 `open -g` 启动应用后就会退出，因此任务显示 `not running` 时，以进程路径判断应用是否运行。若快捷键仍触发访达自带搜索，请检查是否有其他工具占用 ⌘F。

### 卸载

```sh
launchctl bootout "gui/$(id -u)/local.spotlite"
```

在「活动监视器」中退出 Spotlite，再用访达将上述应用和登录启动项移到废纸篓。

## 开发

`make build` 只构建到 `.build/Spotlite.app`。源码为 `main.swift` 和 `Search.swift`，登录启动模板为 `local.spotlite.plist.in`。运行 `make test` 验证文件名匹配和面板布局。`make test-install` 在临时用户目录模拟登录服务和进程，验证安装、升级与失败回退。

### 维护者检查与提交

仅维护者的检查与提交流程使用相邻的 `../calmmit` 工作树，也可以用 `CALMMIT_PATH` 指定本地路径。需要 Node.js。
运行 `make check` 检查脚本、配置、测试、构建和敏感信息。单独运行测试用 `make test`。
用 `node Scripts/calmmit.mjs commit -m "提交说明"` 执行检查并自动解析模型署名。提交和推送前检查通过后，Calmmit 会自动推送到远端。

聚合开发面板启用后，`spotlite` 使用共享监听器检查、提交并推送变更，`spotlite:mac` 显示本机应用启动情况。也可在仓库根目录单独运行 `node Scripts/calmmit.mjs watch`。需要更新已安装的应用时运行 `make install`。
