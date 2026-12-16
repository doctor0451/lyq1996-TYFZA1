#!/bin/bash
# https://github.com/P3TERX/Actions-OpenWrt
# File name: diy-part2.sh
# Description: OpenWrt DIY script part 2 (After Update feeds)
#
# 执行时机：workflow 中 "Load custom configuration" 步骤
# 当前工作目录：ponwrt/

# ============================================================
# 1. 修改默认后台管理 IP（如需修改，取消下面一行注释并改成你要的 IP）
# ============================================================
# sed -i 's/192.168.1.1/192.168.10.1/g' package/base-files/files/bin/config_generate

# ============================================================
# 2. 修改固件主机名（如需修改，取消注释并改成你的设备名称）
# ============================================================
# sed -i 's/OpenWrt/TYFZA1/g' package/base-files/files/bin/config_generate

# ============================================================
# 第 6、7、8、9、10、11 段共用：辅助函数 set_config
# 兼容三种情况：已存在、已注释、不存在
# ============================================================
set_config() {
    local key="$1"
    local value="$2"
    if grep -q "^${key}=" .config; then
        sed -i "s|^${key}=.*|${key}=${value}|" .config
    elif grep -q "^# ${key} is not set" .config; then
        sed -i "s|^# ${key} is not set|${key}=${value}|" .config
    else
        echo "${key}=${value}" >> .config
    fi
}

# ============================================================
# 0. 选中目标平台与设备（方案 A：config-6.18 为内核片段，不充当 .config）
#    .config 由 make defconfig 从默认配置展开，此处补齐 target/device
# ============================================================
echo "选中 rtl9617c 目标平台与 TYFZA1 2.5G 设备..."

# 确保 .config 存在，避免后续 sed/grep 因文件缺失报错
[ -f .config ] || touch .config

# 先关闭所有已选中的 DEVICE，避免 pt1500_h10 等残留 =y 导致 defconfig 回退
sed -i -E 's/^(CONFIG_TARGET_rtl9617c_DEVICE_[^=]+)=y/# \1 is not set/' .config

# 开启 target 与 multi profile，确保 DEVICE_ 符号被 Kconfig 识别
set_config CONFIG_TARGET_rtl9617c y
set_config CONFIG_TARGET_MULTI_PROFILE y

# 唯一选中 tianyi_tyfza1_2p5g（含 PACKAGES 行）
set_config CONFIG_TARGET_rtl9617c_DEVICE_tianyi_tyfza1_2p5g y
set_config CONFIG_TARGET_rtl9617c_DEVICE_PACKAGES_tianyi_tyfza1_2p5g ""

# 兜底：若 defconfig 尚未生成对应行，追加到 .config 末尾
grep -q "^CONFIG_TARGET_rtl9617c=" .config || echo "CONFIG_TARGET_rtl9617c=y" >> .config
grep -q "^CONFIG_TARGET_rtl9617c_DEVICE_tianyi_tyfza1_2p5g=" .config || echo "CONFIG_TARGET_rtl9617c_DEVICE_tianyi_tyfza1_2p5g=y" >> .config

# ============================================================
# 已按"编译说明"移除以下段落：
#   - 原第 3 段：an7581 机型白名单（目标改为 rtl9617c TYFZA1）
#   - 原第 4 段：luci-app-airoha-npu / luci-app-traffic / vnstat2 选中
#   - 原第 5 段：自定义 APK 集成（files/etc/apk/custom-packages 与 uci-defaults 脚本）
#   - 原第 6 段：iStore 商店
#   - 原第 10 段：U盘驱动 + Samba4
# ============================================================

# ============================================================
# 7. 启用 plugin.txt 中的插件与主题（云编译时可选，默认启用）
#    分三类："luci插件：" / "插件：" / "主题："
# ============================================================
if [ "${PLUGINS_ENABLED:-true}" = "true" ]; then
    echo "插件与主题支持已启用，开始配置..."
    if [ -f "$GITHUB_WORKSPACE/plugin.txt" ]; then
        current_section=""
        while IFS= read -r line || [ -n "$line" ]; do
            line=$(echo "$line" | tr -d '\r' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
            [ -z "$line" ] && continue
            if [[ "$line" == *"luci插件："* ]]; then
                current_section="luci"
                continue
            elif [[ "$line" == *"插件："* ]]; then
                current_section="pkg"
                continue
            elif [[ "$line" == *"主题："* ]]; then
                current_section="theme"
                continue
            fi
            if [[ "$line" == "#"* ]]; then
                continue
            fi
            pkg_name="$line"
            if [ "$current_section" = "theme" ]; then
                if [ "$pkg_name" = "Argon" ]; then pkg_name="luci-theme-argon"; fi
                if [ "$pkg_name" = "Bootstrap" ]; then pkg_name="luci-theme-bootstrap"; fi
                if [ "$pkg_name" = "Carbon" ]; then pkg_name="luci-theme-carbon"; fi
                echo "选中主题: $pkg_name"
                set_config "CONFIG_PACKAGE_${pkg_name}" y
            elif [ "$current_section" = "luci" ]; then
                if [[ "$pkg_name" != luci-app-* ]]; then
                    echo "选中LuCI插件: luci-app-${pkg_name}"
                    set_config "CONFIG_PACKAGE_luci-app-${pkg_name}" y
                    set_config "CONFIG_PACKAGE_${pkg_name}" y
                else
                    echo "选中LuCI插件: $pkg_name"
                    set_config "CONFIG_PACKAGE_${pkg_name}" y
                fi
            elif [ "$current_section" = "pkg" ]; then
                echo "选中插件: $pkg_name"
                set_config "CONFIG_PACKAGE_${pkg_name}" y
            fi
        done < "$GITHUB_WORKSPACE/plugin.txt"
        echo "插件与主题配置完成。"
    else
        echo "未找到 plugin.txt，跳过第 7 段。"
    fi
else
    echo "插件与主题支持未启用（PLUGINS_ENABLED=${PLUGINS_ENABLED:-true}），跳过第 7 段。"
fi

# ============================================================
# 8. 启用 Docker 内核支持（云编译时可选，默认启用）
# ============================================================
if [ "${DOCKER_KERNEL_ENABLED:-true}" = "true" ]; then
    echo "Docker 内核支持已启用，开始配置..."
    set_config CONFIG_KERNEL_CGROUPS           y
    set_config CONFIG_KERNEL_NAMESPACES        y
    set_config CONFIG_KERNEL_CGROUP_DEVICE     y
    set_config CONFIG_KERNEL_MEMCG             y
    set_config CONFIG_KERNEL_CGROUP_FREEZER    y
    set_config CONFIG_KERNEL_CGROUP_PIDS       y
    set_config CONFIG_KERNEL_VETH              y
    set_config CONFIG_KERNEL_BRIDGE            y
    set_config CONFIG_KERNEL_OVERLAY_FS        y
    set_config CONFIG_KERNEL_IPVLAN            y

    for kmod in \
        kmod-veth \
        kmod-ipt-nat \
        kmod-ipt-nat6 \
        kmod-ipt-physdev \
        kmod-ipt-extra \
        kmod-nf-ipvs \
        kmod-br-netfilter \
        kmod-nft-compat \
        kmod-dm \
        kmod-fs-ext4 \
        kmod-fs-btrfs \
        kmod-ipvlan \
    ; do
        set_config "CONFIG_PACKAGE_${kmod}" y
    done
    echo "Docker 内核支持配置完成。"
else
    echo "Docker 内核支持未启用（DOCKER_KERNEL_ENABLED=${DOCKER_KERNEL_ENABLED:-true}），跳过第 8 段。"
fi

# ============================================================
# 9. 启用 Docker 用户态软件（云编译时可选，默认关闭）
# ============================================================
if [ "${DOCKER_APPS_ENABLED:-false}" = "true" ]; then
    echo "Docker 用户态软件已启用，开始配置..."
    for pkg in \
        docker \
        dockerd \
        docker-compose \
        luci-app-dockerman \
        luci-i18n-dockerman-zh-cn \
    ; do
        set_config "CONFIG_PACKAGE_${pkg}" y
    done
    echo "Docker 用户态软件配置完成。"
else
    echo "Docker 用户态软件未启用（DOCKER_APPS_ENABLED=${DOCKER_APPS_ENABLED:-false}），跳过第 9 段。"
fi

# ============================================================
# 11. 启用 luci-theme-carbon 主题（云编译时可选，默认启用）
#     是否执行由 workflow_dispatch 的 enable_carbon_theme 开关控制
#     对应环境变量：CARBON_THEME_ENABLED = true / false
# ============================================================
if [ "${CARBON_THEME_ENABLED:-true}" = "true" ]; then
    echo "luci-theme-carbon 主题已启用，开始配置..."
    set_config CONFIG_PACKAGE_luci-theme-carbon y
    echo "luci-theme-carbon 配置完成。"
else
    echo "luci-theme-carbon 未启用（CARBON_THEME_ENABLED=${CARBON_THEME_ENABLED:-true}），跳过第 11 段。"
fi

# ============================================================
# 12. 修复 apk base-files.version 读写路径不一致问题
#     上游 commit a4e92f0484：将 version 文件从 TMP_DIR 迁移到 STAGING_DIR
#     参考：https://github.com/openwrt/openwrt/pull/21803
# ============================================================
echo "修复 apk version 文件读写路径..."

# 读取端（package/Makefile）：TMP_DIR → STAGING_DIR
sed -i 's|TMP_DIR)/base-files\.version|STAGING_DIR)/base-files.version|g' package/Makefile 2>/dev/null || true
sed -i 's|TMP_DIR)/libc\.version|STAGING_DIR)/libc.version|g' package/Makefile 2>/dev/null || true
sed -i 's|TMP_DIR)/kernel\.version|STAGING_DIR)/kernel.version|g' package/Makefile 2>/dev/null || true

# 写入端（base-files/Makefile）：TMP_DIR → STAGING_DIR
sed -i 's|TMP_DIR)/base-files\.version|STAGING_DIR)/base-files.version|g' package/base-files/Makefile 2>/dev/null || true
sed -i 's|TMP_DIR)/libc\.version|STAGING_DIR)/libc.version|g' package/base-files/Makefile 2>/dev/null || true

# 读取端（kernel/linux/Makefile）：TMP_DIR → STAGING_DIR
sed -i 's|TMP_DIR)/base-files\.version|STAGING_DIR)/base-files.version|g' package/kernel/linux/Makefile 2>/dev/null || true

# 验证：打印所有 .version 引用，确认读写两端都指向 STAGING_DIR
echo "--- 验证 base-files.version ---"
grep -n "base-files\.version" package/Makefile package/base-files/Makefile package/kernel/linux/Makefile 2>/dev/null || echo "未找到"
echo "--- 验证 libc.version ---"
grep -n "libc\.version" package/Makefile package/base-files/Makefile 2>/dev/null || echo "未找到"
echo "--- 验证 kernel.version ---"
grep -n "kernel\.version" package/Makefile 2>/dev/null || echo "未找到"
