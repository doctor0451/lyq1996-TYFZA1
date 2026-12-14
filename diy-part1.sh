#!/bin/bash
# https://github.com/P3TERX/Actions-OpenWrt
# File name: diy-part1.sh
# Description: OpenWrt DIY script part 1 (Before Update feeds)
#
# 执行时机：workflow 中 "Load custom feeds" 步骤
# 当前工作目录：ponwrt/

# ============================================================
# 1. 克隆 luci-theme-carbon 主题（编译期参与编译）
#    "编译说明"第二节：编译前询问是否编译，缺省编译
# ============================================================
if [ ! -d "package/luci-theme-carbon" ]; then
    git clone --depth=1 https://github.com/mrjoechen/luci-theme-carbon.git package/luci-theme-carbon
else
    echo "package/luci-theme-carbon already exists, skip clone."
fi

echo "diy-part1.sh done: luci-theme-carbon cloned."
