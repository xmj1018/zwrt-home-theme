#!/bin/sh
# FerroOS 首页主题 · 卸载脚本（只删本主题文件，不动系统其它部分）
set -e
log(){ echo "[ferro-uninstall] $*"; }

if [ -d /www/luci-static/resources ]; then WWW=/www; else WWW=/usr/share; fi
DEST="$WWW/luci-static"

log "删除首页 view / CSS / 图标 / 菜单 / ACL / RPC ..."
rm -f "$DEST/resources/view/zte-home/index.js"
rmdir "$DEST/resources/view/zte-home" 2>/dev/null || true
rm -f "$DEST/resources/preload/zte_ota_notify.js"
rm -f "$DEST/resources/zte-app-icons/apps.json" "$DEST/resources/zte-app-icons/sprite.webp"
rmdir "$DEST/resources/zte-app-icons" 2>/dev/null || true
rm -f "$DEST/zte-home/home.css"
rmdir "$DEST/zte-home" 2>/dev/null || true
rm -f /usr/share/luci/menu.d/luci-app-zte-home.json
rm -f /usr/share/rpcd/acl.d/luci-app-zte-home.json
rm -f /usr/share/rpcd/acl.d/zte.pon.json
rm -f /usr/libexec/rpcd/zte.pon

log "恢复默认首页设置（若曾设置）..."
uci -q delete luci.main.homepage 2>/dev/null || true
uci -q commit luci 2>/dev/null || true

log "重启 rpcd ..."
/etc/init.d/rpcd restart >/dev/null 2>&1 || true

log "完成。刷新浏览器即恢复原主题。"
