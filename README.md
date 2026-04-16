这是一个功能完整、带日志提示和错误处理的 Bash 终端工具。它支持从命令行参数或文件批量读取仓库地址，自动管理基础仓库（Bare Repo），并在指定目录生成 Worktree。


### 🛠️ 安装与使用

1. **保存脚本**
   ```bash
   curl -o git-worktree-batch.sh https://raw.githubusercontent.com/your-repo/path/to/git-worktree-batch.sh # 或直接复制上方代码
   chmod +x git-worktree-batch.sh
   sudo mv git-worktree-batch.sh /usr/local/bin/  # 可选：加入 PATH 方便全局调用
   ```

2. **基础用法**
   ```bash
   # 将多个仓库的 worktree 创建到 ~/projects 目录，默认检出 main 分支
   bash git-worktree-batch.sh -d ~/base_repo/rd_tech_plan_0417 https://gitlab.chehejia.com/vrdos/master_data/rd-tech-project-ui.git https://gitlab.chehejia.com/vrdos/master_data/rd-tech-project-api.git


   ```

3. **从文件批量导入**
   创建 `repos.txt`：
   ```text
   https://github.com/org/frontend.git
   https://github.com/org/backend.git  # 支持注释
   git@github.com:org/infra.git
   ```
   执行：
   ```bash
   git-worktree-batch.sh -l repos.txt -d ~/dev -b develop -B /mnt/fastdisk/.git-bases
   ```

### 💡 核心设计说明

| 特性 | 说明 |
|------|------|
| **Bare Repo 基础库** | 使用 `git clone --bare` 存储元数据，不包含工作区文件，大幅节省磁盘空间。Worktree 是它的“分身”。 |
| **智能跳过** | 自动检测目标路径是否已存在 Worktree，避免重复创建或冲突。 |
| **分支容错** | 若目标分支在本地不存在，自动尝试 `fetch` 并从 `origin/branch` 创建，适配 CI/CD 或新建仓库场景。 |
| **独立管理** | 每个仓库拥有独立的 Base Dir 和 Worktree Dir，互不干扰，安全隔离。 |

### ⚠️ 注意事项
1. **Git 版本要求**：`git worktree` 需 `>= 2.5`（现代发行版默认满足）。
2. **分支名称**：若仓库默认分支为 `master` 而非 `main`，请使用 `-b master` 参数。
3. **权限与认证**：私有仓库需提前配置 SSH Key 或 Git Credential Manager，脚本依赖原生 `git clone` 的认证流程。
4. **清理 Worktree**：删除工作区后，记得执行 `git worktree prune` 清理元数据残留：
   ```bash
   git -C <base_repo_path> worktree prune
   ```

如需支持**不同仓库指定不同分支**、**自动同步远程更新**或生成 **JSON 报告**，可告知，我可为你扩展对应模块。