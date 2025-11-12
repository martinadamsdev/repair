# Configuration Index

Quick reference index for all configuration files.

## Quick Access

- **Get Started**: [QUICKSTART.md](QUICKSTART.md) - 5-minute setup guide
- **Full Guide**: [README.md](README.md) - Complete documentation
- **Summary**: [SUMMARY.md](SUMMARY.md) - Statistics and overview

## Configuration Files by Service

### HAProxy (Load Balancer)
```
haproxy/
├── Dockerfile              # HAProxy Docker image
└── haproxy.cfg            # Load balancer configuration
```
**Key Features**: Read/write separation, health checks, statistics

### PgBouncer (Connection Pool)
```
pgbouncer/
├── Dockerfile              # PgBouncer Docker image
├── pgbouncer.ini          # Connection pooling config
└── userlist.txt           # User authentication
```
**Key Features**: Transaction pooling, 10,000 connections, admin console

### Traefik (API Gateway)
```
traefik/
├── traefik.yml            # Static configuration
└── dynamic.yml            # Dynamic routing rules
```
**Key Features**: Auto HTTPS, Docker discovery, rate limiting, CORS

### Prometheus (Monitoring)
```
prometheus/
├── prometheus.yml         # Scrape configuration
└── alerts.yml            # Alert rules (50+ alerts)
```
**Key Features**: 15+ targets, 30-day retention, comprehensive alerts

### Grafana (Dashboards)
```
grafana/
├── grafana.ini                              # Grafana config
└── provisioning/
    ├── datasources/prometheus.yml          # Prometheus datasource
    └── dashboards/
        ├── dashboard.yml                    # Provisioning config
        └── postgres.json                    # PostgreSQL dashboard
```
**Key Features**: Auto-provisioned, 13 panels, PostgreSQL focus

### WAL-G (Backup)
```
walg/
├── Dockerfile             # PostgreSQL + WAL-G
├── walg.json             # Backup configuration
└── cron/backup.cron      # Automated backups
```
**Key Features**: S3 storage, encryption, daily backups, PITR

### Redis (Cache)
```
redis/
├── redis-master.conf     # Master configuration
├── redis-replica.conf    # Replica configuration
└── sentinel.conf         # Sentinel (HA)
```
**Key Features**: Replication, Sentinel failover, AOF + RDB

### Patroni (PostgreSQL HA)
```
patroni/
├── primary/
│   ├── Dockerfile        # Primary Patroni image
│   └── patroni.yml      # Primary configuration
└── replica/
    ├── Dockerfile        # Replica Patroni image
    └── patroni.yml      # Replica configuration
```
**Key Features**: Automatic failover, Etcd integration, REST API

## Utility Scripts

```
scripts/
├── init-db.sh            # Database initialization
├── backup.sh             # Manual backup
├── restore.sh            # Database restore
├── health-check.sh       # Health checks
└── generate-ssl-dev.sh   # SSL certificates
```

### Quick Script Reference

| Script | Purpose | Usage |
|--------|---------|-------|
| init-db.sh | Initialize database | `./scripts/init-db.sh` |
| backup.sh | Create backup | `./scripts/backup.sh --full` |
| restore.sh | Restore database | `./scripts/restore.sh` |
| health-check.sh | Check all services | `./scripts/health-check.sh` |
| generate-ssl-dev.sh | Generate SSL certs | `./scripts/generate-ssl-dev.sh` |

## Configuration Templates

```
.env.example              # Environment variables template
docker-compose.yml        # Service orchestration (from Task #9)
```

## Documentation Files

```
README.md                 # Complete configuration guide (1,000 lines)
QUICKSTART.md            # Quick start guide (400 lines)
SUMMARY.md               # Statistics and overview (100 lines)
INDEX.md                 # This file
```

## Common Tasks

### Initial Setup
1. Copy `.env.example` to `.env`
2. Generate secure passwords
3. Update `pgbouncer/userlist.txt`
4. Follow [QUICKSTART.md](QUICKSTART.md)

### Daily Operations
- Check health: `./scripts/health-check.sh`
- View logs: `docker-compose logs -f`
- Monitor: Open Grafana at http://localhost:3000

### Backup & Recovery
- Create backup: `./scripts/backup.sh --full`
- List backups: `wal-g backup-list`
- Restore: `./scripts/restore.sh`

### Monitoring
- Grafana: http://localhost:3000
- Prometheus: http://localhost:9090
- HAProxy Stats: http://localhost:8404/stats
- Traefik Dashboard: http://localhost:8080

## File Locations

All configuration files are located in:
```
/Users/martinadamsdev/workspace/repair/docs/micro/configs/
```

## Statistics

- **Total Files**: 32
- **Configuration Lines**: 5,929
- **Services Configured**: 8
- **Utility Scripts**: 5
- **Documentation**: 4

## Port Reference

| Service | Port | URL |
|---------|------|-----|
| PostgreSQL (Write) | 5432 | postgres://haproxy:5432 |
| PostgreSQL (Read) | 5433 | postgres://haproxy:5433 |
| PgBouncer | 6432 | postgres://pgbouncer:6432 |
| HAProxy Stats | 8404 | http://localhost:8404/stats |
| Redis Master | 6379 | redis://redis-master:6379 |
| Redis Sentinel | 26379 | redis://sentinel:26379 |
| Traefik HTTP | 80 | http://localhost |
| Traefik HTTPS | 443 | https://localhost |
| Traefik Dashboard | 8080 | http://localhost:8080 |
| Prometheus | 9090 | http://localhost:9090 |
| Grafana | 3000 | http://localhost:3000 |
| Patroni API | 8008 | http://localhost:8008 |

## Environment Variables

19 required environment variables:
- PostgreSQL: 8 variables
- Redis: 2 variables
- Grafana: 3 variables
- WAL-G: 4 variables
- HAProxy: 1 variable
- Optional: 1 variable

See `.env.example` for complete list.

## Support

- Issues? Check [README.md](README.md) troubleshooting section
- Quick start? See [QUICKSTART.md](QUICKSTART.md)
- Overview? Read [SUMMARY.md](SUMMARY.md)

---

**Version**: 1.0
**Created**: 2024-01-15
**Status**: Production Ready ✓
