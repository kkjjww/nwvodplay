# 影视播放器（NW.js）

基于 NW.js 的 Windows 桌面影视播放器。界面在 `html/index.html`，用 Alpine.js 做交互、hls.js 播 m3u8。

## 仓库里有什么

```
package.json          NW.js 应用清单，main 指向 html/index.html
html/                 应用本体
  index.html          主界面
  hls.min.js          hls.js（播放 m3u8）
  public-sources.json 片源清单
js/alpinejs.min.js    Alpine.js
build.ps1             便携包打包脚本
.gitignore            排除 NW.js 运行时二进制
```

仓库只放源码，约 530KB。**NW.js 运行时不在仓库里**（`nw.exe`、`nw.dll`、各 `*.dll`、`*.pak`、`*.dat`、`locales/` 等，合计 500MB 以上），由 `.gitignore` 排除——GitHub 单文件上限 100MB，`nw.dll` 有 292MB，本来也推不上去。

## 本地跑起来

1. 下载 NW.js **0.112.0 win-x64**（与当前运行的运行时版本一致）：

   https://dl.nwjs.io/v0.112.0/nwjs-v0.112.0-win-x64.zip

   版本列表见 https://nwjs.io/downloads/ 。normal 版就够用，SDK 版多带开发者工具，调试更方便。

2. 解压后把里面的运行时文件全部复制到本仓库根目录（和 `package.json` 同级）：`nw.exe`、`nw.dll`、`nw_elf.dll`、`node.dll`、`ffmpeg.dll`、`libEGL.dll`、`libGLESv2.dll`、`icudtl.dat`、`nw_*.pak`、`resources.pak`、`v8_context_snapshot.bin`、`vk_swiftshader.dll`、`vulkan-1.dll` 等文件，以及 `locales/`、`swiftshader/`、`Dictionaries/` 目录。源码文件已存在，复制时不要覆盖 `package.json`、`html/`、`js/`。

3. 运行：

   ```powershell
   .\nw.exe .
   ```

   或直接双击 `nw.exe`（NW.js 会读取同目录的 `package.json`）。

### 关于 ffmpeg.dll（重要）

官方发行包里的 `ffmpeg.dll` 是 Chromium 默认版，**不含 H.264/AAC 解码**，播常见 MP4 会有声无画或直接黑屏。本项目根目录的 `ffmpeg.dll` 是替换过、带专有编解码器的版本，`ffmpeg.dll.bak` 是替换前的原版备份。按上面第 2 步从官网重新拉运行时后，记得把这份 `ffmpeg.dll` 换回去。

## 打包发行

```powershell
powershell -ExecutionPolicy Bypass -File build.ps1
```

产物：`..\dist\影视播放器-win64-v<version>.zip`，版本号取自 `package.json`。

脚本做的事：复制运行时与应用文件到暂存目录 → `nw.exe` 改名为 `影视播放器.exe` → `locales/` 只保留 `zh-CN`、`en-US`（约省 121MB）→ 排除 `ffmpeg.dll.bak`、`build.ps1`、用户数据 → 自检关键文件是否齐全、发行包里是否混入 `nw.exe`、`favorites.json`、`html/downloads` → 以 UTF-8 条目名压缩。

## 数据文件

| 文件 | 是否入库 | 说明 |
| --- | --- | --- |
| `html/public-sources.json` | 是 | 片源清单，随代码维护 |
| `html/categories.json` | 是 | 分类，首次运行会自行拉取并写盘 |
| `html/favorites.json` | 是 | 收藏，属于用户数据，不打包 |
| `html/downloads/` | 否 | 离线影片下载目录，不入库也不打包 |

## 开发备忘

- 远端：`git@github.com:kkjjww/nwvodplay.git`，git 全局配了 `insteadOf`，`https://github.com/` 地址会自动改走 SSH（443 端口）；国内直连 HTTPS 会被重置
- 升级 NW.js 版本后，新解压出来的 dll/pak 会自动被 `.gitignore` 忽略，不会把仓库撑大
- 提交前确认 `git status` 里没有意外加入的二进制文件
