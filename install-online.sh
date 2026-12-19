#!/bin/sh
# ============================================================================
# ZWRT 主题 · 在线一键安装（多源自适应：逐文件 wget，全失败自动切 codeload 整包）
# 来源：AV5 实机成功主题原样移植（Z logo + ZWRT）
#   1) 侧栏主题层：ucode 模板(header/footer/sysauth) + zwrt 静态资源 + menu-zwrt.js
#   2) 网络总览：zte-home view + 相关ACL
#   3) 【主页】AV5 原版 maofan 主页完整应用：
#        - 后端 rpcd/maofan + /usr/share/maofan/*.uc (snapshot/collector等)
#        - 前端 view/maofan/overview.js + maofan/{core,dashboard,overlays}.js/css
#        - 定时采集服务 maofan-collector，首页 admin/dashboard
# 适用：LuCI 24.10+ / 25.12（menu.d + ucode 模板架构）的 OpenWrt/ZWRT/immortalWrt/QWRT
# 在路由器 root 下运行。本脚本会依次探测 raw/github/jsdelivr/gh-proxy，
# 命中一个即可逐文件下载；全部不可达时用 codeload 整包兜底（需 tar，绝大多数固件都有）。
# 用法：
#   wget -qO /tmp/z.sh <脚本URL> && chmod 777 /tmp/z.sh && /tmp/z.sh --set-home --theme
# 参数：--set-home 设maofan主页为首页(推荐)  --theme 切zwrt主题壳(推荐)
#       --cdn 优先用CDN源  --proxy 同 --cdn（代理环境加速）
# 注意：如果连本脚本都 wget 不下来（raw 被重置），请改用 README 里的
#       codeload 整包一条命令，它不依赖 raw/jsdelivr。
# ============================================================================
set -e
log(){ echo "[zwrt] $*"; }
die(){ echo "[zwrt] ERROR: $*" >&2; exit 1; }

# ---- 多源自适应：有代理走 raw/github，无代理走 codeload 整包或 gh-proxy ----
SRC_BASE="https://raw.githubusercontent.com/xmj1018/zwrt-home-theme/master/files"
SOURCES="
https://raw.githubusercontent.com/xmj1018/zwrt-home-theme/master/files
https://cdn.jsdelivr.net/gh/xmj1018/zwrt-home-theme@master/files
https://github.com/xmj1018/zwrt-home-theme/raw/refs/heads/master/files
https://gh-proxy.com/https://raw.githubusercontent.com/xmj1018/zwrt-home-theme/master/files
"
CODELOAD="https://codeload.github.com/xmj1018/zwrt-home-theme/tar.gz/refs/heads/master"
SET_HOME=0; SET_THEME=0; PREFER_CDN=0; LOCAL_TAR=""
while [ $# -gt 0 ]; do
  case "$1" in
    --set-home) SET_HOME=1 ;;
    --theme) SET_THEME=1 ;;
    --cdn|--proxy) PREFER_CDN=1 ;;
    --from-tar) LOCAL_TAR="$2"; shift 2; continue ;;
  esac
  shift
done
if [ "$PREFER_CDN" = 1 ]; then
  SOURCES="
https://cdn.jsdelivr.net/gh/xmj1018/zwrt-home-theme@master/files
https://raw.githubusercontent.com/xmj1018/zwrt-home-theme/master/files
https://github.com/xmj1018/zwrt-home-theme/raw/refs/heads/master/files
https://gh-proxy.com/https://raw.githubusercontent.com/xmj1018/zwrt-home-theme/master/files
"
fi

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

# ===== 多源探测：挑一个能拉到文件的源 =====
# 带重试的下载函数：网络间歇性通断时多试几次
dl_retry() {
  url="$1"; out="$2"; tries="$3"
  i=1
  while [ "$i" -le "$tries" ]; do
    rm -f "$out"
    if wget -q -T 45 -O "$out" "$url" 2>/dev/null && [ -s "$out" ]; then return 0; fi
    if command -v curl >/dev/null 2>&1; then
      if curl -kLfsS -m 45 -o "$out" "$url" 2>/dev/null && [ -s "$out" ]; then return 0; fi
    fi
    i=$((i+1))
  done
  return 1
}

# 探测用小文件（有本地包时跳过联网探测）
PROBE="usr/share/ucode/luci/template/themes/zwrt/header.ut"
GOOD_SRC=""
if [ -z "$LOCAL_TAR" ]; then
  for s in $SOURCES; do
    log "探测源: $s"
    if dl_retry "$s/$PROBE" "$TMPD/.probe" 2; then GOOD_SRC="$s"; break; fi
  done
fi

# 整包兜底：不挑网络环境，一个包拿到全部文件（重试4次应对间歇断连）
fallback_bundle() {
  log "改用 codeload 整包兜底（不挑网络环境，最多重试4次）..."
  dl_retry "$CODELOAD" "$TMPD/repo.tgz" 4 || die "codeload 整包下载失败（设备对 GitHub 全封，请用 README 的完全离线方式）"
  tar -xzf "$TMPD/repo.tgz" -C "$TMPD" 2>/dev/null || die "整包解压失败"
  FILES_ROOT="$TMPD/zwrt-home-theme-master/files"
}

FILES_ROOT="$TMPD"
if [ -n "$LOCAL_TAR" ]; then
  log "使用本地 tar 包: $LOCAL_TAR"
  [ -s "$LOCAL_TAR" ] || die "本地 tar 包不存在或为空: $LOCAL_TAR"
  tar -xzf "$LOCAL_TAR" -C "$TMPD" 2>/dev/null || die "本地 tar 包解压失败"
  FILES_ROOT="$TMPD/zwrt-home-theme-master/files"
elif [ -n "$GOOD_SRC" ]; then
  log "命中源: $GOOD_SRC"
  log "逐个下载主题文件到 $TMPD ..."
  ALL_OK=1
  for f in $REL; do
    [ -n "$f" ] || continue
    mkdir -p "$TMPD/$(dirname "$f")"
    got=0
    for s in $GOOD_SRC $SOURCES; do
      [ -n "$s" ] || continue
      if wget -q -T 20 -O "$TMPD/$f" "$s/$f" 2>/dev/null && [ -s "$TMPD/$f" ]; then got=1; break; fi
    done
    if [ "$got" != 1 ]; then ALL_OK=0; break; fi
  done
  if [ "$ALL_OK" != 1 ]; then fallback_bundle; fi
else
  fallback_bundle
fi
[ -s "$FILES_ROOT/www/luci-static/resources/view/maofan/overview.js" ] || die "主页 overview.js 没下载成功"
[ -s "$FILES_ROOT/usr/share/maofan/snapshot.uc" ] || die "主页后端 snapshot.uc 没下载成功"
[ -s "$FILES_ROOT/usr/share/ucode/luci/template/themes/zwrt/header.ut" ] || die "模板 header 没下载成功"
log "文件就绪: $FILES_ROOT"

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

cp -f "$FILES_ROOT/www/luci-static/resources/view/zte-home/index.js"   "$DEST/resources/view/zte-home/index.js"
cp -f "$FILES_ROOT/www/luci-static/resources/preload/zte_ota_notify.js" "$DEST/resources/preload/zte_ota_notify.js"
cp -f "$FILES_ROOT/www/luci-static/resources/zte-app-icons/apps.json"   "$DEST/resources/zte-app-icons/apps.json"
cp -f "$FILES_ROOT/www/luci-static/resources/zte-app-icons/sprite.webp" "$DEST/resources/zte-app-icons/sprite.webp"
cp -f "$FILES_ROOT/www/luci-static/zte-home/home.css"                  "$DEST/zte-home/home.css"
cp -f "$FILES_ROOT/www/luci-static/zwrt/cascade.css"                   "$DEST/zwrt/cascade.css"
cp -f "$FILES_ROOT/www/luci-static/zwrt/logo.svg"                      "$DEST/zwrt/logo.svg"
cp -f "$FILES_ROOT/www/luci-static/resources/menu-zwrt.js"             "$DEST/resources/menu-zwrt.js"
cp -f "$FILES_ROOT/usr/share/luci/menu.d/luci-app-zte-home.json"       /usr/share/luci/menu.d/luci-app-zte-home.json
cp -f "$FILES_ROOT/usr/share/luci/menu.d/zzz-luci-app-maofan.json"     /usr/share/luci/menu.d/zzz-luci-app-maofan.json
cp -f "$FILES_ROOT/usr/share/rpcd/acl.d/luci-app-zte-home.json"        /usr/share/rpcd/acl.d/luci-app-zte-home.json
cp -f "$FILES_ROOT/usr/share/rpcd/acl.d/zte.pon.json"                  /usr/share/rpcd/acl.d/zte.pon.json
cp -f "$FILES_ROOT/usr/share/rpcd/acl.d/zte.home2.json"                 /usr/share/rpcd/acl.d/zte.home2.json
cp -f "$FILES_ROOT/usr/share/rpcd/acl.d/luci-app-maofan.json"          /usr/share/rpcd/acl.d/luci-app-maofan.json
# 网络总览取数 handler (ucode 插件, 提供 ubus zte.home2)
cp -f "$FILES_ROOT/usr/share/rpcd/ucode/zte.pon.uc"                    /usr/share/rpcd/ucode/zte.pon.uc
chmod 0644 /usr/share/rpcd/ucode/zte.pon.uc

log "安装 ucode 模板(侧栏品牌/页脚/登录页) ..."
mkdir -p "$TPL"
cp -f "$FILES_ROOT/usr/share/ucode/luci/template/themes/zwrt/header.ut"  "$TPL/header.ut"
cp -f "$FILES_ROOT/usr/share/ucode/luci/template/themes/zwrt/footer.ut"  "$TPL/footer.ut"
cp -f "$FILES_ROOT/usr/share/ucode/luci/template/themes/zwrt/sysauth.ut" "$TPL/sysauth.ut"
chmod 0644 "$TPL"/*.ut

log "安装【主页】maofan 应用(后端+前端+采集)..."
# 前端
cp -f "$FILES_ROOT/www/luci-static/resources/maofan/core.js"        "$DEST/resources/maofan/core.js"
cp -f "$FILES_ROOT/www/luci-static/resources/maofan/dashboard.css"  "$DEST/resources/maofan/dashboard.css"
cp -f "$FILES_ROOT/www/luci-static/resources/maofan/dashboard.js"   "$DEST/resources/maofan/dashboard.js"
cp -f "$FILES_ROOT/www/luci-static/resources/maofan/overlays.js"    "$DEST/resources/maofan/overlays.js"
cp -f "$FILES_ROOT/www/luci-static/resources/view/maofan/overview.js" "$DEST/resources/view/maofan/overview.js"
# 后端 rpcd + ucode
cp -f "$FILES_ROOT/usr/libexec/rpcd/maofan" /usr/libexec/rpcd/maofan
chmod 0755 /usr/libexec/rpcd/maofan
for uc in collector config_backup connections-graph connections conntrack-accounting device_save iputil settings_save snapshot static_ip stun upgrade wallpapers wan wifi; do
  cp -f "$FILES_ROOT/usr/share/maofan/$uc.uc" "/usr/share/maofan/$uc.uc"
done
chmod 0644 /usr/share/maofan/*.uc
# 配置 + 采集服务
[ -f /etc/config/maofan ] || cp -f "$FILES_ROOT/etc/config/maofan" /etc/config/maofan
cp -f "$FILES_ROOT/etc/init.d/maofan-collector" /etc/init.d/maofan-collector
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
