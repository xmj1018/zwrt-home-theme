#!/usr/bin/env python3
# 把 files/ 打包成 base64 内嵌到单文件自包含安装器 install-standalone.sh
import base64, io, tarfile, os, pathlib

HERE = pathlib.Path(__file__).resolve().parent.parent
FILES = HERE / "files"
OUT = HERE / "install-standalone.sh"

# 1) 把 files/ 打成 tar.gz（记住相对路径）
buf = io.BytesIO()
with tarfile.open(fileobj=buf, mode="w:gz") as tf:
    for p in sorted(FILES.rglob("*")):
        if p.is_file():
            arc = str(p.relative_to(FILES)).replace("\\", "/")
            info = tf.gettarinfo(str(p), arcname=arc)
            info.mtime = 0          # 固定时间戳，避免设备上 tar 报 "time stamp in the future"
            info.uid = info.gid = 0
            info.uname = info.gname = "root"
            with open(p, "rb") as fh:
                tf.addfile(info, fh)
b64 = base64.b64encode(buf.getvalue()).decode()
b64lines = "\n".join(b64[i:i+76] for i in range(0, len(b64), 76))

HEAD = r'''#!/bin/sh
# ============================================================================
# ZWRT 首页主题 · 单文件自包含一键安装器
# 适用：ZWRT / OpenWrt / ImmortalWrt / QWRT / iStoreOS (LuCI 24.10+ / 25.12)
# 特点：无需外部文件；自动识别 apk/opkg；幂等覆盖；名字=ZWRT，logo=Z
# 用法：scp 本文件到路由器 /tmp，然后  sh /tmp/install-zwrt-home.sh [--set-home]
# ============================================================================
set -e
log(){ echo "[zwrt-home] $*"; }
die(){ echo "[zwrt-home] ERROR: $*" >&2; exit 1; }

TMPD="/tmp/.zwrt-home-$$"
trap 'rm -rf "$TMPD"' EXIT INT TERM
mkdir -p "$TMPD"

log "解包内嵌文件 ..."
# 提取标记之间内容（awk 兼容 busybox；不用 sed 的地址锚点，避免部分 busybox sed 差异）
awk '/^__B64_BEGIN__$/{f=1;next}/^__B64_END__$/{f=0}f' "$0" \
  | tr -d ' \t\r\n' > "$TMPD/files.b64"
[ -s "$TMPD/files.b64" ] || die "内嵌数据提取失败"

# 多级 base64 解码兜底：不同固件能力不同
# 1) base64 命令  2) openssl  3) 纯 awk（busybox 一定自带，最后的保底）
decoded=0
if command -v base64 >/dev/null 2>&1 && base64 -d "$TMPD/files.b64" > "$TMPD/files.tgz" 2>/dev/null && [ -s "$TMPD/files.tgz" ]; then
  decoded=1
elif command -v openssl >/dev/null 2>&1 && openssl base64 -d -A -in "$TMPD/files.b64" -out "$TMPD/files.tgz" 2>/dev/null && [ -s "$TMPD/files.tgz" ]; then
  decoded=1
elif command -v openssl >/dev/null 2>&1 && cat "$TMPD/files.b64" | openssl base64 -d -A > "$TMPD/files.tgz" 2>/dev/null && [ -s "$TMPD/files.tgz" ]; then
  decoded=1
elif LC_ALL=C awk 'BEGIN{b64="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";for(i=1;i<=64;i++)m[substr(b64,i,1)]=i-1}{gsub(/[^A-Za-z0-9+\/=]/,"");acc=0;nb=0;for(i=1;i<=length($0);i++){c=substr($0,i,1);if(c=="=")break;if(!(c in m))continue;acc=acc*64+m[c];nb+=6;if(nb>=8){nb-=8;printf "%c",int(acc/(2^nb));acc=acc%(2^nb)}}}' "$TMPD/files.b64" > "$TMPD/files.tgz" 2>/dev/null && [ -s "$TMPD/files.tgz" ]; then
  decoded=1
fi
[ "$decoded" = 1 ] || die "base64 解码失败（base64 / openssl / awk 均不可用）"
tar -xzf "$TMPD/files.tgz" -C "$TMPD" || die "解包失败"
[ -d "$TMPD/www/luci-static" ] || die "解包内容异常"

# 探测包管理器
if command -v apk >/dev/null 2>&1; then PM=apk
elif command -v opkg >/dev/null 2>&1; then PM=opkg
else PM=none; fi
log "包管理器: $PM"

# 定位 LuCI 静态目录
if [ -d /www/luci-static/resources ]; then DEST=/www/luci-static
elif [ -d /usr/share/luci ]; then DEST=/usr/share/luci-static
else DEST=/www/luci-static; fi
log "LuCI 静态目录: $DEST"

log "安装主题资源 ..."
mkdir -p \
  "$DEST/resources/view/zte-home" "$DEST/resources/view/maofan" \
  "$DEST/resources/maofan" \
  "$DEST/resources/preload" \
  "$DEST/resources/zte-app-icons" \
  "$DEST/zte-home" \
  "$DEST/zwrt" \
  /usr/share/luci/menu.d \
  /usr/share/rpcd/acl.d /usr/share/rpcd/ucode \
  /usr/libexec/rpcd /usr/share/maofan /usr/share/ucode/luci/template/themes/zwrt

rm -f /usr/share/luci/menu.d/zzz-luci-app-zwrt-dashboard.json 2>/dev/null || true

log "安装 ucode 模板(侧栏品牌/页脚/登录页) ..."
TPL=/usr/share/ucode/luci/template/themes/zwrt
for t in header footer sysauth; do
  [ -f "$TMPD/usr/share/ucode/luci/template/themes/zwrt/$t.ut" ] && cp -f "$TMPD/usr/share/ucode/luci/template/themes/zwrt/$t.ut" "$TPL/$t.ut"
done
chmod 0644 "$TPL"/*.ut 2>/dev/null || true

cp -f "$TMPD/www/luci-static/resources/view/zte-home/index.js"   "$DEST/resources/view/zte-home/index.js"
cp -f "$TMPD/www/luci-static/resources/preload/zte_ota_notify.js" "$DEST/resources/preload/zte_ota_notify.js"
cp -f "$TMPD/www/luci-static/resources/zte-app-icons/apps.json"  "$DEST/resources/zte-app-icons/apps.json"
cp -f "$TMPD/www/luci-static/resources/zte-app-icons/sprite.webp" "$DEST/resources/zte-app-icons/sprite.webp"
cp -f "$TMPD/www/luci-static/zte-home/home.css"                  "$DEST/zte-home/home.css"
cp -f "$TMPD/www/luci-static/zwrt/cascade.css"                   "$DEST/zwrt/cascade.css"
[ -f "$TMPD/www/luci-static/zwrt/logo.svg" ] && cp -f "$TMPD/www/luci-static/zwrt/logo.svg" "$DEST/zwrt/logo.svg"
[ -f "$TMPD/www/luci-static/resources/menu-zwrt.js" ] && cp -f "$TMPD/www/luci-static/resources/menu-zwrt.js" "$DEST/resources/menu-zwrt.js"

cp -f "$TMPD/usr/share/luci/menu.d/luci-app-zte-home.json" /usr/share/luci/menu.d/luci-app-zte-home.json
cp -f "$TMPD/usr/share/luci/menu.d/zzz-luci-app-maofan.json" /usr/share/luci/menu.d/zzz-luci-app-maofan.json
cp -f "$TMPD/usr/share/rpcd/acl.d/luci-app-zte-home.json"  /usr/share/rpcd/acl.d/luci-app-zte-home.json
cp -f "$TMPD/usr/share/rpcd/acl.d/zte.pon.json"            /usr/share/rpcd/acl.d/zte.pon.json
cp -f "$TMPD/usr/share/rpcd/acl.d/zte.home2.json"          /usr/share/rpcd/acl.d/zte.home2.json
cp -f "$TMPD/usr/share/rpcd/acl.d/luci-app-maofan.json"    /usr/share/rpcd/acl.d/luci-app-maofan.json
# 网络总览取数 handler (ucode 插件, 提供 ubus zte.home2)
cp -f "$TMPD/usr/share/rpcd/ucode/zte.pon.uc"              /usr/share/rpcd/ucode/zte.pon.uc
chmod 0644 /usr/share/rpcd/ucode/zte.pon.uc
cp -f "$TMPD/usr/libexec/rpcd/zte.pon"                     /usr/libexec/rpcd/zte.pon
chmod 0755 /usr/libexec/rpcd/zte.pon

log "安装 maofan 主页(后端+前端+采集) ..."
cp -f "$TMPD/www/luci-static/resources/maofan/core.js"        "$DEST/resources/maofan/core.js"
cp -f "$TMPD/www/luci-static/resources/maofan/dashboard.css"  "$DEST/resources/maofan/dashboard.css"
cp -f "$TMPD/www/luci-static/resources/maofan/dashboard.js"   "$DEST/resources/maofan/dashboard.js"
cp -f "$TMPD/www/luci-static/resources/maofan/overlays.js"    "$DEST/resources/maofan/overlays.js"
cp -f "$TMPD/www/luci-static/resources/view/maofan/overview.js" "$DEST/resources/view/maofan/overview.js"
[ -f "$TMPD/usr/libexec/rpcd/maofan" ] && { cp -f "$TMPD/usr/libexec/rpcd/maofan" /usr/libexec/rpcd/maofan; chmod 0755 /usr/libexec/rpcd/maofan; }
for uc in collector config_backup connections-graph connections conntrack-accounting device_save iputil settings_save snapshot static_ip stun upgrade wallpapers wan wifi; do
  [ -f "$TMPD/usr/share/maofan/$uc.uc" ] && cp -f "$TMPD/usr/share/maofan/$uc.uc" "/usr/share/maofan/$uc.uc"
done
chmod 0644 /usr/share/maofan/*.uc 2>/dev/null || true
[ -f /etc/config/maofan ] || cp -f "$TMPD/etc/config/maofan" /etc/config/maofan
cp -f "$TMPD/etc/init.d/maofan-collector" /etc/init.d/maofan-collector
chmod 0755 /etc/init.d/maofan-collector

log "重启 rpcd ..."
/etc/init.d/rpcd restart >/dev/null 2>&1 || true
/etc/init.d/maofan-collector enable >/dev/null 2>&1 || true
/etc/init.d/maofan-collector restart >/dev/null 2>&1 || /etc/init.d/maofan-collector start >/dev/null 2>&1 || true

SET_HOME=0; SET_THEME=0
for a in "$@"; do
  case "$a" in
    --set-home) SET_HOME=1 ;;
    --theme) SET_THEME=1 ;;
  esac
done
if [ "$SET_HOME" = 1 ]; then
  log "设 maofan 主页为默认首页 ..."
  uci -q set luci.main.homepage='admin/dashboard' 2>/dev/null || true
  uci -q commit luci 2>/dev/null || true
fi
if [ "$SET_THEME" = 1 ]; then
  log "切换默认主题为 zwrt 并注册 ..."
  uci -q get luci.themes.ZWRT >/dev/null 2>&1 || uci -q set luci.themes.ZWRT='/luci-static/zwrt' 2>/dev/null || true
  uci -q set luci.main.theme='zwrt'
  uci -q set luci.main.mediaurlbase='/luci-static/zwrt'
  uci -q commit luci
fi
log "重启 uhttpd ..."
/etc/init.d/uhttpd restart >/dev/null 2>&1 || true

log "============================================"
log "安装完成！ZWRT 首页主题"
log "入口：LuCI 菜单 →「网络」→「网络总览」"
log "没显示就清浏览器缓存 / 退出重登 LuCI"
log "============================================"
exit 0

# 内嵌文件数据（不要手动修改以下部分）
: <<'__DATA_EOF__'
__B64_BEGIN__
'''

TAIL = '''
__B64_END__
__DATA_EOF__
'''

# 关键：必须用 LF 换行写出，Windows 上 write_text 默认会转 CRLF，
# 导致 busybox sed/awk 的 ^MARK$ 锚点匹配失败、安装器解包失败。
content = (HEAD + b64lines + "\n" + TAIL)
with open(OUT, "w", encoding="utf-8", newline="\n") as f:
    f.write(content)
os.chmod(OUT, 0o755)
print(f"生成: {OUT}  ({OUT.stat().st_size} bytes, CR数={content.count(chr(13))})")
