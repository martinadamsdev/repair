---
description: Create a git commit following Angular commit message convention
---

# Commit Changes

Please help me create a git commit following these requirements:

## Commit Message Format (Angular Style)

```
<type>(<scope>): <subject>

<body>

<footer>
```

## Requirements

1. **Analyze changes**: Review git status and git diff to understand all changes
2. **Choose type**: Select from feat, fix, docs, style, refactor, perf, test, chore, ci, build, revert
3. **Choose scope** (optional): api, db, auth, cache, bus, car, delivery, express, shop, news
4. **Write subject**: Concise description (≤50 chars), in Chinese or English, no period at end
5. **Write body** (if needed): Detailed explanation of changes
6. **Write footer** (if needed): Breaking changes, issue references

## IMPORTANT Restrictions

**FORBIDDEN - DO NOT include:**
- ❌ Any AI-related information
- ❌ "Generated with Claude Code" or similar markers
- ❌ "Co-Authored-By: Claude" or similar attribution
- ❌ Any mention of AI tools in commit message

**FORBIDDEN - DO NOT commit these files:**
- ❌ `CLAUDE.md` - Configuration file, local only
- ❌ `.claude/` - Claude working directory
- ❌ `.mcp.json` - MCP configuration file
- ❌ `docs/` - Documentation directory
- ❌ `*.md` (EXCEPT `README.md`) - All Markdown files except README.md
  - Examples of forbidden: `CHANGELOG.md`, `TODO.md`, `CONTRIBUTING.md`, etc.
  - Only `README.md` is allowed to be committed

## Module-Based Commit Strategy

**IMPORTANT**: This project uses module-based commits. When you have multiple changes across different modules, you MUST create separate commits for each module.

### Why Module-Based Commits?

- ✅ Better code review - Changes are grouped by feature/module
- ✅ Easier rollback - Can revert specific module changes without affecting others
- ✅ Clear history - Git log shows clear progression of work
- ✅ Parallel development - Teams can work on different modules independently

### Module Recognition Rules

Use this table to identify which module/scope a file belongs to:

| File Path Pattern | Module Scope | Description | Example |
|------------------|--------------|-------------|---------|
| `src/views/manage/**` | `manage` | 系统管理视图 | user management, role settings |
| `src/service/api/manage/**` | `manage` | 系统管理API | manage API endpoints |
| `src/views/bus/**` | `bus` | 业务核心视图 | business logic views |
| `src/service/api/bus/**` | `bus` | 业务核心API | business API endpoints |
| `src/views/car/**` | `car` | 车辆模块 | vehicle management |
| `src/views/delivery/**` | `delivery` | 配送模块 | delivery management |
| `src/views/express/**` | `express` | 快递模块 | express management |
| `src/views/shop/**` | `shop` | 商店模块 | shop management |
| `src/views/news/**` | `news` | 新闻模块 | news management |
| `src/service/api/**` | `api` | 通用API层 | generic API utilities |
| `src/service/request/**` | `api` | 请求层 | request interceptors |
| `src/router/**` | `router` | 路由配置 | route definitions |
| `src/store/**` | `store` | 状态管理 | Pinia stores |
| `src/typings/**` | `types` | 类型定义 | TypeScript types |
| `src/styles/**` | `style` | 样式文件 | SCSS/CSS files |
| `src/layouts/**` | `layout` | 布局组件 | layout components |
| `src/components/**` | `component` | 通用组件 | shared components |
| `src/utils/**` | `utils` | 工具函数 | utility functions |
| `src/hooks/**` | `hooks` | Vue组合式函数 | Vue composables |
| `vite.config.ts` | `config` | Vite配置 | Vite configuration |
| `.env*` | `config` | 环境配置 | environment variables |
| `tsconfig.json` | `config` | TS配置 | TypeScript config |
| `package.json` | `build` | 依赖管理 | dependencies |
| `packages/**` | package name | Monorepo包 | @sa/hooks, @sa/utils |

### Commit Order Priority

When creating multiple commits, follow this order:
1. **config** - Configuration changes (affects other modules)
2. **types** - Type definitions (dependencies for other modules)
3. **api** - API layer (dependencies for views)
4. **store** - State management
5. **router** - Routing configuration
6. **layout** - Layout components
7. **manage**, **bus**, **car**, etc. - Feature modules (views)
8. **style** - Styling changes (usually last)

## Example Commits

```
feat(auth): 添加微信登录功能

实现微信小程序登录接口，支持 code2session 和用户信息获取。

Closes #123
```

```
fix(db): 修复数据库连接池泄漏问题

在异常情况下未正确释放连接，导致连接池耗尽。
现已添加 try-finally 确保连接正确释放。
```

```
refactor(api): 优化数据库迁移命令结构
```

### Module-Based Commit Examples

**Scenario: Multiple modules changed in one development session**

Changes made:
- `src/typings/api.d.ts` - Added new API types
- `src/service/api/manage/user.ts` - New user API endpoint
- `src/views/manage/user/index.vue` - New user management page
- `src/store/modules/user.ts` - User state management
- `CLAUDE.md` - Updated (should NOT commit)

Commits to create (in order):

```bash
# Commit 1: Types first (dependencies)
git add src/typings/api.d.ts
git commit -m "feat(types): 添加用户管理 API 类型定义"

# Commit 2: Store
git add src/store/modules/user.ts
git commit -m "feat(store): 新增用户状态管理模块"

# Commit 3: API layer
git add src/service/api/manage/user.ts
git commit -m "feat(api): 新增用户管理 API 接口"

# Commit 4: View (UI)
git add src/views/manage/user/index.vue
git commit -m "feat(manage): 新增用户管理页面"

# CLAUDE.md is NOT committed (forbidden)
```

**Result**: 4 clean, focused commits that can be reviewed and reverted independently.

**Scenario: Cross-cutting refactoring**

Changes made:
- `vite.config.ts` - Updated build config
- `src/service/request/index.ts` - Refactored request interceptor
- `src/service/api/manage/user.ts` - Updated to use new request format
- `src/service/api/bus/order.ts` - Updated to use new request format

Commits to create:

```bash
# Commit 1: Config
git add vite.config.ts
git commit -m "chore(config): 更新 Vite 构建配置"

# Commit 2: API infrastructure
git add src/service/request/index.ts
git commit -m "refactor(api): 重构请求拦截器逻辑"

# Commit 3: Manage module API updates
git add src/service/api/manage/user.ts
git commit -m "refactor(manage): 适配新的请求格式"

# Commit 4: Bus module API updates
git add src/service/api/bus/order.ts
git commit -m "refactor(bus): 适配新的请求格式"
```

## Steps

### For Module-Based Commits (Multiple Modules Changed)

1. **Analyze all changes (with Task Agent parallel optimization)**
   - **Option A: Sequential** (default)
     - Run `git status` to see all changed files
     - Run `git diff` to understand the changes
     - Run `git log --oneline -5` to see recent commit style
   - **Option B: Parallel** (faster, use Task tool to run 3 bash commands concurrently)
     - Launch 3 Task agents in parallel:
       - Agent 1: Run `git status`
       - Agent 2: Run `git diff`
       - Agent 3: Run `git log --oneline -5`
     - Aggregate results from all agents

2. **Group files by module**
   - Use the Module Recognition Rules table above
   - Group files into their respective modules
   - Identify which modules have changes

3. **Filter forbidden files**
   - Remove CLAUDE.md, .claude/, .mcp.json, docs/ from consideration
   - Remove all *.md files EXCEPT README.md

4. **Sort modules by priority**
   - Follow the Commit Order Priority (config → types → api → views → style)

5. **Create commits for each module**
   - **Important**: Commits with dependencies MUST be executed sequentially
   - **Option A: Sequential execution** (when modules have dependencies)
     - For each module in order:
       - Stage only files belonging to that module: `git add <files>`
       - Write appropriate commit message following Angular convention
       - Create commit: `git commit -m "type(scope): subject"`
       - Verify with `git log -1`
   - **Option B: Task Agent parallel execution** (when modules are independent)
     - Only use parallel commits when:
       - ✅ Modules are completely independent (no shared files)
       - ✅ No dependency chain (e.g., types → api → views)
       - ✅ Safe to commit in any order
     - Launch multiple Task agents in parallel:
       - Each agent handles one module's commit
       - Each agent stages files, creates commit, and verifies
     - **Warning**: This is rarely applicable in practice due to typical dependency chains

6. **Final verification**
   - Run `git status` to ensure all intended changes are committed
   - Run `git log --oneline -n <number>` to review all commits created

### For Single Module Commits

1. Run `git status` and `git diff` to analyze changes
2. Determine appropriate type, scope, and write commit message
3. Stage relevant files (skip forbidden files)
4. Create commit with properly formatted message
5. Show commit result with `git log -1` and `git status`

## Task Agent Parallel Optimization

### When to Use Parallel Task Agents

**Analysis Phase** (Highly Recommended):
- ✅ Running multiple git commands (`status`, `diff`, `log`) concurrently
- ✅ Fetching code context from multiple sources
- ✅ Reading multiple documentation files

**Commit Execution Phase** (Rarely Applicable):
- ⚠️ Only when modules are **completely independent**
- ⚠️ Most real-world scenarios have dependency chains
- ⚠️ Sequential execution is safer and recommended by default

### Parallel Analysis Example

```typescript
// Launch 3 Task agents concurrently in analysis phase
Task Agent #1: Execute "git status" and return output
Task Agent #2: Execute "git diff" and return output
Task Agent #3: Execute "git log --oneline -5" and return output

// Wait for all agents to complete, then aggregate results
```

### Why Sequential Commits are Usually Required

In typical development workflows, commits have natural dependencies:

```
types commit (defines interfaces)
  ↓ depends on
api commit (implements interfaces)
  ↓ depends on
store commit (uses API)
  ↓ depends on
view commit (uses store)
```

**Breaking this order can cause**:
- ❌ Build failures (missing type definitions)
- ❌ Runtime errors (undefined API functions)
- ❌ Confusing git history (effects before causes)

### Safe Parallel Commit Scenarios (Rare)

Only parallelize commits when modules are **truly independent**:

```bash
# Example: Independent feature modules (no shared code)
Agent 1: feat(news): add news management page
Agent 2: feat(shop): add shop management page
Agent 3: feat(express): add express management page
```

**Requirements**:
- No shared types or interfaces
- No common API utilities
- No cross-module imports
- Can be developed by separate teams

### Best Practice Recommendation

**Default to sequential commits** unless you are certain modules are independent.

When in doubt, ask yourself:
- Does module B import anything from module A?
- Do they share type definitions?
- Would reversing commit order break the build?

If any answer is "yes", use sequential execution.

Please proceed with creating the commit(s) now.
