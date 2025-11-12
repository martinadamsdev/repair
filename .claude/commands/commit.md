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
3. **Choose scope** (optional): auth, user, db, api, config, middleware, model, service, routes
4. **Write subject**: Concise description (≤50 chars), in English, no period at end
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
| `src/modules/auth/**` | `auth` | Authentication module | auth routes, Better Auth config |
| `src/modules/user/**` | `user` | User management module | user CRUD, business logic |
| `src/modules/*/index.ts` | module name | Module routes | Elysia plugin routes |
| `src/modules/*/model.ts` | `model` | Data models & schemas | TypeBox schemas, types |
| `src/modules/*/service.ts` | `service` | Business logic | database operations, services |
| `src/database/index.ts` | `db` | Database connection | PostgreSQL pool, Drizzle |
| `src/database/schema.ts` | `db` | Database schema | table definitions |
| `src/index.ts` | `api` | Main application | Elysia app, OpenAPI config |
| `drizzle.config.ts` | `config` | Drizzle configuration | ORM config |
| `.env*` | `config` | Environment variables | secrets, database URL |
| `tsconfig.json` | `config` | TypeScript config | TS configuration |
| `package.json` | `build` | Dependencies | package management |
| `docker-compose.yml` | `config` | Docker configuration | container setup |
| `Makefile` | `build` | Build scripts | development commands |
| `README.md` | `docs` | Project documentation | project README |

### Commit Order Priority

When creating multiple commits, follow this order:
1. **config** - Configuration changes (affects other modules)
2. **db** - Database schema changes (dependencies for models)
3. **model** - Data models and TypeBox schemas (dependencies for services)
4. **service** - Business logic and database operations
5. **routes** - API routes (depends on services)
6. **auth**, **user**, etc. - Feature modules (complete module changes)
7. **api** - Main application changes (usually last)

## Example Commits

```
feat(auth): add email/password authentication

Implement email/password authentication using Better Auth
with JWT and cookie-based sessions. Add signup and signin routes.

Closes #123
```

```
fix(db): fix database connection pool leak

Connection was not properly released in error cases, causing pool exhaustion.
Added try-finally blocks to ensure proper connection cleanup.
```

```
refactor(user): optimize user query with Drizzle relations
```

### Module-Based Commit Examples

**Scenario: Multiple modules changed in one development session**

Changes made:
- `src/modules/user/model.ts` - Added User TypeBox schema
- `src/modules/user/service.ts` - User business logic and DB operations
- `src/modules/user/index.ts` - User API routes
- `src/database/schema.ts` - User table definition
- `CLAUDE.md` - Updated (should NOT commit)

Commits to create (in order):

```bash
# Commit 1: Database schema first (dependencies)
git add src/database/schema.ts
git commit -m "feat(db): add user table schema"

# Commit 2: Models
git add src/modules/user/model.ts
git commit -m "feat(model): add User TypeBox schemas"

# Commit 3: Service layer
git add src/modules/user/service.ts
git commit -m "feat(service): add user business logic"

# Commit 4: Routes (API endpoints)
git add src/modules/user/index.ts
git commit -m "feat(user): add user CRUD API routes"

# CLAUDE.md is NOT committed (forbidden)
```

**Result**: 4 clean, focused commits that can be reviewed and reverted independently.

**Scenario: Cross-cutting refactoring**

Changes made:
- `src/database/index.ts` - Updated Drizzle connection configuration
- `src/modules/auth/service.ts` - Updated Better Auth config for new DB setup
- `src/modules/user/service.ts` - Updated user service for new DB connection
- `drizzle.config.ts` - Updated Drizzle Kit configuration

Commits to create:

```bash
# Commit 1: Config
git add drizzle.config.ts
git commit -m "chore(config): update Drizzle Kit configuration"

# Commit 2: Database infrastructure
git add src/database/index.ts
git commit -m "refactor(db): update connection pool configuration"

# Commit 3: Auth module updates
git add src/modules/auth/service.ts
git commit -m "refactor(auth): adapt to new database connection"

# Commit 4: User module updates
git add src/modules/user/service.ts
git commit -m "refactor(user): adapt to new database connection"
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
db schema commit (defines tables)
  ↓ depends on
model commit (defines TypeBox schemas)
  ↓ depends on
service commit (implements business logic)
  ↓ depends on
routes commit (exposes API endpoints)
```

**Breaking this order can cause**:
- ❌ Build failures (missing type definitions)
- ❌ Runtime errors (undefined database tables)
- ❌ Confusing git history (effects before causes)

### Safe Parallel Commit Scenarios (Rare)

Only parallelize commits when modules are **truly independent**:

```bash
# Example: Independent documentation updates (no code dependencies)
Agent 1: docs: update API authentication documentation
Agent 2: docs: add database setup instructions
Agent 3: docs: add deployment guide
```

**Requirements**:
- No shared types or database schemas
- No common service dependencies
- No cross-module imports
- Can be developed by separate teams
- Typically only applies to documentation or completely isolated features

### Best Practice Recommendation

**Default to sequential commits** unless you are certain modules are independent.

When in doubt, ask yourself:
- Does module B import anything from module A?
- Do they share type definitions?
- Would reversing commit order break the build?

If any answer is "yes", use sequential execution.

Please proceed with creating the commit(s) now.
