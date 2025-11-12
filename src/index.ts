/**
 * Legacy Monolithic Application Entry Point
 *
 * This file has been deprecated in favor of the microservices architecture.
 * Please use the individual services in the apps/ directory:
 *
 * - apps/auth-service    (Port 3001) - Authentication & Authorization
 * - apps/user-service    (Port 3002) - User Management
 * - apps/order-service   (Port 3003) - Order Management
 * - apps/payment-service (Port 3004) - Payment Processing
 * - apps/message-service (Port 3005) - Notifications & Messaging
 *
 * To start all microservices:
 *   nx run-many -t serve --parallel=5
 *
 * To start a specific service:
 *   nx serve auth-service
 *
 * API Gateway (Traefik) will be used in production to route requests.
 */

import { Elysia } from "elysia";

const PORT = 3000;

const app = new Elysia()
  .get("/", () => ({
    message: "🔄 This monolithic application has been migrated to microservices",
    architecture: "Microservices",
    services: {
      auth: {
        port: 3001,
        url: "http://localhost:3001",
        docs: "http://localhost:3001/openapi",
        description: "Authentication & Authorization (Better Auth)",
      },
      user: {
        port: 3002,
        url: "http://localhost:3002",
        docs: "http://localhost:3002/openapi",
        description: "User Management",
      },
      order: {
        port: 3003,
        url: "http://localhost:3003",
        docs: "http://localhost:3003/openapi",
        description: "Order Management & Shopping Cart",
      },
      payment: {
        port: 3004,
        url: "http://localhost:3004",
        docs: "http://localhost:3004/openapi",
        description: "Payment Processing",
      },
      message: {
        port: 3005,
        url: "http://localhost:3005",
        docs: "http://localhost:3005/openapi",
        description: "Notifications & Messaging",
      },
    },
    commands: {
      startAll: "nx run-many -t serve --parallel=5",
      startOne: "nx serve <service-name>",
      build: "nx run-many -t build",
      test: "nx run-many -t test",
    },
  }))

  .get("/health", () => ({
    status: "deprecated",
    message: "This monolithic app is deprecated. Use microservices instead.",
    timestamp: new Date().toISOString(),
  }))

  .listen(PORT);

console.log(`
╔════════════════════════════════════════════════════════════╗
║                                                            ║
║  ⚠️  DEPRECATED MONOLITH                                   ║
║                                                            ║
║  This application has been migrated to microservices.      ║
║  Please use the services in apps/ directory instead.       ║
║                                                            ║
║  📋 Service Info:  http://localhost:${PORT}                     ║
║                                                            ║
║  🚀 Start all services:                                    ║
║     nx run-many -t serve --parallel=5                      ║
║                                                            ║
╚════════════════════════════════════════════════════════════╝
`);
