import { Elysia } from "elysia";
import { openapi } from '@elysiajs/openapi';
import { cors } from '@elysiajs/cors';
import { userPlugin } from "./modules/user";
import { testConnection } from "./database";

const PORT = process.env.USER_SERVICE_PORT || 3002;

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
      // Use Scalar UI (modern, beautiful documentation interface)
      provider: 'scalar',

      // Documentation access path
      path: '/openapi',

      // OpenAPI documentation configuration
      documentation: {
        info: {
          title: 'User Service API',
          version: '1.0.0',
          description: 'User management microservice - handles user CRUD operations',
        },
        servers: [
          {
            url: `http://localhost:${PORT}`,
            description: 'Development server',
          },
        ],
        components: {
          securitySchemes: {
            bearerAuth: {
              type: 'http',
              scheme: 'bearer',
              bearerFormat: 'JWT',
              description: 'JWT token from Auth Service',
            },
          },
        },
        tags: [
          {
            name: 'Users',
            description: 'User management operations',
          },
          {
            name: 'General',
            description: 'General service endpoints',
          },
        ],
      },

      // Scalar UI custom configuration
      scalarConfig: {
        theme: 'purple',
        darkMode: true,
      },
    })
  )
  // Register user module
  .use(userPlugin)

  // Root path
  .get("/", () => ({
    service: "user-service",
    version: "1.0.0",
    status: "running",
    docs: "/openapi",
  }), {
    detail: {
      tags: ['General'],
      summary: 'Service info',
      description: 'Returns service information',
    }
  })

  // Health check
  .get("/health", async () => {
    const dbHealthy = await testConnection();

    return {
      service: "user-service",
      status: dbHealthy ? "healthy" : "unhealthy",
      timestamp: new Date().toISOString(),
      database: dbHealthy ? "connected" : "disconnected",
    };
  }, {
    detail: {
      tags: ['General'],
      summary: 'Health check',
      description: 'Returns service health status including database connection',
    }
  })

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

  // Start server
  .listen(PORT);

console.log(`
╔════════════════════════════════════════════════════════════╗
║                                                            ║
║  👤 User Service Running                                   ║
║                                                            ║
║  🌐 Service URL:  http://localhost:${PORT}                     ║
║  📚 API Docs:     http://localhost:${PORT}/openapi            ║
║  💚 Health:       http://localhost:${PORT}/health             ║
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
