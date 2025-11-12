# =============================================
# Patroni Replica Node Dockerfile
# PostgreSQL 18 + Patroni 3.3 + WAL-G
# =============================================
FROM postgres:18-alpine

LABEL maintainer="Repair Team <dev@repair.com>"
LABEL description="PostgreSQL 18 Replica with Patroni and WAL-G for HA"

# Environment variables
ENV PATRONI_VERSION=3.3.0 \
    WALG_VERSION=3.0.0 \
    LANG=en_US.utf8 \
    PGDATA=/var/lib/postgresql/data

# Install dependencies
RUN set -ex \
    && apk add --no-cache \
        # Python and pip for Patroni
        python3 \
        py3-pip \
        py3-psycopg2 \
        # Build dependencies
        gcc \
        python3-dev \
        musl-dev \
        libpq-dev \
        # Runtime dependencies
        curl \
        bash \
        jq \
        ca-certificates \
        tzdata \
        # Process management
        supervisor \
    # Install Patroni
    && pip3 install --no-cache-dir --break-system-packages \
        patroni[etcd3]==${PATRONI_VERSION} \
        python-etcd \
    # Install WAL-G
    && curl -L https://github.com/wal-g/wal-g/releases/download/v${WALG_VERSION}/wal-g-pg-alpine-amd64.tar.gz \
        | tar -xz -C /usr/local/bin \
    && chmod +x /usr/local/bin/wal-g \
    # Clean up build dependencies
    && apk del gcc python3-dev musl-dev \
    && rm -rf /var/cache/apk/* \
    && rm -rf /root/.cache

# Create necessary directories
RUN mkdir -p \
    /var/lib/postgresql/data \
    /var/lib/postgresql/wal_archive \
    /etc/patroni \
    /var/log/patroni \
    && chown -R postgres:postgres \
        /var/lib/postgresql \
        /etc/patroni \
        /var/log/patroni

# Copy Patroni configuration
COPY patroni.yml /etc/patroni/patroni.yml
RUN chmod 600 /etc/patroni/patroni.yml \
    && chown postgres:postgres /etc/patroni/patroni.yml

# Copy entrypoint script
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

# Health check script
COPY healthcheck.sh /healthcheck.sh
RUN chmod +x /healthcheck.sh

# Expose PostgreSQL and Patroni REST API ports
EXPOSE 5432 8008

# Volume for data persistence
VOLUME ["/var/lib/postgresql/data", "/var/lib/postgresql/wal_archive"]

# Switch to postgres user
USER postgres

# Set entrypoint
ENTRYPOINT ["/entrypoint.sh"]

# Start Patroni
CMD ["patroni", "/etc/patroni/patroni.yml"]
