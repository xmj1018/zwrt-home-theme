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

## 一键安装（推荐：一条命令，全搞定）

SSH 登录到路由器（OpenWrt / ZWRT 里你本来就是 root），**粘贴下面这一条命令**回车即可。
它把每个主题文件从 GitHub 逐个 wget 到 `/tmp`，再安装到系统——纯下载+复制，
**不依赖 base64 / openssl / tar 解码**，老固件也能装：

```sh
wget -qO /tmp/z.sh https://raw.githubusercontent.com/xmj1018/zwrt-home-theme/master/install-online.sh && chmod 777 /tmp/z.sh && /tmp/z.sh --set-home --theme
```

> **一定要带 `--theme`**：它把默认主题切成 zwrt 并注册主题。侧栏左上角 **Z logo + ZWRT**
> 由主题的 ucode 模板（header.ut）渲染，不切主题就看不到完整外观。

GitHub 下载不动时，把脚本地址换成 CDN，并在末尾加 `--cdn`：
```sh
wget -qO /tmp/z.sh https://cdn.jsdelivr.net/gh/xmj1018/zwrt-home-theme@master/install-online.sh && chmod 777 /tmp/z.sh && /tmp/z.sh --set-home --theme --cdn
```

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

## 从仓库clone安装（files/ 分文件版）

```sh
git clone <本仓库> && cd FerroOS主题-移植仓库
scp -r install.sh uninstall.sh files root@192.168.1.1:/tmp/zwrt-home/
ssh root@192.168.1.1 'sh /tmp/zwrt-home/install.sh --set-home'
```

## 编译固件时集成（不想刷机后再装）

如果你想把主题直接做进固件（CI 云编译 / 本地 `make`），见
**[BUILD-INTEGRATION.md](BUILD-INTEGRATION.md)**：源码根目录 `files/` overlay（推荐）、
做成 ipk/apk 包、以及 CI 里的注入步骤，都写好了。

## 一键卸载（同样一条命令，不用上传文件）

SSH 登录路由器（root），粘贴这一条——它会下载卸载脚本到 `/tmp`、赋权、执行，
删除本主题/主页装的所有文件、停掉采集服务、恢复默认 bootstrap 主题：

```sh
wget -qO /tmp/u.sh https://raw.githubusercontent.com/xmj1018/zwrt-home-theme/master/uninstall-online.sh && chmod 777 /tmp/u.sh && /tmp/u.sh
```

GitHub 下载不动时用 CDN：
```sh
wget -qO /tmp/u.sh https://cdn.jsdelivr.net/gh/xmj1018/zwrt-home-theme@master/uninstall-online.sh && chmod 777 /tmp/u.sh && /tmp/u.sh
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
