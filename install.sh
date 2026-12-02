#!/usr/bin/env bash
# cm-socks 一键安装：先选部署方式（全部 / 只装 SOCKS5 / 只装 VLESS），
# 安装 GOST 3 和 Xray，创建 SOCKS5 代理和 VLESS 加密入口，之后输入 cm 进入管理面板。
#
#   bash <(curl -fsSL https://raw.githubusercontent.com/CHIMOOO/cm-socks/main/install.sh)
#
# 免交互示例：DEPLOY=all V4_MODE=rand V6_MODE=rand bash <(curl -fsSL ...)
set -euo pipefail

REPO=CHIMOOO/cm-socks
CM_BIN=/usr/local/bin/cm

# 从最新 Release 的标签下载：main 分支的 raw 地址有 5 分钟 CDN 缓存，刚推送的修复拿不到。
latest_ref() {
    local tag
    tag="$(curl -fsSL --max-time 15 "https://api.github.com/repos/$REPO/releases/latest" 2>/dev/null |
        sed -n 's/^[[:space:]]*"tag_name":[[:space:]]*"\([^"]*\)".*/\1/p')" || true
    printf '%s\n' "${tag:-main}"
}

# 整个脚本包在函数里，下载不完整时不会执行半截。
main() {
    [[ $EUID -eq 0 ]] || { echo '请使用 root 执行' >&2; exit 1; }

    if ! command -v curl >/dev/null; then
        if command -v apt-get >/dev/null; then
            apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq curl ca-certificates
        elif command -v dnf >/dev/null; then
            dnf install -y -q curl
        elif command -v yum >/dev/null; then
            yum install -y -q curl
        else
            echo '请先安装 curl' >&2
            exit 1
        fi
    fi

    tmp="$(mktemp)"
    trap 'rm -f -- "$tmp"' EXIT
    curl -fsSL "https://raw.githubusercontent.com/$REPO/$(latest_ref)/cm" -o "$tmp"
    bash -n "$tmp"
    install -m 755 "$tmp" "$CM_BIN.new"
    mv -f "$CM_BIN.new" "$CM_BIN"

    # 最新 Release 里的 cm 还没有 deploy 时，按原来的步骤只装 SOCKS5。
    # grep 不加 -q：读完全部输出，免得 cm 被 SIGPIPE 打断、在 pipefail 下误判。
    if "$CM_BIN" help | grep '^  deploy ' >/dev/null; then
        "$CM_BIN" deploy
    else
        "$CM_BIN" install
        "$CM_BIN" create
    fi

    printf '\n安装完成，以后输入 cm 即可进入管理面板\n' >&2
}

main "$@"
