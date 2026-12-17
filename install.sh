#!/bin/sh
# ============================================================================
# FerroOS 首页主题 · 通用一键安装脚本
# 适用：ZWRT / OpenWrt / ImmortalWrt / QWRT / iStoreOS (LuCI 24.10+ / 25.12)
# 特性：自动识别 apk/opkg、自动定位 LuCI 目录、幂等覆盖、保留用户配置
# 用法：把本脚本和 files/ 目录放同一层，然后 sh install.sh
# ============================================================================
set -e

PKG="ferro-home-luci"          # 内部标识
TITLE="FerroOS 首页主题"
BASE="$(cd "$(dirname "$0")" && pwd)"
SRC="$BASE/files"

log(){ echo "[ferro-install] $*"; }
die(){ echo "[ferro-install] ERROR: $*" >&2; exit 1; }

[ -d "$SRC" ] || die "找不到 files/ 目录（应与本脚本同级）"

# ---- 1. 探测包管理器 / 根目录 ----
if command -v apk >/dev/null 2>&1; then PM=apk
elif command -v opkg >/dev/null 2>&1; then PM=opkg
else PM=none; fi
log "包管理器: $PM"

# ---- 2. 定位 LuCI 静态目录 ----
# 新式 LuCI(24.10+/25.12) 的 view 在 /www/luci-static/resources
if [ -d /www/luci-static/resources ]; then
  WWW=/www
elif [ -d /usr/share/luci ]; then
  # 少数发行把 www 挂在 /usr/share
  WWW=/usr/share
else
  WWW=/www
fi
DEST="$WWW/luci-static"
log "LuCI 静态目录: $DEST"

# ---- 3. 复制文件（幂等覆盖）----
log "安装首页 view / CSS / 图标 / 菜单 / ACL / RPC ..."
mkdir -p \
  "$DEST/resources/view/zte-home" \
  "$DEST/resources/preload" \
  "$DEST/resources/zte-app-icons" \
  "$DEST/zte-home" \
  "$DEST/zwrt" \
  /usr/share/luci/menu.d \
  /usr/share/rpcd/acl.d \
  /usr/libexec/rpcd

cp -f "$SRC/www/luci-static/resources/view/zte-home/index.js"  "$DEST/resources/view/zte-home/index.js"
cp -f "$SRC/www/luci-static/resources/preload/zte_ota_notify.js" "$DEST/resources/preload/zte_ota_notify.js"
cp -f "$SRC/www/luci-static/resources/zte-app-icons/apps.json"   "$DEST/resources/zte-app-icons/apps.json"
cp -f "$SRC/www/luci-static/resources/zte-app-icons/sprite.webp" "$DEST/resources/zte-app-icons/sprite.webp"
cp -f "$SRC/www/luci-static/zte-home/home.css"                   "$DEST/zte-home/home.css"
cp -f "$SRC/www/luci-static/zwrt/cascade.css"                    "$DEST/zwrt/cascade.css"
[ -f "$SRC/www/luci-static/zwrt/logo.svg" ] && cp -f "$SRC/www/luci-static/zwrt/logo.svg" "$DEST/zwrt/logo.svg"
[ -f "$SRC/www/luci-static/resources/menu-zwrt.js" ] && cp -f "$SRC/www/luci-static/resources/menu-zwrt.js" "$DEST/resources/menu-zwrt.js"

cp -f "$SRC/usr/share/luci/menu.d/luci-app-zte-home.json"  /usr/share/luci/menu.d/luci-app-zte-home.json
cp -f "$SRC/usr/share/rpcd/acl.d/luci-app-zte-home.json"   /usr/share/rpcd/acl.d/luci-app-zte-home.json
cp -f "$SRC/usr/share/rpcd/acl.d/zte.pon.json"             /usr/share/rpcd/acl.d/zte.pon.json
cp -f "$SRC/usr/libexec/rpcd/zte.pon"                      /usr/libexec/rpcd/zte.pon
chmod 0755 /usr/libexec/rpcd/zte.pon

# ---- 4. 品牌配置（名字 / logo），若 brand/ 里有则应用 ----
if [ -f "$BASE/brand/apply-brand.sh" ]; then
  log "应用品牌配置（名字 / logo）..."
  sh "$BASE/brand/apply-brand.sh" "$DEST"
fi

# ---- 5. 重启 rpcd 让 zte.pon 生效 ----
log "重启 rpcd ..."
/etc/init.d/rpcd restart >/dev/null 2>&1 || true

# ---- 6. 可选：设为默认首页 ----
# 用法：sh install.sh --set-home   追加 --theme 同时切换 zwrt 主题壳
SET_HOME=0; SET_THEME=0
for a in "$@"; do
  case "$a" in
    --set-home) SET_HOME=1 ;;
    --theme) SET_THEME=1 ;;
  esac
done

if [ "$SET_HOME" = 1 ]; then
  log "设为默认首页 ..."
  # 新式 LuCI：把默认视图指到 zte-home/index
  uci -q set luci.main.homepage='admin/zwrt-home' 2>/dev/null || true
  uci -q commit luci 2>/dev/null || true
fi
if [ "$SET_THEME" = 1 ]; then
  log "切换默认主题为 zwrt（如需原始主题壳）..."
  uci -q set luci.main.theme='zwrt'
  uci -q set luci.main.mediaurlbase='/luci-static/zwrt'
  uci -q commit luci
fi

# ---- 7. 完成 ----
log "============================================"
log "安装完成！$TITLE"
log "入口：LuCI 菜单 →「网络」→「网络总览」"
log "若没显示，请：清浏览器缓存 / 退出重登 LuCI"
if [ "$SET_HOME" != 1 ]; then
  log "想设为默认首页：sh $0 --set-home"
fi
log "============================================"
