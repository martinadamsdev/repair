# ============================================================================
# PgBouncer Dockerfile - PostgreSQL Connection Pooler
# ============================================================================
# Purpose: Build PgBouncer image with optimal connection pooling
# Base: Official PgBouncer Alpine image
# ============================================================================

FROM pgbouncer/pgbouncer:1.21.0

# Install runtime dependencies
USER root
RUN apk add --no-cache \
    bash \
    curl \
    postgresql-client \
    ca-certificates

# Create directories
RUN mkdir -p /etc/pgbouncer /var/log/pgbouncer && \
    chown -R pgbouncer:pgbouncer /etc/pgbouncer /var/log/pgbouncer

# Copy configuration files
COPY pgbouncer.ini /etc/pgbouncer/pgbouncer.ini
COPY userlist.txt /etc/pgbouncer/userlist.txt

# Set correct permissions
RUN chmod 644 /etc/pgbouncer/pgbouncer.ini && \
    chmod 600 /etc/pgbouncer/userlist.txt && \
    chown pgbouncer:pgbouncer /etc/pgbouncer/*

# Health check script
COPY <<'EOF' /usr/local/bin/health-check.sh
#!/bin/bash
# PgBouncer health check via admin console
psql -h localhost -p 6432 -U pgbouncer pgbouncer -c "SHOW POOLS;" > /dev/null 2>&1 || exit 1
EOF

RUN chmod +x /usr/local/bin/health-check.sh

# Expose PgBouncer port
EXPOSE 6432

# Health check
HEALTHCHECK --interval=10s --timeout=5s --start-period=10s --retries=3 \
    CMD /usr/local/bin/health-check.sh

# Switch back to pgbouncer user
USER pgbouncer

# Start PgBouncer
CMD ["pgbouncer", "/etc/pgbouncer/pgbouncer.ini"]
