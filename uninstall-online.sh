#!/bin/sh
# ZWRT 主题 · 在线一键卸载（本脚本下载到 /tmp 后执行，内部只删文件、不联网）
# 用法(路由器 root 下一条命令)：
#   wget -qO /tmp/u.sh https://raw.githubusercontent.com/xmj1018/zwrt-home-theme/master/uninstall-online.sh && chmod 777 /tmp/u.sh && /tmp/u.sh
# ============================================================================
# ZWRT 主题 + maofan 主页 · 卸载脚本
# 只删本主题/主页装入的文件，尽量不动系统其它配置
# 在路由器 root 下运行：sh /tmp/uninstall.sh
# ============================================================================
set -e
log(){ echo "[zwrt-uninstall] $*"; }

if [ -d /www/luci-static/resources ]; then WWW=/www; else WWW=/usr/share; fi
DEST="$WWW/luci-static"

log "停止并禁用 maofan 采集服务 ..."
/etc/init.d/maofan-collector stop   >/dev/null 2>&1 || true
/etc/init.d/maofan-collector disable >/dev/null 2>&1 || true

log "删除【主页】maofan 应用(后端+前端+采集+配置) ..."
rm -f "$DEST/resources/view/maofan/overview.js"
rmdir "$DEST/resources/view/maofan" 2>/dev/null || true
rm -f "$DEST/resources/maofan/core.js" "$DEST/resources/maofan/dashboard.css" \
      "$DEST/resources/maofan/dashboard.js" "$DEST/resources/maofan/overlays.js"
rmdir "$DEST/resources/maofan" 2>/dev/null || true
rm -f /usr/libexec/rpcd/maofan
rm -f /usr/share/maofan/*.uc
rmdir /usr/share/maofan 2>/dev/null || true
rm -f /usr/share/luci/menu.d/zzz-luci-app-maofan.json
rm -f /usr/share/rpcd/acl.d/luci-app-maofan.json
rm -f /etc/init.d/maofan-collector
# 配置保留还是删除？默认删除主题自带配置；若你改过可注释掉下行
rm -f /etc/config/maofan
rm -f /tmp/maofan-history.json /tmp/maofan-daily.json 2>/dev/null || true

log "删除网络总览(zte-home)与侧栏主题资源 ..."
rm -f "$DEST/resources/view/zte-home/index.js"
rmdir "$DEST/resources/view/zte-home" 2>/dev/null || true
rm -f "$DEST/resources/preload/zte_ota_notify.js"
rm -f "$DEST/resources/zte-app-icons/apps.json" "$DEST/resources/zte-app-icons/sprite.webp"
rmdir "$DEST/resources/zte-app-icons" 2>/dev/null || true
rm -f "$DEST/zte-home/home.css"
rmdir "$DEST/zte-home" 2>/dev/null || true
rm -f "$DEST/resources/menu-zwrt.js"
rm -f /usr/share/luci/menu.d/luci-app-zte-home.json
rm -f /usr/share/rpcd/acl.d/luci-app-zte-home.json
rm -f /usr/share/rpcd/acl.d/zte.pon.json
rm -f /usr/share/rpcd/acl.d/zte.home2.json
rm -f /usr/share/rpcd/ucode/zte.pon.uc
rm -f /usr/libexec/rpcd/zte.pon

log "删除 zwrt ucode 模板(侧栏品牌/页脚/登录页) ..."
rm -f /usr/share/ucode/luci/template/themes/zwrt/header.ut \
      /usr/share/ucode/luci/template/themes/zwrt/footer.ut \
      /usr/share/ucode/luci/template/themes/zwrt/sysauth.ut
rmdir /usr/share/ucode/luci/template/themes/zwrt 2>/dev/null || true
# 清理旧的假主页菜单残留
rm -f /usr/share/luci/menu.d/zzz-luci-app-zwrt-dashboard.json 2>/dev/null || true

log "恢复默认主题/首页设置 ..."
uci -q delete luci.themes.ZWRT 2>/dev/null || true
uci -q delete luci.main.homepage 2>/dev/null || true
cur=$(uci -q get luci.main.theme 2>/dev/null || true)
[ "$cur" = "zwrt" ] && uci -q set luci.main.theme='bootstrap' 2>/dev/null || true
mb=$(uci -q get luci.main.mediaurlbase 2>/dev/null || true)
[ "$mb" = "/luci-static/zwrt" ] && uci -q set luci.main.mediaurlbase='/luci-static/bootstrap' 2>/dev/null || true
uci -q commit luci 2>/dev/null || true

log "重启服务 ..."
/etc/init.d/rpcd restart   >/dev/null 2>&1 || true
/etc/init.d/uhttpd restart >/dev/null 2>&1 || true

log "============================================"
log "卸载完成！刷新浏览器(退出重登/Ctrl+F5)即恢复原主题"
log "============================================"
exit 0
