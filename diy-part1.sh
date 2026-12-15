#!/bin/bash
# https://github.com/P3TERX/Actions-OpenWrt
# File name: diy-part1.sh
# Description: OpenWrt DIY script part 1 (Before Update feeds)
#
# 执行时机：workflow 中 "Load custom feeds" 步骤
# 当前工作目录：ponwrt/

# ============================================================
# 1. 移除不需要的 feed（可选）
# ============================================================
# sed -i '/helloworld/d' feeds.conf.default

# ============================================================
# 2. 克隆 luci-theme-carbon 主题（编译期参与编译）
#    "编译说明"第二节：编译前询问是否编译，缺省编译
# ============================================================
if [ ! -d "package/luci-theme-carbon" ]; then
    git clone --depth=1 https://github.com/mrjoechen/luci-theme-carbon.git package/luci-theme-carbon
else
    echo "package/luci-theme-carbon already exists, skip clone."
fi

# ============================================================
# 已按"编译说明"移除以下段落：
#   - 原第 2 段中 luci-app-airoha-npu、luci-app-traffic 克隆（rtl9617c-openwrt 已实现）
#   - 原第 3 段：kenzok8/small-package feed 追加
#   - 原第 4 段：qwe-qaq/luci-app 的 natmode / pon-status APK 拉取与推送
#   - 原第 5 段：autocore 覆盖逻辑
# ============================================================

echo "diy-part1.sh done: luci-theme-carbon cloned."
