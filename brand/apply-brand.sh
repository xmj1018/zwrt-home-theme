#!/bin/sh
# ============================================================================
# 品牌配置：把左上角「名字」和「logo」替换成 custom 版本
# 由 install.sh 自动调用。逻辑：
#   1) 若 brand/custom-logo.svg 存在，用它覆盖 zwrt/logo.svg，并把 index.js
#      里内嵌的 #zwrt-logo 图形改为引用外部 logo（若可行）。
#   2) 若 brand/brand.conf 里写了 BRAND_NAME，替换 index.js 里的 FerroOS 字样。
# 参数：$1 = luci-static 目录
# ============================================================================
DEST="${1:-/www/luci-static}"
HERE="$(cd "$(dirname "$0")" && pwd)"
IDX="$DEST/resources/view/zte-home/index.js"

# ---- 名字替换 ----
# 默认不动（保留 FerroOS）。想改名字：编辑 brand.conf 里 BRAND_NAME=xxx
CONF="$HERE/brand.conf"
if [ -f "$CONF" ]; then
  NAME=$(grep -E '^BRAND_NAME=' "$CONF" | head -1 | cut -d= -f2-)
  if [ -n "$NAME" ] && [ -f "$IDX" ]; then
    echo "[brand] 名字 FerroOS -> $NAME"
    # 只替换可见文本 text:'FerroOS'，避免动到内部 key/存储名
    sed -i "s/text:'FerroOS'/text:'$NAME'/g" "$IDX"
  fi
fi

# ---- logo 替换 ----
# 若提供了 custom-logo.svg，覆盖主题壳 logo.svg。
# 注意：首页左上角 logo 是内嵌 SVG(#zwrt-logo)，改它需见 README「换 logo」章节。
if [ -f "$HERE/custom-logo.svg" ]; then
  echo "[brand] 覆盖主题壳 logo.svg"
  cp -f "$HERE/custom-logo.svg" "$DEST/zwrt/logo.svg"
fi
