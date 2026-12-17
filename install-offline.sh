#!/bin/sh
# ============================================================================
# ZWRT 主题 · 离线一键安装（配套 zwrt-offline.tar.gz，全程不联网）
# 用法：把 install-offline.sh 和 files/ 目录一起放到路由器同一目录（如 /tmp）
#   cd /tmp && chmod 777 install-offline.sh && ./install-offline.sh --set-home --theme
# 适合设备 HTTPS 下载不通（代理 fake-ip 坏掉）的情况。
# ============================================================================
set -e
log(){ echo "[zwrt] $*"; }
die(){ echo "[zwrt] ERROR: $*" >&2; exit 1; }

DIR=$(cd "$(dirname "$0")" && pwd)
SRC="$DIR/files"
[ -d "$SRC" ] || die "找不到 $SRC 目录，请把 files/ 和本脚本放同一目录"

SET_HOME=0; SET_THEME=0
for a in "$@"; do
  case "$a" in
    --set-home) SET_HOME=1 ;;
    --theme) SET_THEME=1 ;;
  esac
done

REL="
usr/share/ucode/luci/template/themes/zwrt/header.ut
usr/share/ucode/luci/template/themes/zwrt/footer.ut
usr/share/ucode/luci/template/themes/zwrt/sysauth.ut
usr/share/luci/menu.d/luci-app-zte-home.json
usr/share/luci/menu.d/zzz-luci-app-maofan.json
usr/share/rpcd/acl.d/luci-app-zte-home.json
usr/share/rpcd/acl.d/zte.pon.json
usr/share/rpcd/acl.d/zte.home2.json
usr/share/rpcd/ucode/zte.pon.uc
usr/share/rpcd/acl.d/luci-app-maofan.json
www/luci-static/resources/view/zte-home/index.js
www/luci-static/resources/preload/zte_ota_notify.js
www/luci-static/resources/zte-app-icons/apps.json
www/luci-static/resources/zte-app-icons/sprite.webp
www/luci-static/zte-home/home.css
www/luci-static/zwrt/cascade.css
www/luci-static/zwrt/logo.svg
www/luci-static/resources/menu-zwrt.js
usr/libexec/rpcd/maofan
usr/share/maofan/collector.uc
usr/share/maofan/config_backup.uc
usr/share/maofan/connections-graph.uc
usr/share/maofan/connections.uc
usr/share/maofan/conntrack-accounting.uc
usr/share/maofan/device_save.uc
usr/share/maofan/iputil.uc
usr/share/maofan/settings_save.uc
usr/share/maofan/snapshot.uc
usr/share/maofan/static_ip.uc
usr/share/maofan/stun.uc
usr/share/maofan/upgrade.uc
usr/share/maofan/wallpapers.uc
usr/share/maofan/wan.uc
usr/share/maofan/wifi.uc
etc/config/maofan
etc/init.d/maofan-collector
www/luci-static/resources/maofan/core.js
www/luci-static/resources/maofan/dashboard.css
www/luci-static/resources/maofan/dashboard.js
www/luci-static/resources/maofan/overlays.js
www/luci-static/resources/view/maofan/overview.js
"

log "离线源文件: $SRC"
for f in $REL; do
  [ -n "$f" ] || continue
  [ -f "$SRC/$f" ] || die "缺少文件: $f"
  [ -s "$SRC/$f" ] || die "空文件: $f"
done
log "文件校验通过 ($(echo $REL | wc -w) 个)"

if [ -d /www/luci-static/resources ]; then DEST=/www/luci-static
elif [ -d /usr/share/luci ]; then DEST=/usr/share/luci-static
else DEST=/www/luci-static; fi
log "LuCI 静态目录: $DEST"
TPL=/usr/share/ucode/luci/template/themes/zwrt

rm -f /usr/share/luci/menu.d/zzz-luci-app-zwrt-dashboard.json 2>/dev/null || true

log "安装侧栏主题静态资源 ..."
mkdir -p \
  "$DEST/resources/view/zte-home" "$DEST/resources/view/maofan" \
  "$DEST/resources/maofan" "$DEST/resources/preload" \
  "$DEST/resources/zte-app-icons" "$DEST/zte-home" "$DEST/zwrt" \
  /usr/share/luci/menu.d /usr/share/rpcd/acl.d /usr/share/rpcd/ucode /usr/libexec/rpcd /usr/share/maofan

cp -f "$SRC/www/luci-static/resources/view/zte-home/index.js"   "$DEST/resources/view/zte-home/index.js"
cp -f "$SRC/www/luci-static/resources/preload/zte_ota_notify.js" "$DEST/resources/preload/zte_ota_notify.js"
cp -f "$SRC/www/luci-static/resources/zte-app-icons/apps.json"   "$DEST/resources/zte-app-icons/apps.json"
cp -f "$SRC/www/luci-static/resources/zte-app-icons/sprite.webp" "$DEST/resources/zte-app-icons/sprite.webp"
cp -f "$SRC/www/luci-static/zte-home/home.css"                  "$DEST/zte-home/home.css"
cp -f "$SRC/www/luci-static/zwrt/cascade.css"                   "$DEST/zwrt/cascade.css"
cp -f "$SRC/www/luci-static/zwrt/logo.svg"                      "$DEST/zwrt/logo.svg"
cp -f "$SRC/www/luci-static/resources/menu-zwrt.js"             "$DEST/resources/menu-zwrt.js"
cp -f "$SRC/usr/share/luci/menu.d/luci-app-zte-home.json"       /usr/share/luci/menu.d/luci-app-zte-home.json
cp -f "$SRC/usr/share/luci/menu.d/zzz-luci-app-maofan.json"     /usr/share/luci/menu.d/zzz-luci-app-maofan.json
cp -f "$SRC/usr/share/rpcd/acl.d/luci-app-zte-home.json"        /usr/share/rpcd/acl.d/luci-app-zte-home.json
cp -f "$SRC/usr/share/rpcd/acl.d/zte.pon.json"                  /usr/share/rpcd/acl.d/zte.pon.json
cp -f "$SRC/usr/share/rpcd/acl.d/zte.home2.json"                /usr/share/rpcd/acl.d/zte.home2.json
cp -f "$SRC/usr/share/rpcd/acl.d/luci-app-maofan.json"          /usr/share/rpcd/acl.d/luci-app-maofan.json
cp -f "$SRC/usr/share/rpcd/ucode/zte.pon.uc"                    /usr/share/rpcd/ucode/zte.pon.uc
chmod 0644 /usr/share/rpcd/ucode/zte.pon.uc

log "安装 ucode 模板 ..."
mkdir -p "$TPL"
cp -f "$SRC/usr/share/ucode/luci/template/themes/zwrt/header.ut"  "$TPL/header.ut"
cp -f "$SRC/usr/share/ucode/luci/template/themes/zwrt/footer.ut"  "$TPL/footer.ut"
cp -f "$SRC/usr/share/ucode/luci/template/themes/zwrt/sysauth.ut" "$TPL/sysauth.ut"
chmod 0644 "$TPL"/*.ut

log "安装 maofan 主页应用 ..."
cp -f "$SRC/www/luci-static/resources/maofan/core.js"        "$DEST/resources/maofan/core.js"
cp -f "$SRC/www/luci-static/resources/maofan/dashboard.css"  "$DEST/resources/maofan/dashboard.css"
cp -f "$SRC/www/luci-static/resources/maofan/dashboard.js"   "$DEST/resources/maofan/dashboard.js"
cp -f "$SRC/www/luci-static/resources/maofan/overlays.js"    "$DEST/resources/maofan/overlays.js"
cp -f "$SRC/www/luci-static/resources/view/maofan/overview.js" "$DEST/resources/view/maofan/overview.js"
cp -f "$SRC/usr/libexec/rpcd/maofan" /usr/libexec/rpcd/maofan
chmod 0755 /usr/libexec/rpcd/maofan
for uc in collector config_backup connections-graph connections conntrack-accounting device_save iputil settings_save snapshot static_ip stun upgrade wallpapers wan wifi; do
  cp -f "$SRC/usr/share/maofan/$uc.uc" "/usr/share/maofan/$uc.uc"
done
chmod 0644 /usr/share/maofan/*.uc
[ -f /etc/config/maofan ] || cp -f "$SRC/etc/config/maofan" /etc/config/maofan
cp -f "$SRC/etc/init.d/maofan-collector" /etc/init.d/maofan-collector
chmod 0755 /etc/init.d/maofan-collector

log "注册并切换主题 ..."
uci -q get luci.themes.ZWRT >/dev/null 2>&1 || uci -q add_list luci.themes.ZWRT='/luci-static/zwrt' 2>/dev/null || true
uci -q get luci.themes.ZWRT >/dev/null 2>&1 || uci -q set luci.themes.ZWRT='/luci-static/zwrt' 2>/dev/null || true
if [ "$SET_THEME" = 1 ]; then
  uci -q set luci.main.theme='zwrt' 2>/dev/null || true
  uci -q set luci.main.mediaurlbase='/luci-static/zwrt' 2>/dev/null || true
fi
if [ "$SET_HOME" = 1 ]; then
  uci -q set luci.main.homepage='admin/dashboard' 2>/dev/null || true
fi
uci -q commit luci 2>/dev/null || true

log "重启服务 ..."
/etc/init.d/rpcd restart >/dev/null 2>&1 || true
/etc/init.d/uhttpd restart >/dev/null 2>&1 || true
/etc/init.d/maofan-collector enable >/dev/null 2>&1 || true
/etc/init.d/maofan-collector restart >/dev/null 2>&1 || /etc/init.d/maofan-collector start >/dev/null 2>&1 || true

log "============================================"
log "离线安装完成！ZWRT 主题（Z logo + ZWRT）"
log "退出重登 / Ctrl+F5 清缓存后生效"
log "============================================"
exit 0
