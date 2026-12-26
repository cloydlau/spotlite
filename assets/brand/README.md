# SpotLite 品牌资源

正式标志「文件夹放大镜」以蓝色文件夹作为放大镜的镜片。

- `logo.png` 是选定的透明 PNG 原图（1254 × 1254）。官网和 macOS 图标均以此为源。
- `logo.prompt.txt` 保存内置 imagegen 生成这版标志时的提示词。生成时参考了 macOS Spotlight 的应用图标。
- `app-icon-macos.icns` 是 macOS 导出文件，包含 16、32、128、256、512 点的标准及 Retina 版本。

更新主图后在仓库根目录运行 `bash Scripts/build-icon.sh` 重新导出，再运行 `make build` 检查打包及签名。官网通过 `limphase-website` 中的 `pnpm sync:assets` 同步主图。
