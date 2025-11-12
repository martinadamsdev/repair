# ============================================================================
# WAL-G Dockerfile - PostgreSQL Backup & Recovery
# ============================================================================
# Purpose: Build PostgreSQL image with WAL-G for continuous archiving
# Base: Official PostgreSQL 18 image
# ============================================================================

FROM postgres:18-alpine

# Install WAL-G and dependencies
RUN apk add --no-cache \
    wget \
    curl \
    bash \
    ca-certificates \
    openssl \
    go \
    git \
    make

# Build WAL-G from source
RUN wget -O /tmp/wal-g.tar.gz \
    https://github.com/wal-g/wal-g/releases/download/v2.0.1/wal-g-pg-ubuntu-20.04-amd64.tar.gz && \
    tar -xvzf /tmp/wal-g.tar.gz -C /usr/local/bin/ && \
    rm /tmp/wal-g.tar.gz && \
    chmod +x /usr/local/bin/wal-g

# Or build from source (alternative):
# RUN git clone https://github.com/wal-g/wal-g.git /tmp/wal-g && \
#     cd /tmp/wal-g && \
#     make install && \
#     make pg_install && \
#     rm -rf /tmp/wal-g

# Create WAL-G directories
RUN mkdir -p /var/lib/postgresql/wal-g /var/log/wal-g && \
    chown -R postgres:postgres /var/lib/postgresql/wal-g /var/log/wal-g

# Copy WAL-G configuration
COPY walg.json /var/lib/postgresql/.walg.json
RUN chown postgres:postgres /var/lib/postgresql/.walg.json && \
    chmod 600 /var/lib/postgresql/.walg.json

# Copy backup scripts
COPY scripts/backup.sh /usr/local/bin/backup.sh
COPY scripts/restore.sh /usr/local/bin/restore.sh
COPY scripts/archive-push.sh /usr/local/bin/archive-push.sh
COPY scripts/archive-get.sh /usr/local/bin/archive-get.sh

RUN chmod +x /usr/local/bin/*.sh && \
    chown postgres:postgres /usr/local/bin/backup.sh /usr/local/bin/restore.sh \
    /usr/local/bin/archive-push.sh /usr/local/bin/archive-get.sh

# Copy cron job for automated backups
COPY cron/backup.cron /etc/cron.d/wal-g-backup
RUN chmod 0644 /etc/cron.d/wal-g-backup && \
    crontab -u postgres /etc/cron.d/wal-g-backup

# Install cron
RUN apk add --no-cache dcron

# Custom entrypoint for WAL-G integration
COPY <<'EOF' /usr/local/bin/docker-entrypoint-walg.sh
#!/bin/bash
set -e

# Start cron daemon
crond -b

# Run original PostgreSQL entrypoint
exec docker-entrypoint.sh "$@"
EOF

RUN chmod +x /usr/local/bin/docker-entrypoint-walg.sh

# Health check
HEALTHCHECK --interval=30s --timeout=5s --start-period=30s --retries=3 \
    CMD pg_isready -U postgres || exit 1

# Use custom entrypoint
ENTRYPOINT ["/usr/local/bin/docker-entrypoint-walg.sh"]

# Default command
CMD ["postgres"]
