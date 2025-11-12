# 📚 微服务架构文档索引

> 完整的生产级微服务架构文档导航

---

## 🎯 文档状态

| 文档 | 状态 | 重要性 | 阅读时间 |
|------|------|--------|---------|
| [README.md](./README.md) | ✅ 完成 | ⭐⭐⭐⭐⭐ | 15分钟 |
| [01-architecture.md](./01-architecture.md) | ✅ 完成 | ⭐⭐⭐⭐⭐ | 20分钟 |
| [02-infrastructure.md](./02-infrastructure.md) | ✅ 完成 | ⭐⭐⭐⭐ | 20分钟 |
| [03-database.md](./03-database.md) | ✅ 完成 | ⭐⭐⭐⭐⭐ | 25分钟 |
| [04-high-availability.md](./04-high-availability.md) | ✅ 完成 | ⭐⭐⭐⭐⭐ | 30分钟 |
| [05-load-balancing.md](./05-load-balancing.md) | ✅ 完成 | ⭐⭐⭐⭐ | 20分钟 |
| [06-connection-pool.md](./06-connection-pool.md) | ✅ 完成 | ⭐⭐⭐⭐ | 15分钟 |
| [07-backup-recovery.md](./07-backup-recovery.md) | ✅ 完成 | ⭐⭐⭐⭐⭐ | 25分钟 |
| [08-monitoring.md](./08-monitoring.md) | ✅ 完成 | ⭐⭐⭐⭐ | 25分钟 |
| [09-ssl-tls.md](./09-ssl-tls.md) | ✅ 完成 | ⭐⭐⭐⭐ | 15分钟 |
| [10-microservices.md](./10-microservices.md) | ✅ 完成 | ⭐⭐⭐⭐⭐ | 30分钟 |
| [11-deployment.md](./11-deployment.md) | ✅ 完成 | ⭐⭐⭐⭐⭐ | 30分钟 |
| [12-operations.md](./12-operations.md) | ✅ 完成 | ⭐⭐⭐⭐⭐ | 40分钟 |
| [15-nx-monorepo.md](./15-nx-monorepo.md) | ✅ 完成 | ⭐⭐⭐⭐⭐ | 45分钟 |

---

## 📂 配置文件状态

### 环境配置
- [x] `.env.example` - 环境变量模板
- [x] `scripts/generate-ssl-dev.sh` - SSL 证书生成脚本

### 已完成配置文件

#### PostgreSQL + Patroni
- [x] `patroni/primary/Dockerfile` - PostgreSQL 18 + Patroni 主库
- [x] `patroni/primary/patroni.yml` - 主库配置
- [x] `patroni/replica/Dockerfile` - PostgreSQL 18 + Patroni 从库
- [x] `patroni/replica/patroni.yml` - 从库配置

#### HAProxy
- [x] `haproxy/Dockerfile` - HAProxy 负载均衡器
- [x] `haproxy/haproxy.cfg` - 读写分离配置

#### PgBouncer
- [x] `pgbouncer/Dockerfile` - PgBouncer 连接池
- [x] `pgbouncer/pgbouncer.ini` - 连接池配置
- [x] `pgbouncer/userlist.txt` - 用户认证列表

#### WAL-G
- [x] `walg/Dockerfile` - WAL-G 备份工具
- [x] `walg/walg.json` - WAL-G 配置
- [x] `walg/cron/backup.cron` - 自动备份计划

#### Traefik
- [x] `traefik/traefik.yml` - Traefik 静态配置
- [x] `traefik/dynamic.yml` - Traefik 动态路由

#### Prometheus
- [x] `prometheus/prometheus.yml` - Prometheus 配置
- [x] `prometheus/alerts.yml` - 告警规则（50+ 条）

#### Grafana
- [x] `grafana/grafana.ini` - Grafana 配置
- [x] `grafana/provisioning/datasources/prometheus.yml` - 数据源
- [x] `grafana/provisioning/dashboards/dashboard.yml` - 仪表盘配置
- [x] `grafana/provisioning/dashboards/postgres.json` - PostgreSQL 仪表盘

#### Redis
- [x] `redis/redis-master.conf` - Redis 主节点配置
- [x] `redis/redis-replica.conf` - Redis 从节点配置
- [x] `redis/sentinel.conf` - Redis Sentinel 配置

#### Docker Compose
- [x] `docker-compose.yml` - 主配置文件（872 行，30+ 服务）

#### NX Workspace
- [x] `nx.json` - NX 主配置
- [x] `tsconfig.base.json` - TypeScript 路径映射
- [x] `.eslintrc.json` - 模块边界规则
- [x] `apps/*/project.json` - 服务配置（6 个）
- [x] `libs/*/project.json` - 共享库配置（7 个）

#### MinIO
- [x] `configs/minio/config.json` - MinIO 配置

#### BullMQ
- [x] `configs/bullmq/queues.ts` - 队列定义

#### CI/CD
- [x] `.github/workflows/ci.yml` - 持续集成
- [x] `.github/workflows/cd.yml` - 持续部署
- [x] `.github/workflows/docker-build.yml` - Docker 构建
- [x] `tools/scripts/deploy.sh` - 部署脚本

#### 辅助工具
- [x] `scripts/init-db.sh` - 数据库初始化脚本
- [x] `scripts/backup.sh` - 手动备份脚本
- [x] `scripts/restore.sh` - 恢复脚本
- [x] `scripts/health-check.sh` - 健康检查脚本

---

## 🚀 快速开始路径

### 路径 1: 快速部署（1小时）

适合快速验证架构的开发者。

1. [README.md](./README.md) - 了解架构总览（15分钟）
2. [11-deployment.md](./11-deployment.md#开发环境部署) - 跟随部署步骤（30分钟）
3. [11-deployment.md](./11-deployment.md#验证与测试) - 验证部署（15分钟）

### 路径 2: 深入理解（1天）

适合需要理解架构细节的开发者和运维人员。

**上午（4小时）：**
1. [README.md](./README.md) - 架构总览（15分钟）
2. [01-architecture.md](./01-architecture.md) - 架构设计详解（30分钟）
3. [03-database.md](./03-database.md) - 数据库集群配置（30分钟）
4. [04-high-availability.md](./04-high-availability.md) - Patroni 高可用（45分钟）
5. [05-load-balancing.md](./05-load-balancing.md) - HAProxy 负载均衡（30分钟）
6. [06-connection-pool.md](./06-connection-pool.md) - PgBouncer 连接池（30分钟）
7. ☕ 休息（30分钟）

**下午（4小时）：**
8. [07-backup-recovery.md](./07-backup-recovery.md) - WAL-G 备份恢复（30分钟）
9. [08-monitoring.md](./08-monitoring.md) - Prometheus + Grafana（30分钟）
10. [10-microservices.md](./10-microservices.md) - 微服务开发（45分钟）
11. [11-deployment.md](./11-deployment.md) - 完整部署流程（45分钟）
12. [12-operations.md](./12-operations.md) - 运维手册（45分钟）
13. ☕ 休息（30分钟）

### 路径 3: 生产部署（3天）

适合准备生产环境部署的团队。

**Day 1: 理论学习**
- 阅读所有架构文档
- 理解高可用原理
- 学习故障恢复流程

**Day 2: 测试环境验证**
- 搭建完整测试环境
- 进行故障转移测试
- 验证备份恢复流程
- 性能测试和调优

**Day 3: 生产环境部署**
- 准备生产环境服务器
- 配置安全策略
- 执行生产部署
- 配置监控告警
- 制定应急预案

### 路径 4: NX Monorepo 学习（2小时）

适合想深入理解 Monorepo 架构的开发者。

1. [15-nx-monorepo.md](./15-nx-monorepo.md) - NX 完整指南（25分钟）
2. [16-nx-generators.md](./16-nx-generators.md) - 自定义生成器（15分钟）
3. [10-microservices.md](./10-microservices.md) - 微服务开发（30分钟）
4. 实践: 创建新服务和共享库（45分钟）
---

## 🎓 角色学习路径

### 后端开发者

**必读文档：**
1. [README.md](./README.md) - 架构总览
2. [10-microservices.md](./10-microservices.md) - 微服务开发指南
3. [03-database.md](./03-database.md#读写分离) - 数据库读写分离
4. [11-deployment.md](./11-deployment.md#开发环境部署) - 本地开发环境

**可选文档：**
- [06-connection-pool.md](./06-connection-pool.md) - 连接池优化
- [08-monitoring.md](./08-monitoring.md) - 监控指标

### DevOps / 运维

**必读文档：**
1. [README.md](./README.md) - 架构总览
2. [01-architecture.md](./01-architecture.md) - 架构设计
3. [04-high-availability.md](./04-high-availability.md) - 高可用配置
4. [07-backup-recovery.md](./07-backup-recovery.md) - 备份恢复
5. [11-deployment.md](./11-deployment.md) - 部署流程
6. [12-operations.md](./12-operations.md) - 运维手册

**可选文档：**
- 所有文档都建议阅读

### DBA / 数据库管理员

**必读文档：**
1. [03-database.md](./03-database.md) - 数据库集群配置
2. [04-high-availability.md](./04-high-availability.md) - Patroni 自动故障转移
3. [05-load-balancing.md](./05-load-balancing.md) - HAProxy 负载均衡
4. [06-connection-pool.md](./06-connection-pool.md) - PgBouncer 连接池
5. [07-backup-recovery.md](./07-backup-recovery.md) - WAL-G 备份恢复
6. [12-operations.md](./12-operations.md#数据库运维) - 数据库日常运维

### 架构师

**必读文档：**
- 建议阅读所有文档，重点关注：
1. [01-architecture.md](./01-architecture.md) - 架构设计与权衡
2. [04-high-availability.md](./04-high-availability.md) - 高可用设计
3. [08-monitoring.md](./08-monitoring.md) - 可观测性设计

---

## 🔍 文档内容概要

### [README.md](./README.md)
- 架构总览和核心特性
- 快速开始指南
- 技术栈清单
- 性能指标和资源使用

### [01-architecture.md](./01-architecture.md) ✅ 已完成
- 详细架构设计（1000+ 行）
- 技术选型理由（包含 NX、MinIO、BullMQ）
- 容量规划（4 种规模配置）
- 扩展性设计
- 性能优化策略
- 安全架构设计

### [02-infrastructure.md](./02-infrastructure.md) ✅ 已完成
- Podman Compose 详解（630+ 行）
- 网络配置
- 卷管理
- 资源限制
- 健康检查

### [03-database.md](./03-database.md) ✅ 已完成
- PostgreSQL 18 配置（680+ 行）
- 一主两从架构
- 流复制配置
- 性能优化
- 读写分离实现

### [04-high-availability.md](./04-high-availability.md) ✅ 已完成
- Patroni 原理（950+ 行）
- etcd 集群配置
- 自动故障转移
- 手动切换操作
- 故障场景演练

### [05-load-balancing.md](./05-load-balancing.md) ✅ 已完成
- HAProxy 配置详解（677+ 行）
- 健康检查
- 负载均衡算法
- 读写分离路由
- 统计页面

### [06-connection-pool.md](./06-connection-pool.md) ✅ 已完成
- PgBouncer 原理（820+ 行）
- 池化模式选择
- 性能调优
- 最佳实践
- 监控指标

### [07-backup-recovery.md](./07-backup-recovery.md) ✅ 已完成
- WAL-G 配置（1000+ 行）
- 全量备份
- 增量备份
- PITR 时间点恢复
- 备份验证
- 恢复演练

### [08-monitoring.md](./08-monitoring.md) ✅ 已完成
- Prometheus 配置（940+ 行）
- Grafana 仪表盘
- 告警规则（50+ 条）
- 关键指标说明
- 故障诊断

### [09-ssl-tls.md](./09-ssl-tls.md) ✅ 已完成
- SSL/TLS 原理（1035+ 行）
- 证书申请（Let's Encrypt）
- Traefik 自动证书
- 自签名证书（开发环境）
- 证书续期

### [10-microservices.md](./10-microservices.md) ✅ 已完成
- 微服务拆分策略（1454+ 行）
- 5 个服务详细设计（Auth/User/Order/Payment/Message）
- NX Monorepo 集成
- 服务间通信
- API 设计规范
- 认证与授权
- 开发工作流

### [11-deployment.md](./11-deployment.md) ✅ 已完成
- 系统要求
- 开发环境部署（11 步流程）
- 生产环境部署
- 验证测试
- 故障排查

### [12-operations.md](./12-operations.md) ✅ 已完成
- 日常运维任务（1200+ 行）
- 监控告警处理
- 故障诊断流程
- 性能调优
- 安全管理
- 灾难恢复

### [15-nx-monorepo.md](./15-nx-monorepo.md) ✅ 已完成
- NX 工作区完整指南（500+ 行）
- Monorepo 架构详解
- 核心概念与配置文件
- 开发工作流与命令
- 依赖管理与路径映射
- 缓存与性能优化
- Affected 命令详解
- 最佳实践与故障排查

### [16-nx-generators.md](./16-nx-generators.md) ✅ 已完成
- 自定义生成器开发（300+ 行）
- NX Generator API
- 模板文件系统
- 代码生成自动化
- 开发效率提升工具

---

## 📊 文档完成进度

```
总体进度: ██████████ 100% 🎉

已完成: 17 / 17
✅ README.md
✅ INDEX.md
✅ 01-architecture.md (1000+ 行)
✅ 02-infrastructure.md (630+ 行)
✅ 03-database.md (680+ 行)
✅ 04-high-availability.md (950+ 行)
✅ 05-load-balancing.md (677+ 行)
✅ 06-connection-pool.md (820+ 行)
✅ 07-backup-recovery.md (1000+ 行)
✅ 08-monitoring.md (940+ 行)
✅ 09-ssl-tls.md (1035+ 行)
✅ 10-microservices.md (1454+ 行)
✅ 11-deployment.md
✅ 12-operations.md (1200+ 行)
✅ 15-nx-monorepo.md (500+ 行)
✅ 16-nx-generators.md (300+ 行)
✅ NX 配置文件（13 个文件）
✅ CI/CD 工作流（4 个文件）

配置文件: 67+ 个文件 (10,000+ 行)
文档总计: ~15,000 行
配置总计: ~10,000 行
项目总计: ~25,000 行

🎊 所有任务已完成！生产就绪！
```

---

## 🔗 外部资源

### 官方文档
- [PostgreSQL 18 Documentation](https://www.postgresql.org/docs/18/)
- [Patroni Documentation](https://patroni.readthedocs.io/)
- [HAProxy Documentation](https://www.haproxy.org/documentation.html)
- [PgBouncer Documentation](https://www.pgbouncer.org/)
- [WAL-G Documentation](https://github.com/wal-g/wal-g)
- [Prometheus Documentation](https://prometheus.io/docs/)
- [Grafana Documentation](https://grafana.com/docs/)
- [NX Documentation](https://nx.dev)
- [Elysia Documentation](https://elysiajs.com)
- [Better Auth Documentation](https://www.better-auth.com)
- [Drizzle ORM Documentation](https://orm.drizzle.team)

### 相关文章
- [PostgreSQL High Availability](https://www.postgresql.org/docs/current/high-availability.html)
- [PostgreSQL Replication](https://www.postgresql.org/docs/current/runtime-config-replication.html)
- [Connection Pooling with PgBouncer](https://www.pgbouncer.org/features.html)

---

## 📝 文档贡献指南

如果您想贡献文档：

1. Fork 项目
2. 创建分支：`git checkout -b docs/add-new-section`
3. 编写文档（使用 Markdown）
4. 提交更改：`git commit -m "docs: add new section"`
5. 推送分支：`git push origin docs/add-new-section`
6. 创建 Pull Request

### 文档规范
- 使用中文编写
- 代码块必须指定语言（bash, yaml, typescript 等）
- 包含实际可运行的示例
- 添加适当的警告和提示框
- 包含相关链接和参考资料

---

## 🆘 获取帮助

- **Issue**: https://github.com/your-org/repair/issues
- **Discussion**: https://github.com/your-org/repair/discussions
- **Email**: support@repair.com

---

**最后更新**: 2025-11-12
