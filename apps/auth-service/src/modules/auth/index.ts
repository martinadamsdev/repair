import { Elysia, t } from "elysia";
import { auth } from "./service";

export const authPlugin = new Elysia({
  prefix: "/api/auth",

  detail: {
    tags: ['Authentication'],
    description: 'Authentication and authorization endpoints',
  }
})
  // Better Auth 处理所有认证路由
  .all("/*", async ({ request }) => {
    return auth.handler(request);
  }, {
    detail: {
      summary: 'Better Auth endpoints',
      description: 'Handles all authentication requests including sign-up, sign-in, sign-out, password reset, email verification, etc.',
      tags: ['Authentication'],
    }
  })

  // 获取当前会话
  .get("/session", async ({ request }) => {
    const session = await auth.api.getSession({
      headers: request.headers
    });

    if (!session) {
      return { user: null, session: null };
    }

    return session;
  }, {
    response: t.Object({
      user: t.Nullable(t.Object({
        id: t.String({ description: 'User ID' }),
        email: t.String({ description: 'User email address' }),
        name: t.String({ description: 'User name' }),
        emailVerified: t.Boolean({ description: 'Email verification status' }),
        createdAt: t.Date({ description: 'Account creation timestamp' }),
        updatedAt: t.Date({ description: 'Last update timestamp' }),
      })),
      session: t.Nullable(t.Object({
        id: t.String({ description: 'Session ID' }),
        userId: t.String({ description: 'Associated user ID' }),
        expiresAt: t.Date({ description: 'Session expiration time' }),
        token: t.String({ description: 'Session token' }),
      })),
    }, {
      description: 'Current user session information'
    }),
    detail: {
      summary: 'Get current session',
      description: 'Returns the authenticated user session or null if not authenticated',
      tags: ['Authentication'],
      security: [
        { bearerAuth: [] },
        { cookieAuth: [] },
      ],
    }
  });
