# ZWRT 首页主题 · 编译固件时如何集成

本主题不是传统 LuCI theme，而是三组文件的组合（首页 view + 数据后端 + 主题壳）：
所以"集成进固件"的本质就是**把这些文件放进 rootfs 的对应路径**。推荐用 OpenWrt
原生的 `files/` overlay 机制，最省事、最贴合现有的 CMCC 源码云编译流程；也给出
做成 ipk/apk 包的方式。

涉及的目标路径（编译后 rootfs 里的位置）：

| 文件（本仓库 files/ 下） | 编译进固件的目标路径 |
|---|---|
| `usr/libexec/rpcd/zte.pon` | `/usr/libexec/rpcd/zte.pon` |
| `usr/share/rpcd/acl.d/zte.pon.json` | `/usr/share/rpcd/acl.d/zte.pon.json` |
| `usr/share/rpcd/acl.d/luci-app-zte-home.json` | `/usr/share/rpcd/acl.d/luci-app-zte-home.json` |
| `usr/share/luci/menu.d/luci-app-zte-home.json` | `/usr/share/luci/menu.d/luci-app-zte-home.json` |
| `www/luci-static/resources/view/zte-home/index.js` | `/www/luci-static/resources/view/zte-home/index.js` |
| `www/luci-static/resources/preload/zte_ota_notify.js` | `/www/luci-static/resources/preload/zte_ota_notify.js` |
| `www/luci-static/resources/zte-app-icons/{apps.json,sprite.webp}` | `/www/luci-static/resources/zte-app-icons/` |
| `www/luci-static/zte-home/home.css` | `/www/luci-static/zte-home/home.css` |
| `www/luci-static/zwrt/{cascade.css,logo.svg}` | `/www/luci-static/zwrt/` |
| `www/luci-static/resources/menu-zwrt.js` | `/www/luci-static/resources/menu-zwrt.js` |

---

## 方案 A：源码根目录 files/ overlay（★ 推荐，最贴合现有 CI）

OpenWrt 编译时会把**源码根目录的 `files/`** 原样覆盖进 rootfs。只要把本仓库的
`files/` 放进去，`make` 出来的固件就自带这个主题，无需打包、无需装包。

在你的 openwrt 源码目录（例如 `czghzh/openwrt @ 25b6adf65a`）执行：

```sh
# 假设本仓库在 /path/FerroOS主题-移植仓库，源码在 /path/openwrt
cd /path/openwrt

# 源码已有 files/ 就合并（保留你原有的 overlay），没有就直接拷
mkdir -p files
cp -a /path/FerroOS主题-移植仓库/files/. files/

# 确认关键文件已就位
ls files/www/luci-static/resources/view/zte-home/index.js \
    files/usr/share/luci/menu.d/luci-app-zte-home.json \
    files/usr/libexec/rpcd/zte.pon

# 正常编译
make -j$(nproc)
```

想让 theme 壳（cascade.css / logo / 菜单）成为默认外观，可一并把 LuCI 默认主题设成
`zwrt`——把下面这段写进 `files/etc/config/luci`（目录不存在先 `mkdir -p files/etc/config`）：

```sh
config core 'main'
	option mediaurlbase '/luci-static/zwrt'
	option theme 'zwrt'
```

> 注意：`luci.main.homepage` 默认不用设；菜单里已经有「网络 → 网络总览」入口。
> 若要设为登录首页，再加 `option homepage 'admin/zwrt-home'`。

**在 CI（GitHub Actions）里**：在你的 workflow 里，"编译前注入"那一步（就是现在跑
`patch_cmcc_g7615v1_ultimate.py` / `g7615v1-nondead-uboot-port.py` 的位置）之前或之后，
加一步把 `files/` 合并进源码根目录即可：

```yaml
- name: 注入 ZWRT 首页主题
  run: |
    mkdir -p openwrt/files
    cp -a "$GITHUB_WORKSPACE/FerroOS主题-移植仓库/files/." openwrt/files/
```

这样每次云编译出的新固件都自带主题，不用刷完机再手动装脚本。

---

## 方案 B：做成 ipk / apk 包（可单独安装、可进 menuconfig 勾选）

适合想把它当作普通软件包管理（可装可卸、可单独升级）的场景。

1. 在源码里新建一个包目录 `package/luci-app-zte-home/`，把本仓库 `files/` 的内容
   原样放到 `package/luci-app-zte-home/rootfs/` 下。
2. 新建 `package/luci-app-zte-home/Makefile`：

```makefile
include $(TOPDIR)/rules.mk

PKG_NAME:=luci-app-zte-home
PKG_VERSION:=1.0
PKG_RELEASE:=1

include $(INCLUDE_DIR)/package.mk

define Package/luci-app-zte-home
  SECTION:=luci
  CATEGORY:=LuCI
  SUBMENU:=3. Applications
  TITLE:=ZWRT 首页主题 (zte-home)
  DEPENDS:=+luci-base
endef

define Package/luci-app-zte-home/description
  ZWRT 风格网络总览首页，含 Z logo、实时数据卡片与 OTA 入口。
endef

define Build/Compile
	# 纯静态文件，无需编译
endef

define Package/luci-app-zte-home/install
	$(INSTALL_DIR) $(1)/
	$(CP) ./rootfs/. $(1)/
	$(CHMOD) 0755 $(1)/usr/libexec/rpcd/zte.pon
endef

$(eval $(call BuildPackage,luci-app-zte-home))
```

3. 编译：

```sh
make menuconfig          # LuCI -> Applications -> 勾选 luci-app-zte-home
make -j$(nproc) package/luci-app-zte-home/compile
```

生成的 ipk/apk 在 `bin/packages/`，可单独 `opkg install` / `apk add`。
新版 OpenWrt（25.12）用 apk，构建系统会自动产出 apk，无需改 Makefile。

---

## 方案 C：不集成，刷完机用一键脚本装

适合"给群友的通用固件"，不想把主题写死进固件：

```sh
scp install-standalone.sh root@192.168.1.1:/tmp/install-zwrt-home.sh
ssh root@192.168.1.1 'sh /tmp/install-zwrt-home.sh --set-home'
```

单文件自包含，自动识别 apk/opkg，装完重启 rpcd。详见 README.md。

---

## 验证是否集成成功

刷入/安装后：

```sh
ls -l /www/luci-static/resources/view/zte-home/index.js \
      /usr/share/luci/menu.d/luci-app-zte-home.json \
      /usr/libexec/rpcd/zte.pon
/etc/init.d/rpcd restart
```

浏览器打开 LuCI →「网络」→「网络总览」，左上角应显示 **Z logo + ZWRT**。
若改了 `luci.main.homepage`，登录后直接进首页。清浏览器缓存再试。

## 常见问题

- **菜单里找不到入口**：确认 `menu.d/luci-app-zte-home.json` 在
  `/usr/share/luci/menu.d/`，且 `acl.d/luci-app-zte-home.json` 存在（菜单 depends 这个 ACL）；
  重启 rpcd、清缓存、退出重登。
- **首页白屏/报错**：LuCI 需 24.10+ / 25.12（menu.d 架构）；老版 22.03 不支持。
- **数据卡片显示 `--`/默认值**：正常降级。若目标 rpcd 不加载 Lua 脚本（ucode 版），
  实时数据不可用，但页面布局/菜单/跳转/中文都正常。
- **品牌/logo 修改**：见 README.md「改名字 / 换 logo」。改完 `files/` 后需重新跑
  `python3 scripts/build_standalone.py` 生成单文件安装器（方案 C 才需要；方案 A/B 直接用 files/）。
