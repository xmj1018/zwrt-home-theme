#!/bin/sh
# ============================================================================
# ZWRT 首页主题 · 在线一键安装（逐文件 wget，无 base64 / 无解包）
# 适用：ZWRT / OpenWrt / ImmortalWrt / QWRT / iStoreOS (LuCI 24.10+ / 25.12)
# 在路由器 root 下运行：本脚本把每个主题文件 wget 到 /tmp，再 cp 到系统目录。
# 用法：wget -qO /tmp/z.sh <本脚本URL> && chmod 777 /tmp/z.sh && /tmp/z.sh --set-home
# 参数：--set-home 设为默认首页  --theme 切换zwrt主题壳  --cdn 用CDN备用源
# ============================================================================
set -e
log(){ echo "[zwrt-online] $*"; }
die(){ echo "[zwrt-online] ERROR: $*" >&2; exit 1; }

BASE="https://raw.githubusercontent.com/xmj1018/zwrt-home-theme/master/files"
CDN="https://cdn.jsdelivr.net/gh/xmj1018/zwrt-home-theme@master/files"
SRC="$BASE"
SET_HOME=0; SET_THEME=0
for a in "$@"; do
  case "$a" in
    --set-home) SET_HOME=1 ;;
    --theme) SET_THEME=1 ;;
    --cdn) SRC="$CDN" ;;
  esac
done

TMPD="/tmp/.zwrt-online-$$"
trap 'rm -rf "$TMPD"' EXIT INT TERM
mkdir -p "$TMPD"

# 需要的文件（相对 files/ 的路径）
REL="usr/libexec/rpcd/zte.pon
usr/share/rpcd/acl.d/zte.pon.json
usr/share/rpcd/acl.d/luci-app-zte-home.json
usr/share/luci/menu.d/luci-app-zte-home.json
www/luci-static/resources/view/zte-home/index.js
www/luci-static/resources/preload/zte_ota_notify.js
www/luci-static/resources/zte-app-icons/apps.json
www/luci-static/resources/zte-app-icons/sprite.webp
www/luci-static/zte-home/home.css
www/luci-static/zwrt/cascade.css
www/luci-static/zwrt/logo.svg
www/luci-static/resources/menu-zwrt.js"

log "下载源: $SRC"
log "逐个下载主题文件到 $TMPD ..."
for f in $REL; do
  mkdir -p "$TMPD/$(dirname "$f")"
  wget -qO "$TMPD/$f" "$SRC/$f" || die "下载失败: $SRC/$f"
  [ -s "$TMPD/$f" ] || die "下载到空文件: $f"
done
[ -s "$TMPD/www/luci-static/resources/view/zte-home/index.js" ] || die "首页文件没下载成功"

# 定位 LuCI 静态目录
if [ -d /www/luci-static/resources ]; then DEST=/www/luci-static
elif [ -d /usr/share/luci ]; then DEST=/usr/share/luci-static
else DEST=/www/luci-static; fi
log "LuCI 静态目录: $DEST"

log "安装到系统 ..."
mkdir -p \
  "$DEST/resources/view/zte-home" \
  "$DEST/resources/preload" \
  "$DEST/resources/zte-app-icons" \
  "$DEST/zte-home" "$DEST/zwrt" \
  /usr/share/luci/menu.d /usr/share/rpcd/acl.d /usr/libexec/rpcd

cp -f "$TMPD/www/luci-static/resources/view/zte-home/index.js"   "$DEST/resources/view/zte-home/index.js"
cp -f "$TMPD/www/luci-static/resources/preload/zte_ota_notify.js" "$DEST/resources/preload/zte_ota_notify.js"
cp -f "$TMPD/www/luci-static/resources/zte-app-icons/apps.json"   "$DEST/resources/zte-app-icons/apps.json"
cp -f "$TMPD/www/luci-static/resources/zte-app-icons/sprite.webp" "$DEST/resources/zte-app-icons/sprite.webp"
cp -f "$TMPD/www/luci-static/zte-home/home.css"                  "$DEST/zte-home/home.css"
cp -f "$TMPD/www/luci-static/zwrt/cascade.css"                   "$DEST/zwrt/cascade.css"
cp -f "$TMPD/www/luci-static/zwrt/logo.svg"                      "$DEST/zwrt/logo.svg"
cp -f "$TMPD/www/luci-static/resources/menu-zwrt.js"             "$DEST/resources/menu-zwrt.js"
cp -f "$TMPD/usr/share/luci/menu.d/luci-app-zte-home.json"       /usr/share/luci/menu.d/luci-app-zte-home.json
cp -f "$TMPD/usr/share/rpcd/acl.d/luci-app-zte-home.json"        /usr/share/rpcd/acl.d/luci-app-zte-home.json
cp -f "$TMPD/usr/share/rpcd/acl.d/zte.pon.json"                  /usr/share/rpcd/acl.d/zte.pon.json
cp -f "$TMPD/usr/libexec/rpcd/zte.pon"                           /usr/libexec/rpcd/zte.pon
chmod 0755 /usr/libexec/rpcd/zte.pon

log "重启 rpcd ..."
/etc/init.d/rpcd restart >/dev/null 2>&1 || true

if [ "$SET_HOME" = 1 ]; then
  log "设为默认首页 ..."
  uci -q set luci.main.homepage='admin/zwrt-home' 2>/dev/null || true
  uci -q commit luci 2>/dev/null || true
fi
if [ "$SET_THEME" = 1 ]; then
  log "切换默认主题为 zwrt ..."
  uci -q set luci.main.theme='zwrt' 2>/dev/null || true
  uci -q set luci.main.mediaurlbase='/luci-static/zwrt' 2>/dev/null || true
  uci -q commit luci 2>/dev/null || true
fi

log "============================================"
log "安装完成！ZWRT 首页主题"
log "入口：登录后台即见（--set-home）或 菜单 →「网络总览」"
log "没显示就清浏览器缓存 / 退出重登 LuCI"
log "============================================"
exit 0
