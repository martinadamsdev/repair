import { Elysia } from "elysia";
import { openapi } from "@elysiajs/openapi";
import { cors } from "@elysiajs/cors";
import { authPlugin } from "./modules/auth";
import { testConnection } from "./database";

const PORT = process.env.AUTH_SERVICE_PORT || 3001;

const app = new Elysia()
  // CORS configuration
  .use(
    cors({
      origin: true, // Allow all origins in development
      credentials: true,
    })
  )

  // OpenAPI documentation with Scalar UI
  .use(
    openapi({
      // 使用 Scalar UI (现代化、美观的文档界面)
      provider: 'scalar',

      // 文档访问路径
      path: '/openapi',

      // OpenAPI 文档配置
      documentation: {
        info: {
          title: 'Auth Service API',
          version: '1.0.0',
          description: 'Authentication and authorization microservice using Better Auth',
          contact: {
            name: 'API Support',
            email: 'support@example.com',
          },
          license: {
            name: 'MIT',
            url: 'https://opensource.org/licenses/MIT',
          },
        },

        // 服务器配置
        servers: [
          {
            url: 'http://localhost:3001',
            description: 'Development server',
          },
          {
            url: 'https://auth.example.com',
            description: 'Production server',
          },
        ],

        // 认证配置
        components: {
          securitySchemes: {
            bearerAuth: {
              type: 'http',
              scheme: 'bearer',
              bearerFormat: 'JWT',
              description: 'Enter your Bearer token from Better Auth',
            },
            cookieAuth: {
              type: 'apiKey',
              in: 'cookie',
              name: 'better-auth.session_token',
              description: 'Session cookie automatically set by Better Auth',
            },
          },
        },

        // 标签分组
        tags: [
          {
            name: 'Health',
            description: 'Health check endpoints',
          },
          {
            name: 'Authentication',
            description: 'Authentication and authorization (powered by Better Auth)',
          },
        ],
      },

      // Scalar UI 自定义配置
      scalarConfig: {
        theme: 'purple',
        darkMode: true,
      },
    })
  )

  // Health check
  .get("/health", () => ({
    status: "ok",
    service: "auth-service",
    timestamp: new Date().toISOString(),
  }), {
    detail: {
      summary: "Health check",
      description: "Returns the health status of the auth service",
      tags: ["Health"],
    }
  })

  // Mount auth module
  .use(authPlugin)

  // Global error handler
  .onError(({ code, error, set }) => {
    console.error(`[Error] ${code}:`, error);

    if (code === 'NOT_FOUND') {
      set.status = 404;
      return {
        error: 'Not Found',
        message: 'The requested resource was not found',
      };
    }

    if (code === 'VALIDATION') {
      set.status = 400;
      return {
        error: 'Validation Error',
        message: error.message,
      };
    }

    set.status = 500;
    return {
      error: 'Internal Server Error',
      message: process.env.NODE_ENV === 'production'
        ? 'An unexpected error occurred'
        : error.message,
    };
  })

  .listen(PORT);

// Startup message and database connection test
console.log(`
╔════════════════════════════════════════════════════════════╗
║                                                            ║
║  🔐 Auth Service Running                                   ║
║                                                            ║
║  🌐 API URL:    http://localhost:${PORT}                      ║
║  📚 API Docs:   http://localhost:${PORT}/openapi             ║
║  📄 OpenAPI:    http://localhost:${PORT}/openapi/json        ║
║  💚 Health:     http://localhost:${PORT}/health              ║
║                                                            ║
╚════════════════════════════════════════════════════════════╝
`);

// Test database connection
testConnection();

// Graceful shutdown
process.on('SIGTERM', () => {
  console.log('SIGTERM signal received: closing HTTP server');
  app.server?.stop();
  process.exit(0);
});

process.on('SIGINT', () => {
  console.log('SIGINT signal received: closing HTTP server');
  app.server?.stop();
  process.exit(0);
});

export default app;
