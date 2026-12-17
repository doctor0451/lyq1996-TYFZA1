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
# 辅助函数 set_config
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
# 0. 目标平台与设备切换交由 workflow 的 Download package 步骤完成
#    原因：真实符号为 CONFIG_TARGET_rtl9617c_generic_DEVICE_tianyi_tyfza1_2p5g
#    必须在 make defconfig 展开后再精确替换并收敛
# ============================================================
echo "diy-part2.sh: target/device 切换交由 workflow 的 Download package 步骤完成。"

# ============================================================
# 0.1 确保 base-files 被选中 + 使用 apk 包管理器
# ============================================================
echo "确保 base-files 与 CONFIG_USE_APK 已开启..."
set_config CONFIG_PACKAGE_base-files y
set_config CONFIG_USE_APK y
grep -q "^CONFIG_PACKAGE_base-files=" .config || echo "CONFIG_PACKAGE_base-files=y" >> .config
grep -q "^CONFIG_USE_APK=" .config || echo "CONFIG_USE_APK=y" >> .config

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
# ============================================================
if [ "${CARBON_THEME_ENABLED:-true}" = "true" ]; then
    echo "luci-theme-carbon 主题已启用，开始配置..."
    set_config CONFIG_PACKAGE_luci-theme-carbon y
    echo "luci-theme-carbon 配置完成。"
else
    echo "luci-theme-carbon 未启用（CARBON_THEME_ENABLED=${CARBON_THEME_ENABLED:-true}），跳过第 11 段。"
fi

# ============================================================
# 12. 补上内核 syncconfig 询问的缺失符号
#     Realtek RTD129x RTC (RTC_DRV_RTD119X) 在 CI 非交互环境下
#     会被 Kconfig 当作 (NEW) 询问，导致 syncconfig 失败。
#     写入内核配置片段，确保合并后有明确值。
# ============================================================
echo "补上内核缺失符号 CONFIG_RTC_DRV_RTD119X..."
if [ -f target/linux/rtl9617c/config-6.18 ]; then
    grep -q "CONFIG_RTC_DRV_RTD119X" target/linux/rtl9617c/config-6.18 || \
        echo "# CONFIG_RTC_DRV_RTD119X is not set" >> target/linux/rtl9617c/config-6.18
fi
if [ -f target/linux/generic/config-6.18 ]; then
    grep -q "CONFIG_RTC_DRV_RTD119X" target/linux/generic/config-6.18 || \
        echo "# CONFIG_RTC_DRV_RTD119X is not set" >> target/linux/generic/config-6.18
fi

echo "diy-part2.sh done: 插件/主题、Docker 内核/用户态软件、Carbon 主题按开关配置；target/device 切换交由 workflow 完成。"
