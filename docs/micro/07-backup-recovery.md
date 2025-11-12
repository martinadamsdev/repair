# WAL-G 备份恢复指南

## 目录

1. [WAL-G 架构原理](#walg-架构原理)
2. [WAL 归档机制](#wal-归档机制)
3. [备份类型](#备份类型)
4. [存储配置](#存储配置)
5. [备份策略设计](#备份策略设计)
6. [自动备份配置](#自动备份配置)
7. [备份操作](#备份操作)
8. [恢复操作](#恢复操作)
9. [PITR 时间点恢复](#pitr-时间点恢复)
10. [备份验证](#备份验证)
11. [备份保留策略](#备份保留策略)
12. [性能优化](#性能优化)
13. [监控与告警](#监控与告警)
14. [灾难恢复演练](#灾难恢复演练)
15. [故障排查](#故障排查)

---

## WAL-G 架构原理

### 1.1 WAL-G 简介

WAL-G 是一个用于 PostgreSQL 的开源备份和恢复工具，支持增量备份、压缩和加密。

**核心特性**:
- 增量备份（基于 WAL）
- 压缩传输（LZ4、ZSTD、Brotli）
- 并行处理
- 支持多种存储后端（S3、MinIO、Azure、GCS）
- PITR 时间点恢复
- 备份验证

### 1.2 架构组件

```
┌─────────────────────────────────────────────────────────────┐
│                       PostgreSQL 实例                        │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐     │
│  │   数据文件    │  │   WAL 日志   │  │  archive_cmd │     │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘     │
└─────────┼──────────────────┼──────────────────┼─────────────┘
          │                  │                  │
          │ basebackup       │ WAL segments     │ archive
          │                  │                  │
          ▼                  ▼                  ▼
    ┌─────────────────────────────────────────────────┐
    │                   WAL-G Agent                    │
    │  ┌──────────┐  ┌──────────┐  ┌──────────┐     │
    │  │  压缩引擎 │  │  加密模块 │  │  上传管理 │     │
    │  └──────────┘  └──────────┘  └──────────┘     │
    └─────────────────────┬───────────────────────────┘
                          │
                          ▼
    ┌─────────────────────────────────────────────────┐
    │            对象存储 (MinIO/S3)                   │
    │  ┌──────────────┐  ┌──────────────┐            │
    │  │  全量备份    │  │  WAL 归档    │            │
    │  │  basebackup  │  │  wal_archive │            │
    │  └──────────────┘  └──────────────┘            │
    └─────────────────────────────────────────────────┘
```

### 1.3 工作流程

**备份流程**:
```
1. 触发备份 (手动/定时)
   ├─ WAL-G 启动 basebackup
   ├─ 连接 PostgreSQL (复制协议)
   ├─ 执行 pg_start_backup()
   ├─ 拷贝数据文件 (并行)
   ├─ 压缩数据流
   ├─ 上传到对象存储
   ├─ 执行 pg_stop_backup()
   └─ 记录备份元数据

2. WAL 归档 (持续进行)
   ├─ PostgreSQL 完成 WAL 段
   ├─ 调用 archive_command
   ├─ WAL-G 压缩 WAL 文件
   ├─ 上传到对象存储
   └─ 返回成功状态
```

**恢复流程**:
```
1. 停止 PostgreSQL 服务
2. 清空数据目录
3. WAL-G 下载基础备份
4. 解压到数据目录
5. 创建 recovery.signal
6. 配置恢复参数
7. 启动 PostgreSQL
8. 自动应用 WAL 日志
9. 恢复到目标时间点
10. 完成恢复并切换到正常模式
```

---

## WAL 归档机制

### 2.1 WAL 工作原理

**什么是 WAL (Write-Ahead Logging)**:
- PostgreSQL 所有数据更改先写入 WAL 日志
- WAL 日志是顺序写入，性能高
- 确保数据持久性和一致性
- 每个 WAL 段默认 16MB

**WAL 生命周期**:
```
1. 生成阶段
   ├─ 事务修改数据
   ├─ 写入 WAL buffer
   ├─ 提交时刷盘 (fsync)
   └─ 写入 pg_wal/000000010000000000000001

2. 归档阶段
   ├─ WAL 段写满或手动切换
   ├─ 调用 archive_command
   ├─ WAL-G 上传到对象存储
   └─ 标记为已归档

3. 回收阶段
   ├─ 检查点完成
   ├─ WAL 段不再需要
   └─ 删除或重用
```

### 2.2 归档配置

**postgresql.conf 配置**:
```ini
# WAL 归档基础配置
wal_level = replica                    # 必须是 replica 或 logical
archive_mode = on                      # 启用归档
archive_command = 'wal-g wal-push %p'  # 归档命令
archive_timeout = 300                  # 5分钟强制切换 WAL

# WAL 写入优化
wal_compression = on                   # WAL 压缩（PostgreSQL 9.5+）
wal_log_hints = on                     # 用于增量备份
max_wal_size = 4GB                     # WAL 最大大小
min_wal_size = 1GB                     # WAL 最小保留

# 检查点配置
checkpoint_timeout = 15min             # 检查点间隔
checkpoint_completion_target = 0.9     # 检查点分散写入

# 归档保留
wal_keep_size = 2GB                    # 保留 WAL 用于流复制
```

**环境变量配置**:
```bash
# WAL-G S3/MinIO 配置
export WALG_S3_PREFIX="s3://postgres-backups/wal-archive"
export AWS_ENDPOINT="http://minio:9000"
export AWS_ACCESS_KEY_ID="minioadmin"
export AWS_SECRET_ACCESS_KEY="minioadmin"
export AWS_REGION="us-east-1"
export AWS_S3_FORCE_PATH_STYLE="true"

# WAL-G 性能配置
export WALG_COMPRESSION_METHOD="zstd"  # 压缩算法
export WALG_UPLOAD_CONCURRENCY="4"     # 并发上传
export WALG_UPLOAD_DISK_CONCURRENCY="2"
export WALG_DOWNLOAD_CONCURRENCY="4"
```

### 2.3 归档验证

**检查归档状态**:
```bash
# 查看归档进程
ps aux | grep "wal-g wal-push"

# 查看归档统计
psql -c "SELECT * FROM pg_stat_archiver;"

# 输出示例:
 archived_count | last_archived_wal            | last_archived_time        | failed_count
----------------+------------------------------+---------------------------+--------------
           1234 | 000000010000000000000045     | 2025-01-15 10:30:45+00    |            0

# 强制 WAL 切换
psql -c "SELECT pg_switch_wal();"

# 检查未归档的 WAL
ls -lh /var/lib/postgresql/data/pg_wal/ | grep -v archive_status
```

**归档延迟监控**:
```sql
-- 查看归档延迟
SELECT
    now() - last_archived_time AS archive_lag,
    pg_wal_lsn_diff(pg_current_wal_lsn(),
                    CONCAT(last_archived_wal, '/00000000')::pg_lsn) / 1024 / 1024 AS mb_behind
FROM pg_stat_archiver;

-- 查看待归档的 WAL 文件数
SELECT COUNT(*) AS pending_wal_files
FROM pg_ls_waldir()
WHERE name > (SELECT last_archived_wal FROM pg_stat_archiver);
```

---

## 备份类型

### 3.1 全量备份 (Base Backup)

**特点**:
- 完整的数据库快照
- 包含所有数据文件、配置文件
- 不依赖其他备份
- 恢复速度快，但占用空间大

**使用场景**:
- 首次备份
- 定期完整备份（周/月）
- 作为增量备份的基础

**备份命令**:
```bash
# 基础全量备份
wal-g backup-push /var/lib/postgresql/data

# 带并行压缩
WALG_UPLOAD_CONCURRENCY=8 \
WALG_UPLOAD_DISK_CONCURRENCY=4 \
wal-g backup-push /var/lib/postgresql/data

# 验证备份
wal-g backup-list
```

### 3.2 增量备份 (Incremental via WAL)

**特点**:
- 基于 WAL 日志的连续备份
- 只存储变更数据
- 占用空间小，但恢复时间长
- 需要完整的 WAL 链

**工作原理**:
```
全量备份 (Day 0) ─┬─ WAL 001 (Day 1)
                  ├─ WAL 002 (Day 1)
                  ├─ WAL 003 (Day 2)
                  └─ WAL 004 (Day 2)

恢复时: Base Backup + WAL 001-004 = 完整数据
```

**自动增量备份**:
```bash
# archive_command 已配置，自动归档 WAL
# 每个 WAL 段完成时自动上传
archive_command = 'wal-g wal-push %p'
```

### 3.3 差异备份 (Delta Backup)

**特点**:
- WAL-G 企业版功能
- 只备份自上次全量备份后的更改页
- 比 WAL 归档更高效
- 需要 wal_log_hints = on

**配置示例**:
```bash
# 启用增量备份支持
psql -c "ALTER SYSTEM SET wal_log_hints = on;"
psql -c "SELECT pg_reload_conf();"

# 执行差异备份（需要企业版）
# wal-g backup-push --delta /var/lib/postgresql/data
```

### 3.4 备份对比

| 类型       | 大小    | 速度    | 恢复时间 | 适用场景              |
|------------|---------|---------|----------|----------------------|
| 全量备份   | 大      | 慢      | 快       | 定期完整备份         |
| WAL 增量   | 小      | 快      | 中等     | 持续保护、PITR       |
| 差异备份   | 中等    | 中等    | 快       | 频繁备份场景         |

---

## 存储配置

### 4.1 MinIO 存储后端

**MinIO 部署**:
```yaml
# docker-compose.yml
services:
  minio:
    image: minio/minio:latest
    container_name: minio
    ports:
      - "9000:9000"    # API
      - "9001:9001"    # Console
    environment:
      MINIO_ROOT_USER: minioadmin
      MINIO_ROOT_ACCESS_KEY: minioadmin
      MINIO_ROOT_SECRET_KEY: minioadmin123456
    volumes:
      - minio_data:/data
    command: server /data --console-address ":9001"
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:9000/minio/health/live"]
      interval: 30s
      timeout: 10s
      retries: 3

volumes:
  minio_data:
    driver: local
```

**创建备份桶**:
```bash
# 安装 MinIO 客户端
wget https://dl.min.io/client/mc/release/linux-amd64/mc
chmod +x mc
mv mc /usr/local/bin/

# 配置 MinIO 别名
mc alias set myminio http://localhost:9000 minioadmin minioadmin123456

# 创建备份桶
mc mb myminio/postgres-backups
mc mb myminio/postgres-wal-archive

# 设置生命周期策略（可选）
mc ilm add --expiry-days 90 myminio/postgres-backups
```

### 4.2 AWS S3 配置

**环境变量**:
```bash
# S3 标准配置
export WALG_S3_PREFIX="s3://my-postgres-backups"
export AWS_REGION="us-east-1"
export AWS_ACCESS_KEY_ID="AKIAIOSFODNN7EXAMPLE"
export AWS_SECRET_ACCESS_KEY="wJalrXUtnFEMI/K7MDENG/bPxRfiCYEXAMPLEKEY"

# 使用 IAM 角色（推荐）
export AWS_REGION="us-east-1"
# 不需要显式配置 KEY，使用 EC2 实例角色

# S3 兼容存储（如 MinIO）
export WALG_S3_PREFIX="s3://postgres-backups"
export AWS_ENDPOINT="https://minio.example.com"
export AWS_S3_FORCE_PATH_STYLE="true"
```

**IAM 权限策略**:
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "s3:PutObject",
        "s3:GetObject",
        "s3:DeleteObject",
        "s3:ListBucket"
      ],
      "Resource": [
        "arn:aws:s3:::my-postgres-backups/*",
        "arn:aws:s3:::my-postgres-backups"
      ]
    }
  ]
}
```

### 4.3 Azure Blob Storage

**配置示例**:
```bash
export AZURE_STORAGE_ACCOUNT="mybackupaccount"
export AZURE_STORAGE_ACCESS_KEY="your-access-key"
export WALG_AZ_PREFIX="azure://postgres-backups"
```

### 4.4 Google Cloud Storage

**配置示例**:
```bash
export GOOGLE_APPLICATION_CREDENTIALS="/path/to/service-account-key.json"
export WALG_GS_PREFIX="gs://my-postgres-backups"
```

### 4.5 存储加密

**客户端加密**:
```bash
# 生成加密密钥
openssl rand -base64 32 > /etc/wal-g/encryption.key
chmod 600 /etc/wal-g/encryption.key

# 配置加密
export WALG_LIBSODIUM_KEY=$(cat /etc/wal-g/encryption.key)
export WALG_LIBSODIUM_KEY_PATH="/etc/wal-g/encryption.key"

# 执行加密备份
wal-g backup-push /var/lib/postgresql/data
```

**服务端加密 (S3)**:
```bash
# 使用 S3 SSE-S3
export WALG_S3_SSE="AES256"

# 使用 S3 SSE-KMS
export WALG_S3_SSE="aws:kms"
export WALG_S3_SSE_KMS_ID="arn:aws:kms:us-east-1:123456789012:key/12345678-1234-1234-1234-123456789012"
```

---

## 备份策略设计

### 5.1 3-2-1 备份策略

**原则**:
- **3** 份数据副本（1 生产 + 2 备份）
- **2** 种不同存储介质
- **1** 份异地备份

**实施方案**:
```
1. 生产数据库 (PostgreSQL 主库)
   └─ 实时数据

2. 本地备份 (MinIO/NFS)
   ├─ 每日全量备份
   ├─ 持续 WAL 归档
   └─ 保留 30 天

3. 异地备份 (AWS S3)
   ├─ 每周全量同步
   ├─ WAL 归档实时同步
   └─ 保留 90 天
```

### 5.2 备份频率

**推荐策略**:
```
├─ 全量备份
│  ├─ 每日: 低峰期 (凌晨 2:00)
│  ├─ 每周: 周日完整备份
│  └─ 每月: 月底归档备份
│
├─ 增量备份 (WAL)
│  └─ 实时归档 (每 16MB 或 5 分钟)
│
└─ 备份验证
   └─ 每周一次恢复测试
```

### 5.3 保留策略

**时间窗口**:
```bash
# 保留最近 7 天所有备份
# 保留 4 周的周备份
# 保留 12 月的月备份
# 保留 1 年的年度备份

# WAL-G 保留策略
wal-g delete retain FULL 7                # 保留 7 个全量备份
wal-g delete retain 7                     # 保留 7 天内所有备份
wal-g delete before FIND_FULL base_000005 # 删除指定备份前的所有备份
wal-g delete before 2025-01-01T00:00:00Z  # 删除指定时间前的备份
```

### 5.4 存储空间规划

**估算公式**:
```
总备份空间 = (数据库大小 × 压缩率) × 备份份数 + WAL 归档大小

示例:
- 数据库大小: 100 GB
- 压缩率: 0.3 (ZSTD 压缩)
- 每日全量备份保留 7 天: 100 GB × 0.3 × 7 = 210 GB
- WAL 归档 (每天 10 GB): 10 GB × 30 天 = 300 GB
- 总空间需求: 210 + 300 = 510 GB
```

---

## 自动备份配置

### 6.1 Cron 定时任务

**备份脚本**:
```bash
#!/bin/bash
# /usr/local/bin/postgres-backup.sh

set -euo pipefail

# 日志配置
LOG_FILE="/var/log/postgresql/backup.log"
DATE=$(date +"%Y-%m-%d %H:%M:%S")

log() {
    echo "[$DATE] $1" | tee -a "$LOG_FILE"
}

# 加载环境变量
source /etc/wal-g/env.sh

# 执行备份
log "Starting full backup..."

if wal-g backup-push /var/lib/postgresql/data; then
    log "Backup completed successfully"

    # 列出备份
    wal-g backup-list

    # 清理旧备份
    log "Cleaning old backups..."
    wal-g delete retain 7

    log "Backup job finished"
    exit 0
else
    log "ERROR: Backup failed!"
    exit 1
fi
```

**环境变量文件**:
```bash
# /etc/wal-g/env.sh

export WALG_S3_PREFIX="s3://postgres-backups"
export AWS_ENDPOINT="http://minio:9000"
export AWS_ACCESS_KEY_ID="minioadmin"
export AWS_SECRET_ACCESS_KEY="minioadmin"
export AWS_REGION="us-east-1"
export AWS_S3_FORCE_PATH_STYLE="true"

export WALG_COMPRESSION_METHOD="zstd"
export WALG_UPLOAD_CONCURRENCY="8"
export WALG_UPLOAD_DISK_CONCURRENCY="4"
export PGHOST="/var/run/postgresql"
export PGPORT="5432"
export PGUSER="postgres"
```

**Cron 配置**:
```bash
# 编辑 crontab
sudo crontab -e

# 每日凌晨 2:00 全量备份
0 2 * * * /usr/local/bin/postgres-backup.sh

# 每小时强制 WAL 切换（确保及时归档）
0 * * * * psql -U postgres -c "SELECT pg_switch_wal();"

# 每周日凌晨 3:00 验证备份
0 3 * * 0 /usr/local/bin/verify-backup.sh

# 每月 1 号凌晨 4:00 清理超过 90 天的备份
0 4 1 * * /usr/local/bin/cleanup-old-backups.sh
```

### 6.2 Systemd Timer

**Systemd 服务**:
```ini
# /etc/systemd/system/postgres-backup.service

[Unit]
Description=PostgreSQL WAL-G Backup
After=postgresql.service
Requires=postgresql.service

[Service]
Type=oneshot
User=postgres
Group=postgres
EnvironmentFile=/etc/wal-g/env.sh
ExecStart=/usr/local/bin/postgres-backup.sh
StandardOutput=journal
StandardError=journal
```

**Systemd Timer**:
```ini
# /etc/systemd/system/postgres-backup.timer

[Unit]
Description=Daily PostgreSQL Backup Timer
Requires=postgres-backup.service

[Timer]
OnCalendar=daily
AccuracySec=1h
Persistent=true

[Install]
WantedBy=timers.target
```

**启用定时器**:
```bash
# 重载 systemd
sudo systemctl daemon-reload

# 启用并启动定时器
sudo systemctl enable postgres-backup.timer
sudo systemctl start postgres-backup.timer

# 查看定时器状态
sudo systemctl list-timers --all

# 查看备份日志
sudo journalctl -u postgres-backup.service -f
```

### 6.3 Kubernetes CronJob

**CronJob 配置**:
```yaml
apiVersion: batch/v1
kind: CronJob
metadata:
  name: postgres-backup
  namespace: database
spec:
  schedule: "0 2 * * *"  # 每日 02:00
  concurrencyPolicy: Forbid
  successfulJobsHistoryLimit: 3
  failedJobsHistoryLimit: 3
  jobTemplate:
    spec:
      template:
        spec:
          restartPolicy: OnFailure
          containers:
          - name: wal-g-backup
            image: wal-g/wal-g:latest
            command:
            - /bin/bash
            - -c
            - |
              set -e
              echo "Starting backup at $(date)"
              wal-g backup-push /var/lib/postgresql/data
              echo "Backup completed at $(date)"
              wal-g delete retain 7
            env:
            - name: WALG_S3_PREFIX
              value: "s3://postgres-backups"
            - name: AWS_ENDPOINT
              value: "http://minio.minio.svc.cluster.local:9000"
            - name: AWS_ACCESS_KEY_ID
              valueFrom:
                secretKeyRef:
                  name: minio-credentials
                  key: access-key
            - name: AWS_SECRET_ACCESS_KEY
              valueFrom:
                secretKeyRef:
                  name: minio-credentials
                  key: secret-key
            - name: WALG_COMPRESSION_METHOD
              value: "zstd"
            volumeMounts:
            - name: pgdata
              mountPath: /var/lib/postgresql/data
          volumes:
          - name: pgdata
            persistentVolumeClaim:
              claimName: postgres-data
```

---

## 备份操作

### 7.1 手动全量备份

**基础备份**:
```bash
# 执行全量备份
wal-g backup-push /var/lib/postgresql/data

# 输出示例:
INFO: 2025/01/15 10:30:00 Doing full backup
INFO: 2025/01/15 10:30:05 Starting part 1 ...
INFO: 2025/01/15 10:35:20 Finished part 1
INFO: 2025/01/15 10:35:20 Starting part 2 ...
INFO: 2025/01/15 10:40:15 Backup completed
INFO: 2025/01/15 10:40:15 Backup name: base_000000010000000000000042_D_000000010000000000000040
```

**带性能优化**:
```bash
# 并行上传（8 个并发线程）
WALG_UPLOAD_CONCURRENCY=8 \
WALG_UPLOAD_DISK_CONCURRENCY=4 \
wal-g backup-push /var/lib/postgresql/data

# 使用更高压缩率（ZSTD level 9）
WALG_COMPRESSION_METHOD=zstd \
WALG_COMPRESSION_LEVEL=9 \
wal-g backup-push /var/lib/postgresql/data
```

### 7.2 查看备份列表

**列出所有备份**:
```bash
# 基础列表
wal-g backup-list

# 输出示例:
name                                          modified             wal_segment_backup_start
base_000000010000000000000042_D_000000010000000000000040  2025-01-15T10:40:15Z  000000010000000000000042
base_000000010000000000000035_D_000000010000000000000030  2025-01-14T10:35:20Z  000000010000000000000035
base_00000001000000000000002A                             2025-01-13T10:30:10Z  00000001000000000000002A

# JSON 格式输出
wal-g backup-list --json | jq '.'

# 详细信息
wal-g backup-list --detail
```

**查询特定备份**:
```bash
# 按时间过滤
wal-g backup-list | grep "2025-01-15"

# 最新备份
wal-g backup-list | head -n 2

# 最老备份
wal-g backup-list | tail -n 2
```

### 7.3 验证备份

**检查备份完整性**:
```bash
# 验证最新备份
LATEST_BACKUP=$(wal-g backup-list | head -n 2 | tail -n 1 | awk '{print $1}')
wal-g backup-fetch /tmp/restore-test "$LATEST_BACKUP" --verify

# 输出示例:
INFO: 2025/01/15 11:00:00 Fetching backup base_000000010000000000000042...
INFO: 2025/01/15 11:00:05 Verifying backup integrity...
INFO: 2025/01/15 11:05:00 Backup verification successful
```

### 7.4 WAL 归档管理

**手动推送 WAL**:
```bash
# 强制 WAL 切换
psql -U postgres -c "SELECT pg_switch_wal();"

# 手动推送 WAL 段
wal-g wal-push /var/lib/postgresql/data/pg_wal/000000010000000000000042

# 批量推送
for wal in /var/lib/postgresql/data/pg_wal/0000*; do
    wal-g wal-push "$wal"
done
```

**查看 WAL 归档**:
```bash
# 列出归档的 WAL
wal-g wal-show

# 输出示例:
000000010000000000000040
000000010000000000000041
000000010000000000000042
000000010000000000000043

# 统计 WAL 数量
wal-g wal-show | wc -l
```

---

## 恢复操作

### 8.1 完整恢复流程

**步骤 1: 停止数据库**:
```bash
# Systemd
sudo systemctl stop postgresql

# Docker
docker stop postgres

# 手动
pg_ctl stop -D /var/lib/postgresql/data
```

**步骤 2: 备份当前数据（可选）**:
```bash
# 移动现有数据目录
mv /var/lib/postgresql/data /var/lib/postgresql/data.old.$(date +%Y%m%d)

# 或直接删除（确保有备份！）
rm -rf /var/lib/postgresql/data/*
```

**步骤 3: 创建新数据目录**:
```bash
mkdir -p /var/lib/postgresql/data
chown -R postgres:postgres /var/lib/postgresql/data
chmod 700 /var/lib/postgresql/data
```

**步骤 4: 恢复基础备份**:
```bash
# 恢复最新备份
wal-g backup-fetch /var/lib/postgresql/data LATEST

# 或恢复指定备份
wal-g backup-fetch /var/lib/postgresql/data base_000000010000000000000042

# 输出示例:
INFO: 2025/01/15 12:00:00 Starting backup fetch
INFO: 2025/01/15 12:00:05 Downloading base backup...
INFO: 2025/01/15 12:05:00 Extracting backup...
INFO: 2025/01/15 12:10:00 Backup fetch completed
```

**步骤 5: 配置恢复参数**:
```bash
# 创建 recovery.signal (PostgreSQL 12+)
touch /var/lib/postgresql/data/recovery.signal

# 配置 postgresql.conf 或 postgresql.auto.conf
cat >> /var/lib/postgresql/data/postgresql.auto.conf <<EOF
restore_command = 'wal-g wal-fetch %f %p'
recovery_target_timeline = 'latest'
EOF

# 如果是 PITR，添加时间点配置
# recovery_target_time = '2025-01-15 11:30:00+00'
```

**步骤 6: 启动数据库**:
```bash
# Systemd
sudo systemctl start postgresql

# Docker
docker start postgres

# 手动
pg_ctl start -D /var/lib/postgresql/data
```

**步骤 7: 监控恢复进度**:
```bash
# 查看 PostgreSQL 日志
tail -f /var/lib/postgresql/data/log/postgresql-*.log

# 日志输出示例:
2025-01-15 12:15:00 UTC [1234]: LOG:  starting archive recovery
2025-01-15 12:15:05 UTC [1234]: LOG:  restored log file "000000010000000000000042" from archive
2025-01-15 12:15:10 UTC [1234]: LOG:  restored log file "000000010000000000000043" from archive
2025-01-15 12:15:30 UTC [1234]: LOG:  redo done at 0/43000028
2025-01-15 12:15:35 UTC [1234]: LOG:  selected new timeline ID: 2
2025-01-15 12:15:40 UTC [1234]: LOG:  archive recovery complete
2025-01-15 12:15:45 UTC [1234]: LOG:  database system is ready to accept connections
```

**步骤 8: 验证恢复**:
```bash
# 连接数据库
psql -U postgres -c "SELECT version();"

# 检查数据完整性
psql -U postgres -d mydb -c "SELECT COUNT(*) FROM users;"

# 查看恢复时间线
psql -U postgres -c "SELECT * FROM pg_stat_wal_receiver;"
```

### 8.2 恢复到新服务器

**场景**: 在新服务器上从备份恢复数据库

**步骤**:
```bash
# 1. 在新服务器上安装 PostgreSQL 和 WAL-G
sudo apt install postgresql-15 wal-g

# 2. 配置 WAL-G 环境变量（同备份服务器）
export WALG_S3_PREFIX="s3://postgres-backups"
export AWS_ENDPOINT="http://minio:9000"
# ... 其他配置

# 3. 停止 PostgreSQL 初始化的实例
sudo systemctl stop postgresql
rm -rf /var/lib/postgresql/15/main/*

# 4. 恢复备份
wal-g backup-fetch /var/lib/postgresql/15/main LATEST

# 5. 修改配置（如果需要）
vim /var/lib/postgresql/15/main/postgresql.conf
# 更新 listen_addresses, port 等

# 6. 配置恢复
touch /var/lib/postgresql/15/main/recovery.signal
echo "restore_command = 'wal-g wal-fetch %f %p'" >> /var/lib/postgresql/15/main/postgresql.auto.conf

# 7. 启动数据库
sudo systemctl start postgresql
```

### 8.3 Docker 容器恢复

**Docker Compose 配置**:
```yaml
services:
  postgres-restore:
    image: postgres:15
    container_name: postgres-restore
    environment:
      POSTGRES_PASSWORD: secret
      WALG_S3_PREFIX: "s3://postgres-backups"
      AWS_ENDPOINT: "http://minio:9000"
      AWS_ACCESS_KEY_ID: "minioadmin"
      AWS_SECRET_ACCESS_KEY: "minioadmin"
    volumes:
      - restore_data:/var/lib/postgresql/data
      - ./restore.sh:/docker-entrypoint-initdb.d/restore.sh
    command: >
      bash -c "
      wal-g backup-fetch /var/lib/postgresql/data LATEST &&
      touch /var/lib/postgresql/data/recovery.signal &&
      echo \"restore_command = 'wal-g wal-fetch %f %p'\" >> /var/lib/postgresql/data/postgresql.auto.conf &&
      docker-entrypoint.sh postgres
      "
```

---

## PITR 时间点恢复

### 9.1 PITR 原理

**什么是 PITR**:
- Point-In-Time Recovery (时间点恢复)
- 恢复到过去任意时刻的数据库状态
- 基于 WAL 日志的精确回放
- 用于误删除数据、逻辑错误恢复

**PITR 工作流程**:
```
1. 选择基础备份（早于目标时间）
   ├─ 恢复全量备份
   └─ 解压到数据目录

2. 应用 WAL 日志
   ├─ 从归档获取 WAL 段
   ├─ 顺序应用事务
   ├─ 停止在目标时间点
   └─ 创建新时间线

3. 数据库启动
   └─ 以正常模式运行
```

### 9.2 恢复到特定时间

**配置示例**:
```bash
# 1. 恢复基础备份
wal-g backup-fetch /var/lib/postgresql/data LATEST

# 2. 创建恢复配置
cat > /var/lib/postgresql/data/postgresql.auto.conf <<EOF
restore_command = 'wal-g wal-fetch %f %p'
recovery_target_time = '2025-01-15 11:30:00+00'
recovery_target_action = 'promote'
EOF

# 3. 创建恢复信号文件
touch /var/lib/postgresql/data/recovery.signal

# 4. 启动数据库
pg_ctl start -D /var/lib/postgresql/data
```

**恢复目标选项**:
```ini
# 按时间恢复
recovery_target_time = '2025-01-15 11:30:00+00'

# 按事务 ID 恢复
recovery_target_xid = '12345678'

# 按 WAL 位置恢复
recovery_target_lsn = '0/42000000'

# 按还原点恢复
recovery_target_name = 'before_migration'

# 恢复到最新（默认）
recovery_target = 'immediate'
```

**恢复后动作**:
```ini
# promote: 完成恢复后提升为主库（默认）
recovery_target_action = 'promote'

# pause: 恢复到目标后暂停，等待手动检查
recovery_target_action = 'pause'

# shutdown: 恢复完成后关闭数据库
recovery_target_action = 'shutdown'
```

### 9.3 创建还原点

**手动创建还原点**:
```sql
-- 在重大操作前创建还原点
SELECT pg_create_restore_point('before_data_migration');

-- 输出: before_data_migration

-- 执行危险操作
BEGIN;
DELETE FROM users WHERE created_at < '2020-01-01';
COMMIT;

-- 如果发现错误，可以恢复到还原点
```

**恢复到还原点**:
```bash
# 配置恢复目标
cat > /var/lib/postgresql/data/postgresql.auto.conf <<EOF
restore_command = 'wal-g wal-fetch %f %p'
recovery_target_name = 'before_data_migration'
recovery_target_action = 'promote'
EOF

touch /var/lib/postgresql/data/recovery.signal
pg_ctl start -D /var/lib/postgresql/data
```

### 9.4 PITR 验证

**验证恢复时间**:
```sql
-- 检查当前数据库时间
SELECT pg_last_xact_replay_timestamp();

-- 输出: 2025-01-15 11:30:00.123456+00

-- 验证数据是否正确
SELECT * FROM users WHERE id = 12345;

-- 检查误删除的数据是否恢复
SELECT COUNT(*) FROM deleted_records WHERE deleted_at > '2025-01-15 11:30:00';
```

### 9.5 PITR 示例场景

**场景: 误删除数据恢复**:
```bash
# 1. 发现问题时间: 2025-01-15 14:00
# 2. 误删除发生时间: 2025-01-15 13:45
# 3. 恢复到误删除前: 2025-01-15 13:44

# 执行恢复
wal-g backup-fetch /tmp/pitr-recovery LATEST
cd /tmp/pitr-recovery

cat > postgresql.auto.conf <<EOF
restore_command = 'wal-g wal-fetch %f %p'
recovery_target_time = '2025-01-15 13:44:00+00'
recovery_target_action = 'pause'
EOF

touch recovery.signal
pg_ctl start -D .

# 等待恢复完成，查看日志
tail -f log/postgresql-*.log

# 数据库暂停后，手动验证数据
psql -c "SELECT COUNT(*) FROM deleted_table;"

# 确认数据正确后，提升为主库
psql -c "SELECT pg_wal_replay_resume();"
```

---

## 备份验证

### 10.1 完整性验证

**备份文件完整性**:
```bash
# 验证备份元数据
wal-g backup-list --detail --json | jq '.[] | {name, start_time, finish_time, data_size}'

# 下载备份到临时目录验证
BACKUP_NAME="base_000000010000000000000042"
TEMP_DIR="/tmp/backup-verify-$(date +%s)"

mkdir -p "$TEMP_DIR"
wal-g backup-fetch "$TEMP_DIR" "$BACKUP_NAME"

# 检查关键文件
ls -lh "$TEMP_DIR"/PG_VERSION
ls -lh "$TEMP_DIR"/base/
ls -lh "$TEMP_DIR"/global/pg_control

# 使用 pg_controldata 验证
pg_controldata "$TEMP_DIR"

# 清理临时目录
rm -rf "$TEMP_DIR"
```

### 10.2 恢复测试

**自动化恢复测试脚本**:
```bash
#!/bin/bash
# /usr/local/bin/verify-backup.sh

set -euo pipefail

TEST_DIR="/tmp/backup-test-$(date +%s)"
TEST_PORT=15432
LOG_FILE="/var/log/postgresql/backup-verify.log"

log() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] $1" | tee -a "$LOG_FILE"
}

cleanup() {
    log "Cleaning up test environment..."
    pg_ctl stop -D "$TEST_DIR" || true
    rm -rf "$TEST_DIR"
}

trap cleanup EXIT

log "Starting backup verification..."

# 1. 恢复最新备份
log "Fetching latest backup to $TEST_DIR"
wal-g backup-fetch "$TEST_DIR" LATEST

# 2. 配置测试实例
log "Configuring test instance on port $TEST_PORT"
echo "port = $TEST_PORT" >> "$TEST_DIR/postgresql.auto.conf"
echo "restore_command = 'wal-g wal-fetch %f %p'" >> "$TEST_DIR/postgresql.auto.conf"
touch "$TEST_DIR/recovery.signal"

# 3. 启动测试实例
log "Starting test PostgreSQL instance..."
pg_ctl start -D "$TEST_DIR" -l "$TEST_DIR/logfile"

# 等待启动
sleep 10

# 4. 验证数据库
log "Verifying database..."
if psql -p "$TEST_PORT" -U postgres -c "SELECT version();" > /dev/null 2>&1; then
    log "✓ Database connection successful"
else
    log "✗ Database connection failed"
    exit 1
fi

# 检查表数量
TABLE_COUNT=$(psql -p "$TEST_PORT" -U postgres -t -c "SELECT COUNT(*) FROM pg_tables WHERE schemaname = 'public';")
log "Tables found: $TABLE_COUNT"

# 5. 数据完整性检查
log "Running integrity checks..."
psql -p "$TEST_PORT" -U postgres -c "SELECT pg_database.datname, pg_size_pretty(pg_database_size(pg_database.datname)) FROM pg_database;"

# 6. 验证 WAL 恢复
log "Verifying WAL recovery..."
psql -p "$TEST_PORT" -U postgres -c "SELECT pg_is_in_recovery();"

log "✓ Backup verification completed successfully"
exit 0
```

**执行验证**:
```bash
# 手动执行
/usr/local/bin/verify-backup.sh

# 定时验证（每周日）
0 3 * * 0 /usr/local/bin/verify-backup.sh
```

### 10.3 数据一致性检查

**PostgreSQL 内置检查**:
```sql
-- 检查数据库完整性
SELECT datname, pg_database_size(datname) FROM pg_database;

-- 检查表统计信息
SELECT schemaname, tablename, n_live_tup, n_dead_tup
FROM pg_stat_user_tables
ORDER BY n_live_tup DESC;

-- 检查索引健康
SELECT schemaname, tablename, indexname, idx_scan, idx_tup_read, idx_tup_fetch
FROM pg_stat_user_indexes
ORDER BY idx_scan DESC;

-- 检查损坏的索引
REINDEX DATABASE mydb;
```

**pg_checksums 验证**:
```bash
# 启用数据校验和（需要重启）
pg_ctl stop -D /var/lib/postgresql/data
pg_checksums --enable -D /var/lib/postgresql/data
pg_ctl start -D /var/lib/postgresql/data

# 验证数据文件校验和
pg_checksums --check -D /var/lib/postgresql/data
```

---

## 备份保留策略

### 11.1 保留命令

**按备份数量保留**:
```bash
# 保留最近 7 个全量备份
wal-g delete retain FULL 7

# 保留最近 30 个备份（包括增量）
wal-g delete retain 30

# 保留最近 14 天内的所有备份
wal-g delete before 14days
```

**按时间保留**:
```bash
# 删除指定日期前的备份
wal-g delete before 2025-01-01T00:00:00Z

# 删除 30 天前的备份
wal-g delete before $(date -d '30 days ago' -Iseconds)

# 删除指定备份之前的所有备份
wal-g delete before FIND_FULL base_000000010000000000000042
```

**删除特定备份**:
```bash
# 删除单个备份（及其 WAL）
wal-g delete target base_000000010000000000000035

# 删除所有备份（危险！）
wal-g delete everything CONFIRM
```

### 11.2 GFS 策略 (Grandfather-Father-Son)

**策略设计**:
```
├─ Son (每日备份) - 保留 7 天
├─ Father (每周备份) - 保留 4 周
└─ Grandfather (每月备份) - 保留 12 月
```

**实施脚本**:
```bash
#!/bin/bash
# /usr/local/bin/gfs-retention.sh

set -euo pipefail

source /etc/wal-g/env.sh

DAY_OF_WEEK=$(date +%u)   # 1-7 (周一到周日)
DAY_OF_MONTH=$(date +%d)  # 01-31

# 每日备份保留 7 天
wal-g delete retain 7

# 每周日，标记为周备份（移动到不同前缀）
if [ "$DAY_OF_WEEK" -eq 7 ]; then
    echo "Weekly backup - extending retention"
    # 逻辑: 复制到 weekly/ 前缀
fi

# 每月 1 号，标记为月备份
if [ "$DAY_OF_MONTH" -eq "01" ]; then
    echo "Monthly backup - extending retention"
    # 逻辑: 复制到 monthly/ 前缀
fi
```

### 11.3 容量管理

**监控存储使用**:
```bash
# 查看备份总大小
wal-g backup-list --detail --json | jq '[.[] | .data_size] | add'

# 查看单个备份大小
wal-g backup-list --detail | awk '{print $1, $5}'

# MinIO 客户端查看
mc du myminio/postgres-backups --recursive
```

**自动清理脚本**:
```bash
#!/bin/bash
# /usr/local/bin/cleanup-old-backups.sh

MAX_STORAGE_GB=500
CURRENT_USAGE=$(mc du myminio/postgres-backups --json | jq -r '.size' | awk '{sum+=$1} END {print sum/1024/1024/1024}')

if (( $(echo "$CURRENT_USAGE > $MAX_STORAGE_GB" | bc -l) )); then
    echo "Storage usage ($CURRENT_USAGE GB) exceeds limit ($MAX_STORAGE_GB GB)"
    echo "Deleting old backups..."
    wal-g delete retain 5
fi
```

---

## 性能优化

### 12.1 并行上传

**配置并发**:
```bash
# 上传并发（网络 I/O）
export WALG_UPLOAD_CONCURRENCY=8          # 并发上传线程数
export WALG_DOWNLOAD_CONCURRENCY=8        # 并发下载线程数

# 磁盘 I/O 并发
export WALG_UPLOAD_DISK_CONCURRENCY=4     # 并发读取磁盘
export WALG_DOWNLOAD_DISK_CONCURRENCY=4   # 并发写入磁盘

# 执行备份
wal-g backup-push /var/lib/postgresql/data
```

**性能测试**:
```bash
# 测试不同并发度
for concurrency in 2 4 8 16; do
    echo "Testing WALG_UPLOAD_CONCURRENCY=$concurrency"
    time WALG_UPLOAD_CONCURRENCY=$concurrency wal-g backup-push /var/lib/postgresql/data
done
```

### 12.2 压缩优化

**压缩算法对比**:
```bash
# LZ4 - 快速压缩，低 CPU
export WALG_COMPRESSION_METHOD=lz4
time wal-g backup-push /var/lib/postgresql/data

# ZSTD - 平衡压缩率和速度
export WALG_COMPRESSION_METHOD=zstd
export WALG_COMPRESSION_LEVEL=3          # 1-22，默认 3
time wal-g backup-push /var/lib/postgresql/data

# Brotli - 高压缩率，高 CPU
export WALG_COMPRESSION_METHOD=brotli
export WALG_COMPRESSION_LEVEL=6
time wal-g backup-push /var/lib/postgresql/data
```

**压缩率对比**:
```
算法      | 速度    | 压缩率 | CPU 使用
----------|---------|--------|----------
lz4       | 极快    | 低     | 很低
zstd:3    | 快      | 中     | 低
zstd:9    | 中等    | 高     | 中等
brotli:6  | 慢      | 很高   | 高
```

### 12.3 网络优化

**带宽限制**:
```bash
# 使用 trickle 限制带宽（100 MB/s）
trickle -u 102400 wal-g backup-push /var/lib/postgresql/data

# 使用 cgroup 限制（需要 root）
cgcreate -g net_cls:/walg
echo "100000000" > /sys/fs/cgroup/net_cls/walg/net_cls.rate_limit_us
cgexec -g net_cls:walg wal-g backup-push /var/lib/postgresql/data
```

**连接池优化**:
```bash
# S3/MinIO 连接参数
export AWS_MAX_RETRIES=5
export AWS_RETRY_MODE=adaptive

# HTTP 超时设置
export WALG_UPLOAD_TIMEOUT=3600           # 1 小时
export WALG_DOWNLOAD_TIMEOUT=3600
```

### 12.4 I/O 优化

**ionice 优化**:
```bash
# 降低 I/O 优先级（避免影响生产）
ionice -c 3 wal-g backup-push /var/lib/postgresql/data

# 结合 nice 降低 CPU 优先级
nice -n 19 ionice -c 3 wal-g backup-push /var/lib/postgresql/data
```

**磁盘缓存**:
```bash
# 备份前清理缓存
sync && echo 3 > /proc/sys/vm/drop_caches

# 使用 direct I/O（绕过缓存）
export WALG_USE_DIRECT_IO=true
```

---

## 监控与告警

### 13.1 备份状态监控

**备份成功率**:
```bash
#!/bin/bash
# /usr/local/bin/check-backup-status.sh

LATEST_BACKUP=$(wal-g backup-list --json | jq -r '.[0].backup_name')
LATEST_TIME=$(wal-g backup-list --json | jq -r '.[0].finish_time')

# 转换为时间戳
BACKUP_TS=$(date -d "$LATEST_TIME" +%s)
NOW_TS=$(date +%s)
AGE_HOURS=$(( (NOW_TS - BACKUP_TS) / 3600 ))

if [ "$AGE_HOURS" -gt 25 ]; then
    echo "CRITICAL: Last backup is $AGE_HOURS hours old"
    exit 2
elif [ "$AGE_HOURS" -gt 24 ]; then
    echo "WARNING: Last backup is $AGE_HOURS hours old"
    exit 1
else
    echo "OK: Last backup $LATEST_BACKUP is $AGE_HOURS hours old"
    exit 0
fi
```

### 13.2 WAL 归档监控

**归档延迟监控**:
```sql
-- 创建监控视图
CREATE OR REPLACE VIEW backup_monitor AS
SELECT
    archived_count,
    last_archived_wal,
    last_archived_time,
    failed_count,
    now() - last_archived_time AS archive_lag,
    pg_wal_lsn_diff(
        pg_current_wal_lsn(),
        CONCAT(last_archived_wal, '/00000000')::pg_lsn
    ) / 1024 / 1024 AS mb_behind
FROM pg_stat_archiver;

-- 查询
SELECT * FROM backup_monitor;
```

**Prometheus Exporter**:
```yaml
# prometheus.yml
scrape_configs:
  - job_name: 'postgres_backup'
    static_configs:
      - targets: ['postgres:9187']
    metrics_path: /metrics

# postgres_exporter 查询
pg_stat_archiver_archived_count
pg_stat_archiver_failed_count
pg_stat_archiver_last_archived_age_seconds
```

### 13.3 告警规则

**Prometheus 告警**:
```yaml
# alerts.yml
groups:
  - name: postgres_backup
    interval: 60s
    rules:
      - alert: BackupTooOld
        expr: time() - pg_backup_last_success_timestamp > 86400
        for: 1h
        labels:
          severity: warning
        annotations:
          summary: "PostgreSQL backup is older than 24 hours"

      - alert: BackupFailed
        expr: increase(pg_backup_failures_total[1h]) > 0
        for: 5m
        labels:
          severity: critical
        annotations:
          summary: "PostgreSQL backup failed"

      - alert: WALArchiveFailed
        expr: pg_stat_archiver_failed_count > 0
        for: 10m
        labels:
          severity: critical
        annotations:
          summary: "WAL archiving is failing"
```

### 13.4 日志监控

**结构化日志**:
```bash
# WAL-G 日志输出
export WALG_LOG_LEVEL=INFO              # DEBUG, INFO, WARN, ERROR
export WALG_LOG_FILE=/var/log/wal-g/backup.log

# JSON 格式日志
export WALG_JSON_LOGS=true

# 执行备份
wal-g backup-push /var/lib/postgresql/data 2>&1 | tee -a /var/log/wal-g/backup.log
```

**日志分析**:
```bash
# 统计备份时间
grep "Backup completed" /var/log/wal-g/backup.log | \
    awk '{print $1, $2, $NF}' | \
    sort

# 统计失败次数
grep -c "ERROR" /var/log/wal-g/backup.log

# 最近 10 次备份大小
wal-g backup-list --detail | head -11 | awk '{print $1, $5}'
```

---

## 灾难恢复演练

### 14.1 完整演练流程

**演练场景**: 生产数据库完全丢失，需要从备份恢复

**步骤 1: 准备演练环境**:
```bash
# 创建隔离环境
docker network create dr-test

# 启动 MinIO（模拟生产备份存储）
docker run -d --name minio-dr \
    --network dr-test \
    -e MINIO_ROOT_USER=minioadmin \
    -e MINIO_ROOT_PASSWORD=minioadmin \
    -v minio-dr-data:/data \
    minio/minio server /data
```

**步骤 2: 模拟灾难**:
```bash
# 记录当前数据状态
psql -U postgres -c "SELECT COUNT(*) FROM users;" > /tmp/before-disaster.txt

# 停止生产数据库（模拟）
docker stop postgres-prod

# 删除数据目录（模拟数据丢失）
docker volume rm postgres-prod-data
```

**步骤 3: 执行恢复**:
```bash
# 启动新容器
docker run -d --name postgres-recovered \
    --network dr-test \
    -e POSTGRES_PASSWORD=secret \
    -e WALG_S3_PREFIX=s3://postgres-backups \
    -e AWS_ENDPOINT=http://minio-dr:9000 \
    -e AWS_ACCESS_KEY_ID=minioadmin \
    -e AWS_SECRET_ACCESS_KEY=minioadmin \
    -v postgres-recovered-data:/var/lib/postgresql/data \
    postgres:15

# 等待容器启动
sleep 10

# 执行恢复
docker exec postgres-recovered bash -c "
    wal-g backup-fetch /var/lib/postgresql/data LATEST
    touch /var/lib/postgresql/data/recovery.signal
    echo \"restore_command = 'wal-g wal-fetch %f %p'\" >> /var/lib/postgresql/data/postgresql.auto.conf
"

# 重启容器完成恢复
docker restart postgres-recovered
```

**步骤 4: 验证恢复**:
```bash
# 等待恢复完成
docker logs -f postgres-recovered | grep "database system is ready"

# 验证数据
docker exec postgres-recovered psql -U postgres -c "SELECT COUNT(*) FROM users;" > /tmp/after-recovery.txt

# 对比数据
diff /tmp/before-disaster.txt /tmp/after-recovery.txt
```

**步骤 5: 性能测试**:
```bash
# pgbench 基准测试
docker exec postgres-recovered pgbench -i -s 10 postgres
docker exec postgres-recovered pgbench -c 10 -j 2 -t 1000 postgres

# 检查查询性能
docker exec postgres-recovered psql -U postgres -c "EXPLAIN ANALYZE SELECT * FROM users WHERE id = 1000;"
```

**步骤 6: 清理**:
```bash
docker stop postgres-recovered minio-dr
docker rm postgres-recovered minio-dr
docker network rm dr-test
```

### 14.2 RTO/RPO 测试

**RTO (Recovery Time Objective) 测试**:
```bash
#!/bin/bash
# 测量恢复时间

START_TIME=$(date +%s)

# 执行恢复
wal-g backup-fetch /tmp/rto-test LATEST
pg_ctl start -D /tmp/rto-test

# 等待数据库可用
until psql -p 15432 -U postgres -c "SELECT 1" > /dev/null 2>&1; do
    sleep 1
done

END_TIME=$(date +%s)
RTO=$((END_TIME - START_TIME))

echo "Recovery Time: $RTO seconds"
```

**RPO (Recovery Point Objective) 测试**:
```bash
# 最后备份时间
LAST_BACKUP=$(wal-g backup-list --json | jq -r '.[0].finish_time')

# 当前时间
CURRENT_TIME=$(date -Iseconds)

# 计算 RPO
RPO=$(( $(date -d "$CURRENT_TIME" +%s) - $(date -d "$LAST_BACKUP" +%s) ))

echo "Recovery Point Objective: $RPO seconds ($((RPO / 3600)) hours)"
```

### 14.3 多区域灾难恢复

**跨区域复制**:
```bash
# 主区域备份到 us-east-1
export WALG_S3_PREFIX="s3://backups-us-east-1"
wal-g backup-push /var/lib/postgresql/data

# 复制到灾备区域 us-west-2
aws s3 sync s3://backups-us-east-1 s3://backups-us-west-2 --region us-west-2

# 从灾备区域恢复
export WALG_S3_PREFIX="s3://backups-us-west-2"
export AWS_REGION="us-west-2"
wal-g backup-fetch /var/lib/postgresql/data LATEST
```

---

## 故障排查

### 15.1 常见问题

**问题 1: 备份失败 - "permission denied"**:
```bash
# 症状
ERROR: backup-push failed: permission denied

# 原因
# 1. WAL-G 没有读取数据目录权限
# 2. 没有写入对象存储权限

# 解决
# 检查文件权限
ls -ld /var/lib/postgresql/data
# 应该是 postgres:postgres 700

# 检查 S3 权限
aws s3 ls s3://postgres-backups/

# 修复权限
chown -R postgres:postgres /var/lib/postgresql/data
chmod 700 /var/lib/postgresql/data
```

**问题 2: WAL 归档失败**:
```bash
# 症状
psql -c "SELECT * FROM pg_stat_archiver;"
# failed_count > 0

# 原因
# archive_command 配置错误或网络问题

# 排查
# 手动执行归档命令
su - postgres
cd /var/lib/postgresql/data/pg_wal
wal-g wal-push 000000010000000000000042

# 检查日志
tail -f /var/lib/postgresql/data/log/postgresql-*.log | grep archive

# 修复
# 确保环境变量正确加载
cat > /etc/wal-g/env.sh <<EOF
export WALG_S3_PREFIX="s3://postgres-backups"
export AWS_ENDPOINT="http://minio:9000"
export AWS_ACCESS_KEY_ID="minioadmin"
export AWS_SECRET_ACCESS_KEY="minioadmin"
EOF

# 修改 archive_command
archive_command = 'source /etc/wal-g/env.sh && wal-g wal-push %p'
```

**问题 3: 恢复卡住**:
```bash
# 症状
# 数据库恢复过程中长时间没有进展

# 原因
# WAL 文件下载失败或缺失

# 排查
# 查看恢复日志
tail -f /var/lib/postgresql/data/log/postgresql-*.log

# 检查 WAL 归档完整性
wal-g wal-show | wc -l

# 检查特定 WAL 是否存在
wal-g wal-fetch 000000010000000000000045 /tmp/test.wal

# 解决
# 如果 WAL 缺失，只能恢复到最后可用的 WAL
# 修改 recovery.conf
recovery_target = 'immediate'
recovery_target_action = 'promote'
```

**问题 4: 备份空间不足**:
```bash
# 症状
ERROR: No space left on device

# 排查
df -h /backup-storage
mc du myminio/postgres-backups

# 解决
# 删除旧备份
wal-g delete retain 3

# 或删除指定时间前的备份
wal-g delete before 2024-12-01T00:00:00Z

# 扩容存储
# （依赖具体存储方案）
```

### 15.2 调试技巧

**启用详细日志**:
```bash
# 设置 DEBUG 级别
export WALG_LOG_LEVEL=DEBUG

# 执行命令查看详细输出
wal-g backup-push /var/lib/postgresql/data 2>&1 | tee /tmp/debug.log
```

**测试连接**:
```bash
# 测试 S3/MinIO 连接
aws s3 ls s3://postgres-backups/ --endpoint-url http://minio:9000

# 测试上传
echo "test" > /tmp/test.txt
aws s3 cp /tmp/test.txt s3://postgres-backups/test.txt --endpoint-url http://minio:9000

# 测试下载
aws s3 cp s3://postgres-backups/test.txt /tmp/test-download.txt --endpoint-url http://minio:9000
```

**手动恢复测试**:
```bash
# 下载备份元数据
wal-g backup-list --json > /tmp/backups.json

# 检查备份内容
wal-g backup-fetch /tmp/test-restore LATEST --verify

# 部分恢复（只恢复特定表空间）
wal-g backup-fetch /tmp/test-restore LATEST --tablespace "pg_default"
```

### 15.3 性能问题

**备份太慢**:
```bash
# 症状
# 备份耗时超过预期

# 优化
# 1. 增加并发
export WALG_UPLOAD_CONCURRENCY=16
export WALG_UPLOAD_DISK_CONCURRENCY=8

# 2. 使用更快的压缩算法
export WALG_COMPRESSION_METHOD=lz4

# 3. 降低压缩级别
export WALG_COMPRESSION_LEVEL=1

# 4. 检查网络瓶颈
iftop -i eth0

# 5. 检查磁盘 I/O
iostat -x 5
```

**恢复太慢**:
```bash
# 优化下载并发
export WALG_DOWNLOAD_CONCURRENCY=16
export WALG_DOWNLOAD_DISK_CONCURRENCY=8

# 使用更快的解压
export WALG_COMPRESSION_METHOD=lz4

# 优化 PostgreSQL 恢复性能
# postgresql.conf
shared_buffers = 4GB
maintenance_work_mem = 1GB
max_wal_size = 16GB
checkpoint_timeout = 30min
```

### 15.4 数据一致性问题

**恢复后数据不一致**:
```bash
# 检查恢复时间线
psql -c "SELECT * FROM pg_control_checkpoint();"

# 检查 WAL 应用进度
psql -c "SELECT pg_last_wal_replay_lsn();"

# 验证数据
VACUUM ANALYZE;
REINDEX DATABASE mydb;

# 检查表损坏
SELECT pg_database.datname, pg_stat_get_last_vacuum_time(pg_class.oid)
FROM pg_database, pg_class
WHERE pg_database.datname = current_database();
```

---

## 附录

### A. WAL-G 命令速查表

```bash
# 备份操作
wal-g backup-push <pgdata>              # 创建全量备份
wal-g backup-list                       # 列出所有备份
wal-g backup-list --detail --json       # 详细 JSON 输出
wal-g backup-fetch <dest> <name>        # 恢复指定备份
wal-g backup-fetch <dest> LATEST        # 恢复最新备份

# WAL 操作
wal-g wal-push <wal-file>               # 归档 WAL 文件
wal-g wal-fetch <wal-name> <dest>       # 获取 WAL 文件
wal-g wal-show                          # 列出归档的 WAL

# 删除操作
wal-g delete retain <num>               # 保留最近 N 个备份
wal-g delete retain FULL <num>          # 保留最近 N 个全量备份
wal-g delete before <time>              # 删除指定时间前的备份
wal-g delete target <name>              # 删除指定备份
wal-g delete everything CONFIRM         # 删除所有备份

# 验证操作
wal-g backup-fetch <dest> <name> --verify  # 验证备份完整性
```

### B. 环境变量参考

```bash
# 通用配置
WALG_LOG_LEVEL=INFO                     # 日志级别
WALG_JSON_LOGS=true                     # JSON 格式日志
WALG_COMPRESSION_METHOD=zstd            # 压缩算法
WALG_COMPRESSION_LEVEL=3                # 压缩级别

# 并发配置
WALG_UPLOAD_CONCURRENCY=8               # 上传并发
WALG_DOWNLOAD_CONCURRENCY=8             # 下载并发
WALG_UPLOAD_DISK_CONCURRENCY=4          # 磁盘读并发
WALG_DOWNLOAD_DISK_CONCURRENCY=4        # 磁盘写并发

# S3 配置
WALG_S3_PREFIX=s3://bucket/path         # S3 路径
AWS_ENDPOINT=http://minio:9000          # S3 端点
AWS_ACCESS_KEY_ID=key                   # 访问密钥
AWS_SECRET_ACCESS_KEY=secret            # 密钥
AWS_REGION=us-east-1                    # 区域
AWS_S3_FORCE_PATH_STYLE=true            # 路径风格

# 加密配置
WALG_LIBSODIUM_KEY=<base64-key>         # 加密密钥
WALG_S3_SSE=AES256                      # S3 服务端加密
```

### C. PostgreSQL 恢复参数

```ini
# 恢复目标
recovery_target_time = '2025-01-15 11:30:00+00'
recovery_target_xid = '12345678'
recovery_target_lsn = '0/42000000'
recovery_target_name = 'restore_point_name'
recovery_target = 'immediate'

# 恢复行为
recovery_target_action = 'promote'      # promote, pause, shutdown
recovery_target_timeline = 'latest'     # latest, current, <number>
recovery_target_inclusive = true        # 包含目标事务

# 恢复命令
restore_command = 'wal-g wal-fetch %f %p'
archive_cleanup_command = 'wal-g wal-cleanup %r'
```

### D. 参考资料

- WAL-G 官方文档: https://github.com/wal-g/wal-g
- PostgreSQL 备份与恢复: https://www.postgresql.org/docs/current/backup.html
- PostgreSQL WAL 机制: https://www.postgresql.org/docs/current/wal-intro.html
- MinIO 文档: https://min.io/docs/minio/linux/index.html

---

**文档版本**: 1.0
**最后更新**: 2025-01-15
**适用版本**: PostgreSQL 15+, WAL-G 2.0+
**作者**: Database Team

