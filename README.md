# ZWRT 首页主题 · 通用一键安装包

从 G7615AV5（ZWRT 25.12 / 内核 7.3.9）实机提取并移植的 FerroOS 风格首页，
已把左上角名字改为 **ZWRT**、保留 **Z** 字 logo。做成通用一键安装器，
可在 **ZWRT / OpenWrt / ImmortalWrt / QWRT / iStoreOS（LuCI 24.10+ / 25.12）** 上安装。

## 这套「主题」到底是什么

它不是传统的 LuCI theme，而是 **3 个部件** 的组合：

| 部件 | 作用 | 关键文件 |
|---|---|---|
| **maofan 主页**（默认首页） | AV5 原版主页，全光链路/终端/流量/壁纸等卡片 | `view/maofan/overview.js` + `maofan/dashboard.js|css` + `/usr/share/maofan/*.uc` + `collector` |
| luci-app-zte-home | 网络总览 view + OTA 通知 + 图标 | `index.js` `home.css` `apps.json` `sprite.webp` `zte_ota_notify.js` |
| luci-theme-zwrt | 主题壳 CSS + logo + 菜单 + ucode 模板 | `cascade.css` `logo.svg` `menu-zwrt.js` + `header.ut` |

**登录进去默认就是 maofan 主页**（`admin/dashboard`，和 AV5 一模一样）；侧栏另有「网络总览」
（`admin/zwrt-home`）。左上角 **Z logo + ZWRT** 由 zwrt 主题的 ucode 模板渲染。

maofan 主页数据由本机 `collector.uc` 定时采集 + `snapshot.uc` 实时汇总，从 `/proc`、`/sys`、
标准 ubus 读取，不依赖私有库；不匹配的字段显示 `--`，不影响页面。

## 一键安装（按你的网络环境选一条）

SSH 登录到路由器（OpenWrt / ZWRT 里你本来就是 root），粘贴下面**对应你环境的一条命令**回车即可。
两种环境都能装上，区别只是下载通道：

### 情况 A：国内直连 / 没有代理 / GitHub 下载不动 —— 用这条（推荐，加速通道）

直接从 GitHub 的 **codeload** 下载整个仓库包再装。`codeload.github.com` 在国内直连通常可达，
不经过被重置的 `raw.githubusercontent.com` / `cdn.jsdelivr.net`：

```sh
cd /tmp && rm -rf zwrt-home-theme-master zwrt.tgz && wget -q -T 60 -O zwrt.tgz https://codeload.github.com/xmj1018/zwrt-home-theme/tar.gz/refs/heads/master && tar -xzf zwrt.tgz && cd zwrt-home-theme-master && chmod 777 install-offline.sh && ./install-offline.sh --set-home --theme
```

wget 拉不动时把 `wget -q -T 60 -O` 换成 `curl -kLfsS -m 60 -o`（设备有 curl 的话）：
```sh
cd /tmp && rm -rf zwrt-home-theme-master zwrt.tgz && curl -kLfsS -m 60 -o zwrt.tgz https://codeload.github.com/xmj1018/zwrt-home-theme/tar.gz/refs/heads/master && tar -xzf zwrt.tgz && cd zwrt-home-theme-master && chmod 777 install-offline.sh && ./install-offline.sh --set-home --theme
```

### 情况 B：有代理 / 能访问 raw.githubusercontent.com —— 用这条

```sh
wget -qO /tmp/z.sh https://raw.githubusercontent.com/xmj1018/zwrt-home-theme/master/install-online.sh && chmod 777 /tmp/z.sh && /tmp/z.sh --set-home --theme
```

这条拉下来的 `install-online.sh` 已升级为**多源自适应**：依次探测
`raw → github.com → jsdelivr → gh-proxy`，命中一个就逐文件下载；万一全失败，
会自动改用 codeload 整包兜底。所以只要你能把**脚本本身**下下来，后面基本都能装成功。
若 raw 不通但 jsdelivr 通，也可在末尾加 `--cdn` 或 `--proxy` 优先走 CDN。

> **一定要带 `--theme`**：它把默认主题切成 zwrt 并注册主题。侧栏左上角 **Z logo + ZWRT**
> 由主题的 ucode 模板（header.ut）渲染，不切主题就看不到完整外观。

### 都失败了怎么办

先判断是哪种情况：
```sh
wget -qO /dev/null https://raw.githubusercontent.com/xmj1018/zwrt-home-theme/master/install-online.sh && echo RAW_OK || echo RAW_BLOCKED
wget -qO /dev/null https://codeload.github.com/xmj1018/zwrt-home-theme/tar.gz/refs/heads/master && echo CODELOAD_OK || echo CODELOAD_BLOCKED
```
- `RAW_BLOCKED` + `CODELOAD_OK`：用情况 A。
- 两个都 BLOCKED：设备网络对 GitHub 全封，只能用**完全离线**——在电脑上下载本仓库
  Zip，把里面的 `zwrt-offline.tar.gz`（或整个 `files/` + `install-offline.sh`）用 scp 传到
  路由器 `/tmp` 再执行（见下方"完全离线安装"）。
- 提示 `SSL error`：多为系统时间不对或缺少 CA 证书，先 `date` 核对时间、确认已装
  `ca-certificates`；也有可能是运营商对 GitHub 的间歇性重置（表现为时通时断、
  `Connection reset` / `Broken pipe` / `SSL error`），这种直接用完全离线方式最稳。

网络**时通时断**（间歇性重置）时：上面的脚本已对每个源自动重试（探测 2 次、整包兜底
4 次，wget/curl 双后端），多跑几次往往能碰上通的时候；若始终失败，走完全离线方式。

**离线备用（单文件自包含，需能解码 base64；已内含 base64/openssl/awk 三级兜底）**：
```sh
wget -qO /tmp/z.sh https://raw.githubusercontent.com/xmj1018/zwrt-home-theme/master/install-standalone.sh && chmod 777 /tmp/z.sh && /tmp/z.sh --set-home
```

说明：
- 命令在**路由器里**执行（SSH 登录后粘贴），不需要在电脑上下载或用 scp 上传。
- `--set-home` 设为默认首页，登录后台即见；`--theme` 切换 zwrt 主题壳（完整还原 AV5 外观），**建议都加上**。
- 脚本自动定位 LuCI 目录、幂等覆盖（可重复执行），装完自动重启 rpcd 和 uhttpd。
- 完整移植 AV5：maofan 主页（后端+前端+采集服务）+ 网络总览 + zwrt 主题两层（静态资源 + ucode 模板）。
- 装完登录后台：**默认进 maofan 主页**，左上角 **Z logo + ZWRT**；没变化就退出重登 / 清缓存（Ctrl+F5）。

## 完全离线安装（设备网络对 GitHub 全封时）

在**电脑**上下载本仓库 Zip（或 `git clone`）。Zip 里有 `zwrt-offline.tar.gz`（307KB，
只含安装所需文件），也有源码；两种方式任选其一（全程不联网，最稳）：

**方式 1 — 用离线包（小，推荐）：**
```sh
# 电脑上：scp zwrt-offline.tar.gz root@192.168.1.1:/tmp/
# 路由器上：
cd /tmp && rm -rf zwrt-offline-install && mkdir zwrt-offline-install && cd zwrt-offline-install
tar -xzf /tmp/zwrt-offline.tar.gz && chmod 777 install-offline.sh && ./install-offline.sh --set-home --theme
```

**方式 2 — 用仓库整包 + 在线脚本的 `--from-tar`（脚本从本地包取文件，不联网）：**
```sh
# 电脑上下载仓库 Zip：https://github.com/xmj1018/zwrt-home-theme/archive/refs/heads/master.tar.gz
# 传成 /tmp/zwrt.tgz：scp master.tar.gz root@192.168.1.1:/tmp/zwrt.tgz
# 路由器上（脚本可用任意来源的 install-online.sh，甚至本地已有）：
wget -qO /tmp/z.sh <任一能拿到的 install-online.sh 地址> && chmod 777 /tmp/z.sh
/tmp/z.sh --set-home --theme --from-tar /tmp/zwrt.tgz
```
`--from-tar` 会直接用本地整包、跳过所有联网探测，网络全封也能装。

分文件版（`files/` 目录 + `install.sh`）：
```sh
# 电脑上：scp -r install.sh uninstall.sh files root@192.168.1.1:/tmp/zwrt-home/
# 路由器上：
sh /tmp/zwrt-home/install.sh --set-home --theme
```

## 编译固件时集成（不想刷机后再装）

如果你想把主题直接做进固件（CI 云编译 / 本地 `make`），见
**[BUILD-INTEGRATION.md](BUILD-INTEGRATION.md)**：源码根目录 `files/` overlay（推荐）、
做成 ipk/apk 包、以及 CI 里的注入步骤，都写好了。

## 一键卸载（按网络环境选一条）

SSH 登录路由器（root），粘贴对应一条——删除本主题/主页装的所有文件、停掉采集服务、
恢复默认 bootstrap 主题。卸载脚本本身不联网，问题只在"能否下到它"。

**有代理 / raw 可达：**
```sh
wget -qO /tmp/u.sh https://raw.githubusercontent.com/xmj1018/zwrt-home-theme/master/uninstall-online.sh && chmod 777 /tmp/u.sh && /tmp/u.sh
```

**国内直连 / raw 被重置（codeload 通道）：**
```sh
cd /tmp && rm -rf zwrt-home-theme-master zwrt.tgz && wget -q -T 60 -O zwrt.tgz https://codeload.github.com/xmj1018/zwrt-home-theme/tar.gz/refs/heads/master && tar -xzf zwrt.tgz && cd zwrt-home-theme-master && chmod 777 uninstall-online.sh && ./uninstall-online.sh
```

卸载后**退出重登 / 清浏览器缓存（Ctrl+F5）**即恢复原样。若你改过 `/etc/config/maofan`
的配置想保留，可先备份（卸载脚本会删除它）。分文件版见仓库里的 `uninstall.sh`。

## 兼容性说明

- **LuCI 24.10+ / 25.12（JS/ucode 版，menu.d 架构）**：完整支持，首页、数据、OTA 全可用。
- **老版 LuCI（22.03 及更早，Lua controller 架构）**：首页 view 依赖新版
  `require view/rpc/poll`，老版不支持，**不保证可用**。
- OTA（`luci.zte-ota`）依赖目标固件带 ZWRT 的 OTA 后端；没有也不影响首页显示，
  只是 OTA 按钮点了没反应。
- 数据后端 `zte.pon` 是一个 Lua 版 ubus RPC（读 `/proc`/`/sys`/标准 ubus）。
  **注意**：部分新固件（如本机 ZWRT 25.12）的 rpcd 用 ucode 加载器，
  不加载 `/usr/libexec/rpcd/` 下的 Lua 脚本，此时首页的那些实时数据卡片
  会显示 fallback 默认值——**页面布局、菜单、跳转、中文全部正常，不会乱码**。
  数据后端属于"有则显示、无则降级"，不影响主题本身的可用性。
  若目标固件是传统 rpcd（会扫描 libexec/rpcd 的 Lua 脚本），数据卡片可正常实时刷新。
- 数据里 PON 状态优先读 `zte-ponctl status`；目标机没这个命令时，光口状态显示为空，
  其它 CPU/内存/网口/无线照常。

## 目录结构

```
.
├── install-standalone.sh      # ★ 单文件自包含安装器（内嵌全部文件）
├── install.sh                 # 分文件安装器（读 files/）
├── uninstall.sh               # 卸载
├── files/                     # 原始文件树（按目标绝对路径组织）
│   ├── usr/libexec/rpcd/zte.pon
│   ├── usr/share/luci/menu.d/...
│   ├── usr/share/rpcd/acl.d/...
│   └── www/luci-static/...
├── brand/                     # 品牌配置（名字/logo 替换逻辑）
│   ├── apply-brand.sh
│   └── brand.conf
├── scripts/build_standalone.py# 重新生成单文件安装器
└── README.md
```

## 改名字 / 换 logo

左上角名字和 logo 都硬编码在 `files/www/luci-static/resources/view/zte-home/index.js`：

- **名字**：搜 `text:'ZWRT'`（左上角那处），改字符串；OTA 通知里的文字在
  `files/www/luci-static/resources/preload/zte_ota_notify.js`。
- **Z logo**：搜 `svgEl('symbol',{id:'zwrt-logo',...})`，那段 path 就是 Z 造型。
  要换成图片 logo，可把 `<use href:'#zwrt-logo'>` 换成 `<img>`，或替换 symbol 内容。

改完 `files/` 后重新生成单文件安装器：

```sh
python3 scripts/build_standalone.py
```
