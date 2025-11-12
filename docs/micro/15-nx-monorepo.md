# 15 - NX Monorepo 完整指南

> **主题**: NX 工作区架构、工具链与最佳实践
> **难度**: ⭐⭐⭐⭐⭐
> **预计阅读**: 45 分钟

---

## 📋 目录

1. [NX 简介](#nx-简介)
2. [NX Workspace 核心概念](#nx-workspace-核心概念)
3. [Repair 项目目录结构](#repair-项目目录结构)
4. [核心配置文件详解](#核心配置文件详解)
5. [开发工作流](#开发工作流)
6. [依赖管理](#依赖管理)
7. [缓存与性能优化](#缓存与性能优化)
8. [Affected 命令详解](#affected-命令详解)
9. [最佳实践](#最佳实践)
10. [故障排查](#故障排查)

---

## 🎯 NX 简介

### 什么是 NX？

**NX** 是一个智能、快速、可扩展的构建系统，专为 Monorepo 架构设计。它提供了先进的工具链来管理多个项目和库，并通过智能缓存和任务编排实现极致的性能。

### 为什么在微服务架构中使用 NX？

#### 传统方式 vs NX Monorepo

| 特性 | 传统多仓库 | NX Monorepo |
|------|-----------|-------------|
| **代码共享** | 需要发布 npm 包 | 直接引用共享库 |
| **依赖管理** | 各自管理，版本冲突 | 统一管理，单一版本 |
| **代码重构** | 跨仓库困难 | 跨项目轻松重构 |
| **原子提交** | 需要多个 PR | 单个 PR 完成 |
| **构建速度** | 每次全量构建 | 智能增量构建 |
| **CI/CD** | 配置重复 | 统一配置 |
| **类型安全** | 跨包类型不同步 | 完全类型安全 |
| **工具统一** | 各自配置 | 全局共享配置 |

#### 核心优势

✅ **极致性能**
- 计算缓存：构建、测试结果可复用
- 增量构建：只构建受影响的项目
- 并行执行：充分利用 CPU 多核
- 远程缓存：团队共享构建结果

✅ **开发体验**
- 代码生成器：快速创建标准化项目
- 依赖图可视化：清晰了解项目关系
- 智能重构：自动更新导入路径
- 统一工具链：一致的开发体验

✅ **架构约束**
- 模块边界强制：防止循环依赖
- 标签系统：控制项目可见性
- 架构图：实时监控代码健康度

---

## 🏗️ NX Workspace 核心概念

### 1. Projects vs Libraries

#### Projects (应用程序)

位于 `apps/` 目录，可独立部署的应用：

```typescript
// apps/auth-service/src/index.ts
import { Elysia } from 'elysia';
import { authModule } from './modules/auth';

const app = new Elysia()
  .use(authModule)
  .listen(3000);

console.log('🔐 Auth Service running on port 3000');
```

**特点**:
- 独立运行
- 有自己的入口文件
- 可独立部署
- 依赖其他 libraries

#### Libraries (共享库)

位于 `packages/` 或 `libs/` 目录，被 projects 使用：

```typescript
// packages/shared-types/src/user.ts
import { Static, Type } from '@sinclair/typebox';

export const UserSchema = Type.Object({
  id: Type.String({ format: 'uuid' }),
  email: Type.String({ format: 'email' }),
  name: Type.String(),
  createdAt: Type.String({ format: 'date-time' })
});

export type User = Static<typeof UserSchema>;
```

**特点**:
- 不能独立运行
- 提供可复用功能
- 多个 projects 共享
- 类型定义、工具函数、组件等

### 2. Task Dependencies (任务依赖)

NX 自动管理任务执行顺序：

```json
{
  "targets": {
    "build": {
      "dependsOn": ["^build"]  // 先构建所有依赖
    },
    "test": {
      "dependsOn": ["build"]   // 先构建再测试
    }
  }
}
```

### 3. Computation Caching (计算缓存)

NX 会缓存任务结果，相同输入直接复用：

```bash
# 第一次运行
$ nx build auth-service
✔ Building auth-service (10s)

# 代码未改变，直接从缓存读取
$ nx build auth-service
✔ Building auth-service (0.1s) [from cache]
```

### 4. Affected Command Analysis (影响分析)

只测试/构建受影响的项目：

```bash
# 修改了 shared-types/user.ts
$ nx affected:graph
# 显示：shared-types → auth-service → user-service
# 只需重新构建受影响的项目，其他项目跳过
```

---

## 📁 Repair 项目目录结构

### 完整目录树

```
repair/
├── apps/                           # 微服务应用 (5 个可部署服务)
│   ├── auth-service/               # 认证服务
│   │   ├── src/
│   │   │   ├── index.ts            # Elysia 应用
│   │   │   ├── modules/
│   │   │   │   └── auth/
│   │   │   │       ├── index.ts    # 路由注册
│   │   │   │       ├── model.ts    # TypeBox schemas
│   │   │   │       └── service.ts  # Better Auth 配置
│   │   │   └── database/
│   │   │       ├── index.ts        # Drizzle 连接池
│   │   │       └── schema.ts       # Better Auth 生成的表
│   │   ├── project.json
│   │   └── package.json
│   │
│   ├── user-service/               # 用户管理服务
│   │   ├── src/
│   │   │   ├── index.ts
│   │   │   ├── modules/
│   │   │   │   └── user/
│   │   │   │       ├── index.ts    # CRUD 路由
│   │   │   │       ├── model.ts    # User schemas
│   │   │   │       └── service.ts  # 业务逻辑
│   │   │   └── database/
│   │   ├── project.json
│   │   └── package.json
│   │
│   ├── repair-service/             # 维修工单服务
│   │   ├── src/
│   │   │   ├── index.ts
│   │   │   ├── modules/
│   │   │   │   ├── repair/         # 工单管理
│   │   │   │   ├── appointment/    # 预约管理
│   │   │   │   └── workflow/       # 工作流引擎
│   │   │   └── database/
│   │   ├── project.json
│   │   └── package.json
│   │
│   ├── payment-service/            # 支付服务
│   │   ├── src/
│   │   │   ├── index.ts
│   │   │   ├── modules/
│   │   │   │   ├── payment/        # 支付处理
│   │   │   │   ├── invoice/        # 发票管理
│   │   │   │   └── webhook/        # 支付回调
│   │   │   └── database/
│   │   ├── project.json
│   │   └── package.json
│   │
│   ├── notification-service/       # 通知服务
│   │   ├── src/
│   │   │   ├── index.ts
│   │   │   ├── modules/
│   │   │   │   ├── email/          # 邮件通知
│   │   │   │   ├── sms/            # 短信通知
│   │   │   │   └── push/           # 推送通知
│   │   │   ├── queues/             # BullMQ 队列
│   │   │   │   ├── email.queue.ts
│   │   │   │   └── sms.queue.ts
│   │   │   └── database/
│   │   ├── project.json
│   │   └── package.json
│   │
│   └── file-service/               # 文件存储服务
│       ├── src/
│       │   ├── index.ts
│       │   ├── modules/
│       │   │   ├── upload/         # 文件上传
│       │   │   ├── storage/        # MinIO 集成
│       │   │   └── thumbnail/      # 缩略图生成
│       │   └── database/
│       ├── project.json
│       └── package.json
│
├── packages/                       # 共享库 (不可部署)
│   ├── shared-types/               # 通用类型定义
│   │   ├── src/
│   │   │   ├── index.ts            # 导出入口
│   │   │   ├── api/                # API 类型
│   │   │   │   ├── response.ts     # 统一响应格式
│   │   │   │   ├── pagination.ts   # 分页类型
│   │   │   │   └── error.ts        # 错误码定义
│   │   │   ├── entities/           # 实体类型
│   │   │   │   ├── user.ts         # 用户实体
│   │   │   │   ├── repair.ts       # 工单实体
│   │   │   │   └── payment.ts      # 支付实体
│   │   │   └── enums/              # 枚举类型
│   │   │       ├── status.ts       # 状态枚举
│   │   │       └── role.ts         # 角色枚举
│   │   ├── project.json
│   │   └── package.json
│   │
│   ├── shared-utils/               # 通用工具函数
│   │   ├── src/
│   │   │   ├── index.ts
│   │   │   ├── crypto/             # 加密工具
│   │   │   │   ├── hash.ts         # 哈希函数
│   │   │   │   └── jwt.ts          # JWT 工具
│   │   │   ├── validation/         # 验证器
│   │   │   │   ├── email.ts        # 邮箱验证
│   │   │   │   └── phone.ts        # 手机验证
│   │   │   ├── datetime/           # 日期时间
│   │   │   │   └── format.ts
│   │   │   └── logger/             # 日志工具
│   │   │       └── logger.ts
│   │   ├── project.json
│   │   └── package.json
│   │
│   ├── shared-database/            # 数据库配置
│   │   ├── src/
│   │   │   ├── index.ts
│   │   │   ├── pool.ts             # 连接池工厂
│   │   │   ├── migrations/         # 迁移工具
│   │   │   └── seeds/              # 种子数据
│   │   ├── project.json
│   │   └── package.json
│   │
│   ├── shared-config/              # 共享配置
│   │   ├── src/
│   │   │   ├── index.ts
│   │   │   ├── env.ts              # 环境变量验证
│   │   │   ├── cors.ts             # CORS 配置
│   │   │   └── openapi.ts          # OpenAPI 配置
│   │   ├── project.json
│   │   └── package.json
│   │
│   └── shared-auth/                # 认证共享逻辑
│       ├── src/
│       │   ├── index.ts
│       │   ├── middleware/         # 认证中间件
│       │   │   └── require-auth.ts
│       │   └── guards/             # 权限守卫
│       │       └── role-guard.ts
│       ├── project.json
│       └── package.json
│
├── tools/                          # 工具和脚本
│   ├── generators/                 # 代码生成器
│   │   ├── service/                # 服务生成器
│   │   │   ├── index.ts
│   │   │   └── schema.json
│   │   └── module/                 # 模块生成器
│   │       ├── index.ts
│   │       └── schema.json
│   └── scripts/                    # 自动化脚本
│       ├── seed-db.ts              # 数据库种子
│       └── check-health.ts         # 健康检查
│
├── nx.json                         # NX 工作区配置
├── tsconfig.base.json              # 全局 TypeScript 配置
├── package.json                    # 根 package.json
├── .eslintrc.json                  # 全局 ESLint 配置
└── .prettierrc                     # 代码格式化配置
```

### 目录职责划分

| 目录 | 用途 | 示例 |
|------|------|------|
| `apps/` | 可独立部署的微服务 | API 网关、认证服务 |
| `packages/` | 共享库和工具 | 类型定义、工具函数 |
| `tools/` | 开发工具和脚本 | 代码生成器、部署脚本 |

---

## ⚙️ 核心配置文件详解

### 1. nx.json - NX 工作区配置

```json
{
  "$schema": "./node_modules/nx/schemas/nx-schema.json",

  // 工作区布局
  "workspaceLayout": {
    "appsDir": "apps",      // 应用目录
    "libsDir": "packages"   // 库目录
  },

  // 默认项目配置
  "targetDefaults": {
    "build": {
      "dependsOn": ["^build"],  // 构建前先构建依赖
      "cache": true,             // 启用缓存
      "outputs": ["{projectRoot}/dist"]
    },
    "test": {
      "cache": true,
      "inputs": [
        "default",
        "^default",
        "{workspaceRoot}/jest.config.ts"
      ]
    },
    "serve": {
      "cache": false  // 开发服务器不缓存
    }
  },

  // 任务运行器配置
  "tasksRunnerOptions": {
    "default": {
      "runner": "nx/tasks-runners/default",
      "options": {
        "cacheableOperations": ["build", "test", "lint"],
        "parallel": 3,  // 并行任务数
        "cacheDirectory": "tmp/nx-cache"
      }
    }
  },

  // 受影响项目分析
  "affected": {
    "defaultBase": "main"  // 对比的基准分支
  },

  // 命名约定
  "cli": {
    "packageManager": "bun",
    "defaultCollection": "@nx/node"
  },

  // 插件配置
  "plugins": [
    {
      "plugin": "@nx/eslint/plugin",
      "options": {
        "targetName": "lint"
      }
    }
  ],

  // 生成器默认值
  "generators": {
    "@nx/node:application": {
      "framework": "none",
      "bundler": "esbuild",
      "linter": "eslint",
      "unitTestRunner": "jest"
    },
    "@nx/node:library": {
      "buildable": true,
      "linter": "eslint",
      "unitTestRunner": "jest"
    }
  },

  // 项目标签 (用于模块边界)
  "namedInputs": {
    "default": ["{projectRoot}/**/*"],
    "production": [
      "!{projectRoot}/**/*.spec.ts",
      "!{projectRoot}/test/**/*"
    ]
  }
}
```

#### 关键配置说明

**1. targetDefaults - 任务默认配置**

```json
{
  "build": {
    "dependsOn": ["^build"],  // ^ 表示先构建依赖项
    "cache": true,             // 启用结果缓存
    "outputs": ["{projectRoot}/dist"]  // 缓存输出目录
  }
}
```

**2. cacheableOperations - 可缓存操作**

```json
{
  "cacheableOperations": [
    "build",   // 构建结果可缓存
    "test",    // 测试结果可缓存
    "lint"     // Lint 结果可缓存
  ]
}
```

**3. parallel - 并行执行**

```json
{
  "parallel": 3  // 同时运行 3 个任务
}
```

### 2. tsconfig.base.json - TypeScript 路径映射

```json
{
  "compileOnSave": false,
  "compilerOptions": {
    "rootDir": ".",
    "sourceMap": true,
    "declaration": false,
    "moduleResolution": "node",
    "emitDecoratorMetadata": true,
    "experimentalDecorators": true,
    "importHelpers": true,
    "target": "es2022",
    "module": "esnext",
    "lib": ["es2022"],
    "skipLibCheck": true,
    "skipDefaultLibCheck": true,
    "strict": true,

    // 路径映射 - 实现跨项目导入
    "paths": {
      // 共享类型
      "@repair/shared-types": [
        "packages/shared-types/src/index.ts"
      ],
      "@repair/shared-types/*": [
        "packages/shared-types/src/*"
      ],

      // 共享工具
      "@repair/shared-utils": [
        "packages/shared-utils/src/index.ts"
      ],
      "@repair/shared-utils/*": [
        "packages/shared-utils/src/*"
      ],

      // 共享数据库
      "@repair/shared-database": [
        "packages/shared-database/src/index.ts"
      ],

      // 共享配置
      "@repair/shared-config": [
        "packages/shared-config/src/index.ts"
      ],

      // 共享认证
      "@repair/shared-auth": [
        "packages/shared-auth/src/index.ts"
      ]
    }
  },
  "exclude": ["node_modules", "tmp"]
}
```

#### 路径映射使用示例

```typescript
// apps/user-service/src/modules/user/service.ts
import { User, UserStatus } from '@repair/shared-types';
import { hashPassword, validateEmail } from '@repair/shared-utils';
import { createPool } from '@repair/shared-database';

export class UserService {
  async createUser(email: string, password: string): Promise<User> {
    // 验证邮箱
    if (!validateEmail(email)) {
      throw new Error('Invalid email');
    }

    // 哈希密码
    const hashedPassword = await hashPassword(password);

    // 创建用户
    return {
      id: crypto.randomUUID(),
      email,
      status: UserStatus.ACTIVE,
      createdAt: new Date().toISOString()
    };
  }
}
```

### 3. package.json - Workspace 配置

```json
{
  "name": "repair",
  "version": "2.0.0",
  "private": true,

  // Workspace 声明
  "workspaces": [
    "apps/*",
    "packages/*"
  ],

  "scripts": {
    // NX 命令
    "start": "nx serve",
    "build": "nx build",
    "test": "nx test",
    "lint": "nx lint",

    // 批量操作
    "build:all": "nx run-many --target=build --all",
    "test:all": "nx run-many --target=test --all",
    "serve:all": "nx run-many --target=serve --all --parallel=6",

    // Affected 命令
    "affected:build": "nx affected --target=build",
    "affected:test": "nx affected --target=test",
    "affected:graph": "nx affected:graph",

    // 依赖图
    "graph": "nx graph",

    // 代码生成
    "generate:service": "nx g @nx/node:application",
    "generate:lib": "nx g @nx/js:library",

    // 缓存管理
    "cache:clear": "nx reset"
  },

  "devDependencies": {
    "@nx/devkit": "^18.0.0",
    "@nx/esbuild": "^18.0.0",
    "@nx/eslint": "^18.0.0",
    "@nx/jest": "^18.0.0",
    "@nx/js": "^18.0.0",
    "@nx/node": "^18.0.0",
    "@nx/workspace": "^18.0.0",
    "nx": "^18.0.0"
  }
}
```

### 4. .eslintrc.json - 模块边界强制

```json
{
  "root": true,
  "ignorePatterns": ["**/*"],
  "plugins": ["@nx"],
  "overrides": [
    {
      "files": ["*.ts", "*.tsx"],
      "extends": ["plugin:@nx/typescript"],
      "rules": {
        // 强制模块边界
        "@nx/enforce-module-boundaries": [
          "error",
          {
            "enforceBuildableLibDependency": true,
            "allow": [],

            // 依赖约束规则
            "depConstraints": [
              {
                "sourceTag": "scope:apps",
                "onlyDependOnLibsWithTags": [
                  "scope:shared",
                  "scope:libs"
                ]
              },
              {
                "sourceTag": "scope:shared",
                "onlyDependOnLibsWithTags": ["scope:shared"]
              },
              {
                "sourceTag": "type:app",
                "onlyDependOnLibsWithTags": [
                  "type:feature",
                  "type:data-access",
                  "type:ui",
                  "type:util"
                ]
              },
              {
                "sourceTag": "type:feature",
                "onlyDependOnLibsWithTags": [
                  "type:data-access",
                  "type:ui",
                  "type:util"
                ]
              },
              {
                "sourceTag": "type:data-access",
                "onlyDependOnLibsWithTags": [
                  "type:data-access",
                  "type:util"
                ]
              },
              {
                "sourceTag": "type:util",
                "onlyDependOnLibsWithTags": ["type:util"]
              }
            ]
          }
        ]
      }
    }
  ]
}
```

### 5. project.json - 项目级配置

每个项目都有自己的 `project.json`：

```json
// apps/auth-service/project.json
{
  "$schema": "../../node_modules/nx/schemas/project-schema.json",

  "name": "auth-service",
  "sourceRoot": "apps/auth-service/src",

  // 项目标签
  "tags": [
    "scope:apps",
    "type:app",
    "platform:server",
    "service:auth"
  ],

  // 任务配置
  "targets": {
    "build": {
      "executor": "@nx/esbuild:esbuild",
      "outputs": ["{options.outputPath}"],
      "options": {
        "outputPath": "dist/apps/auth-service",
        "main": "apps/auth-service/src/index.ts",
        "tsConfig": "apps/auth-service/tsconfig.json",
        "assets": ["apps/auth-service/src/assets"],
        "format": ["esm"],
        "bundle": true,
        "platform": "node",
        "target": "node20"
      }
    },

    "serve": {
      "executor": "@nx/js:node",
      "options": {
        "buildTarget": "auth-service:build",
        "watch": true,
        "port": 3001
      }
    },

    "test": {
      "executor": "@nx/jest:jest",
      "outputs": ["{workspaceRoot}/coverage/apps/auth-service"],
      "options": {
        "jestConfig": "apps/auth-service/jest.config.ts",
        "passWithNoTests": true
      }
    },

    "lint": {
      "executor": "@nx/eslint:lint",
      "outputs": ["{options.outputFile}"],
      "options": {
        "lintFilePatterns": ["apps/auth-service/**/*.ts"]
      }
    }
  }
}
```

---

## 🚀 开发工作流

### 1. 创建新的微服务

```bash
# 使用 NX 生成器创建新服务
nx g @nx/node:application payment-service \
  --directory=apps/payment-service \
  --framework=none \
  --bundler=esbuild \
  --tags=scope:apps,type:app,service:payment

# 目录结构会自动创建
apps/payment-service/
├── src/
│   ├── index.ts
│   └── main.ts
├── project.json
├── tsconfig.json
└── jest.config.ts
```

#### 手动调整为 Elysia 应用

```typescript
// apps/payment-service/src/index.ts
import { Elysia } from 'elysia';
import { openapi } from '@elysiajs/openapi';

const app = new Elysia()
  .use(openapi({
    documentation: {
      info: {
        title: 'Payment Service API',
        version: '1.0.0'
      }
    }
  }))
  .get('/health', () => ({ status: 'ok' }))
  .listen(3004);

console.log('💳 Payment Service running on port 3004');
```

### 2. 创建共享库

```bash
# 创建类型库
nx g @nx/js:library shared-types \
  --directory=packages/shared-types \
  --buildable \
  --publishable=false \
  --tags=scope:shared,type:util

# 创建工具库
nx g @nx/js:library shared-utils \
  --directory=packages/shared-utils \
  --buildable \
  --tags=scope:shared,type:util
```

#### 定义共享类型

```typescript
// packages/shared-types/src/lib/payment.ts
import { Static, Type } from '@sinclair/typebox';

export enum PaymentStatus {
  PENDING = 'pending',
  PROCESSING = 'processing',
  COMPLETED = 'completed',
  FAILED = 'failed',
  REFUNDED = 'refunded'
}

export const PaymentSchema = Type.Object({
  id: Type.String({ format: 'uuid' }),
  userId: Type.String({ format: 'uuid' }),
  amount: Type.Number({ minimum: 0 }),
  currency: Type.String({ default: 'CNY' }),
  status: Type.Enum(PaymentStatus),
  createdAt: Type.String({ format: 'date-time' }),
  completedAt: Type.Optional(Type.String({ format: 'date-time' }))
});

export type Payment = Static<typeof PaymentSchema>;
```

```typescript
// packages/shared-types/src/index.ts
export * from './lib/user';
export * from './lib/payment';
export * from './lib/repair';
export * from './lib/api';
```

### 3. 运行服务

```bash
# 运行单个服务
nx serve auth-service

# 运行多个服务
nx run-many --target=serve --projects=auth-service,user-service,order-service --parallel=3

# 运行所有服务
bun run serve:all  # 并行运行所有 5 个服务
```

### 4. 构建项目

```bash
# 构建单个项目
nx build auth-service

# 构建多个项目
nx run-many --target=build --projects=auth-service,user-service

# 构建所有项目
nx build:all

# 只构建受影响的项目
nx affected --target=build
```

### 5. 测试

```bash
# 测试单个项目
nx test auth-service

# 测试所有项目
nx test:all

# 只测试受影响的项目
nx affected --target=test

# 查看测试覆盖率
nx test auth-service --coverage
```

### 6. Lint 代码

```bash
# Lint 单个项目
nx lint auth-service

# Lint 所有项目
nx run-many --target=lint --all

# 自动修复
nx lint auth-service --fix
```

---

## 📦 依赖管理

### TypeScript 路径映射

在任何服务中使用共享库：

```typescript
// apps/repair-service/src/modules/repair/service.ts
import { User, Repair, RepairStatus } from '@repair/shared-types';
import { hashPassword, validateUUID } from '@repair/shared-utils';
import { createPool } from '@repair/shared-database';
import { requireAuth } from '@repair/shared-auth';

export class RepairService {
  async createRepair(userId: string, description: string): Promise<Repair> {
    // 验证 UUID
    if (!validateUUID(userId)) {
      throw new Error('Invalid user ID');
    }

    return {
      id: crypto.randomUUID(),
      userId,
      description,
      status: RepairStatus.PENDING,
      createdAt: new Date().toISOString()
    };
  }
}
```

### 依赖图可视化

```bash
# 查看整个工作区的依赖图
nx graph

# 查看特定项目的依赖
nx graph --focus=auth-service

# 查看受影响项目的依赖图
nx affected:graph
```

#### 依赖图示例

```
┌───────────────┐
│ auth-service  │
└───────┬───────┘
        │
    ┌───┴─────────────────┐
    │                     │
┌───▼──────────┐  ┌──────▼────────┐
│ user-service │  │ order-service │
└───┬──────────┘  └───────┬───────┘
    │                     │
    └──────────┬──────────┘
               │
    ┌──────────▼──────────┐
    │  @repair/shared-    │
    │       types         │
    └─────────────────────┘
```

### 循环依赖检测

NX 会自动检测并阻止循环依赖：

```bash
# 如果创建了循环依赖
$ nx build auth-service

Error: Circular dependency detected:
  auth-service → user-service → auth-service
```

### 模块边界验证

```typescript
// ❌ 错误：apps 不能依赖其他 apps
// apps/auth-service/src/index.ts
import { UserService } from '../../../user-service/src/modules/user/service';
// ESLint Error: @nx/enforce-module-boundaries

// ✅ 正确：通过共享库通信
// apps/auth-service/src/index.ts
import { User } from '@repair/shared-types';
// 通过 HTTP API 调用 user-service
```

---

## ⚡ 缓存与性能优化

### 本地计算缓存

NX 会缓存以下操作的结果：

```bash
# 第一次构建
$ nx build auth-service
> nx run auth-service:build
  Building auth-service...
  ✔ Build completed in 8.2s

# 代码未改变，直接从缓存读取
$ nx build auth-service
> nx run auth-service:build [from cache]
  ✔ Build completed in 0.1s (from cache)
```

### 缓存机制原理

NX 根据以下因素生成缓存键：

1. **输入文件内容** - 源代码文件哈希
2. **依赖库版本** - package.json 内容
3. **配置文件** - tsconfig.json, project.json
4. **环境变量** - 影响构建的环境变量

只要这些因素不变，结果就可以复用。

### 远程缓存 (NX Cloud)

启用 NX Cloud 后，团队成员可以共享缓存：

```bash
# 初始化 NX Cloud
nx connect-to-nx-cloud

# 团队成员 A 构建
$ nx build auth-service
✔ Build completed in 8.2s
📤 Uploading cache to NX Cloud...

# 团队成员 B 构建相同代码
$ nx build auth-service
✔ Build completed in 0.3s (from remote cache)
📥 Downloaded from NX Cloud
```

#### 性能提升对比

| 场景 | 无缓存 | 本地缓存 | 远程缓存 |
|------|--------|----------|----------|
| 首次构建 | 50s | 50s | 50s |
| 重复构建 | 50s | 0.5s | 0.5s |
| CI 构建 | 50s | 50s | 0.8s ⭐ |
| 切换分支 | 50s | 10s | 1s ⭐ |

### 清除缓存

```bash
# 清除所有缓存
nx reset

# 只清除特定项目缓存
rm -rf tmp/nx-cache/auth-service*
```

### 缓存目录结构

```
tmp/nx-cache/
├── 3a8f9c2d1e4b5a6c.tar.gz  # auth-service build 缓存
├── 7b2e8f1a3c9d4e5f.tar.gz  # user-service build 缓存
└── manifest.json              # 缓存索引
```

---

## 🎯 Affected 命令详解

### 什么是 Affected？

Affected 命令只对受影响的项目执行任务，大幅提升 CI/CD 速度。

### 基本用法

```bash
# 查看哪些项目受影响
nx affected:apps
nx affected:libs

# 可视化受影响的项目
nx affected:graph

# 构建受影响的项目
nx affected --target=build

# 测试受影响的项目
nx affected --target=test

# 对比特定分支
nx affected --target=build --base=main --head=feature/payment
```

### 影响分析示例

#### 场景 1: 修改共享类型

```bash
# 修改了 packages/shared-types/src/lib/user.ts
$ git diff main

diff --git a/packages/shared-types/src/lib/user.ts b/packages/shared-types/src/lib/user.ts
+++ b/packages/shared-types/src/lib/user.ts
@@ -5,6 +5,7 @@ export const UserSchema = Type.Object({
   email: Type.String({ format: 'email' }),
   name: Type.String(),
+  phone: Type.String({ format: 'phone' }),  // 新增字段
   createdAt: Type.String({ format: 'date-time' })
 });

# 查看受影响的项目
$ nx affected:apps
> Affected apps:
  - auth-service
  - user-service
  - order-service

# 只需重新构建这 3 个服务，其他 2 个服务跳过
$ nx affected --target=build
```

#### 场景 2: 修改单个服务

```bash
# 只修改了 apps/payment-service/src/index.ts
$ nx affected:apps
> Affected apps:
  - payment-service

# 只构建 1 个服务，其他 4 个跳过
$ nx affected --target=build
```

### CI/CD 集成

在 CI 中使用 Affected 命令可以大幅减少构建时间：

```yaml
# .github/workflows/ci.yml
name: CI

on:
  pull_request:
    branches: [main]

jobs:
  build:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v3
        with:
          fetch-depth: 0  # 重要：需要完整历史

      - name: Setup Bun
        uses: oven-sh/setup-bun@v1

      - name: Install dependencies
        run: bun install

      # 只构建受影响的项目
      - name: Build affected projects
        run: bun nx affected --target=build --base=origin/main

      # 只测试受影响的项目
      - name: Test affected projects
        run: bun nx affected --target=test --base=origin/main

      # 只 lint 受影响的项目
      - name: Lint affected projects
        run: bun nx affected --target=lint --base=origin/main
```

### 性能对比

| 场景 | 传统 CI | 使用 Affected | 提升 |
|------|---------|---------------|------|
| 修改单个服务 | 构建 6 个服务 (5min) | 构建 1 个服务 (50s) | **83%** ⬇️ |
| 修改共享类型 | 构建 6 个服务 (5min) | 构建 4 个服务 (3.5min) | **30%** ⬇️ |
| 修改文档 | 构建 6 个服务 (5min) | 跳过所有构建 (5s) | **98%** ⬇️ |

---

## 🏆 最佳实践

### 1. 标签策略

为每个项目定义清晰的标签：

```json
// apps/auth-service/project.json
{
  "tags": [
    "scope:apps",      // 作用域：应用
    "type:app",        // 类型：应用程序
    "platform:server", // 平台：服务器端
    "service:auth",    // 服务：认证
    "team:backend"     // 团队：后端团队
  ]
}
```

```json
// packages/shared-types/project.json
{
  "tags": [
    "scope:shared",    // 作用域：共享
    "type:util",       // 类型：工具库
    "platform:agnostic" // 平台：无关
  ]
}
```

### 2. 模块边界规则

```json
// .eslintrc.json
{
  "@nx/enforce-module-boundaries": [
    "error",
    {
      "depConstraints": [
        // 应用只能依赖共享库
        {
          "sourceTag": "scope:apps",
          "onlyDependOnLibsWithTags": ["scope:shared"]
        },

        // 共享库只能依赖其他共享库
        {
          "sourceTag": "scope:shared",
          "onlyDependOnLibsWithTags": ["scope:shared"]
        },

        // 服务端代码不能依赖客户端代码
        {
          "sourceTag": "platform:server",
          "bannedExternalImports": ["react", "vue"]
        },

        // 后端团队不能修改前端代码
        {
          "sourceTag": "team:backend",
          "onlyDependOnLibsWithTags": [
            "platform:server",
            "platform:agnostic"
          ]
        }
      ]
    }
  ]
}
```

### 3. 共享库设计模式

#### ✅ 好的设计

```typescript
// packages/shared-types/src/lib/api/response.ts
export interface ApiResponse<T = unknown> {
  success: boolean;
  data?: T;
  error?: ApiError;
  meta?: PaginationMeta;
}

export interface ApiError {
  code: string;
  message: string;
  details?: Record<string, unknown>;
}

// 所有服务使用统一的响应格式
```

#### ❌ 不好的设计

```typescript
// packages/shared-types/src/lib/user-api-response.ts
export interface UserApiResponse {
  // 特定于某个服务的类型，不应该在共享库中
  userId: string;
  userEmail: string;
  // ...
}

// 应该在 user-service 内部定义
```

### 4. 何时创建新库

| 场景 | 是否创建新库 | 原因 |
|------|-------------|------|
| 多个服务需要相同的类型定义 | ✅ 是 | 避免代码重复 |
| 通用的工具函数 (日期格式化等) | ✅ 是 | 代码复用 |
| 只在单个服务使用的类型 | ❌ 否 | 放在服务内部 |
| 业务逻辑 | ❌ 否 | 应该在服务中实现 |

### 5. 依赖版本管理

```json
// package.json (根目录)
{
  "dependencies": {
    // 所有服务共享相同版本
    "elysia": "1.0.0",
    "better-auth": "1.3.34",
    "drizzle-orm": "0.44.7"
  },

  // 不要在子项目 package.json 中重复声明
}
```

### 6. 构建优化

```json
// nx.json
{
  "targetDefaults": {
    "build": {
      "dependsOn": ["^build"],

      // 定义输出目录用于缓存
      "outputs": ["{projectRoot}/dist"],

      // 定义影响构建的输入
      "inputs": [
        "production",
        "^production"
      ]
    }
  },

  "namedInputs": {
    "production": [
      "default",
      "!{projectRoot}/**/*.spec.ts",
      "!{projectRoot}/test/**/*",
      "!{projectRoot}/.eslintrc.json"
    ]
  }
}
```

### 7. 测试策略

```bash
# 开发时：只测试修改的代码
nx affected --target=test

# CI 时：测试所有受影响的项目
nx affected --target=test --base=origin/main --head=HEAD

# 发布前：测试所有项目
nx run-many --target=test --all
```

### 8. Git 工作流

```bash
# 创建功能分支
git checkout -b feature/payment-integration

# 修改代码
# ...

# 提交前：检查受影响的项目
nx affected:graph

# 运行受影响项目的测试
nx affected --target=test

# 提交代码
git add .
git commit -m "feat(payment): add payment service"

# 推送并创建 PR
git push origin feature/payment-integration
```

---

## 🔧 故障排查

### 问题 1: 缓存导致构建失败

**症状**:
```bash
$ nx build auth-service
Error: Cannot find module '@repair/shared-types'
```

**原因**: 共享库已更新但缓存未清除

**解决方案**:
```bash
# 清除所有缓存
nx reset

# 重新构建
nx build auth-service
```

### 问题 2: 路径映射不工作

**症状**:
```typescript
import { User } from '@repair/shared-types';
// Error: Cannot find module '@repair/shared-types'
```

**检查清单**:
1. ✅ `tsconfig.base.json` 中是否定义了路径映射
2. ✅ 共享库的 `package.json` 中是否有 `name` 字段
3. ✅ IDE 是否重启 (VSCode 需要重启 TypeScript 服务器)

**解决方案**:
```bash
# VSCode: 重启 TypeScript 服务器
Cmd+Shift+P → "TypeScript: Restart TS Server"

# 确认路径映射配置
cat tsconfig.base.json | grep -A 10 "paths"
```

### 问题 3: 循环依赖

**症状**:
```bash
$ nx build auth-service
Error: Circular dependency detected:
  auth-service → shared-database → auth-service
```

**原因**: 共享库不应该依赖应用程序

**解决方案**:
```typescript
// ❌ 错误：shared-database 不应该导入 auth-service
// packages/shared-database/src/lib/pool.ts
import { AuthConfig } from '../../../apps/auth-service/src/config';

// ✅ 正确：将配置移到共享库
// packages/shared-config/src/lib/auth.ts
export interface AuthConfig {
  secret: string;
  tokenExpiry: number;
}
```

### 问题 4: 依赖图错误

**症状**:
```bash
$ nx graph
Error: Cannot read project graph
```

**解决方案**:
```bash
# 清除 NX 缓存
nx reset

# 重新安装依赖
rm -rf node_modules
bun install

# 验证所有 project.json 文件格式正确
find apps packages -name "project.json" -exec cat {} \;
```

### 问题 5: 构建速度慢

**检查清单**:
1. ✅ 是否启用了缓存？
2. ✅ 是否使用了 `nx affected`？
3. ✅ 并行度设置是否合理？

**优化方案**:
```json
// nx.json
{
  "tasksRunnerOptions": {
    "default": {
      "options": {
        // 增加并行度 (根据 CPU 核心数调整)
        "parallel": 6,

        // 确保启用缓存
        "cacheableOperations": ["build", "test", "lint"]
      }
    }
  }
}
```

### 问题 6: 模块边界违规

**症状**:
```bash
$ nx lint auth-service
Error: A project tagged with "scope:apps" can only depend on libs tagged with "scope:shared"
```

**解决方案**:
```typescript
// ❌ 错误：apps 之间不能直接依赖
// apps/auth-service/src/index.ts
import { UserService } from '../../../user-service/src/modules/user/service';

// ✅ 正确：通过 HTTP API 或消息队列通信
// apps/auth-service/src/modules/auth/service.ts
async function getUserInfo(userId: string) {
  const response = await fetch(`http://user-service:3002/users/${userId}`);
  return response.json();
}
```

### 问题 7: NX Cloud 连接失败

**症状**:
```bash
$ nx build auth-service
Warning: Unable to connect to NX Cloud
```

**解决方案**:
```bash
# 检查 nx.json 中的配置
cat nx.json | grep -A 5 "nxCloudAccessToken"

# 重新连接
nx connect-to-nx-cloud

# 或者禁用远程缓存 (仅本地开发)
export NX_CLOUD_NO_TIMEOUTS=true
```

---

## 📊 性能监控

### 构建性能分析

```bash
# 生成性能报告
nx build auth-service --verbose

# 输出示例
Task: auth-service:build
  Cache hit: false
  Execution time: 8.2s
  Dependencies built: 2
    - @repair/shared-types (0.5s, cached)
    - @repair/shared-utils (0.3s, cached)
```

### 缓存命中率

```bash
# 查看缓存统计
nx run-many --target=build --all --verbose

# 输出
Tasks completed: 6/6
Cache hits: 4/6 (66.7%)
Total time: 12.3s
Time saved by cache: 28.4s
```

### 依赖图复杂度

```bash
# 分析依赖深度
nx graph --file=graph.json

# 检查循环依赖
nx graph --file=graph.json --focus=circular
```

---

## 🎓 学习资源

### 官方文档
- [NX 官方文档](https://nx.dev)
- [NX Monorepo 指南](https://nx.dev/concepts/more-concepts/why-monorepos)

### 推荐阅读
- [Monorepo 最佳实践](https://nx.dev/concepts/decisions/monorepos)
- [Module Boundaries](https://nx.dev/concepts/decisions/module-boundaries)
- [Computation Caching](https://nx.dev/concepts/how-caching-works)

### 视频教程
- [NX Workspace 入门](https://www.youtube.com/watch?v=E188J7E_MDU)
- [NX Cloud 使用指南](https://www.youtube.com/watch?v=S3VLmMxBgek)

---

## 📝 总结

### NX Monorepo 的核心价值

1. **代码复用** - 通过共享库避免重复代码
2. **类型安全** - 跨项目的完整类型推导
3. **高效构建** - 智能缓存和增量构建
4. **架构约束** - 强制模块边界和依赖规则
5. **开发体验** - 统一的工具链和工作流

### 关键命令速查

```bash
# 创建
nx g @nx/node:application my-service      # 创建服务
nx g @nx/js:library my-lib               # 创建库

# 运行
nx serve my-service                      # 运行服务
nx run-many --target=serve --all        # 运行所有服务

# 构建
nx build my-service                      # 构建单个
nx affected --target=build               # 构建受影响的

# 测试
nx test my-service                       # 测试单个
nx affected --target=test                # 测试受影响的

# 可视化
nx graph                                 # 查看依赖图
nx affected:graph                        # 查看受影响的

# 维护
nx reset                                 # 清除缓存
```

### 下一步

- 阅读 [10 - 微服务开发指南](./10-microservices.md) 了解服务拆分策略
- 阅读 [01 - 架构设计](./01-architecture.md) 了解整体架构
- 实践创建一个新的微服务并集成到 Monorepo 中

---

> **版本**: 1.0.0
> **作者**: Repair Team
> **最后更新**: 2025-11-12
