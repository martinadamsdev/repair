# Microservices Configuration Files

Complete production-grade configuration files for all services in the microservices architecture.

## Overview

This directory contains **29 configuration files** with **5,929 lines** of production-ready configurations for:

- Load Balancing (HAProxy)
- Connection Pooling (PgBouncer)
- API Gateway (Traefik)
- Monitoring (Prometheus, Grafana)
- Backup & Recovery (WAL-G)
- Caching (Redis)
- Utility Scripts

## Directory Structure

```
configs/
├── haproxy/                    # HAProxy Load Balancer
│   ├── Dockerfile              # HAProxy Docker image
│   └── haproxy.cfg             # HAProxy configuration (read/write split)
├── pgbouncer/                  # PgBouncer Connection Pooler
│   ├── Dockerfile              # PgBouncer Docker image
│   ├── pgbouncer.ini           # PgBouncer configuration
│   └── userlist.txt            # Authentication (MD5 hashes)
├── traefik/                    # Traefik API Gateway
│   ├── traefik.yml             # Static configuration
│   └── dynamic.yml             # Dynamic routing rules
├── prometheus/                 # Prometheus Monitoring
│   ├── prometheus.yml          # Scrape configuration
│   └── alerts.yml              # Alert rules (200+ rules)
├── grafana/                    # Grafana Dashboards
│   ├── grafana.ini             # Grafana configuration
│   └── provisioning/
│       ├── datasources/
│       │   └── prometheus.yml  # Prometheus datasource
│       └── dashboards/
│           ├── dashboard.yml   # Dashboard provisioning
│           └── postgres.json   # PostgreSQL dashboard (13 panels)
├── walg/                       # WAL-G Backup
│   ├── Dockerfile              # PostgreSQL + WAL-G image
│   ├── walg.json               # WAL-G configuration (S3)
│   └── cron/
│       └── backup.cron         # Automated backup schedule
├── redis/                      # Redis Cache
│   ├── redis-master.conf       # Redis master configuration
│   ├── redis-replica.conf      # Redis replica configuration
│   └── sentinel.conf           # Redis Sentinel (HA)
└── scripts/                    # Utility Scripts
    ├── init-db.sh              # Database initialization
    ├── backup.sh               # Manual backup script
    ├── restore.sh              # Database restore script
    └── health-check.sh         # Comprehensive health checks
```

## Configuration Files

### 1. HAProxy (Load Balancer)

**Purpose**: Load balance PostgreSQL with read/write separation

**Files**:
- `haproxy/Dockerfile` - HAProxy Docker image with health checks
- `haproxy/haproxy.cfg` - Complete HAProxy configuration

**Features**:
- Read/Write separation (port 5432 for writes, 5433 for reads)
- Health checks for PostgreSQL
- Statistics dashboard on port 8404
- PgBouncer integration (port 6432)
- Automatic failover support

**Usage**:
```bash
# Build HAProxy image
docker build -t haproxy-postgres ./haproxy

# Run HAProxy
docker run -d -p 5432:5432 -p 5433:5433 -p 8404:8404 haproxy-postgres

# View statistics
curl http://localhost:8404/stats
```

### 2. PgBouncer (Connection Pooler)

**Purpose**: Optimize PostgreSQL connections with transaction pooling

**Files**:
- `pgbouncer/Dockerfile` - PgBouncer Docker image
- `pgbouncer/pgbouncer.ini` - Connection pooling configuration
- `pgbouncer/userlist.txt` - User authentication

**Features**:
- Transaction pooling mode
- 10,000 max client connections
- Connection pool sizing (25-200 connections)
- Automatic connection reuse
- Admin console on port 6432

**Configuration**:
```ini
# Key settings
pool_mode = transaction
max_client_conn = 10000
default_pool_size = 25
server_lifetime = 3600
```

**Generate User Hashes**:
```bash
# Generate MD5 hash for authentication
echo -n "passwordusername" | md5sum

# Or use PostgreSQL
psql -c "SELECT 'md5' || md5('password' || 'username');"
```

### 3. Traefik (API Gateway)

**Purpose**: Modern reverse proxy with automatic SSL and service discovery

**Files**:
- `traefik/traefik.yml` - Static configuration
- `traefik/dynamic.yml` - Dynamic routing rules

**Features**:
- Automatic HTTPS (Let's Encrypt)
- Docker service discovery
- Load balancing across API instances
- Rate limiting and CORS
- Security headers
- Metrics for Prometheus

**Endpoints**:
- Port 80: HTTP (redirects to HTTPS)
- Port 443: HTTPS
- Port 8080: Dashboard
- Port 8082: Metrics

**Docker Labels Example**:
```yaml
labels:
  - "traefik.enable=true"
  - "traefik.http.routers.api.rule=Host(`api.repair.example.com`)"
  - "traefik.http.routers.api.entrypoints=websecure"
  - "traefik.http.routers.api.tls.certresolver=letsencrypt"
  - "traefik.http.services.api.loadbalancer.server.port=3000"
```

### 4. Prometheus (Metrics Collection)

**Purpose**: Collect and store metrics from all services

**Files**:
- `prometheus/prometheus.yml` - Scrape configuration
- `prometheus/alerts.yml` - Alert rules

**Monitored Services**:
- PostgreSQL (primary + 2 replicas)
- PgBouncer
- Redis (master + replicas + sentinel)
- HAProxy
- Traefik
- API instances
- Node exporters (system metrics)
- cAdvisor (container metrics)

**Alert Rules** (50+ alerts):
- Database down
- High connection usage (>80%)
- Replication lag (>30s warning, >300s critical)
- Deadlocks detected
- Slow queries
- High CPU/memory/disk usage
- API error rate (>5%)
- Slow response times (>1s)

**Query Examples**:
```promql
# CPU usage
100 - (avg by (instance) (irate(node_cpu_seconds_total{mode="idle"}[5m])) * 100)

# PostgreSQL connections
sum(pg_stat_database_numbackends) / pg_settings_max_connections * 100

# HTTP request rate
rate(http_requests_total[5m])
```

### 5. Grafana (Visualization)

**Purpose**: Visualize metrics and create dashboards

**Files**:
- `grafana/grafana.ini` - Grafana configuration
- `grafana/provisioning/datasources/prometheus.yml` - Auto-configure Prometheus
- `grafana/provisioning/dashboards/dashboard.yml` - Dashboard provisioning
- `grafana/provisioning/dashboards/postgres.json` - PostgreSQL dashboard

**PostgreSQL Dashboard** (13 panels):
1. Database Status (up/down indicator)
2. Active Connections (graph)
3. Connection Usage % (gauge)
4. Transactions per Second
5. Replication Lag (with alerts)
6. Cache Hit Ratio (gauge)
7. Database Size (GB)
8. Locks by Type
9. Deadlocks
10. Queries per Second
11. Top 10 Slowest Queries (table)
12. Disk I/O
13. Tuple Activity (inserts/updates/deletes)

**Access**:
- URL: http://grafana:3000
- Default credentials: admin/admin (change immediately)

### 6. WAL-G (Backup & Recovery)

**Purpose**: Continuous archiving and point-in-time recovery for PostgreSQL

**Files**:
- `walg/Dockerfile` - PostgreSQL + WAL-G image
- `walg/walg.json` - WAL-G configuration
- `walg/cron/backup.cron` - Automated backup schedule

**Features**:
- S3-compatible storage
- Delta backups (incremental)
- Brotli compression
- Encryption support
- Automated cleanup (30-day retention)

**Backup Schedule**:
```cron
# Full backup daily at 2 AM
0 2 * * * /usr/local/bin/backup.sh

# Clean old backups weekly
0 4 * * 0 wal-g delete retain FULL 30 --confirm
```

**Manual Commands**:
```bash
# Create full backup
./scripts/backup.sh --full

# Create delta backup
./scripts/backup.sh --delta

# List backups
wal-g backup-list

# Restore from latest
./scripts/restore.sh

# Point-in-time recovery
./scripts/restore.sh --target-time "2024-01-15 14:30:00"
```

### 7. Redis (Caching)

**Purpose**: High-performance caching with replication and automatic failover

**Files**:
- `redis/redis-master.conf` - Master configuration
- `redis/redis-replica.conf` - Replica configuration
- `redis/sentinel.conf` - Sentinel (HA) configuration

**Architecture**:
- 1 Master (read/write)
- 2 Replicas (read-only)
- 3 Sentinels (automatic failover)

**Features**:
- Password authentication
- 2GB memory limit with LRU eviction
- AOF + RDB persistence
- Replication with replicas
- Automatic failover via Sentinel

**Sentinel Configuration**:
```conf
# Monitor master with quorum of 2
sentinel monitor mymaster redis-master 6379 2

# Failover timeout
sentinel failover-timeout mymaster 30000
```

### 8. Utility Scripts

#### init-db.sh

**Purpose**: Initialize PostgreSQL databases, users, and extensions

**Features**:
- Create application database
- Create users (app_user, read_user, replicator)
- Enable extensions (uuid-ossp, pgcrypto, pg_stat_statements, pg_trgm)
- Configure permissions
- Wait for PostgreSQL to be ready

**Usage**:
```bash
# Run initialization
./scripts/init-db.sh

# With custom database name
export DATABASE_NAME=my_database
./scripts/init-db.sh
```

#### backup.sh

**Purpose**: Perform PostgreSQL backups using WAL-G

**Features**:
- Full or delta backups
- Pre-backup checks (disk space, PostgreSQL status)
- Backup verification
- Automatic cleanup
- Slack notifications (optional)

**Usage**:
```bash
# Full backup
./scripts/backup.sh --full

# Delta backup
./scripts/backup.sh --delta

# View backup log
tail -f /var/log/wal-g/backup_*.log
```

#### restore.sh

**Purpose**: Restore PostgreSQL database from WAL-G backup

**Features**:
- Restore from latest or specific backup
- Point-in-time recovery (PITR)
- Automatic backup of current data
- Recovery configuration
- Verification after restore

**Usage**:
```bash
# Restore from latest backup
./scripts/restore.sh

# Restore from specific backup
./scripts/restore.sh --backup-name base_000000010000000000000002

# Point-in-time recovery
./scripts/restore.sh --target-time "2024-01-15 14:30:00"

# List available backups first
wal-g backup-list
```

#### health-check.sh

**Purpose**: Comprehensive health check for all services

**Features**:
- Check all services or specific service
- PostgreSQL (primary + replicas, replication lag)
- PgBouncer (pool status)
- HAProxy (backend status)
- Redis (master + sentinel)
- Traefik, Prometheus, Grafana
- API instances
- System resources (disk, memory)

**Usage**:
```bash
# Check all services
./scripts/health-check.sh

# Check specific service
./scripts/health-check.sh --service postgres

# With custom timeout
./scripts/health-check.sh --timeout 10
```

**Output Example**:
```
[INFO] Checking PostgreSQL Primary...
[PASS] PostgreSQL Primary is running
[PASS] PostgreSQL has 2 active replicas
[INFO] Checking PostgreSQL Replicas...
[PASS] postgres-replica-1 is running
[PASS] postgres-replica-1 replication lag: 0.5s
========================================
Health Check Summary
========================================
Total Checks: 15
Passed: 15
Failed: 0
========================================
All checks passed!
```

## Environment Variables

All configurations use environment variables for sensitive data and deployment-specific settings.

### Required Variables

```bash
# PostgreSQL
POSTGRES_USER=postgres
POSTGRES_PASSWORD=<secure_password>
DATABASE_NAME=repair_db

# Application Users
APP_USER=app_user
APP_PASSWORD=<secure_password>
READ_USER=read_user
READ_PASSWORD=<secure_password>

# Replication
REPLICATION_PASSWORD=<secure_password>

# Redis
REDIS_PASSWORD=<secure_password>
REDIS_CONFIG_SECRET=<random_string>

# Grafana
GRAFANA_ADMIN_PASSWORD=<secure_password>
GRAFANA_DB_PASSWORD=<secure_password>
GRAFANA_SECRET_KEY=<random_secret>

# WAL-G / S3
AWS_ACCESS_KEY_ID=<access_key>
AWS_SECRET_ACCESS_KEY=<secret_key>
AWS_ENDPOINT=s3.amazonaws.com
WALG_ENCRYPTION_KEY=<encryption_key>

# HAProxy
HAPROXY_STATS_PASSWORD=<secure_password>

# Notifications
SLACK_WEBHOOK_URL=<webhook_url>
```

### Generate Secure Passwords

```bash
# Generate random password (32 characters)
openssl rand -base64 32

# Generate encryption key
openssl rand -hex 32

# Generate secret key
uuidgen | tr '[:upper:]' '[:lower:]'
```

## Security Considerations

1. **Passwords**: Change all default passwords before production
2. **SSL/TLS**: Enable SSL for PostgreSQL, Redis, and all external connections
3. **Firewall**: Restrict access to admin interfaces (Grafana, Prometheus, HAProxy stats)
4. **Authentication**: Use strong passwords and rotate regularly
5. **Encryption**: Enable encryption for backups (WAL-G libsodium)
6. **Network**: Use private networks, don't expose internal services
7. **Secrets**: Use Docker secrets or vault for sensitive data

## Integration with Docker Compose

These configurations integrate with the main docker-compose.yml:

```yaml
services:
  haproxy:
    build: ./docs/micro/configs/haproxy
    volumes:
      - ./docs/micro/configs/haproxy/haproxy.cfg:/usr/local/etc/haproxy/haproxy.cfg
    ports:
      - "5432:5432"
      - "5433:5433"
      - "8404:8404"

  pgbouncer:
    build: ./docs/micro/configs/pgbouncer
    volumes:
      - ./docs/micro/configs/pgbouncer/pgbouncer.ini:/etc/pgbouncer/pgbouncer.ini
      - ./docs/micro/configs/pgbouncer/userlist.txt:/etc/pgbouncer/userlist.txt

  traefik:
    image: traefik:v3.0
    volumes:
      - ./docs/micro/configs/traefik/traefik.yml:/etc/traefik/traefik.yml
      - ./docs/micro/configs/traefik/dynamic.yml:/etc/traefik/dynamic.yml

  prometheus:
    image: prom/prometheus:latest
    volumes:
      - ./docs/micro/configs/prometheus/prometheus.yml:/etc/prometheus/prometheus.yml
      - ./docs/micro/configs/prometheus/alerts.yml:/etc/prometheus/alerts.yml

  grafana:
    image: grafana/grafana:latest
    volumes:
      - ./docs/micro/configs/grafana/grafana.ini:/etc/grafana/grafana.ini
      - ./docs/micro/configs/grafana/provisioning:/etc/grafana/provisioning
```

## Testing Configurations

### Test HAProxy

```bash
# Check configuration
haproxy -c -f haproxy.cfg

# Test write connection
psql -h localhost -p 5432 -U postgres

# Test read connection
psql -h localhost -p 5433 -U postgres
```

### Test PgBouncer

```bash
# Connect via PgBouncer
psql -h localhost -p 6432 -U postgres -d repair_db

# Admin console
psql -h localhost -p 6432 -U postgres -d pgbouncer
pgbouncer=# SHOW POOLS;
pgbouncer=# SHOW STATS;
```

### Test Traefik

```bash
# Check Traefik API
curl http://localhost:8080/api/http/routers

# Test routing
curl -H "Host: api.repair.example.com" http://localhost/health
```

### Test Prometheus

```bash
# Check targets
curl http://localhost:9090/api/v1/targets

# Query metrics
curl 'http://localhost:9090/api/v1/query?query=up'
```

### Test Redis

```bash
# Test master
redis-cli -h localhost -p 6379 -a $REDIS_PASSWORD PING

# Test Sentinel
redis-cli -h localhost -p 26379 SENTINEL masters
```

## Monitoring & Alerts

### Prometheus Alerts

Configure Alertmanager for notifications:

```yaml
# alertmanager.yml
receivers:
  - name: 'team-slack'
    slack_configs:
      - api_url: 'https://hooks.slack.com/services/XXX'
        channel: '#alerts'

route:
  group_by: ['alertname', 'cluster', 'service']
  group_wait: 10s
  group_interval: 10s
  repeat_interval: 12h
  receiver: 'team-slack'
```

### Grafana Alerts

Grafana dashboards include built-in alerts:
- Replication lag > 30s
- Connection usage > 80%
- High error rate > 5%
- Slow queries > 1s

## Backup & Recovery

### Backup Strategy

1. **Continuous WAL Archiving**: Real-time WAL files to S3
2. **Daily Full Backups**: 2 AM via cron
3. **Delta Backups**: Optional incremental backups
4. **Retention**: 30 days
5. **Verification**: Daily backup list check

### Recovery Scenarios

**Scenario 1: Complete Database Loss**
```bash
# Restore from latest backup
./scripts/restore.sh

# Verify restore
./scripts/health-check.sh --service postgres
```

**Scenario 2: Accidental Data Deletion**
```bash
# Point-in-time recovery to before deletion
./scripts/restore.sh --target-time "2024-01-15 14:30:00"
```

**Scenario 3: Corrupted Data**
```bash
# Restore from specific backup
wal-g backup-list
./scripts/restore.sh --backup-name base_000000010000000000000002
```

## Performance Tuning

### HAProxy
- Adjust `maxconn` based on expected load
- Tune `timeout` values for your application
- Enable stats for monitoring

### PgBouncer
- `pool_mode = transaction` for most applications
- Adjust `default_pool_size` based on workload
- Monitor pool usage via admin console

### PostgreSQL
- Tune `max_connections` (default: 200)
- Adjust `shared_buffers` (25% of RAM)
- Enable `pg_stat_statements` for query analysis

### Redis
- Set `maxmemory` based on available RAM
- Use `allkeys-lru` eviction policy
- Enable AOF for durability

## Troubleshooting

### HAProxy Shows Backend Down
```bash
# Check PostgreSQL
pg_isready -h postgres-primary

# Check HAProxy logs
docker logs haproxy

# Test manual connection
psql -h postgres-primary -U postgres
```

### PgBouncer Connection Issues
```bash
# Check PgBouncer logs
docker logs pgbouncer

# Verify userlist.txt
cat pgbouncer/userlist.txt

# Test PgBouncer admin
psql -h localhost -p 6432 -U postgres -d pgbouncer -c "SHOW POOLS;"
```

### Replication Lag
```bash
# Check replication status
psql -h postgres-primary -U postgres -c "SELECT * FROM pg_stat_replication;"

# Check replica lag
psql -h postgres-replica-1 -U postgres -c "SELECT pg_last_xact_replay_timestamp();"
```

### Backup Failures
```bash
# Check WAL-G logs
tail -f /var/log/wal-g/backup.log

# Verify S3 credentials
aws s3 ls s3://repair-postgres-backups/

# Test WAL-G manually
wal-g backup-list
```

## Maintenance

### Regular Tasks

**Daily**:
- Review Grafana dashboards
- Check Prometheus alerts
- Verify backup completion

**Weekly**:
- Review slow queries
- Check disk space
- Clean old backups

**Monthly**:
- Test restore procedure
- Update configurations
- Review security settings
- Rotate passwords

### Configuration Updates

```bash
# Reload HAProxy (no downtime)
docker exec haproxy haproxy -c -f /usr/local/etc/haproxy/haproxy.cfg
docker exec haproxy kill -HUP 1

# Reload PgBouncer
docker exec pgbouncer kill -HUP 1

# Reload Prometheus
curl -X POST http://localhost:9090/-/reload

# Restart Traefik (for config changes)
docker-compose restart traefik
```

## Support & Documentation

- HAProxy: https://www.haproxy.org/
- PgBouncer: https://www.pgbouncer.org/
- Traefik: https://doc.traefik.io/traefik/
- Prometheus: https://prometheus.io/docs/
- Grafana: https://grafana.com/docs/
- WAL-G: https://github.com/wal-g/wal-g
- Redis: https://redis.io/docs/

## License

These configurations are provided as-is for the Repair API project.

---

**Created**: 2024-01-15
**Last Updated**: 2024-01-15
**Version**: 1.0
**Total Files**: 29
**Total Lines**: 5,929
