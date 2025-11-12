# 📚 Repair API - 文档中心

完整的项目文档索引 - 包含单体应用文档和微服务架构文档。

**项目架构**: NX Monorepo + 5 个微服务 (Auth/User/Order/Payment/Message)

## 📊 文档统计

- **微服务架构文档**: 17 篇 (~15,000 行)
- **配置文件**: 67+ 个
- **代码示例**: 200+ 个
- **架构图**: 多个 ASCII 图表

## 📖 文档导航

### 🚀 快速开始
- **[返回主页](../README.md)** - 项目概览
- **[SETUP.md](./SETUP.md)** - NX Monorepo 微服务设置指南 ⭐
  - NX workspace 初始化
  - 5 个微服务启动
  - 基础设施配置 (PostgreSQL/Redis/MinIO)

### 🏗️ 微服务架构 ⭐ NEW
- **[docs/micro/](./micro/)** - 完整微服务架构文档 (17 篇)
  - [README.md](./micro/README.md) - 架构总览
  - [INDEX.md](./micro/INDEX.md) - 完整文档索引
  - [01-architecture.md](./micro/01-architecture.md) - 架构设计详解
  - [10-microservices.md](./micro/10-microservices.md) - 微服务开发指南
  - [15-nx-monorepo.md](./micro/15-nx-monorepo.md) - NX Monorepo 使用指南
  - [16-nx-generators.md](./micro/16-nx-generators.md) - NX 自定义生成器
  - [11-deployment.md](./micro/11-deployment.md) - 部署指南
  - ... 更多文档请查看 [INDEX.md](./micro/INDEX.md)

### 🛠️ 开发工具
- **[MAKEFILE.md](./MAKEFILE.md)** - Makefile 使用指南 (可选)
- **[NX Commands](./micro/15-nx-monorepo.md#nx-命令)** - NX 常用命令

### 🐳 容器化
- **[PODMAN.md](./PODMAN.md)** - Podman 完整指南
  - Mac M1/M2 安装
  - 多容器管理 (PostgreSQL + Redis + MinIO)

### 🔧 开发规范
- **[CLAUDE.md](../CLAUDE.md)** - NX Monorepo 开发规范 ⭐ 更新
  - 微服务架构模式
  - 共享库使用
  - 服务间通信

---

## 🎯 推荐阅读顺序

### 首次使用
1. [主页 README.md](../README.md) - 了解项目概况
2. [PODMAN.md](./PODMAN.md) - 安装 Podman (Mac M1/M2)
3. [SETUP.md](./SETUP.md) - NX 微服务环境搭建
4. [docs/micro/README.md](./micro/README.md) - 微服务架构总览

### 微服务开发者
1. [主页 README.md](../README.md) - 了解项目
2. [docs/micro/README.md](./micro/README.md) - 微服务架构总览
3. [docs/micro/15-nx-monorepo.md](./micro/15-nx-monorepo.md) - NX Monorepo 指南
4. [SETUP.md](./SETUP.md) - NX 微服务环境搭建
5. [docs/micro/10-microservices.md](./micro/10-microservices.md) - 微服务开发
6. [CLAUDE.md](../CLAUDE.md) - 开发规范

### 日常开发
1. [docs/micro/15-nx-monorepo.md](./micro/15-nx-monorepo.md) - NX 常用命令
2. [CLAUDE.md](../CLAUDE.md) - 遵循开发规范
3. [docs/micro/10-microservices.md](./micro/10-microservices.md) - 微服务开发参考

---

## 📝 文档更新日志

### 2025-11-12
- ✅ 重组文档结构，将详细文档移至 `docs/` 目录
- ✅ 合并 PODMAN_INSTALL.md 和 PODMAN.md
- ✅ 更新所有文档间的引用链接
- ✅ 添加文档中心索引

---

**[⬅️ 返回主页](../README.md)**
