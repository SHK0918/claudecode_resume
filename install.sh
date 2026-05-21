#!/usr/bin/env bash
# install.sh — 安装 ccr 到 ~/.claude/bin/，并把目录加入 PATH。
#
# 用法:
#   ./install.sh               # 标准模式：缺 fzf/jq 时询问后用 brew 安装
#   ./install.sh --mirror      # 镜像模式：用 gh-proxy.com 直接下载 fzf 二进制
#                               # （网络无法访问 GitHub/Homebrew 时使用）
#   ./install.sh --help        # 显示帮助

set -euo pipefail

usage() {
  cat <<EOF
ccr installer

用法:
  ./install.sh               标准安装（缺依赖时通过 brew 询问后安装）
  ./install.sh --mirror      使用 gh-proxy.com 镜像下载 fzf 二进制（适用于无法访问 GitHub 的环境）
  ./install.sh --help        显示帮助

安装位置:
  脚本:    ~/.claude/bin/ccr
  PATH:    自动追加到 ~/.zshrc
EOF
}

MIRROR_MODE=0
for arg in "$@"; do
  case "$arg" in
    --mirror) MIRROR_MODE=1 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "未知参数: $arg" >&2; usage; exit 1 ;;
  esac
done

# 平台检测：仅支持 macOS
OS=$(uname -s)
if [[ "$OS" != "Darwin" ]]; then
  echo "[错误] ccr 当前仅支持 macOS，检测到 $OS" >&2
  exit 1
fi

ARCH=$(uname -m)
case "$ARCH" in
  arm64) FZF_ARCH="darwin_arm64" ;;
  x86_64) FZF_ARCH="darwin_amd64" ;;
  *) echo "[错误] 不支持的架构: $ARCH" >&2; exit 1 ;;
esac

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
SRC="$SCRIPT_DIR/bin/ccr"
DST_DIR="$HOME/.claude/bin"
DST="$DST_DIR/ccr"

if [[ ! -f "$SRC" ]]; then
  echo "[错误] 源脚本不存在: $SRC" >&2
  exit 1
fi

# 询问函数
ask_yes() {
  local prompt="$1"
  local reply
  read -r -p "$prompt [y/N] " reply
  [[ "$reply" =~ ^[Yy]$ ]]
}

# 通过 gh-proxy 下载 fzf 二进制到 ~/.claude/bin/
install_fzf_mirror() {
  local version="0.55.0"
  local url="https://gh-proxy.com/https://github.com/junegunn/fzf/releases/download/v${version}/fzf-${version}-${FZF_ARCH}.tar.gz"
  local tmp="/tmp/fzf-ccr-install.tgz"
  echo "[镜像] 从 gh-proxy.com 下载 fzf ${version} (${FZF_ARCH})..."
  if ! curl -sSL --max-time 120 -o "$tmp" "$url"; then
    echo "[错误] 镜像下载失败，请检查网络或换源" >&2
    exit 1
  fi
  if ! file "$tmp" | grep -q 'gzip compressed'; then
    echo "[错误] 下载内容不是合法的 gz 文件" >&2
    rm -f "$tmp"
    exit 1
  fi
  mkdir -p "$DST_DIR"
  tar -xzf "$tmp" -C "$DST_DIR/"
  chmod +x "$DST_DIR/fzf"
  rm -f "$tmp"
  echo "[完成] fzf 已安装到 $DST_DIR/fzf"
}

# 通过 brew 装依赖
install_via_brew() {
  local pkg="$1"
  if ! command -v brew >/dev/null 2>&1; then
    echo "[错误] 缺少 brew，无法自动安装 $pkg。请手动安装后重试" >&2
    exit 1
  fi
  echo "[brew] 正在安装 $pkg..."
  HOMEBREW_NO_AUTO_UPDATE=1 brew install "$pkg"
}

# 检测并处理 jq
if ! command -v jq >/dev/null 2>&1; then
  if ask_yes "缺少依赖 jq，是否用 brew 安装？"; then
    install_via_brew jq
  else
    echo "[错误] 请先安装 jq 后重试" >&2
    exit 1
  fi
fi

# 检测并处理 fzf
# 注意：~/.claude/bin 可能不在 PATH 里，要单独检查那个路径
FZF_BIN=""
if command -v fzf >/dev/null 2>&1; then
  FZF_BIN=$(command -v fzf)
elif [[ -x "$DST_DIR/fzf" ]]; then
  FZF_BIN="$DST_DIR/fzf"
fi

if [[ -z "$FZF_BIN" ]]; then
  if [[ "$MIRROR_MODE" -eq 1 ]]; then
    install_fzf_mirror
  elif ask_yes "缺少依赖 fzf，是否用 brew 安装？(网络问题可中断后用 --mirror 模式)"; then
    install_via_brew fzf
  else
    echo "[错误] 请先安装 fzf 后重试，或使用 ./install.sh --mirror" >&2
    exit 1
  fi
fi

# 安装 ccr 脚本
mkdir -p "$DST_DIR"
cp "$SRC" "$DST"
chmod +x "$DST"
echo "[完成] ccr 已安装到 $DST"

# 幂等写 PATH 到 ~/.zshrc
ZSHRC="$HOME/.zshrc"
PATH_LINE='export PATH="$HOME/.claude/bin:$PATH"'
if [[ -f "$ZSHRC" ]] && grep -Fq "$HOME/.claude/bin" "$ZSHRC"; then
  echo "[跳过] ~/.zshrc 已含 ~/.claude/bin 的 PATH 配置"
else
  {
    echo ""
    echo "# ccr: Claude Code 历史会话选择器"
    echo "$PATH_LINE"
  } >> "$ZSHRC"
  echo "[完成] PATH 已追加到 $ZSHRC"
fi

cat <<EOF

──────────────────────────────────────────
安装完成。请执行以下任一操作让 PATH 生效：

  1. 新开一个终端
  2. 或在当前终端运行: source ~/.zshrc

然后在任意项目目录中输入: ccr
──────────────────────────────────────────
EOF
