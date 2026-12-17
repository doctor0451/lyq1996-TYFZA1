#
# https://github.com/P3TERX/Actions-OpenWrt
#
# File: .github/workflows/openwrt-builder.yml
# Description: Build OpenWrt using GitHub Actions
#
# Copyright (c) 2019-2024 P3TERX <https://p3terx.com>
#
# This is free software, licensed under the MIT License.
# See /LICENSE for more information.
#

name: PonWrt Builder

on:
  repository_dispatch:
  workflow_dispatch:
    inputs:
      enable_carbon_theme:
        description: '启用 luci-theme-carbon 主题'
        required: false
        default: true
        type: boolean
      enable_plugins:
        description: '安装 plugin.txt 中的插件和主题'
        required: false
        default: true
        type: boolean
      enable_docker_kernel:
        description: '启用 Docker 内核支持 (Cgroups/IPvlan等)'
        required: false
        default: true
        type: boolean
      enable_docker_apps:
        description: '启用 Docker 用户态软件 (dockerd等)'
        required: false
        default: false
        type: boolean
      disable_recovery:
        description: '不发布 initramfs-recovery 固件'
        required: false
        default: true
        type: boolean

env:
  REPO_URL: https://github.com/lyq1996/rtl9617c-openwrt.git
  REPO_BRANCH: refactor
  FEEDS_CONF: feeds.conf.default
  CONFIG_FILE: ""            # 方案 A：config-6.18 为内核片段，不充当 .config；target/device 由 diy-part2.sh 补齐
  DIY_P1_SH: diy-part1.sh
  DIY_P2_SH: diy-part2.sh
  UPLOAD_BIN_DIR: false
  UPLOAD_FIRMWARE: true
  UPLOAD_RELEASE: true
  TZ: Asia/Shanghai
  CARBON_THEME_ENABLED: ${{ github.event.inputs.enable_carbon_theme || 'true' }}
  PLUGINS_ENABLED: ${{ github.event.inputs.enable_plugins || 'true' }}
  DOCKER_KERNEL_ENABLED: ${{ github.event.inputs.enable_docker_kernel || 'true' }}
  DOCKER_APPS_ENABLED: ${{ github.event.inputs.enable_docker_apps || 'false' }}
  DISABLE_RECOVERY: ${{ github.event.inputs.disable_recovery || 'true' }}
  KEEP_WORKFLOW_RUNS: 10
  KEEP_RELEASES: 10
  KEEP_DAYS: 20
  GH_TOKEN: ${{ secrets.GITHUB_TOKEN }}

jobs:
  build:
    runs-on: ubuntu-22.04
    name: PonWrt${{ github.event.inputs.enable_carbon_theme == 'true' && '-Carbon主题' || '' }}${{ github.event.inputs.enable_plugins == 'true' && '-插件' || '' }}${{ (github.event.inputs.enable_docker_kernel == 'true' || github.event.inputs.enable_docker_apps == 'true') && '-docker' || '' }}${{ github.event.inputs.enable_docker_kernel == 'true' && '_kernel' || '' }}${{ github.event.inputs.enable_docker_apps == 'true' && '_apps' || '' }}
    permissions:
      actions: write
      contents: write

    steps:
    - name: Checkout
      uses: actions/checkout@main
      with:
        fetch-depth: 0

    # 👈 编制说明.txt 语义修正：编译前的要求文档（内容固定，不含编译结果）
    # 注意：若 main 分支开启保护规则，直接 push 会被拒绝，建议用 PR 方式或给 bot 加 bypass 权限
    - name: Generate and Commit 编制说明.txt
      run: |
        cat > 编制说明.txt << 'EOF'
        编译要求说明
        ================================
        模板: https://github.com/P3TERX/Actions-OpenWrt
        源仓库: https://github.com/lyq1996/rtl9617c-openwrt
        目标机型: TYFZA1（Profile: tianyi_tyfza1_2p5g）
        .config 来源: 由 make defconfig 展开，target/device 由 diy-part2.sh 补齐

        编译前可选开关（workflow_dispatch）:
          - 编译 luci-theme-carbon 主题（默认: 是）
          - 安装 plugin.txt 插件与主题（默认: 是）
          - 启用 Docker 内核支持（默认: 是）
          - 启用 Docker 用户态软件（默认: 否）
          - 不发布 initramfs-recovery 固件（默认: 是）
        EOF
        git config user.name "github-actions[bot]"
        git config user.email "github-actions[bot]@users.noreply.github.com"
        git add 编制说明.txt
        git commit -m "Auto-update 编制说明.txt [skip ci]" || true
        git push origin HEAD:${{ github.ref_name }} || true

    - name: Initialization environment
      env:
        DEBIAN_FRONTEND: noninteractive
      run: |
        sudo rm -rf /etc/apt/sources.list.d/* /usr/share/dotnet /usr/local/lib/android /opt/ghc /opt/hostedtoolcache/CodeQL
        sudo docker image prune --all --force
        sudo -E apt-get -qq update

        # ============================================================
        # 添加 LLVM 官方源并安装 clang-18 / lld-18 / llvm-18
        # 原因：Ubuntu 22.04 默认 clang-14 编译 rtl9617c-pe-offload 固件时崩溃
        # ============================================================
        wget -qO- https://apt.llvm.org/llvm-snapshot.gpg.key | sudo gpg --dearmor -o /usr/share/keyrings/llvm.gpg
        echo "deb [signed-by=/usr/share/keyrings/llvm.gpg] http://apt.llvm.org/jammy/ llvm-toolchain-jammy-18 main" | sudo tee /etc/apt/sources.list.d/llvm.list
        sudo -E apt-get -qq update
        sudo -E apt-get -qq install -y clang-18 lld-18 llvm-18

        # 让系统默认的 clang / ld.lld / llvm-objcopy 指向 18 版本
        sudo update-alternatives --install /usr/bin/clang clang /usr/bin/clang-18 100
        sudo update-alternatives --install /usr/bin/ld.lld ld.lld /usr/bin/ld.lld-18 100
        sudo update-alternatives --install /usr/bin/llvm-objcopy llvm-objcopy /usr/bin/llvm-objcopy-18 100
        # 兜底：直接软链，确保 PATH 中优先取到 18 版本
        sudo ln -sf /usr/bin/clang-18 /usr/bin/clang
        sudo ln -sf /usr/bin/ld.lld-18 /usr/bin/ld.lld
        sudo ln -sf /usr/bin/llvm-objcopy-18 /usr/bin/llvm-objcopy

        # 安装其余依赖（多行换行显示，已补齐 ponwrt 参考列表）
        sudo -E apt-get -qq install -y \
          ack antlr3 asciidoc autoconf automake autopoint binutils bison \
          build-essential bzip2 ccache cmake cpio curl \
          device-tree-compiler ecj fastjar flex gawk gettext \
          gcc-multilib g++-multilib git gnutls-dev gperf haveged \
          help2man intltool lib32gcc-s1 libc6-dev-i386 libelf-dev \
          libglib2.0-dev libgmp3-dev libltdl-dev libmpc-dev libmpfr-dev \
          libncurses-dev libpython3-dev libreadline-dev libssl-dev \
          libtool libyaml-dev libz-dev lrzsz mkisofs msmtp nano \
          ninja-build p7zip p7zip-full patch pkgconf python3 python3-pip \
          python3-ply python3-docutils python3-pyelftools qemu-utils re2c \
          rsync scons squashfs-tools subversion swig texinfo uglifyjs \
          upx-ucl unzip vim wget xmlto xxd zlib1g-dev zstd

        # 安装 Rust 工具链并添加 aarch64 musl 目标
        # 解决 rtl9617c-pon-control 编译时 can't find crate for `core` 的问题
        curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
        source "$HOME/.cargo/env"
        rustup target add aarch64-unknown-linux-musl

        sudo -E apt-get -qq autoremove --purge
        sudo -E apt-get -qq clean
        sudo timedatectl set-timezone "$TZ"
        sudo mkdir -p /workdir
        sudo chown $USER:$GROUPS /workdir

    - name: Clone source code
      working-directory: /workdir
      run: |
        df -hT $PWD
        git clone $REPO_URL -b $REPO_BRANCH ponwrt
        ln -sf /workdir/ponwrt $GITHUB_WORKSPACE/ponwrt
        cd ponwrt && git config --global --add safe.directory /workdir/ponwrt

    - name: Load custom feeds
      run: |
        [ -e $FEEDS_CONF ] && mv $FEEDS_CONF ponwrt/feeds.conf.default
        chmod +x $DIY_P1_SH
        cd ponwrt
        $GITHUB_WORKSPACE/$DIY_P1_SH

    - name: Update feeds
      run: |
        cd ponwrt
        ./scripts/feeds clean
        ./scripts/feeds update -a
        ./scripts/feeds install -a

    - name: Load custom configuration
      run: |
        [ -e files ] && mv files ponwrt/files
        [ -e plugin.txt ] && cp plugin.txt ponwrt/plugin.txt
        # 方案 A：CONFIG_FILE 为空时不覆盖 .config，由 defconfig + diy-part2.sh 补齐
        if [ -n "$CONFIG_FILE" ] && [ -f "ponwrt/$CONFIG_FILE" ]; then
          cp "ponwrt/$CONFIG_FILE" ponwrt/.config
        else
          echo "CONFIG_FILE 未设置或不存在，跳过复制 .config"
        fi
        chmod +x $DIY_P2_SH
        cd ponwrt
        $GITHUB_WORKSPACE/$DIY_P2_SH

        # 动态拼接固件前缀，根据 Docker 选项详细区分
        PREFIX="PonWrt_TYFZA1-ubi"
        if [ "${DOCKER_KERNEL_ENABLED:-false}" = "true" ] && [ "${DOCKER_APPS_ENABLED:-false}" = "true" ]; then
          PREFIX="${PREFIX}_docker"
        elif [ "${DOCKER_KERNEL_ENABLED:-false}" = "true" ]; then
          PREFIX="${PREFIX}_docker_kmod"
        elif [ "${DOCKER_APPS_ENABLED:-false}" = "true" ]; then
          PREFIX="${PREFIX}_docker_apps"
        fi
        echo "FIRMWARE_PREFIX=${PREFIX}" >> $GITHUB_ENV

    - name: Download package
      id: package
      run: |
        cd ponwrt
        make defconfig
        ./scripts/config --disable JSON_OVERVIEW_IMAGE_INFO
        make download -j$(nproc)
        find dl -size -1024c -exec ls -l {} \;
        find dl -size -1024c -exec rm -f {} \;

    - name: Compile the firmware
      id: compile
      run: |
        cd ponwrt
        echo -e "$(nproc) thread compile"
        make -j$(nproc) || make -j1 || make -j1 V=s
        echo "status=success" >> $GITHUB_OUTPUT
        grep '^CONFIG_TARGET.*DEVICE.*=y' .config | sed -r 's/.*DEVICE_(.*)=y/\1/' > DEVICE_NAME
        [ -s DEVICE_NAME ] && echo "DEVICE_NAME=_$(paste -sd '_' DEVICE_NAME)" >> $GITHUB_ENV
        echo "FILE_DATE=_$(date +"%Y%m%d%H%M")" >> $GITHUB_ENV

    - name: Check space usage
      if: (!cancelled())
      run: df -hT

    - name: Upload bin directory
      uses: actions/upload-artifact@main
      if: steps.compile.outputs.status == 'success' && env.UPLOAD_BIN_DIR == 'true'
      with:
        name: PonWrt_bin${{ env.FILE_DATE }}
        path: ponwrt/bin

    - name: Organize files
      id: organize
      if: env.UPLOAD_FIRMWARE == 'true' && !cancelled()
      run: |
        RELEASE_DIR="/tmp/firmware-release"
        mkdir -p "$RELEASE_DIR"

        if [ "${DISABLE_RECOVERY:-true}" = "true" ]; then
          find /workdir/ponwrt/bin/targets -type f \( -name "*.itb" -o -name "*.bin" -o -name "*.manifest" -o -name "*.buildinfo" \) ! -name "*recovery*" ! -name "*initramfs*" -exec cp {} "$RELEASE_DIR/" \;
        else
          find /workdir/ponwrt/bin/targets -type f \( -name "*.itb" -o -name "*.bin" -o -name "*.manifest" -o -name "*.buildinfo" \) -exec cp {} "$RELEASE_DIR/" \;
        fi

        echo "=== Files collected for release ==="
        ls -lh "$RELEASE_DIR/"

        if [ -z "$(ls -A "$RELEASE_DIR")" ]; then
          echo "错误：没有收集到任何固件文件，请检查编译是否成功。"
          exit 1
        fi

        echo "FIRMWARE=$RELEASE_DIR" >> $GITHUB_ENV
        echo "status=success" >> $GITHUB_OUTPUT

    - name: Upload firmware directory
      uses: actions/upload-artifact@main
      if: steps.organize.outputs.status == 'success' && !cancelled()
      with:
        name: ${{ env.FIRMWARE_PREFIX }}${{ env.FILE_DATE }}
        path: ${{ env.FIRMWARE }}

    - name: Generate release tag
      id: tag
      if: env.UPLOAD_RELEASE == 'true' && !cancelled()
      run: |
        echo "release_tag=$(date +"%Y.%m.%d-%H%M")" >> $GITHUB_OUTPUT
        touch release.txt
        echo "## 编译选项" > release.txt
        echo "- **Carbon 主题**: $([ "${CARBON_THEME_ENABLED:-true}" = "true" ] && echo "✅ 已勾选" || echo "❌ 未勾选")" >> release.txt
        echo "- **插件与主题**: $([ "${PLUGINS_ENABLED:-true}" = "true" ] && echo "✅ 已勾选" || echo "❌ 未勾选")" >> release.txt
        echo "- **Docker 内核支持**: $([ "${DOCKER_KERNEL_ENABLED:-true}" = "true" ] && echo "✅ 已勾选" || echo "❌ 未勾选")" >> release.txt
        echo "- **Docker 用户态软件**: $([ "${DOCKER_APPS_ENABLED:-false}" = "true" ] && echo "✅ 已勾选" || echo "❌ 未勾选")" >> release.txt
        echo "status=success" >> $GITHUB_OUTPUT

    - name: Upload firmware to release
      uses: softprops/action-gh-release@v2
      if: steps.tag.outputs.status == 'success' && !cancelled()
      env:
        GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}
      with:
        tag_name: ${{ steps.tag.outputs.release_tag }}
        body_path: release.txt
        files: /tmp/firmware-release/*

    - name: Cleanup Workflow Runs
      if: always()
      env:
        GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}
      run: |
        echo "=== 正在清理 Actions 运行记录 ==="
        echo "--- 优先清理 cancelled/failure 记录 ---"
        gh api repos/${{ github.repository }}/actions/runs --paginate | jq -r '
          .workflow_runs
          | map(select(.conclusion == "cancelled" or .conclusion == "failure"))
          | sort_by(.created_at) | reverse
          | .[2:][] | .id
        ' | while read -r id; do
          if [ -n "$id" ]; then
            echo "强制删除已取消/失败记录: $id"
            gh run delete "$id" || true
          fi
        done

        echo "=== 正在清理正常运行记录 (保留最新 ${{ env.KEEP_WORKFLOW_RUNS }} 个且 ${{ env.KEEP_DAYS }} 天内) ==="
        CUTOFF_TS=$(date -u -d "${{ env.KEEP_DAYS }} days ago" +%s)
        gh api repos/${{ github.repository }}/actions/runs --paginate | jq -r --argjson cutoff_ts "$CUTOFF_TS" '
          .workflow_runs
          | map(select(.conclusion != "cancelled" and .conclusion != "failure"))
          | sort_by(.created_at) | reverse
          | .[ ${{ env.KEEP_WORKFLOW_RUNS }}: ][]
          | select( ( .created_at | fromdateiso8601 ) < $cutoff_ts )
          | .id
        ' | while read -r id; do
          if [ -n "$id" ]; then
            echo "强制删除运行记录: $id"
            gh run delete "$id" || true
          fi
        done

    - name: Cleanup old Releases and Drafts
      if: env.UPLOAD_RELEASE == 'true' && !cancelled()
      env:
        GITHUB_TOKEN: ${{ secrets.GITHUB_TOKEN }}
      run: |
        echo "=== 正在清理所有草稿 ==="
        gh release list --draft --limit 100 --json tagName --jq '.[].tagName' | while read -r tag; do
          if [ -n "$tag" ]; then
            echo "删除草稿: $tag"
            gh release delete "$tag" --yes --cleanup-tag || true
          fi
        done

        echo "=== 正在清理旧版本 (保留最新 ${{ env.KEEP_RELEASES }} 个且 ${{ env.KEEP_DAYS }} 天内) ==="
        CUTOFF_TS=$(date -u -d "${{ env.KEEP_DAYS }} days ago" +%s)
        gh release list --exclude-drafts --limit 100 --json tagName,createdAt --jq "
          (sort_by(.createdAt) | reverse) as \$sorted |
          \$sorted[ ${{ env.KEEP_RELEASES }}: ] |
          map(select( ( .createdAt | fromdateiso8601 ) < $CUTOFF_TS )) |
          .[].tagName
        " | while read -r tag; do
          if [ -n "$tag" ]; then
            echo "删除旧版本: $tag"
            gh release delete "$tag" --yes --cleanup-tag || true
          fi
        done
