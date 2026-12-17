# ZWRT 首页主题 · 通用一键安装包

从 G7615AV5（ZWRT 25.12 / 内核 7.3.9）实机提取并移植的 FerroOS 风格首页，
已把左上角名字改为 **ZWRT**、保留 **Z** 字 logo。做成通用一键安装器，
可在 **ZWRT / OpenWrt / ImmortalWrt / QWRT / iStoreOS（LuCI 24.10+ / 25.12）** 上安装。

## 这套「主题」到底是什么

它不是传统的 LuCI theme，而是 **3 个部件** 的组合：

| 部件 | 作用 | 关键文件 |
|---|---|---|
| luci-app-zte-home | 首页 view + OTA 通知 + 图标 | `index.js` `home.css` `apps.json` `sprite.webp` `zte_ota_notify.js` |
| ferro-home-rpcd | 数据后端（ubus `zte.pon.home`） | `/usr/libexec/rpcd/zte.pon` + ACL |
| luci-theme-zwrt | 主题壳 CSS + logo + 菜单 | `cascade.css` `logo.svg` `menu-zwrt.js` |

首页数据全部从 `/proc`、`/sys`、标准 ubus（`system`/`network.wireless`）实时读取，
不依赖任何私有库，**换机型也能显示**（不匹配的字段显示 `--` 或 0，不影响页面）。

## 一键安装（推荐：单文件，最省事）

> 下面所有 `192.168.1.1` 都要换成**你路由器后台的地址**（浏览器登录后台用的那个 IP，
> 例如 `192.168.76.1`）。`scp` / `ssh` 这两条是在**电脑上**执行，不是进路由器后执行。

完整三步：**从 GitHub 下载 → 上传到路由器 /tmp → 执行安装**。

**第 1 步：电脑上从 GitHub 下载安装脚本**
```sh
curl -L -o install-standalone.sh https://raw.githubusercontent.com/xmj1018/zwrt-home-theme/master/install-standalone.sh
```

**第 2 步：上传到路由器的 /tmp 目录**（就是把脚本送到 `root@路由器:/tmp/` 下）
```sh
scp install-standalone.sh root@192.168.1.1:/tmp/install-zwrt-home.sh
```

**第 3 步：登录路由器并执行安装**
```sh
ssh root@192.168.1.1
sh /tmp/install-zwrt-home.sh --set-home   # --set-home 设为默认首页，登录即见
```

安装参数（可单独加，也可组合）：
```sh
sh /tmp/install-zwrt-home.sh              # 只装，入口在 菜单 →「网络总览」
sh /tmp/install-zwrt-home.sh --set-home   # 顺便设为默认首页
sh /tmp/install-zwrt-home.sh --theme      # 顺便切换 zwrt 主题壳（想完整还原 AV5 外观）
```

**省事替代（路由器能上网时）**：不用 scp，直接在路由器里下载并执行一条龙：
```sh
ssh root@192.168.1.1
wget -O /tmp/install-zwrt-home.sh https://raw.githubusercontent.com/xmj1018/zwrt-home-theme/master/install-standalone.sh && sh /tmp/install-zwrt-home.sh --set-home
```

**Windows 图形化**：直接双击仓库里的 `install-windows.bat`，按提示输入路由器 IP 即可
（它会依次完成下载 → scp 上传 → 执行）。

脚本会 **自动识别 apk / opkg**、自动定位 LuCI 目录、幂等覆盖（可重复执行），
装完自动重启 rpcd。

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

## 卸载

```sh
sh uninstall.sh        # 只删本主题文件，恢复原主题，不动其它配置
```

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
