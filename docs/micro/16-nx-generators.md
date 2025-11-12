# 16 - NX 自定义生成器

> **主题**: NX 自定义生成器开发指南 - 自动化微服务脚手架
> **难度**: ⭐⭐⭐⭐☆
> **预计阅读**: 35 分钟

---

## 目录

1. [生成器简介](#生成器简介)
2. [为什么需要自定义生成器](#为什么需要自定义生成器)
3. [生成器项目结构](#生成器项目结构)
4. [服务生成器实现](#服务生成器实现)
5. [Schema 配置详解](#schema-配置详解)
6. [模板系统](#模板系统)
7. [库生成器实现](#库生成器实现)
8. [生成器测试](#生成器测试)
9. [最佳实践](#最佳实践)
10. [常见问题排查](#常见问题排查)

---

## 生成器简介

### 什么是 NX 生成器？

NX 生成器（Generators）是用于自动化代码生成的工具，类似于脚手架（Scaffold）或模板引擎。它们可以：

- **快速创建项目结构**：一条命令创建完整的微服务
- **确保一致性**：所有服务遵循相同的架构模式
- **减少人为错误**：自动配置路由、数据库、Docker 等
- **提升开发效率**：从手动 30 分钟减少到 30 秒

### 内置生成器 vs 自定义生成器

**内置生成器**（NX 官方提供）:

```bash
# React 应用
nx g @nx/react:app my-app

# Node 库
nx g @nx/node:lib my-lib

# Express 应用
nx g @nx/express:app my-api
```

**自定义生成器**（项目特定）:

```bash
# 生成符合 Repair 架构的 Elysia 微服务
nx g @repair/service order-service --port=3003

# 生成共享库
nx g @repair/lib shared-events --directory=libs/shared/events

# 生成数据库模块
nx g @repair/module payment --service=payment-service
```

### 使用场景

**适合使用生成器的场景**:

- ✅ 创建新的微服务（Gateway、Auth、User、Order 等）
- ✅ 添加新的共享库（shared-types、shared-utils）
- ✅ 生成标准化的模块（CRUD、认证、文件上传）
- ✅ 创建 Docker 配置和 CI/CD 文件

**不适合使用生成器的场景**:

- ❌ 复杂的业务逻辑（需要人工编写）
- ❌ 一次性的特殊需求
- ❌ 高度定制化的组件

---

## 为什么需要自定义生成器

### 问题：手动创建服务的痛点

假设要创建一个新的 `order-service`，手动需要：

**1. 创建目录结构**（5 分钟）:

```bash
mkdir -p apps/order-service/src/{database,modules/order}
```

**2. 编写配置文件**（10 分钟）:

```json
// apps/order-service/project.json
{
  "name": "order-service",
  "targets": {
    "dev": {
      "executor": "@nx/js:node",
      "options": {
        "buildTarget": "order-service:build",
        "watch": true
      }
    },
    "build": {
      "executor": "@nx/esbuild:esbuild",
      "options": {
        "outputPath": "dist/apps/order-service",
        "main": "apps/order-service/src/index.ts",
        "tsConfig": "apps/order-service/tsconfig.json"
      }
    }
  }
}
```

**3. 编写样板代码**（15 分钟）:

```typescript
// apps/order-service/src/index.ts
import { Elysia } from 'elysia';
import { openapi } from '@elysiajs/openapi';
import { orderPlugin } from './modules/order';

const app = new Elysia()
  .use(openapi({
    provider: 'scalar',
    path: '/openapi',
    documentation: {
      info: {
        title: 'Order Service',
        version: '1.0.0',
      },
    },
  }))
  .use(orderPlugin)
  .listen(3003);

console.log('🚀 Order Service running on http://localhost:3003');
```

**4. 配置数据库**（5 分钟）:

```typescript
// apps/order-service/src/database/index.ts
import { drizzle } from 'drizzle-orm/node-postgres';
import { Pool } from 'pg';
import * as schema from './schema';

const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
  max: 10,
});

export const db = drizzle(pool, { schema });
```

**5. 创建模块**（10 分钟）:

```typescript
// apps/order-service/src/modules/order/index.ts
import { Elysia } from 'elysia';

export const orderPlugin = new Elysia({ prefix: '/api/orders' })
  .get('/', () => ({ orders: [] }));
```

**总耗时：45 分钟**，且容易出错（端口冲突、路径错误、配置遗漏）。

### 解决方案：使用生成器

**一条命令完成所有工作**:

```bash
nx g @repair/service order-service --port=3003
```

**执行结果**（30 秒）:

```
✔ 创建目录结构
✔ 生成 project.json
✔ 生成 index.ts（Elysia + OpenAPI）
✔ 生成 database/index.ts（Drizzle）
✔ 生成 database/schema.ts（初始 schema）
✔ 生成 modules/order/index.ts（路由）
✔ 生成 modules/order/model.ts（TypeBox schemas）
✔ 生成 modules/order/service.ts（业务逻辑）
✔ 生成 Dockerfile
✔ 生成 .env.example
✔ 更新 workspace 配置

✨ 成功！Order Service 已创建在 apps/order-service
🚀 运行 'nx dev order-service' 启动服务
```

---

## 生成器项目结构

### 标准目录结构

```
tools/
└── generators/
    ├── service/                    # 微服务生成器
    │   ├── schema.json             # 参数定义（CLI 接口）
    │   ├── schema.d.ts             # TypeScript 类型
    │   ├── index.ts                # 生成器主逻辑
    │   └── files/                  # 模板文件
    │       ├── src/
    │       │   ├── index.ts__tmpl__
    │       │   ├── database/
    │       │   │   ├── index.ts__tmpl__
    │       │   │   └── schema.ts__tmpl__
    │       │   └── modules/
    │       │       └── __name__/
    │       │           ├── index.ts__tmpl__
    │       │           ├── model.ts__tmpl__
    │       │           └── service.ts__tmpl__
    │       ├── Dockerfile__tmpl__
    │       ├── .env.example__tmpl__
    │       └── project.json__tmpl__
    │
    ├── lib/                        # 共享库生成器
    │   ├── schema.json
    │   ├── index.ts
    │   └── files/
    │       ├── src/
    │       │   └── index.ts__tmpl__
    │       └── project.json__tmpl__
    │
    └── module/                     # 模块生成器
        ├── schema.json
        ├── index.ts
        └── files/
            ├── index.ts__tmpl__
            ├── model.ts__tmpl__
            └── service.ts__tmpl__
```

### 文件命名规则

**模板文件**:

- `file.ts__tmpl__` - 使用 EJS 模板语法，生成时去掉 `__tmpl__` 后缀
- `__name__` - 动态目录名，替换为实际名称
- `__directory__` - 动态路径

**示例**:

```
输入: nx g @repair/service order-service

模板文件:
  files/src/modules/__name__/index.ts__tmpl__

生成文件:
  apps/order-service/src/modules/order/index.ts
```

---

## 服务生成器实现

### Schema 定义

**`tools/generators/service/schema.json`**:

```json
{
  "$schema": "http://json-schema.org/schema",
  "cli": "nx",
  "$id": "RepairService",
  "title": "Create a Repair microservice",
  "description": "Generate a new Elysia-based microservice with complete structure",
  "type": "object",
  "properties": {
    "name": {
      "type": "string",
      "description": "Service name (e.g., 'order-service')",
      "$default": {
        "$source": "argv",
        "index": 0
      },
      "x-prompt": "What is the name of the service?",
      "pattern": "^[a-z][a-z0-9-]*$"
    },
    "port": {
      "type": "number",
      "description": "HTTP port for the service",
      "default": 3000,
      "x-prompt": "Which port should the service run on?"
    },
    "directory": {
      "type": "string",
      "description": "Directory where to place the service",
      "default": "apps"
    },
    "tags": {
      "type": "string",
      "description": "Tags for the project (comma-separated)",
      "default": ""
    },
    "database": {
      "type": "boolean",
      "description": "Include database setup (Drizzle ORM)",
      "default": true
    },
    "auth": {
      "type": "boolean",
      "description": "Include Better Auth integration",
      "default": false
    },
    "docker": {
      "type": "boolean",
      "description": "Generate Dockerfile",
      "default": true
    }
  },
  "required": ["name", "port"]
}
```

### TypeScript 类型定义

**`tools/generators/service/schema.d.ts`**:

```typescript
export interface ServiceGeneratorSchema {
  name: string;
  port: number;
  directory?: string;
  tags?: string;
  database?: boolean;
  auth?: boolean;
  docker?: boolean;
}
```

### 生成器主逻辑

**`tools/generators/service/index.ts`**:

```typescript
import {
  Tree,
  formatFiles,
  generateFiles,
  joinPathFragments,
  updateJson,
  names,
} from '@nx/devkit';
import { ServiceGeneratorSchema } from './schema';

interface NormalizedSchema extends ServiceGeneratorSchema {
  projectName: string;
  projectRoot: string;
  projectDirectory: string;
  parsedTags: string[];
  className: string;
  propertyName: string;
  constantName: string;
}

/**
 * 规范化输入参数
 */
function normalizeOptions(
  tree: Tree,
  options: ServiceGeneratorSchema
): NormalizedSchema {
  const name = names(options.name).fileName; // order-service
  const projectDirectory = options.directory
    ? `${names(options.directory).fileName}/${name}`
    : name;
  const projectName = projectDirectory.replace(/\//g, '-'); // apps-order-service
  const projectRoot = joinPathFragments('apps', name);
  const parsedTags = options.tags
    ? options.tags.split(',').map((s) => s.trim())
    : [];

  return {
    ...options,
    projectName,
    projectRoot,
    projectDirectory,
    parsedTags,
    className: names(name).className, // OrderService
    propertyName: names(name).propertyName, // orderService
    constantName: names(name).constantName, // ORDER_SERVICE
  };
}

/**
 * 生成项目文件
 */
function addFiles(tree: Tree, options: NormalizedSchema) {
  const templateOptions = {
    ...options,
    ...names(options.name),
    tmpl: '', // 移除 __tmpl__ 后缀
    dot: '.', // 生成 .env 文件
  };

  generateFiles(
    tree,
    joinPathFragments(__dirname, 'files'),
    options.projectRoot,
    templateOptions
  );
}

/**
 * 更新 workspace 配置
 */
function updateWorkspaceConfig(tree: Tree, options: NormalizedSchema) {
  // 更新 workspace.json 或 nx.json
  updateJson(tree, 'workspace.json', (json) => {
    json.projects = json.projects || {};
    json.projects[options.projectName] = {
      root: options.projectRoot,
      projectType: 'application',
      sourceRoot: `${options.projectRoot}/src`,
      targets: {
        dev: {
          executor: '@nx/js:node',
          options: {
            buildTarget: `${options.projectName}:build`,
            watch: true,
            runBuildTargetDependencies: false,
          },
        },
        build: {
          executor: '@nx/esbuild:esbuild',
          options: {
            outputPath: `dist/${options.projectRoot}`,
            main: `${options.projectRoot}/src/index.ts`,
            tsConfig: `${options.projectRoot}/tsconfig.json`,
            assets: [`${options.projectRoot}/*.md`],
            bundle: true,
            thirdParty: true,
            external: ['pg-native'],
          },
        },
        serve: {
          executor: '@nx/js:node',
          options: {
            buildTarget: `${options.projectName}:build`,
            port: options.port,
          },
        },
        lint: {
          executor: '@nx/linter:eslint',
          options: {
            lintFilePatterns: [`${options.projectRoot}/**/*.ts`],
          },
        },
        test: {
          executor: '@nx/jest:jest',
          options: {
            jestConfig: `${options.projectRoot}/jest.config.ts`,
            passWithNoTests: true,
          },
        },
      },
      tags: options.parsedTags,
    };
    return json;
  });
}

/**
 * 主生成器函数
 */
export default async function (tree: Tree, options: ServiceGeneratorSchema) {
  const normalizedOptions = normalizeOptions(tree, options);

  // 1. 生成文件
  addFiles(tree, normalizedOptions);

  // 2. 更新 workspace 配置
  updateWorkspaceConfig(tree, normalizedOptions);

  // 3. 格式化所有生成的文件
  await formatFiles(tree);

  // 4. 返回成功消息
  return () => {
    console.log(`
✨ 成功创建 ${normalizedOptions.projectName}！

📁 位置: ${normalizedOptions.projectRoot}
🔌 端口: ${options.port}
🏷️  标签: ${normalizedOptions.parsedTags.join(', ') || '无'}

📚 下一步:
  1. cd ${normalizedOptions.projectRoot}
  2. 配置环境变量: cp .env.example .env
  3. 启动服务: nx dev ${normalizedOptions.projectName}
  4. 访问 OpenAPI 文档: http://localhost:${options.port}/openapi
    `);
  };
}
```

---

## Schema 配置详解

### 基本字段类型

**字符串类型**:

```json
{
  "name": {
    "type": "string",
    "description": "Service name",
    "pattern": "^[a-z][a-z0-9-]*$",
    "minLength": 3,
    "maxLength": 50,
    "x-prompt": "What is the name?"
  }
}
```

**数字类型**:

```json
{
  "port": {
    "type": "number",
    "description": "HTTP port",
    "default": 3000,
    "minimum": 1024,
    "maximum": 65535
  }
}
```

**布尔类型**:

```json
{
  "database": {
    "type": "boolean",
    "description": "Include database setup",
    "default": true,
    "x-prompt": "Include database? (Y/n)"
  }
}
```

**枚举类型**:

```json
{
  "framework": {
    "type": "string",
    "description": "Web framework",
    "enum": ["elysia", "express", "fastify"],
    "default": "elysia",
    "x-prompt": {
      "message": "Which framework?",
      "type": "list",
      "items": [
        { "value": "elysia", "label": "Elysia (推荐)" },
        { "value": "express", "label": "Express" },
        { "value": "fastify", "label": "Fastify" }
      ]
    }
  }
}
```

### 高级功能

**条件字段**（根据其他字段显示）:

```json
{
  "database": {
    "type": "boolean",
    "default": true
  },
  "orm": {
    "type": "string",
    "enum": ["drizzle", "prisma", "typeorm"],
    "x-prompt": {
      "message": "Which ORM?",
      "type": "list"
    },
    "x-show-if": "database === true"
  }
}
```

**自动参数**（从命令行第一个参数读取）:

```json
{
  "name": {
    "type": "string",
    "$default": {
      "$source": "argv",
      "index": 0
    }
  }
}
```

### 验证规则

**正则表达式**:

```json
{
  "name": {
    "type": "string",
    "pattern": "^[a-z][a-z0-9-]*$"
  }
}
```

**自定义验证**（在 `index.ts` 中）:

```typescript
function validateOptions(options: ServiceGeneratorSchema) {
  if (options.port < 1024 || options.port > 65535) {
    throw new Error('Port must be between 1024-65535');
  }

  if (options.name.length < 3) {
    throw new Error('Name must be at least 3 characters');
  }

  // 检查端口是否已被占用
  const existingServices = getExistingServices();
  if (existingServices.some((s) => s.port === options.port)) {
    throw new Error(`Port ${options.port} is already in use`);
  }
}
```

---

## 模板系统

### EJS 模板语法

**基本变量替换**:

```typescript
// files/src/index.ts__tmpl__
import { Elysia } from 'elysia';

const app = new Elysia()
  .get('/health', () => ({ status: 'ok' }))
  .listen(<%= port %>);

console.log('🚀 <%= className %> running on http://localhost:<%= port %>');
```

**生成结果**（`nx g @repair/service order-service --port=3003`）:

```typescript
import { Elysia } from 'elysia';

const app = new Elysia()
  .get('/health', () => ({ status: 'ok' }))
  .listen(3003);

console.log('🚀 OrderService running on http://localhost:3003');
```

### 条件渲染

**`if/else` 语句**:

```typescript
// files/src/index.ts__tmpl__
import { Elysia } from 'elysia';
<% if (database) { %>
import { db } from './database';
<% } %>
<% if (auth) { %>
import { authPlugin } from './modules/auth';
<% } %>

const app = new Elysia()
<% if (auth) { %>
  .use(authPlugin)
<% } %>
  .listen(<%= port %>);
```

**生成结果**（`--database=true --auth=true`）:

```typescript
import { Elysia } from 'elysia';
import { db } from './database';
import { authPlugin } from './modules/auth';

const app = new Elysia()
  .use(authPlugin)
  .listen(3003);
```

### 循环渲染

**数组遍历**:

```typescript
// files/src/database/schema.ts__tmpl__
import { pgTable, uuid, varchar, timestamp } from 'drizzle-orm/pg-core';

<% tables.forEach((table) => { %>
export const <%= table.name %> = pgTable('<%= table.name %>', {
  id: uuid('id').primaryKey().defaultRandom(),
  <% table.columns.forEach((col) => { %>
  <%= col.name %>: <%= col.type %>('<%= col.name %>'),
  <% }) %>
  createdAt: timestamp('created_at').defaultNow(),
});
<% }) %>
```

### 复杂模板示例

**完整 `index.ts` 模板**:

```typescript
// files/src/index.ts__tmpl__
import { Elysia } from 'elysia';
import { openapi } from '@elysiajs/openapi';
<% if (database) { %>
import { db, testConnection } from './database';
<% } %>
import { <%= propertyName %>Plugin } from './modules/<%= fileName %>';

const app = new Elysia()
  .use(
    openapi({
      provider: 'scalar',
      path: '/openapi',
      documentation: {
        info: {
          title: '<%= className %> API',
          version: '1.0.0',
          description: '<%= description || "Microservice API" %>',
        },
        servers: [
          { url: 'http://localhost:<%= port %>', description: 'Development' },
          <% if (productionUrl) { %>
          { url: '<%= productionUrl %>', description: 'Production' },
          <% } %>
        ],
        tags: [
          { name: '<%= className %>', description: '<%= description %>' },
        ],
      },
    })
  )
  .get('/health', () => ({
    status: 'ok',
    service: '<%= name %>',
    timestamp: new Date().toISOString(),
  }))
  .use(<%= propertyName %>Plugin)
  .listen(<%= port %>);

<% if (database) { %>
// 测试数据库连接
testConnection().then((connected) => {
  if (!connected) {
    console.error('❌ Failed to connect to database');
    process.exit(1);
  }
});
<% } %>

console.log(`
🚀 <%= className %> running on http://localhost:<%= port %>
📖 OpenAPI docs: http://localhost:<%= port %>/openapi
<% if (database) { %>
🗄️  Database: Connected
<% } %>
`);

export type App = typeof app;
```

---

## 库生成器实现

### Schema 定义

**`tools/generators/lib/schema.json`**:

```json
{
  "$schema": "http://json-schema.org/schema",
  "cli": "nx",
  "$id": "RepairLib",
  "title": "Create a shared library",
  "description": "Generate a new shared library for the Repair monorepo",
  "type": "object",
  "properties": {
    "name": {
      "type": "string",
      "description": "Library name (e.g., 'shared-types')",
      "$default": {
        "$source": "argv",
        "index": 0
      },
      "x-prompt": "What is the name of the library?"
    },
    "directory": {
      "type": "string",
      "description": "Directory path (e.g., 'libs/shared')",
      "default": "libs"
    },
    "importPath": {
      "type": "string",
      "description": "Import path (e.g., '@repair/shared-types')",
      "x-prompt": "What is the import path?"
    },
    "publishable": {
      "type": "boolean",
      "description": "Should this library be publishable to npm?",
      "default": false
    }
  },
  "required": ["name"]
}
```

### 生成器实现

**`tools/generators/lib/index.ts`**:

```typescript
import {
  Tree,
  formatFiles,
  generateFiles,
  joinPathFragments,
  updateJson,
  names,
} from '@nx/devkit';
import { LibGeneratorSchema } from './schema';

export default async function (tree: Tree, options: LibGeneratorSchema) {
  const normalizedOptions = {
    ...options,
    ...names(options.name),
    projectRoot: joinPathFragments(
      options.directory || 'libs',
      names(options.name).fileName
    ),
    importPath: options.importPath || `@repair/${options.name}`,
  };

  // 生成文件
  generateFiles(
    tree,
    joinPathFragments(__dirname, 'files'),
    normalizedOptions.projectRoot,
    normalizedOptions
  );

  // 更新 workspace 配置
  updateJson(tree, 'workspace.json', (json) => {
    json.projects[normalizedOptions.fileName] = {
      root: normalizedOptions.projectRoot,
      projectType: 'library',
      sourceRoot: `${normalizedOptions.projectRoot}/src`,
      targets: {
        build: {
          executor: '@nx/js:tsc',
          options: {
            outputPath: `dist/${normalizedOptions.projectRoot}`,
            tsConfig: `${normalizedOptions.projectRoot}/tsconfig.lib.json`,
            packageJson: `${normalizedOptions.projectRoot}/package.json`,
            main: `${normalizedOptions.projectRoot}/src/index.ts`,
          },
        },
        lint: {
          executor: '@nx/linter:eslint',
          options: {
            lintFilePatterns: [`${normalizedOptions.projectRoot}/**/*.ts`],
          },
        },
        test: {
          executor: '@nx/jest:jest',
          options: {
            jestConfig: `${normalizedOptions.projectRoot}/jest.config.ts`,
          },
        },
      },
    };
    return json;
  });

  // 更新 tsconfig.base.json（路径映射）
  updateJson(tree, 'tsconfig.base.json', (json) => {
    json.compilerOptions.paths = json.compilerOptions.paths || {};
    json.compilerOptions.paths[normalizedOptions.importPath] = [
      `${normalizedOptions.projectRoot}/src/index.ts`,
    ];
    return json;
  });

  await formatFiles(tree);

  return () => {
    console.log(`
✨ 成功创建库 ${normalizedOptions.importPath}！

📁 位置: ${normalizedOptions.projectRoot}
📦 导入: import { ... } from '${normalizedOptions.importPath}';

🔧 使用示例:
  // 在其他项目的 package.json 添加:
  {
    "dependencies": {
      "${normalizedOptions.importPath}": "workspace:*"
    }
  }
    `);
  };
}
```

---

## 生成器测试

### 单元测试

**`tools/generators/service/index.spec.ts`**:

```typescript
import { Tree, readProjectConfiguration } from '@nx/devkit';
import { createTreeWithEmptyWorkspace } from '@nx/devkit/testing';
import generator from './index';
import { ServiceGeneratorSchema } from './schema';

describe('service generator', () => {
  let tree: Tree;
  const options: ServiceGeneratorSchema = {
    name: 'test-service',
    port: 4000,
  };

  beforeEach(() => {
    tree = createTreeWithEmptyWorkspace();
  });

  it('should generate service files', async () => {
    await generator(tree, options);

    // 检查文件是否存在
    expect(tree.exists('apps/test-service/src/index.ts')).toBeTruthy();
    expect(tree.exists('apps/test-service/project.json')).toBeTruthy();
    expect(tree.exists('apps/test-service/Dockerfile')).toBeTruthy();
  });

  it('should update workspace config', async () => {
    await generator(tree, options);

    const config = readProjectConfiguration(tree, 'test-service');
    expect(config.root).toBe('apps/test-service');
    expect(config.targets.serve.options.port).toBe(4000);
  });

  it('should respect options', async () => {
    await generator(tree, { ...options, database: false });

    const content = tree.read('apps/test-service/src/index.ts', 'utf-8');
    expect(content).not.toContain('import { db }');
  });

  it('should generate module files', async () => {
    await generator(tree, options);

    const modulePath = 'apps/test-service/src/modules/test';
    expect(tree.exists(`${modulePath}/index.ts`)).toBeTruthy();
    expect(tree.exists(`${modulePath}/model.ts`)).toBeTruthy();
    expect(tree.exists(`${modulePath}/service.ts`)).toBeTruthy();
  });

  it('should validate port range', async () => {
    await expect(
      generator(tree, { ...options, port: 80 })
    ).rejects.toThrow('Port must be between 1024-65535');
  });
});
```

### E2E 测试

**`tools/generators/service/e2e.spec.ts`**:

```typescript
import { execSync } from 'child_process';
import { rmSync } from 'fs';

describe('service generator E2E', () => {
  const testService = 'e2e-test-service';
  const testDir = `apps/${testService}`;

  afterEach(() => {
    // 清理生成的文件
    try {
      rmSync(testDir, { recursive: true, force: true });
    } catch {}
  });

  it('should generate and build service', () => {
    // 生成服务
    execSync(`nx g @repair/service ${testService} --port=5000`, {
      stdio: 'inherit',
    });

    // 构建服务
    const buildOutput = execSync(`nx build ${testService}`).toString();
    expect(buildOutput).toContain('Successfully compiled');

    // 运行测试
    const testOutput = execSync(`nx test ${testService}`).toString();
    expect(testOutput).toContain('PASS');
  });

  it('should generate service with all options', () => {
    execSync(
      `nx g @repair/service ${testService} --port=5000 --database=true --auth=true --docker=true`,
      { stdio: 'inherit' }
    );

    // 验证生成的文件
    const files = [
      'src/index.ts',
      'src/database/index.ts',
      'src/database/schema.ts',
      'src/modules/auth/index.ts',
      'Dockerfile',
    ];

    files.forEach((file) => {
      expect(require('fs').existsSync(`${testDir}/${file}`)).toBe(true);
    });
  });
});
```

---

## 最佳实践

### 1. 保持模板简洁

**不好的做法**（在模板中写复杂逻辑）:

```typescript
// ❌ 复杂逻辑不应在模板中
<%
const features = [];
if (database) features.push('Database');
if (auth) features.push('Auth');
if (cache) features.push('Cache');
const featureList = features.map((f, i) => `${i + 1}. ${f}`).join('\n');
%>
// Features: <%= featureList %>
```

**好的做法**（在生成器中处理逻辑）:

```typescript
// ✅ 在 index.ts 中处理
function normalizeOptions(options) {
  const features = [];
  if (options.database) features.push('Database');
  if (options.auth) features.push('Auth');
  if (options.cache) features.push('Cache');

  return {
    ...options,
    featureList: features.map((f, i) => `${i + 1}. ${f}`).join('\n'),
  };
}

// 模板中直接使用
// Features: <%= featureList %>
```

### 2. 提供合理的默认值

```json
{
  "port": {
    "type": "number",
    "default": 3000,
    "description": "HTTP port (auto-increment if taken)"
  },
  "database": {
    "type": "boolean",
    "default": true,
    "description": "Include database (recommended for most services)"
  }
}
```

### 3. 验证输入

```typescript
function validateOptions(tree: Tree, options: ServiceGeneratorSchema) {
  // 1. 检查名称冲突
  const existingProjects = getProjects(tree);
  if (existingProjects.has(options.name)) {
    throw new Error(`Project '${options.name}' already exists`);
  }

  // 2. 检查端口冲突
  const usedPorts = Array.from(existingProjects.values())
    .map((p) => p.targets?.serve?.options?.port)
    .filter(Boolean);

  if (usedPorts.includes(options.port)) {
    throw new Error(
      `Port ${options.port} is already in use. Try: ${suggestPort(usedPorts)}`
    );
  }

  // 3. 验证命名规范
  if (!/^[a-z][a-z0-9-]*$/.test(options.name)) {
    throw new Error(
      'Name must start with a letter and contain only lowercase letters, numbers, and hyphens'
    );
  }
}
```

### 4. 自动更新相关配置

```typescript
function updateConfigurations(tree: Tree, options: NormalizedSchema) {
  // 1. 更新 workspace.json
  updateWorkspaceConfig(tree, options);

  // 2. 更新 tsconfig.base.json（路径映射）
  updateJson(tree, 'tsconfig.base.json', (json) => {
    json.compilerOptions.paths[`@repair/${options.name}`] = [
      `${options.projectRoot}/src/index.ts`,
    ];
    return json;
  });

  // 3. 更新 docker-compose.yml（如果存在）
  if (tree.exists('docker-compose.yml')) {
    updateDockerCompose(tree, options);
  }

  // 4. 更新根 README.md
  const readme = tree.read('README.md', 'utf-8');
  tree.write(
    'README.md',
    readme.replace(
      '## Services\n',
      `## Services\n- [${options.name}](${options.projectRoot}/README.md)\n`
    )
  );
}
```

### 5. 提供清晰的输出消息

```typescript
return () => {
  console.log(`
✨ ${chalk.green('成功创建')} ${chalk.bold(normalizedOptions.projectName)}

📁 位置:     ${normalizedOptions.projectRoot}
🔌 端口:     ${options.port}
🏷️  标签:    ${normalizedOptions.parsedTags.join(', ') || '无'}

📚 下一步:
  ${chalk.cyan('1.')} 配置环境变量:
     ${chalk.gray('$')} cd ${normalizedOptions.projectRoot}
     ${chalk.gray('$')} cp .env.example .env
     ${chalk.gray('$')} vim .env

  ${chalk.cyan('2.')} 启动开发服务器:
     ${chalk.gray('$')} nx dev ${normalizedOptions.projectName}

  ${chalk.cyan('3.')} 访问服务:
     ${chalk.blue('http://localhost:' + options.port)}
     ${chalk.blue('http://localhost:' + options.port + '/openapi')}

  ${chalk.cyan('4.')} 构建生产版本:
     ${chalk.gray('$')} nx build ${normalizedOptions.projectName}

💡 提示:
  - 查看生成的 README.md 了解更多
  - 运行 'nx graph' 查看项目依赖关系
  - 运行 'nx affected:test' 执行受影响的测试
  `);
};
```

---

## 常见问题排查

### 问题 1: 模板文件未生成

**症状**:

```bash
nx g @repair/service test-service
# 没有错误，但文件未生成
```

**原因**: 模板文件路径错误或命名不符合规范。

**解决方案**:

```typescript
// ❌ 错误：相对路径
generateFiles(tree, './files', options.projectRoot, templateOptions);

// ✅ 正确：使用 __dirname
generateFiles(
  tree,
  joinPathFragments(__dirname, 'files'),
  options.projectRoot,
  templateOptions
);

// 确保文件命名正确
// ✅ index.ts__tmpl__
// ❌ index.ts.tmpl
// ❌ index.ts.ejs
```

### 问题 2: 变量未替换

**症状**:

```typescript
// 生成的文件中包含原始模板语法
console.log('Port: <%= port %>');
```

**原因**: 模板选项未正确传递。

**解决方案**:

```typescript
const templateOptions = {
  ...options,
  ...names(options.name), // 添加 names 工具函数
  tmpl: '', // 重要：移除 __tmpl__ 后缀
  dot: '.', // 重要：生成 .env 等点文件
};

generateFiles(tree, templatePath, targetPath, templateOptions);
```

### 问题 3: workspace.json 更新失败

**症状**:

```bash
Error: Cannot find project 'test-service'
```

**原因**: 项目未正确注册到 workspace。

**解决方案**:

```typescript
// 方式 1: 使用 addProjectConfiguration
import { addProjectConfiguration } from '@nx/devkit';

addProjectConfiguration(tree, options.projectName, {
  root: options.projectRoot,
  projectType: 'application',
  sourceRoot: `${options.projectRoot}/src`,
  targets: { /* ... */ },
  tags: options.parsedTags,
});

// 方式 2: 生成 project.json 文件
tree.write(
  `${options.projectRoot}/project.json`,
  JSON.stringify({
    name: options.projectName,
    $schema: '../../node_modules/nx/schemas/project-schema.json',
    sourceRoot: `${options.projectRoot}/src`,
    projectType: 'application',
    targets: { /* ... */ },
  }, null, 2)
);
```

### 问题 4: 生成器无法找到

**症状**:

```bash
nx g @repair/service test
# Cannot find generator '@repair/service'
```

**原因**: 生成器未注册或路径配置错误。

**解决方案**:

**`workspace.json` 或 `nx.json`**:

```json
{
  "generators": {
    "@repair/service": {
      "executor": "./tools/generators/service"
    },
    "@repair/lib": {
      "executor": "./tools/generators/lib"
    }
  }
}
```

**或在根 `package.json` 中**:

```json
{
  "nx": {
    "generators": {
      "@repair/service": "./tools/generators/service",
      "@repair/lib": "./tools/generators/lib"
    }
  }
}
```

---

## 总结

### 关键要点

1. **自动化优先**: 使用生成器减少重复劳动，确保一致性
2. **Schema 驱动**: 通过 JSON Schema 定义参数和验证规则
3. **模板系统**: EJS 模板支持条件渲染和循环
4. **工具函数**: 使用 `@nx/devkit` 提供的工具函数操作文件树
5. **测试覆盖**: 单元测试 + E2E 测试确保生成器可靠性

### 使用示例

**创建新的微服务**:

```bash
# 基础服务
nx g @repair/service notification-service --port=3004

# 包含认证的服务
nx g @repair/service payment-service --port=3005 --auth=true

# 无数据库的服务（纯 API 网关）
nx g @repair/service gateway --port=3000 --database=false
```

**创建共享库**:

```bash
# 类型库
nx g @repair/lib shared-types --directory=libs/shared/types

# 工具库
nx g @repair/lib shared-utils --directory=libs/shared/utils
```

---

**下一篇**: [NX 工作流与依赖管理](./17-nx-workflow.md) →