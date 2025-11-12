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
3. **Choose scope**: Based on NX Monorepo structure (see Module Recognition Rules)
   - **Microservices**: `auth-service`, `user-service`, `order-service`, `payment-service`, `message-service`
   - **Infrastructure**: `infra`, `nx`, `shared`, `gateway`, `minio`, `redis`, `bullmq`
   - **Components**: `db`, `api`, `model`, `service`, `routes`, `middleware`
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
- ❌ `.nx/cache/` - NX cache directory (build artifacts)
- ❌ `dist/` - Build output directory
- ❌ `node_modules/` - Dependencies (should be in .gitignore)

## Module-Based Commit Strategy

**IMPORTANT**: This project uses module-based commits. When you have multiple changes across different modules, you MUST create separate commits for each module.

### Why Module-Based Commits?

- ✅ Better code review - Changes are grouped by feature/module
- ✅ Easier rollback - Can revert specific module changes without affecting others
- ✅ Clear history - Git log shows clear progression of work
- ✅ Parallel development - Teams can work on different modules independently

### Module Recognition Rules (NX Monorepo + Microservices)

Use this table to identify which module/scope a file belongs to:

| File Path Pattern | Module Scope | Description | Example |
|------------------|--------------|-------------|---------|
| **NX Monorepo** | | | |
| `nx.json` | `nx` | NX workspace config | monorepo configuration |
| `workspace.json` | `nx` | NX workspace schema | workspace settings |
| `.nxignore` | `nx` | NX ignore patterns | NX cache exclusions |
| `tsconfig.base.json` | `nx` | Shared TypeScript config | base TS configuration |
| **Microservices** | | | |
| `apps/auth-service/**` | `auth-service` | Auth microservice | authentication API |
| `apps/user-service/**` | `user-service` | User microservice | user management API |
| `apps/order-service/**` | `order-service` | Order microservice | order processing API |
| `apps/payment-service/**` | `payment-service` | Payment microservice | payment processing API |
| `apps/message-service/**` | `message-service` | Message microservice | messaging/notifications |
| `apps/*/project.json` | service name | NX project config | service-specific NX config |
| `apps/*/Dockerfile` | service name | Service Docker image | containerization |
| **Shared Libraries** | | | |
| `libs/shared/**` | `shared` | Shared libraries | common utilities, types |
| `libs/shared/db/**` | `shared/db` | Shared database | DB connection, schema |
| `libs/shared/auth/**` | `shared/auth` | Shared auth utilities | auth helpers, middleware |
| **Infrastructure** | | | |
| `docker-compose.yml` | `infra` | Container orchestration | multi-container setup |
| `docker-compose.*.yml` | `infra` | Env-specific compose | dev/prod configurations |
| `traefik/**` | `infra` | Traefik config | API gateway, routing |
| `nginx/**` | `infra` | Nginx config | reverse proxy, load balancer |
| `k8s/**` | `infra` | Kubernetes manifests | K8s deployments |
| `.github/**` | `ci` | GitHub Actions | CI/CD workflows |
| **Services/Tools** | | | |
| `minio/**` | `minio` | MinIO config | object storage |
| `redis/**` | `redis` | Redis config | cache, sessions |
| `bullmq/**` | `bullmq` | BullMQ config | job queues |
| **Documentation** | | | |
| `README.md` | `docs` | Main documentation | project README |
| `docs/**` | `docs` | Documentation files | guides, architecture |
| **Build & Config** | | | |
| `package.json` | `build` | Root dependencies | monorepo packages |
| `bun.lockb` | `build` | Lock file | dependency versions |
| `.eslintrc.json` | `build` | ESLint config | code linting |

### Commit Order Priority (NX Monorepo)

When creating multiple commits, follow this order:
1. **nx** - NX workspace configuration (affects all projects)
2. **build** - Build tools and root dependencies (package.json, bun.lockb)
3. **infra** - Infrastructure configuration (docker-compose, traefik, k8s)
4. **shared** - Shared libraries (dependencies for services)
   - `shared/types` - Type definitions first
   - `shared/utils` - Utilities and helpers
   - `shared/config` - Configuration management
   - `shared/api-client` - HTTP clients
5. **Infrastructure Services** (support services)
   - `minio` - Object storage
   - `redis` - Cache and sessions
   - `bullmq` - Task queues
6. **Microservices** (business services, in dependency order)
   - `auth-service` - Authentication (required by others)
   - `user-service` - User management (required by others)
   - `order-service` - Order processing
   - `payment-service` - Payment processing
   - `message-service` - Notifications and messaging
7. **ci** - CI/CD workflows and automation
8. **docs** - Documentation updates (usually last)

## Example Commits (NX Monorepo + Microservices)

```
feat(auth-service): add email/password authentication

Implement email/password authentication using Better Auth
with JWT and cookie-based sessions. Add signup and signin routes.

Closes #123
```

```
fix(shared): fix database connection pool leak in shared DB library

Connection was not properly released in error cases, causing pool exhaustion.
Added try-finally blocks to ensure proper connection cleanup.
Affects: auth-service, user-service
```

```
feat(nx): add caching configuration for build and test targets

Enable NX caching for build, test, and lint operations to improve
CI/CD performance. Configured with 3 parallel executors.
```

```
chore(infra): update Traefik configuration for service discovery

Add health check endpoints and circuit breaker configuration
for all microservices. Enable automatic service discovery.
```

```
refactor(order-service): migrate to shared BullMQ queue library

Replace custom queue implementation with @repair/infrastructure-bullmq
for better consistency across services.
```

### Module-Based Commit Examples (NX Monorepo)

**Scenario 1: Adding a new shared library used by multiple services**

Changes made:
- `libs/shared/validation/src/index.ts` - Email validation utilities
- `apps/auth-service/src/modules/auth/service.ts` - Use shared validation
- `apps/user-service/src/modules/user/service.ts` - Use shared validation
- `tsconfig.base.json` - Add path mapping for @repair/shared-validation
- `docs/micro/shared-libraries.md` - Documentation update

Commits to create (in order):

```bash
# Commit 1: NX config first (path mappings)
git add tsconfig.base.json
git commit -m "chore(nx): add path mapping for shared validation library"

# Commit 2: Shared library implementation
git add libs/shared/validation/
git commit -m "feat(shared): add email and phone validation utilities"

# Commit 3: Auth Service adoption
git add apps/auth-service/src/modules/auth/service.ts
git commit -m "refactor(auth-service): migrate to shared validation library"

# Commit 4: User Service adoption
git add apps/user-service/src/modules/user/service.ts
git commit -m "refactor(user-service): migrate to shared validation library"

# Commit 5: Documentation update
git add docs/micro/shared-libraries.md
git commit -m "docs(shared): document validation library usage"
```

**Result**: 5 clean, focused commits that show the progression: config → library → consumers → docs.

**Scenario 2: Implementing a new microservice feature**

Changes made:
- `apps/order-service/src/modules/cart/model.ts` - Cart TypeBox schemas
- `apps/order-service/src/modules/cart/service.ts` - Cart business logic
- `apps/order-service/src/modules/cart/index.ts` - Cart API routes
- `apps/order-service/src/database/schema.ts` - Cart table schema
- `apps/order-service/project.json` - NX configuration update
- `CLAUDE.md` - Updated (should NOT commit)

Commits to create (in order):

```bash
# Commit 1: Database schema first (dependencies)
git add apps/order-service/src/database/schema.ts
git commit -m "feat(order-service): add cart table schema"

# Commit 2: Data models and validation
git add apps/order-service/src/modules/cart/model.ts
git commit -m "feat(order-service): add Cart TypeBox schemas"

# Commit 3: Business logic
git add apps/order-service/src/modules/cart/service.ts
git commit -m "feat(order-service): add cart business logic"

# Commit 4: API routes
git add apps/order-service/src/modules/cart/index.ts
git commit -m "feat(order-service): add cart API endpoints"

# Commit 5: NX project configuration (if needed)
git add apps/order-service/project.json
git commit -m "chore(order-service): update NX project configuration"

# CLAUDE.md is NOT committed (forbidden)
```

**Scenario 3: Cross-service infrastructure update**

Changes made:
- `docker-compose.yml` - Add Redis cluster configuration
- `libs/infrastructure/redis/src/index.ts` - Redis cluster client
- `apps/auth-service/src/index.ts` - Use Redis for sessions
- `apps/user-service/src/index.ts` - Use Redis for caching
- `apps/message-service/src/index.ts` - Use Redis pub/sub
- `.env.example` - Redis cluster environment variables

Commits to create:

```bash
# Commit 1: Infrastructure configuration
git add docker-compose.yml
git commit -m "feat(infra): add Redis cluster configuration"

# Commit 2: Shared infrastructure library
git add libs/infrastructure/redis/
git commit -m "feat(shared): add Redis cluster client library"

# Commit 3: Auth Service integration
git add apps/auth-service/src/index.ts
git commit -m "feat(auth-service): integrate Redis for session storage"

# Commit 4: User Service integration
git add apps/user-service/src/index.ts
git commit -m "feat(user-service): integrate Redis for user caching"

# Commit 5: Message Service integration
git add apps/message-service/src/index.ts
git commit -m "feat(message-service): integrate Redis pub/sub for events"

# Commit 6: Environment configuration
git add .env.example
git commit -m "chore(infra): add Redis cluster environment variables"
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
   - Remove CLAUDE.md, .claude/, .mcp.json from consideration
   - Remove .nx/cache/, dist/, node_modules/ from consideration

4. **Sort modules by priority**
   - Follow the Commit Order Priority (NX Monorepo)
   - Order: nx → build → infra → shared → infrastructure services → microservices → ci → docs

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

### Why Sequential Commits are Usually Required (NX Monorepo)

In typical development workflows, commits have natural dependencies:

**Within a Single Service:**
```
db schema commit (defines tables)
  ↓ depends on
model commit (defines TypeBox schemas)
  ↓ depends on
service commit (implements business logic)
  ↓ depends on
routes commit (exposes API endpoints)
```

**Across Services and Shared Libraries:**
```
nx config commit (path mappings in tsconfig.base.json)
  ↓ depends on
shared library commit (defines shared types and utilities)
  ↓ depends on
service commit (uses shared library via @repair/* imports)
  ↓ depends on
infrastructure commit (docker-compose, Traefik routing)
```

**Breaking this order can cause**:
- ❌ Build failures (missing type definitions, unresolved imports)
- ❌ NX dependency graph errors (missing path mappings)
- ❌ Runtime errors (undefined database tables, missing shared libraries)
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

## NX Monorepo Specific Best Practices

### Affected Projects and Smart Commits

When working in an NX monorepo, you can leverage NX's affected command to identify which projects are impacted by your changes:

```bash
# See which projects are affected by your changes
nx affected:graph

# Run tests only on affected projects
nx affected -t test

# Build only affected projects
nx affected -t build
```

**Commit Strategy for Affected Projects**:
- If your change affects multiple services, create separate commits per service
- Include affected service names in commit messages when relevant
- Example: `fix(shared): update validation logic (affects: auth-service, user-service)`

### NX Cache and Build Outputs

**Never commit NX build artifacts**:
- ❌ `.nx/cache/` - NX computation cache
- ❌ `dist/` - Build output directory
- ❌ `node_modules/` - Dependencies

These should be in your `.gitignore` file.

### Service Dependencies and Import Boundaries

NX enforces library boundaries through `project.json` tags. When committing changes:

1. **Respect dependency direction**: Shared libraries should not import from services
2. **Tag-based commits**: Group commits by NX tags when possible
   - `scope:auth` - Auth-related changes
   - `type:service` - Service implementations
   - `type:lib` - Shared library changes

### Workspace-Level Changes

Changes to workspace configuration should be committed separately:

```bash
# Good: Separate commits for workspace config
git commit -m "chore(nx): update NX to version 18"
git commit -m "chore(nx): enable distributed task execution"

# Bad: Mixing workspace config with service changes
git commit -m "feat(auth-service): add login + update nx.json"
```

### Generators and Custom Tooling

If you create NX generators or custom scripts:

```bash
# Commit generators separately with 'tools' scope
git commit -m "feat(tools): add service generator for microservices"
git commit -m "chore(tools): update deployment scripts"
```

Please proceed with creating the commit(s) now.
