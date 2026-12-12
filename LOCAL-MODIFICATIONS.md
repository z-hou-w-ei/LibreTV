# LibreTV 本地个性化修改记录（LOCAL-MODIFICATIONS.md）

> **用途**：记录 2026-10-20 在本机部署 LibreTV 时做的全部个性化修改，作为升级/更新（git pull）后重新应用补丁、排查功能丢失的对照清单。
> 项目来源：https://github.com/LibreSpark/LibreTV ｜ 本地版本：**v2.24.3**（2026-12-12 从 v2.19.5 升级）｜ 部署目录：`C:\Hack APP\LibreTV`
>
> **🌐 本机个性化修改的公开备份（GitHub fork）**：https://github.com/z-hou-w-ei/LibreTV
> 本地已配置两个远程仓库：`origin` = 上游 LibreSpark/LibreTV（拉取更新用）、`fork` = 本 fork（推送本地修改用）。同步上游的完整流程见 §5。

---

## 1. 修改总览

| 文件 | 类型 | 修改内容 | `git pull` 后状态 |
|---|---|---|---|
| `src/lib/api-guard.ts` | 源码补丁 | 无密码时 API 完全免鉴权 | ⚠️ 可能冲突，需重新应用 |
| `src/app/api/status/route.ts` | 源码补丁 | 无密码时 `verified=true` | ⚠️ 可能冲突，需重新应用 |
| `src/components/auth.tsx` | 源码补丁 | 前端永不弹登录/配置密码框 | ⚠️ 可能冲突，需重新应用 |
| `src/lib/proxy-handlers.ts` | 源码补丁 | 流代理 m3u8 读取防崩溃（客户端断开不击穿进程） | ⚠️ 可能冲突，需重新应用 |
| `src/app/api/live/probe/route.ts` | 源码补丁 | 直播测活 m3u8 读取防崩溃 | ⚠️ 可能冲突，需重新应用 |
| `src/components/live-channel-list.tsx` | 源码补丁 | ~~直播分组标签条改为自动换行（保留并排标签条）~~ **上游 2.23.x 已改为纵向折叠手风琴（分组全列表可见、可键盘导航、虚拟滚动），效果等价且更好，本地补丁在 2.24.3 升级时移除** | ✅ 已由上游实现，无需再打 |
| `src/components/live-player.tsx` | 源码补丁 | 直播换台复用同一 video 元素切换源、不重建播放器（保持 Edge 画中画不暂停，详见 §2.5） | ⚠️ 可能冲突，需重新应用 |
| `src/lib/handoff.ts` | 新增文件 | 设备间「流转」类型 + 设备标识/名称探测 + 续播链接拼装（详见 §4.5） | ✅ 上游无此文件，保留 |
| `src/app/api/handoff/route.ts` | 新增路由 | 流转状态交换接口（内存态，`push`/`claim`/`cancel`） | ✅ 上游无此路由，保留 |
| `src/components/handoff-banner.tsx` | 新增组件 | 全站常驻续播提示条（4 秒轮询） | ✅ 上游无此组件，保留 |
| `src/components/providers.tsx` | 源码补丁 | 挂载 `<HandoffBanner />` | ⚠️ 可能冲突，需重新应用 |
| `src/components/icon.tsx` | 源码补丁 | 新增 `cast` 图标 | ⚠️ 可能冲突，需重新应用 |
| `src/app/watch/page.tsx` | 源码补丁 | 顶栏「流转到其他设备」按钮 + 支持 `sourceName` 参数 | ⚠️ 可能冲突，需重新应用 |
| `src/app/api/search/route.test.ts` | 测试补丁 | 断言从「未配置密码返回 503」改为 200，与免登录补丁对齐（否则 CI 必红，详见 §2.1 末尾） | ⚠️ 可能冲突，需重新应用 |
| `stress_abort_test.py` | 新增文件 | 客户端中断回归压测脚本 | ✅ 未跟踪文件，保留 |
| `.env` | 本地配置 | 免登录 + 8 点播源 + 2 直播源 + 超时参数 | ✅ 已被 `.gitignore` 排除，不受影响 |
| `public/intl.m3u` | 新增文件 | 本地国际精选直播源（6 频道） | ✅ 未跟踪文件，保留 |
| `start-LibreTV.ps1` | 新增脚本 | 自动启动服务 → 开 Edge 窗口 → 全窗关闭才停服；**相对路径 + 优先用目录内捆绑 node.exe**（便携分发，详见 §2.6） | ✅ 未跟踪文件，保留 |
| `LibreTV.bat` | 新增脚本 | 桌面双击入口（隐藏窗口运行 ps1，相对路径） | ✅ 未跟踪文件，保留 |
| `stop-service.bat` | 新增脚本 | 手动停止服务（备用） | ✅ 未跟踪文件，保留 |
| `tray-LibreTV.ps1` | 新增脚本 | **系统托盘常驻启动器**：托盘图标 + 右键菜单（打开 / 复制手机地址 / 开机自启开关 / 重启服务 / 看日志 / 退出），内置看门狗每 10 秒探活，详见 §4.4 | ✅ 未跟踪文件，保留 |
| `LibreTV-Tray.bat` | 新增脚本 | 托盘入口（GBK 编码，调 `wscript.exe` 拉起 vbs） | ✅ 未跟踪文件，保留 |
| `tray-LibreTV.vbs` | 新增脚本 | 无窗口拉起 `tray-LibreTV.ps1`（`WindowStyle Hidden`） | ✅ 未跟踪文件，保留 |
| 桌面 `LibreTV.lnk` | 系统快捷方式 | 指向 `wscript.exe "…\tray-LibreTV.vbs"`，图标 `public/favicon.ico`，双击无黑框、直接进托盘 | ✅ 位于桌面，不受影响 |
| `.next/`（构建产物） | 生成 | `npm run build` 产出 | ✅ 已被 `.gitignore` 排除 |

---

## 2. 源码补丁（免登录 + 画中画保持）

### 2.1 `src/lib/api-guard.ts` — API 守卫放行

修改后 `guardRequest` 在未配置密码时直接放行：

```ts
export function guardRequest(req: Request): NextResponse | null {
  if (!isPasswordConfigured()) {
    return null;                       // ← 本地补丁：无密码完全开放
  }
  if (!sessionFromCookieHeader(req.headers.get('cookie'))) {
    return NextResponse.json({ error: '未登录' }, { status: 401 });
  }
  return null;
}
```

**连带影响：上游有 1 条测试会因此必红**（`src/app/api/search/route.test.ts` 里「未配置密码返回 503」那条），所以同目录的测试断言也一并改成 200 并注明原因。不这么改的话 GitHub Actions 每次 push 都会 `All jobs have failed`（Node 22/24/26 三个矩阵全红，失败步骤只有 `Unit tests`），真正的回归反而被噪声盖住。

### 2.2 `src/app/api/status/route.ts` — 状态接口始终已验证

修改后客户端拿到的 `verified` 在无密码模式下恒为 `true`：

```ts
const passwordRequired = isPasswordConfigured();
// 本地补丁：无密码模式（PASSWORD 未设置）下视为始终已验证，前端不弹登录框
const verified = passwordRequired ? sessionFromCookieHeader(req.headers.get('cookie')) : true;
```

### 2.3 `src/components/auth.tsx` — 前端不弹登录/配置框

修改 `AuthProvider` 内 `/api/status` 回调：`setSetupRequired(false)` 硬编码为恒 `false`：

```tsx
.then((s) => {
  if (cancelled) return;
  setVerified(s.verified);
  // 本地补丁：无密码部署模式，不要求配置密码，也不弹登录/设置框
  setSetupRequired(false);
  setVersion(s.version);
  setChecked(true);
})
```

> 配套约定：`.env` **不设置 `PASSWORD`**。一旦将来在 `.env` 里加了 `PASSWORD`，补丁 2.1/2.2 会自动回到"需登录"模式（`isPasswordConfigured()` 变为 true），行为可预期。

### 2.4 稳定性加固（客户端中断不崩溃 + 服务自动重启）—— 2026-10-20 追加

**问题现象**：使用中操作几步后出现"网络请求失败"，再操作或返回主页提示"无法访问、拒绝连接"（服务进程消失，`server.log.err` 无任何错误）。

**根因**：直播/点播 HLS 流代理 `src/lib/proxy-handlers.ts` 的 m3u8 分支中 `await response.text()` 为**裸调用**（无 try/catch）。用户在流请求传输完成前切台/关页/返回时，服务端 abort 上游连接导致该 promise 以 rejection 结束——Node 对未捕获 rejection 默认直接终止整个进程，且不写任何日志。

**修改**：
1. `src/lib/proxy-handlers.ts` — 两处（`handleProxyRequest` 点播代理、`handleLiveStreamRequest` 直播代理）m3u8 读取包 try/catch，中断时返回 `499`（不抛出、不击穿进程）。
2. `src/app/api/live/probe/route.ts` — `fetchHeadersOnly` 的 m3u8 读取同样加 try/catch（中断按该频道本次探测失败处理）。
3. `start-LibreTV.ps1` — 守护循环重构：**窗口未出现时保持服务运行并持续检测（绝不误停）；有窗口时服务崩溃自动重启（watchdog）；仅当"窗口曾出现且全部关闭"才停服**。窗口打开改为最多重试 3 次。

**验证**（压测脚本 `stress_abort_test.py`）：
- 20 轮 m3u8 manifest 强制中断 + 10 并发流中断 → 服务全程存活；
- 杀掉 node 服务模拟崩溃 → 启动器 20 秒内自动重启；
- 全部 LibreTV 窗口关闭 → 服务正确停止。

### 2.5 画中画保持修复（Edge PiP 不暂停）—— 2026-10-20 追加

**问题现象**：直播播放中使用 Edge 画中画（小窗）后，回到 LibreTV 页面换台/操作，小窗播放会暂停。

**根因**：`src/components/live-player.tsx` 原实现把 `url` 放进播放器创建 effect 的依赖数组——换台（url 变化）时整个播放器 `art.destroy()` 并**新建 video 元素**。浏览器画中画跟随的是原 video 元素，元素被销毁后 PiP 即退出/暂停。

**修复**：直播播放器改为与点播播放器一致的设计——ArtPlayer 实例**只在挂载时创建一次**，换台只切换 HLS/FLV/原生源、复用同一 `<video>` 元素，绝不销毁重建；仅手动"重新加载"（错误恢复）允许重建实例：
1. 创建 effect 依赖数组去掉 `url`（保留 `retryNonce` / 换台回调）；
2. 新增 `switchSource(targetUrl)`：重置播放状态 → `cleanupEngines()`（只销毁 hls/mpegts 引擎）→ 按引擎分发 `setupHls/setupFlv/setupNative` 复用 `art.video`；
3. 新增 `[url]` effect 调用 `switchSourceRef.current?.(url)`（跳过首次挂载）；
4. 各引擎的"直连失败回退代理/原生"统一改用 `fallbackUrl` 参数（基于本次目标地址，而非闭包里的旧 prop）。

**验证**：浏览器实测换台（CCTV13 → CCTV15）——video 元素标记保持不变（同一 DOM 节点未重建）、新频道正常起播（paused=false）。点播播放器（player-shell.tsx）原本就是"只切源不重建"设计，无需改动。

### 2.6 便携单文件安装包（LibreTV-Setup.exe）—— 2026-10-20 追加

**目标**：把整个 LibreTV 打成单文件安装程序，拷贝到其他电脑双击 → 选择目录 → 自动创建桌面 Edge 入口，开箱即用（不依赖目标机器安装 Node.js）。

**实现**：
1. **捆绑运行时**：打包 `node.exe`（Windows x64 官方版）到安装目录；`start-LibreTV.ps1` 的 `Start-LibreTVService` 优先使用 `{安装目录}\node.exe`，找不到才回退系统 PATH 的 node。
2. **相对路径化**：`LibreTV.bat` 的 `cd /d "%~dp0"`、`start-LibreTV.ps1` 的 `$AppDir = $PSScriptRoot`——安装/移动到任意目录都能运行（不再硬编码 `C:\Hack APP\LibreTV`）。
3. **Inno Setup 6 编译**（`LibreTV-installer.iss`）：lzma2 最大压缩，683 MB 源 → **99 MB 单文件**；默认目录 `%LOCALAPPDATA%\Programs\LibreTV`（免管理员权限、可写日志），向导可自选目录；可选创建桌面/开始菜单快捷方式（图标 `public/favicon.ico`，指向 `LibreTV.bat`）；安装完成可选立即启动。

**重新打包方法**（源目录更新后）：
```powershell
# 1. 把最新 node.exe 复制进源目录（仅打包用，打包后可删除）
Copy-Item "C:\Program Files\nodejs\node.exe" "C:\Hack APP\LibreTV\node.exe"
# 2. 编译
& "C:\Users\Administrator\AppData\Local\Programs\Inno Setup 6\ISCC.exe" "C:\Hack APP\LibreTV-installer.iss"
# 3. 删除打包用的 node.exe（避免进 git）
Remove-Item "C:\Hack APP\LibreTV\node.exe"
```
（`.env`、`public/`、直播本地化文件均随包携带；`.git` 与日志已排除。）

**验证记录**（模拟"拷到其他电脑"）：静默安装到 `C:\Hack APP\TestInstall` → 内容完整（node.exe/.next/node_modules/.env/脚本/桌面快捷方式）→ 双击 `LibreTV.bat` 启动：捆绑 node 起服务（status 200）、直播解析 368 频道 / 6 分组、Edge 窗口出现 → 关闭全部 LibreTV 窗口 → 2 秒内服务停止、node 与守护进程全部退出。测试安装已卸载、原桌面快捷方式已恢复指向 `C:\Hack APP\LibreTV`。

### 2.7 升级到上游 v2.24.3（2026-12-12）—— 合并记录

v2.19.5 → v2.24.3 跨 5 个小版本、约 60 个上游提交。用 `git rebase origin/main` 把 10 个本地提交整体移到上游最新之上，只有 3 处冲突：

| 冲突文件 | 原因 | 处理 |
|---|---|---|
| `package-lock.json` | 上游新增依赖 `undici`（SSRF 防护改用自带 dispatcher） | 取上游版本，`npm install` 重新对齐 |
| `src/components/live-channel-list.tsx` | 上游把分组标签条重做成**纵向折叠手风琴**（a764769 / ba69f87），与本地"并排标签条"补丁正面冲突 | 取上游实现、删除本地标签条。上游方案同样满足"全部分组一次可见"，且额外支持键盘导航与虚拟滚动，本地补丁正式退役 |
| `src/components/live-player.tsx` | 两侧都在播放器销毁的 cleanup 里加语句 | 两边都保留：`volumeBoostRef.dispose()` + `switchSourceRef.current = null` |

升级后上游带来的主要新能力（无需额外配置，已生效）：片头/中段/片尾标记与自动跳过、倍速跨集保持、音量增强 1.8×（默认关）、移动端布局重做、订阅自定义刷新周期、TVBox 配置导入导出、SSRF 防线加固、豆瓣推荐栏目自定义与滚动加载。

**升级后校验结果**：

| 检查项 | 结果 |
|---|---|
| `npm run build` | ✅ 通过（20 个静态页，首屏共享 103 kB） |
| `npm run typecheck` | ✅ 0 错误 |
| `npm run lint` | ✅ 0 错误（`live-player.tsx` 有 2 条 unused eslint-disable 警告） |
| `npm test` | ⚠️ 678 通过 / **1 失败**：`src/app/api/search/route.test.ts` 断言"未设密码时搜索返回 503"，与本地"无密码全开放"补丁（§2.1）冲突，属预期差异，勿按上游断言改回 |
| `/api/status` | ✅ `passwordRequired=false`、`verified=true`、`version=2.24.3`、点播源 8、直播源 2 |
| 首页 / 直播页 | ✅ 均 200 |
| 直播源解析 | ✅ `cntv-v4.m3u` 368 频道、6 分组（地方/电影/剧集/卫视/央视/专题） |
| 客户端中断压测 | ✅ `stress_abort_test.py` 全通过（20 轮 m3u8 中断 + 并发中断，服务全程存活）→ §2.4 补丁在 undici 新链路上依然有效 |
| 免登录搜索 | ✅ 接口 200（无 401/503）。**但 8 个采集站当前在本机网络被 DNS 污染**（`ffzyapi.com`/`bfzyapi.com` 等解析到 Facebook/Twitter 段 IP，TCP 443 不通），返回 0 结果属网络侧问题，与本次升级无关 |

升级前完整备份：`C:\Hack APP\LibreTV-backup-20261212\`（源码 + `.env` + 脚本 + m3u，约 0.36 MB），git 侧另有分支 `backup-before-update-20261212` 指向升级前状态。

---

## 3. `.env` 配置（已被 .gitignore 排除，pull 不影响）

当前完整内容（2026-10-20）：

```ini
# 无密码模式：不设置 PASSWORD，站点免登录直接使用（已打补丁支持）
REQUEST_TIMEOUT=20000
MAX_RETRIES=2
SEARCH_SOURCE_TIMEOUT_MS=30000
SEARCH_MAX_PAGES=5
# 允许直播流代理访问内网/保留地址（自建 IPTV 源场景）
LIVE_ALLOW_PRIVATE=1

# 预置点播源（Apple CMS 采集站，8 个均实测可用）
DEFAULT_SOURCES=[{"name":"非凡资源","url":"https://cj.ffzyapi.com/api.php/provide/vod"},{"name":"暴风资源","url":"https://bfzyapi.com/api.php/provide/vod"},{"name":"量子资源","url":"https://cj.lziapi.com/api.php/provide/vod"},{"name":"光速资源","url":"https://api.guangsuapi.com/api.php/provide/vod"},{"name":"红牛资源","url":"https://www.hongniuzy2.com/api.php/provide/vod"},{"name":"极速资源","url":"https://jszyapi.com/api.php/provide/vod"},{"name":"电影天堂","url":"http://caiji.dyttzyapi.com/api.php/provide/vod"},{"name":"百度资源","url":"https://api.apibdzy.com/api.php/provide/vod"}]

# 预置直播源（M3U 订阅，已实测）
DEFAULT_LIVE_SOURCES=[{"name":"央视卫视·IPv4","url":"http://localhost:8080/cntv-v4.m3u","epg":"https://11.112114.xyz/pp.xml"},{"name":"国际新闻·精选","url":"http://localhost:8080/intl.m3u"}]
```

要点：
- 直播源 ① 央视卫视·IPv4：**本地文件** `public/cntv-v4.m3u`（peterhchina CNTV-V4 列表本地化，368 频道：CCTV 全套、CGTN 多语、各卫视）。**不用远程 GitHub 地址的原因**：FastGithub 劫持 GitHub 域后，Node 服务端 fetch 因 TLS 证书校验失败返回 502，订阅拉取报失败；本地文件不依赖任何外网域，永不 502。频道流地址失效时重新下载：`curl -sk -o public/cntv-v4.m3u https://raw.githubusercontent.com/peterhchina/iptv/master/CNTV-V4.m3u`。
- 直播源 ② 国际新闻·精选：指向**本地文件** `public/intl.m3u`（见下），URL 中的端口必须与启动端口（8080）一致。

---

## 4. 新增文件

### 4.1 `public/cntv-v4.m3u` — 央视卫视直播源（本地化，368 频道）

peterhchina 的 CNTV-V4 IPv4 列表，已下载为本地文件（原因见 §3：GitHub 远程地址在 FastGithub 环境下服务端 502）。覆盖 CCTV 全套、CGTN 多语种、各省卫视，抽样实测可播率 28/30。
**更新方法**（流地址失效时）：
```powershell
curl.exe -sk -o "C:\Hack APP\LibreTV\public\cntv-v4.m3u" "https://raw.githubusercontent.com/peterhchina/iptv/master/CNTV-V4.m3u"
```

**频道分组**：LibreTV 的 m3u 解析器优先读取 `#EXTINF` 行内的 `group-title` 属性（`#EXTGRP` 行会被忽略，属性缺失时才生效）。原列表自带 4 组（央视频道/卫视频道/电影频道/地方频道），我用 `re-group.py` 按频道名规则改写为 6 个更具体的分组（368 频道，组名不带重复的"频道"字样）：
| 分组 | 数量 | 识别规则 |
|---|---|---|
| 央视 | 16 | 频道名以 CCTV / CGTN 开头 |
| 卫视 | 26 | 频道名含"卫视" |
| 地方 | 242 | 含省市台特征词（综合/新闻/科教/经视/电视台等） |
| 电影 | 41 | 原属电影组且频道名含"电影" |
| 剧集 | 39 | 原属电影组的影视剧作品（西游记、倚天屠龙记等） |
| 专题 | 4 | 其余（兵器科技、熊猫直播、风云剧场等） |

如需重新分组，修改 `re-group.py` 的分类规则后执行 `python re-group.py`（会同步清除无效的 #EXTGRP 行，并对旧版"X频道"组名自动映射，可重复运行）。

### 4.2 `public/intl.m3u` — 国际新闻精选直播源（6 频道）

实测当前联通宽带上可直连播放；更新项目时**不要删除此文件**：

| 频道 | URL |
|---|---|
| BBC World News | `http://cdns.jp-primehome.com:8000/zhongying/live/playlist.m3u8?cid=cs15` |
| CNN International | `https://turnerlive.warnermediacdn.com/hls/live/586495/cnngo/cnn_slate/VIDEO_0_3564000.m3u8` |
| Fox News Now | `https://fox-foxnewsnow-samsungus.amagi.tv/playlist720p.m3u8` |
| CNA | `https://d2e1asnsl7br7b.cloudfront.net/7782e205e72f43aeb4a48ec97f66ebbe/index_5.m3u8` |
| RT News | `https://rt-glb.rttv.com/dvr/rtnews/playlist_4500Kb.m3u8` |
| RT Documentary | `https://rt-rtd.rttv.com/live/rtdoc/playlist_4500Kb.m3u8` |

> 已验证不可用（无需再试）：半岛、NHK、DW、彭博、CNBC、fanmingming IPv6 列表（本机无公网 IPv6）、移动组播 2409: 段、yanggather 整列表（响应超 40s 导致代理 502）。

### 4.2 启动/停止脚本（3 个，位于项目根目录）

- **`LibreTV.bat`** —— 桌面双击入口：`cd /d "C:\Hack APP\LibreTV"` 后以隐藏窗口运行 `start-LibreTV.ps1`。
- **`start-LibreTV.ps1`** —— 核心启动器，流程：
  1. 检查 8080 端口，未监听则用 `node node_modules\next\dist\bin\next start -p 8080` 后台启动服务（日志 `server.log` / `server.log.err`），轮询 `/api/status` 直到就绪；
  2. 以 `msedge --app=http://localhost:8080` 打开 Edge 应用窗口；
  3. 用 **Win32 `EnumWindows` API 枚举所有可见顶层窗口，按标题含 `LibreTV` 收集窗口句柄**（不依赖进程数，Edge 常驻附加模式下也能正确识别多窗口）；
  4. 轮询直到 LibreTV 窗口**全部关闭**才停止服务。
  > ⚠️ 脚本必须保持 **纯 ASCII 内容**（PowerShell 5.1 对无 BOM 的 UTF-8 中文按 GBK 解析会直接报语法错误）。
- **`stop-service.bat`** —— 手动停止服务（备用）：按 8080 监听 PID `Stop-Process -Force`。

### 4.3 桌面快捷方式（已改为托盘入口）

`C:\Users\Administrator\Desktop\LibreTV.lnk`：
- Target：`C:\Windows\System32\wscript.exe`
- Arguments：`"C:\Hack APP\LibreTV\tray-LibreTV.vbs"`
- WorkingDirectory：`C:\Hack APP\LibreTV`
- Icon：`C:\Hack APP\LibreTV\public\favicon.ico`

> 走 `wscript.exe → vbs → powershell -WindowStyle Hidden` 这条链，双击时**不会闪黑框**，直接落进托盘。
> 旧的窗口版入口 `LibreTV.bat` 保留作备用（想要「一开就是 Edge 窗口、关窗即停服」的旧行为时用它）。

### 4.4 系统托盘常驻 + 开机自启（2026-12-12 追加）

**用途**：把 LibreTV 变成后台常驻服务，不用一直挂着 Edge 窗口；手机在同局域网随时可访问。

**文件三件套**
| 文件 | 作用 |
|---|---|
| `LibreTV-Tray.bat` | 唯一入口（桌面快捷方式与开机自启都指向它），仅调 `wscript.exe tray-LibreTV.vbs` |
| `tray-LibreTV.vbs` | `WScript.Shell.Run` + windowStyle `0`，无窗口拉起 ps1 |
| `tray-LibreTV.ps1` | 真正的托盘程序（WinForms `NotifyIcon` + `ContextMenuStrip`），UTF-8 **带 BOM** + CRLF |

**托盘右键菜单**
| 菜单项 | 行为 |
|---|---|
| 打开 LibreTV | 默认浏览器打开 `http://localhost:8080` |
| 复制手机访问地址 | 把 `http://<本机局域网IP>:8080` 写进剪贴板（托盘气泡里也会显示该地址） |
| 设置 ▸ 开机自动启动 | 勾选即写 `HKCU\Software\Microsoft\Windows\CurrentVersion\Run` 下值名 `LibreTV`，值 `"C:\Hack APP\LibreTV\LibreTV-Tray.bat"`；取消勾选即删除该值。**当前用户级，不需要管理员** |
| 重启服务 | 停掉 8080 上的 node 再重新拉起 |
| 查看运行日志 | 用记事本打开 `tray.log` |
| 退出（停止服务） | 销毁托盘图标 + 停掉 node |

**关键实现**
- **单实例**：`Local\LibreTVTray` 互斥体，重复双击直接退出（不会出现两个图标）。
- **看门狗**：`DoEvents` 200 ms 消息循环，每 10 秒 `Get-NetTCPConnection -LocalPort 8080 -State Listen` 探活，掉线自动重启，连续 3 次失败弹气泡提示。
- **node 定位顺序**：`安装目录\node.exe`（便携包）→ `%ProgramFiles%\nodejs\node.exe` → `PATH` 里的 `node`。**必须显式优先系统 node，否则在受限 PATH 下可能抓到别的运行时**。
- **日志**：`tray.log`（启动/停止/自启开关/看门狗重启都留痕）。

**命令行模式（便于脚本或排查，不开托盘）**
```powershell
$ps  = 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe'
$s   = 'C:\Hack APP\LibreTV\tray-LibreTV.ps1'
& $ps -NoProfile -ExecutionPolicy Bypass -File $s -Status            # Port8080=<pid>  AutoStart=On/Off  LanUrl=<地址>
& $ps -NoProfile -ExecutionPolicy Bypass -File $s -AutoStart On      # 开启开机自启（另有 Off / Query）
& $ps -NoProfile -ExecutionPolicy Bypass -File $s -Stop              # 结束托盘 + 停止服务
```

> ⚠️ 三个新文件的编码是硬约束：`tray-LibreTV.ps1` 必须 **UTF-8 带 BOM + CRLF**（PS 5.1 否则按 GBK 解析中文报语法错）；`.bat` / `.vbs` 必须 **GBK(936) + CRLF**（中文注释不乱码）。改动后用
> `[System.Management.Automation.Language.Parser]::ParseFile()` 校验 errors=0 再上线。

---

### 4.5 设备间「流转」续播（2026-12-12 追加）

**用途**：手机看一半想换到电脑（或反向），不用记进度、不用手动找片源——点一下「流转到其他设备」，另一台设备上打开的 LibreTV 会弹出提示条，点一下就从同一秒接着播。

**交互流程**
1. 播放页顶栏 → 点 **流转到其他设备**（投屏图标）：把 `片名 + 播放地址 + 源信息 + 当前进度` POST 到服务端，**本机自动暂停**（避免两边进度越走越远）。
2. 同一台电脑上跑着的 LibreTV 服务里，其他设备（手机/平板/另一台电脑）**任意页面**都会在 ≤4 秒内弹出提示条：「手机正在播放 · 已看 N% / 片名 / 03:12 / 40:00」。
3. 点 **在这台电脑上继续** → 跳转 `/watch?...&position=195`，播放器按 `position` 精确续播；点「忽略 / 关闭」则这条不再提示。

**新增文件**
| 文件 | 作用 |
|---|---|
| `src/lib/handoff.ts` | `HandoffState` 类型、`HANDOFF_TTL_MS`（30 分钟）、`readHandoffDeviceId()`（localStorage 键 `libretv-handoff-device`，无则生成）、`detectHandoffDeviceLabel()`（UA 判手机/平板/电脑）、`buildHandoffWatchPath()`（拼 `/watch` + `position`） |
| `src/app/api/handoff/route.ts` | `GET ?deviceId=` 取待续播状态；`POST {action: push｜claim｜cancel}`；内存态 `latest` + `claimed` Set；带 `guardRequest` 与 `Cache-Control: no-store` |
| `src/components/handoff-banner.tsx` | 全站常驻提示条，4 秒轮询 + 页面回到前台立即补一次 |

**改动文件**
- `src/components/providers.tsx`：在 `<GlobalDownloadManager />` 旁挂 `<HandoffBanner />`（`/watch` 不渲染 Header，必须挂在 Providers 层才全站生效）。
- `src/components/icon.tsx`：`IconName` 加 `cast`，`PATHS` 加投屏图标。
- `src/app/watch/page.tsx`：顶栏加「流转到其他设备」（移动端只显图标 + `sr-only` 文案）；`resolveSource` 调用补 `name: searchParams.get('sourceName')`。

**设计取舍（改代码前必看）**
- **状态只存内存**：单进程场景够用，服务重启丢一条待续播记录，不影响播放本身。要跨重启保留就得落盘或上 Redis，没必要。
- **全局只保留最近一条**：避免多设备同时被提示、互相打架。
- **必须把源信息一起带上**（`sourceUrl` / `sourceDetail` / `sourceName`）：两台设备的 localStorage 里自定义源不一致，只传 `sourceKey` 会让对方报「点播源不存在」。`resolveSource(store, key, {url, detail, name})` 支持用 fallback 造临时源，正好吃这三个参数。
- **优先 URL `position`**：`getRestorePosition()` 的优先级就是 URL `position` > IndexedDB 记录，所以流转不需要改播放器内核。
- **有效期 30 分钟**：`HANDOFF_TTL_MS`，过期后提示条自动消失，不会第二天开机突然弹出来。
- **`claimed` Set 上限 200**：超过就整体 `clear()`，防止长时间运行内存缓慢增长。

**实测记录（2026-12-12，本机）**
```powershell
# push → 发起方看不到、对方能看到且进度取整
Invoke-RestMethod http://localhost:8080/api/handoff -Method Post -ContentType 'application/json' `
  -Body '{"deviceId":"dev-phone","deviceLabel":"手机","title":"测试片","url":"http://x/1.m3u8","position":125.7,"duration":2400}'
# → ok=True；GET ?deviceId=dev-phone 返回 state:null；GET ?deviceId=dev-pc 返回 position=125
# claim 之后两边都返回空，说明不会被反复提示
```

---

## 5. 同步上游更新 + 恢复本地功能（标准流程）

本机已配置双远程：`origin` = 上游（拉取更新）、`fork` = 个人 fork https://github.com/z-hou-w-ei/LibreTV（备份推送）。

```powershell
cd C:\Hack APP\LibreTV
git status                      # 确认工作区干净（有未提交改动先 commit 或 stash）
git fetch origin                # 拉取上游最新提交
git rebase origin/main          # 把本地个性化提交移到上游最新之上（有冲突会停下）
# 若提示冲突：git status 查看冲突文件 → 手动解决 → git add <文件> → git rebase --continue
git push fork main              # 备份推送个人 fork
git status                      # 确认干净；若 3 个源码补丁文件被上游改动，检查后重打
```

按顺序处理：

1. **7 处源码补丁文件**（免登录 3 个 + 流代理防崩溃 2 个 + 画中画 1 个；分组标签条补丁已于 2.24.3 退役）：
   - rebase 无冲突：检查 §2 中补丁是否仍生效（读文件或 `git log -p`），被上游改没就重新应用；
   - rebase 有冲突：以上游新版为准解决冲突，再按 §2 重新打补丁，`git rebase --continue` 后重新 `git push fork main`。
2. **`.env`、`intl.m3u`、3 个脚本、桌面快捷方式**：均不在版本库或未被跟踪，同步不会动它们，确认仍在即可。
3. **依赖与构建**（源码有变时）：
   ```powershell
   npm install
   npm run build
   ```
4. **回归测试**：
   - `http://localhost:8080/api/status` 应返回 `passwordRequired=false, verified=true`，`defaultSources` 8 项、`defaultLiveSources` 2 项；
   - 首页直接可用（无登录框）；搜索任一关键词有跨源结果（若 8 个采集站域名被 DNS 污染会返回 0 结果，先 `Resolve-DnsName cj.ffzyapi.com` 确认解析是否正常）；
   - 「直播」页两个分组可播放（央视卫视、国际新闻）；
   - `python stress_abort_test.py` 全通过（验证 §2.4 防崩溃补丁）；
   - `npm test` 预期 1 例失败（`search/route.test.ts` 的 503 断言），属免登录补丁的预期差异；
   - 双击桌面快捷方式 → 服务启动+窗口打开；关闭全部窗口 → 服务停止；多开窗口关 1 个服务不停止。

---

## 6. 建议备份清单（防丢失）

将以下文件另存一份（如 `C:\Hack APP\backup-libretv-20261020\`）：
`.env`、`src/lib/api-guard.ts`、`src/app/api/status/route.ts`、`src/components/auth.tsx`、`public/intl.m3u`、`start-LibreTV.ps1`、`LibreTV.bat`、`stop-service.bat`

---

*初版记录：2026-10-20 ｜ 升级到 v2.24.3：2026-12-12 ｜ 托盘常驻 + 开机自启：2026-12-12 ｜ 修改人：本地部署（豆包办公）*
