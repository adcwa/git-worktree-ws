#!/usr/bin/env bash
set -uo pipefail

# ================= 配置与颜色 =================
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

log_info()  { echo -e "${GREEN}[INFO]${NC} $*"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC} $*"; }
log_error() { echo -e "${RED}[ERROR]${NC} $*" >&2; }

# ================= 使用帮助 =================
usage() {
  cat <<EOF
${CYAN}Usage:${NC} $(basename "$0") [OPTIONS] <repo1> <repo2> ...
       $(basename "$0") -l repos.txt [OPTIONS]

${CYAN}Options:${NC}
  -d, --dir <path>       指定 Worktree 输出目录 (默认: ./worktrees)
  -b, --branch <name>    指定要检出的分支 (默认: main)
  -B, --base-dir <path>  存放基础(Bare)仓库的目录 (默认: ./.git-bases)
  -l, --list <file>      从文件读取仓库列表 (每行一个 URL，支持 # 注释)
  -h, --help             显示此帮助信息

${CYAN}Example:${NC}
  $(basename "$0") -d ~/dev -b develop https://github.com/user/a.git https://github.com/user/b.git
  $(basename "$0") -l repos.txt -B /mnt/fastdisk/bases
EOF
  exit 0
}

# ================= 参数解析 =================
TARGET_DIR="./worktrees"
BASE_DIR="./.git-bases"
BRANCH="main"
REPOS_FILE=""
REPOS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    -d|--dir)       TARGET_DIR="$2"; shift 2 ;;
    -b|--branch)    BRANCH="$2"; shift 2 ;;
    -B|--base-dir)  BASE_DIR="$2"; shift 2 ;;
    -l|--list)      REPOS_FILE="$2"; shift 2 ;;
    -h|--help)      usage ;;
    *)              REPOS+=("$1"); shift ;;
  esac
done

# ================= 仓库列表加载 =================
if [[ -n "$REPOS_FILE" ]]; then
  if [[ ! -f "$REPOS_FILE" ]]; then
    log_error "文件不存在: $REPOS_FILE"
    exit 1
  fi
  while IFS= read -r line || [[ -n "$line" ]]; do
    line="${line%%#*}" # 去除注释
    line="${line%"${line##*[![:space:]]}"}" # 去除尾部空白
    [[ -z "$line" ]] && continue
    REPOS+=("$line")
  done < "$REPOS_FILE"
fi

if [[ ${#REPOS[@]} -eq 0 ]]; then
  log_error "未指定任何仓库地址。"
  usage
fi

# ================= 环境检查 =================
if ! command -v git &> /dev/null; then
  log_error "未找到 git 命令，请安装后重试。"
  exit 1
fi

mkdir -p "$TARGET_DIR" "$BASE_DIR"
log_info "🎯 目标目录: $TARGET_DIR"
log_info "📦 基础目录: $BASE_DIR"
log_info "🌿 检出分支: $BRANCH"
log_info "📊 共处理 ${#REPOS[@]} 个仓库..."
echo "---"

SUCCESS=0
FAILED=0

# ================= 主循环 =================
for repo_url in "${REPOS[@]}"; do
  # 清洗 URL 并提取仓库名
  repo_url="${repo_url%% }"
  repo_url="${repo_url## }"
  repo_name=$(basename "$repo_url" | sed 's/\.git$//')
  
  base_path="$BASE_DIR/$repo_name"
  worktree_path="$TARGET_DIR/$repo_name"

  log_info "🔄 处理: $repo_url"

  # 1. 检查 Worktree 是否已存在
  if [[ -d "$worktree_path/.git" || -f "$worktree_path/.git" ]]; then
    log_warn "⏭️  Worktree 已存在: $worktree_path，跳过。"
    SUCCESS=$((SUCCESS + 1))
    continue
  fi

  # 2. 克隆基础仓库（Bare 模式节省空间）
  if [[ ! -d "$base_path/HEAD" ]]; then
    log_info "  📥 克隆基础仓库至 $base_path ..."
    if ! git clone --bare "$repo_url" "$base_path" 2>/dev/null; then
      log_error "  ❌ 克隆失败: $repo_url"
      FAILED=$((FAILED + 1))
      continue
    fi
  fi

  # 3. 创建 Worktree
  log_info "  🌳 创建 Worktree: $worktree_path (branch: $BRANCH) ..."
  if git -C "$base_path" worktree add "$worktree_path" "$BRANCH" 2>/dev/null; then
    log_info "  ✅ 成功: $repo_name"
    SUCCESS=$((SUCCESS + 1))
  else
    # 降级策略：尝试从远程引用创建
    log_warn "  ⚠️ 分支 '$BRANCH' 可能不存在，尝试从 origin/$BRANCH 创建..."
    git -C "$base_path" fetch origin 2>/dev/null || true
    if git -C "$base_path" worktree add "$worktree_path" "origin/$BRANCH" 2>/dev/null; then
      log_info "  ✅ 成功 (远程分支): $repo_name"
      SUCCESS=$((SUCCESS + 1))
    else
      log_error "  ❌ Worktree 创建失败: $repo_url"
      FAILED=$((FAILED + 1))
    fi
  fi
done

# ================= 结果汇总 =================
echo "---"
if [[ $FAILED -eq 0 ]]; then
  log_info "🎉 全部完成! 成功: $SUCCESS / $((SUCCESS + FAILED))"
else
  log_warn "⚠️ 执行完毕。成功: $SUCCESS | 失败: $FAILED"
  exit 1
fi