#!/bin/sh
# ============================================================================
# ZWRT 主题 · 在线一键安装（逐文件 wget，无 base64 / 无解包 / 无 tar）
# 来源：AV5 实机成功主题原样移植（Z logo + ZWRT），完整两层：
#   1) 静态资源 /www/luci-static/   —— 首页、CSS、图标、侧栏脚本
#   2) ucode 模板 /usr/share/ucode/luci/template/themes/zwrt/ —— 侧栏header/页脚/登录页
# 适用：LuCI 24.10+ / 25.12（menu.d + ucode 模板架构）的 OpenWrt/ZWRT/immortalWrt/QWRT
# 在路由器 root 下运行。用法：
#   wget -qO /tmp/z.sh <脚本URL> && chmod 777 /tmp/z.sh && /tmp/z.sh --set-home --theme
# 参数：--set-home 设为默认首页  --theme 切换默认主题(推荐)  --cdn 用CDN备用源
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
# ucode 模板层（侧栏品牌/页脚/登录页 —— 左上角 ZWRT + Z logo 就靠它）
REL="usr/share/ucode/luci/template/themes/zwrt/header.ut
usr/share/ucode/luci/template/themes/zwrt/footer.ut
usr/share/ucode/luci/template/themes/zwrt/sysauth.ut
usr/share/luci/menu.d/luci-app-zte-home.json
usr/share/luci/menu.d/zzz-luci-app-zwrt-dashboard.json
usr/share/rpcd/acl.d/luci-app-zte-home.json
usr/share/rpcd/acl.d/zte.pon.json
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
  wget -qO "$TMPD/$f" "$SRC/$f" || die "下载失败(可试 --cdn): $SRC/$f"
  [ -s "$TMPD/$f" ] || die "下载到空文件: $f"
done
[ -s "$TMPD/www/luci-static/resources/view/zte-home/index.js" ] || die "首页文件没下载成功"
[ -s "$TMPD/usr/share/ucode/luci/template/themes/zwrt/header.ut" ] || die "模板 header 没下载成功"

# ===== 定位 LuCI 静态目录 =====
if [ -d /www/luci-static/resources ]; then DEST=/www/luci-static
elif [ -d /usr/share/luci ]; then DEST=/usr/share/luci-static
else DEST=/www/luci-static; fi
log "LuCI 静态目录: $DEST"

TPL=/usr/share/ucode/luci/template/themes/zwrt
log "安装静态资源 ..."
mkdir -p \
  "$DEST/resources/view/zte-home" \
  "$DEST/resources/preload" \
  "$DEST/resources/zte-app-icons" \
  "$DEST/zte-home" "$DEST/zwrt" \
  /usr/share/luci/menu.d /usr/share/rpcd/acl.d

cp -f "$TMPD/www/luci-static/resources/view/zte-home/index.js"   "$DEST/resources/view/zte-home/index.js"
cp -f "$TMPD/www/luci-static/resources/preload/zte_ota_notify.js" "$DEST/resources/preload/zte_ota_notify.js"
cp -f "$TMPD/www/luci-static/resources/zte-app-icons/apps.json"   "$DEST/resources/zte-app-icons/apps.json"
cp -f "$TMPD/www/luci-static/resources/zte-app-icons/sprite.webp" "$DEST/resources/zte-app-icons/sprite.webp"
cp -f "$TMPD/www/luci-static/zte-home/home.css"                  "$DEST/zte-home/home.css"
cp -f "$TMPD/www/luci-static/zwrt/cascade.css"                   "$DEST/zwrt/cascade.css"
cp -f "$TMPD/www/luci-static/zwrt/logo.svg"                      "$DEST/zwrt/logo.svg"
cp -f "$TMPD/www/luci-static/resources/menu-zwrt.js"             "$DEST/resources/menu-zwrt.js"
cp -f "$TMPD/usr/share/luci/menu.d/luci-app-zte-home.json"       /usr/share/luci/menu.d/luci-app-zte-home.json
cp -f "$TMPD/usr/share/luci/menu.d/zzz-luci-app-zwrt-dashboard.json" /usr/share/luci/menu.d/zzz-luci-app-zwrt-dashboard.json
cp -f "$TMPD/usr/share/rpcd/acl.d/luci-app-zte-home.json"        /usr/share/rpcd/acl.d/luci-app-zte-home.json
cp -f "$TMPD/usr/share/rpcd/acl.d/zte.pon.json"                  /usr/share/rpcd/acl.d/zte.pon.json

log "安装 ucode 模板(侧栏品牌/页脚/登录页) ..."
mkdir -p "$TPL"
cp -f "$TMPD/usr/share/ucode/luci/template/themes/zwrt/header.ut"  "$TPL/header.ut"
cp -f "$TMPD/usr/share/ucode/luci/template/themes/zwrt/footer.ut"  "$TPL/footer.ut"
cp -f "$TMPD/usr/share/ucode/luci/template/themes/zwrt/sysauth.ut" "$TPL/sysauth.ut"
chmod 0644 "$TPL"/*.ut

# ===== 注册主题(让它在 系统→系统→主题 里可选) =====
log "注册 ZWRT 主题 ..."
uci -q get luci.themes.ZWRT >/dev/null 2>&1 || uci -q add_list luci.themes.ZWRT='/luci-static/zwrt' 2>/dev/null || true
# 部分版本 luci.themes 是 internal，add_list 不适用；用 set 兜底
uci -q get luci.themes.ZWRT >/dev/null 2>&1 || uci -q set luci.themes.ZWRT='/luci-static/zwrt' 2>/dev/null || true

if [ "$SET_THEME" = 1 ]; then
  log "切换默认主题为 zwrt ..."
  uci -q set luci.main.theme='zwrt' 2>/dev/null || true
  uci -q set luci.main.mediaurlbase='/luci-static/zwrt' 2>/dev/null || true
fi
if [ "$SET_HOME" = 1 ]; then
  log "设为默认首页 ..."
  uci -q set luci.main.homepage='admin/zwrt-home' 2>/dev/null || true
fi
uci -q commit luci 2>/dev/null || true

log "重启服务 ..."
/etc/init.d/rpcd restart >/dev/null 2>&1 || true
/etc/init.d/uhttpd restart >/dev/null 2>&1 || true

log "============================================"
log "安装完成！ZWRT 主题（Z logo + ZWRT）"
log "左上角应为 Z logo + ZWRT；入口：登录即见 或 菜单→网络总览"
log "没变化就 退出重登 / 清浏览器缓存 (Ctrl+F5)"
log "============================================"
exit 0
