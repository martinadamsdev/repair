# ============================================================================
# HAProxy Dockerfile - PostgreSQL Load Balancer
# ============================================================================
# Purpose: Build HAProxy image with health checks and monitoring
# Base: Official HAProxy 2.9 Alpine image (lightweight and secure)
# ============================================================================

FROM haproxy:2.9-alpine

# Install runtime dependencies
RUN apk add --no-cache \
    curl \
    bash \
    postgresql-client \
    ca-certificates

# Create HAProxy user and directories
RUN mkdir -p /var/lib/haproxy && \
    chown -R haproxy:haproxy /var/lib/haproxy

# Copy HAProxy configuration
COPY haproxy.cfg /usr/local/etc/haproxy/haproxy.cfg

# Validate configuration on build
RUN haproxy -c -f /usr/local/etc/haproxy/haproxy.cfg

# Health check script
COPY <<'EOF' /usr/local/bin/health-check.sh
#!/bin/bash
# HAProxy health check
curl -f http://localhost:8404/stats || exit 1
EOF

RUN chmod +x /usr/local/bin/health-check.sh

# Expose ports
# 5432: PostgreSQL proxy
# 5433: Read-only replicas
# 8404: Stats/monitoring
EXPOSE 5432 5433 8404

# Health check
HEALTHCHECK --interval=10s --timeout=5s --start-period=10s --retries=3 \
    CMD /usr/local/bin/health-check.sh

# Run as haproxy user
USER haproxy

# Start HAProxy
CMD ["haproxy", "-f", "/usr/local/etc/haproxy/haproxy.cfg"]
