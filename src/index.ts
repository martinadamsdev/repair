import { Elysia } from "elysia";
import { openapi } from '@elysiajs/openapi';
import { authPlugin } from "./modules/auth";
import { userPlugin } from "./modules/user";
import { testConnection } from "./database";

const app = new Elysia()
  .use(
    openapi({
      // 使用 Scalar UI (现代化、美观的文档界面)
      provider: 'scalar',

      // 文档访问路径
      path: '/openapi',

      // OpenAPI 文档配置
      documentation: {
        info: {
          title: 'Repair API Documentation',
          version: '1.0.0',
          description: 'REST API built with Elysia, Better Auth, Drizzle ORM, and PostgreSQL',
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
            url: 'http://localhost:3000',
            description: 'Development server',
          },
          {
            url: 'https://api.example.com',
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
              name: 'auth_session',
              description: 'Session cookie automatically set by Better Auth',
            },
          },
        },

        // 标签分组
        tags: [
          {
            name: 'General',
            description: 'General endpoints',
          },
          {
            name: 'Authentication',
            description: 'Authentication and authorization (powered by Better Auth)',
          },
          {
            name: 'Users',
            description: 'User management operations',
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
  // 注册认证模块
  .use(authPlugin)

  // 注册用户模块
  .use(userPlugin)

  // 根路径
  .get("/", () => ({
    message: "🦊 Welcome to Repair API",
    version: "1.0.0",
    docs: "/openapi",
  }), {
    detail: {
      tags: ['General'],
      summary: 'API welcome message',
      description: 'Returns welcome message and API information',
    }
  })

  // 健康检查
  .get("/health", async () => {
    const dbHealthy = await testConnection();

    return {
      status: dbHealthy ? "healthy" : "unhealthy",
      timestamp: new Date().toISOString(),
      database: dbHealthy ? "connected" : "disconnected",
    };
  }, {
    detail: {
      tags: ['General'],
      summary: 'Health check',
      description: 'Returns API health status including database connection',
    }
  })

  // 启动服务器
  .listen(3000);

console.log(`
╔════════════════════════════════════════════════════════════╗
║                                                            ║
║  🦊 Elysia Server Running                                  ║
║                                                            ║
║  🌐 API URL:    http://localhost:3000                      ║
║  📚 API Docs:   http://localhost:3000/openapi             ║
║  📄 OpenAPI:    http://localhost:3000/openapi/json        ║
║  💚 Health:     http://localhost:3000/health              ║
║                                                            ║
╚════════════════════════════════════════════════════════════╝
`);

// 测试数据库连接
testConnection();
