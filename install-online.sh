#!/bin/sh
# ============================================================================
# ZWRT 主题 · 在线一键安装（逐文件 wget，无 base64 / 无解包 / 无 tar）
# 来源：AV5 实机成功主题原样移植（Z logo + ZWRT）
#   1) 侧栏主题层：ucode 模板(header/footer/sysauth) + zwrt 静态资源 + menu-zwrt.js
#   2) 网络总览：zte-home view + 相关ACL
#   3) 【主页】AV5 原版 maofan 主页完整应用：
#        - 后端 rpcd/maofan + /usr/share/maofan/*.uc (snapshot/collector等)
#        - 前端 view/maofan/overview.js + maofan/{core,dashboard,overlays}.js/css
#        - 定时采集服务 maofan-collector，首页 admin/dashboard
# 适用：LuCI 24.10+ / 25.12（menu.d + ucode 模板架构）的 OpenWrt/ZWRT/immortalWrt/QWRT
# 在路由器 root 下运行。用法：
#   wget -qO /tmp/z.sh <脚本URL> && chmod 777 /tmp/z.sh && /tmp/z.sh --set-home --theme
# 参数：--set-home 设maofan主页为首页(推荐)  --theme 切zwrt主题壳(推荐)  --cdn 用CDN备用源
# ============================================================================
set -e
log(){ echo "[zwrt] $*"; }
die(){ echo "[zwrt] ERROR: $*" >&2; exit 1; }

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

TMPD="/tmp/.zwrt-install-$$"
trap 'rm -rf "$TMPD"' EXIT INT TERM
mkdir -p "$TMPD"

# ===== 全部文件（相对 files/ 的路径）=====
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

log "下载源: $SRC"
log "逐个下载主题文件到 $TMPD ..."
for f in $REL; do
  [ -n "$f" ] || continue
  mkdir -p "$TMPD/$(dirname "$f")"
  wget -qO "$TMPD/$f" "$SRC/$f" || die "下载失败(可试 --cdn): $SRC/$f"
  [ -s "$TMPD/$f" ] || die "下载到空文件: $f"
done
[ -s "$TMPD/www/luci-static/resources/view/maofan/overview.js" ] || die "主页 overview.js 没下载成功"
[ -s "$TMPD/usr/share/maofan/snapshot.uc" ] || die "主页后端 snapshot.uc 没下载成功"
[ -s "$TMPD/usr/share/ucode/luci/template/themes/zwrt/header.ut" ] || die "模板 header 没下载成功"

# ===== 定位 LuCI 静态目录 =====
if [ -d /www/luci-static/resources ]; then DEST=/www/luci-static
elif [ -d /usr/share/luci ]; then DEST=/usr/share/luci-static
else DEST=/www/luci-static; fi
log "LuCI 静态目录: $DEST"

TPL=/usr/share/ucode/luci/template/themes/zwrt

# ===== 清理旧的假主页菜单(若之前装过) =====
rm -f /usr/share/luci/menu.d/zzz-luci-app-zwrt-dashboard.json 2>/dev/null || true

log "安装侧栏主题静态资源 ..."
mkdir -p \
  "$DEST/resources/view/zte-home" "$DEST/resources/view/maofan" \
  "$DEST/resources/maofan" \
  "$DEST/resources/preload" \
  "$DEST/resources/zte-app-icons" \
  "$DEST/zte-home" "$DEST/zwrt" \
  /usr/share/luci/menu.d /usr/share/rpcd/acl.d /usr/share/rpcd/ucode /usr/libexec/rpcd /usr/share/maofan

cp -f "$TMPD/www/luci-static/resources/view/zte-home/index.js"   "$DEST/resources/view/zte-home/index.js"
cp -f "$TMPD/www/luci-static/resources/preload/zte_ota_notify.js" "$DEST/resources/preload/zte_ota_notify.js"
cp -f "$TMPD/www/luci-static/resources/zte-app-icons/apps.json"   "$DEST/resources/zte-app-icons/apps.json"
cp -f "$TMPD/www/luci-static/resources/zte-app-icons/sprite.webp" "$DEST/resources/zte-app-icons/sprite.webp"
cp -f "$TMPD/www/luci-static/zte-home/home.css"                  "$DEST/zte-home/home.css"
cp -f "$TMPD/www/luci-static/zwrt/cascade.css"                   "$DEST/zwrt/cascade.css"
cp -f "$TMPD/www/luci-static/zwrt/logo.svg"                      "$DEST/zwrt/logo.svg"
cp -f "$TMPD/www/luci-static/resources/menu-zwrt.js"             "$DEST/resources/menu-zwrt.js"
cp -f "$TMPD/usr/share/luci/menu.d/luci-app-zte-home.json"       /usr/share/luci/menu.d/luci-app-zte-home.json
cp -f "$TMPD/usr/share/luci/menu.d/zzz-luci-app-maofan.json"     /usr/share/luci/menu.d/zzz-luci-app-maofan.json
cp -f "$TMPD/usr/share/rpcd/acl.d/luci-app-zte-home.json"        /usr/share/rpcd/acl.d/luci-app-zte-home.json
cp -f "$TMPD/usr/share/rpcd/acl.d/zte.pon.json"                  /usr/share/rpcd/acl.d/zte.pon.json
cp -f "$TMPD/usr/share/rpcd/acl.d/zte.home2.json"                 /usr/share/rpcd/acl.d/zte.home2.json
cp -f "$TMPD/usr/share/rpcd/acl.d/luci-app-maofan.json"          /usr/share/rpcd/acl.d/luci-app-maofan.json
# 网络总览取数 handler (ucode 插件, 提供 ubus zte.home2)
cp -f "$TMPD/usr/share/rpcd/ucode/zte.pon.uc"                    /usr/share/rpcd/ucode/zte.pon.uc
chmod 0644 /usr/share/rpcd/ucode/zte.pon.uc

log "安装 ucode 模板(侧栏品牌/页脚/登录页) ..."
mkdir -p "$TPL"
cp -f "$TMPD/usr/share/ucode/luci/template/themes/zwrt/header.ut"  "$TPL/header.ut"
cp -f "$TMPD/usr/share/ucode/luci/template/themes/zwrt/footer.ut"  "$TPL/footer.ut"
cp -f "$TMPD/usr/share/ucode/luci/template/themes/zwrt/sysauth.ut" "$TPL/sysauth.ut"
chmod 0644 "$TPL"/*.ut

log "安装【主页】maofan 应用(后端+前端+采集)..."
# 前端
cp -f "$TMPD/www/luci-static/resources/maofan/core.js"        "$DEST/resources/maofan/core.js"
cp -f "$TMPD/www/luci-static/resources/maofan/dashboard.css"  "$DEST/resources/maofan/dashboard.css"
cp -f "$TMPD/www/luci-static/resources/maofan/dashboard.js"   "$DEST/resources/maofan/dashboard.js"
cp -f "$TMPD/www/luci-static/resources/maofan/overlays.js"    "$DEST/resources/maofan/overlays.js"
cp -f "$TMPD/www/luci-static/resources/view/maofan/overview.js" "$DEST/resources/view/maofan/overview.js"
# 后端 rpcd + ucode
cp -f "$TMPD/usr/libexec/rpcd/maofan" /usr/libexec/rpcd/maofan
chmod 0755 /usr/libexec/rpcd/maofan
for uc in collector config_backup connections-graph connections conntrack-accounting device_save iputil settings_save snapshot static_ip stun upgrade wallpapers wan wifi; do
  cp -f "$TMPD/usr/share/maofan/$uc.uc" "/usr/share/maofan/$uc.uc"
done
chmod 0644 /usr/share/maofan/*.uc
# 配置 + 采集服务
[ -f /etc/config/maofan ] || cp -f "$TMPD/etc/config/maofan" /etc/config/maofan
cp -f "$TMPD/etc/init.d/maofan-collector" /etc/init.d/maofan-collector
chmod 0755 /etc/init.d/maofan-collector

# ===== 注册主题(让它在 系统→系统→主题 里可选) =====
log "注册 ZWRT 主题 ..."
uci -q get luci.themes.ZWRT >/dev/null 2>&1 || uci -q add_list luci.themes.ZWRT='/luci-static/zwrt' 2>/dev/null || true
uci -q get luci.themes.ZWRT >/dev/null 2>&1 || uci -q set luci.themes.ZWRT='/luci-static/zwrt' 2>/dev/null || true

if [ "$SET_THEME" = 1 ]; then
  log "切换默认主题为 zwrt ..."
  uci -q set luci.main.theme='zwrt' 2>/dev/null || true
  uci -q set luci.main.mediaurlbase='/luci-static/zwrt' 2>/dev/null || true
fi
if [ "$SET_HOME" = 1 ]; then
  log "设 maofan 主页为默认首页 ..."
  uci -q set luci.main.homepage='admin/dashboard' 2>/dev/null || true
fi
uci -q commit luci 2>/dev/null || true

log "重启服务 ..."
/etc/init.d/rpcd restart >/dev/null 2>&1 || true
/etc/init.d/uhttpd restart >/dev/null 2>&1 || true
/etc/init.d/maofan-collector enable >/dev/null 2>&1 || true
/etc/init.d/maofan-collector restart >/dev/null 2>&1 || /etc/init.d/maofan-collector start >/dev/null 2>&1 || true

log "============================================"
log "安装完成！ZWRT 主题（Z logo + ZWRT）"
log "主页：登录即见(maofan 网络总览风格)；侧栏也有 主页 + 网络总览"
log "左上角应为 Z logo + ZWRT；没变化就 退出重登 / 清缓存(Ctrl+F5)"
log "============================================"
exit 0
