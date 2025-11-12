import { Elysia, t } from "elysia";
import { auth } from "../auth/service";

// 认证中间件
const requireAuth = async (request: Request) => {
  const session = await auth.api.getSession({ headers: request.headers });

  if (!session) {
    throw new Error("Unauthorized: Authentication required");
  }

  return session;
};

export const userPlugin = new Elysia({
  prefix: "/api/users",

  detail: {
    tags: ['Users'],
    description: 'User management operations',
  }
})
  // 获取用户列表
  .get("/", async ({ request, query }) => {
    // 验证认证
    await requireAuth(request);

    // TODO: 从数据库查询用户
    const page = query.page || 1;
    const limit = query.limit || 10;

    return {
      users: [],
      pagination: {
        page,
        limit,
        total: 0,
        totalPages: 0,
      }
    };
  }, {
    query: t.Object({
      page: t.Optional(t.Number({ minimum: 1, description: 'Page number' })),
      limit: t.Optional(t.Number({ minimum: 1, maximum: 100, description: 'Items per page' })),
    }),
    response: t.Object({
      users: t.Array(t.Object({
        id: t.String({ description: 'User ID' }),
        email: t.String({ format: 'email', description: 'User email' }),
        name: t.String({ description: 'User full name' }),
        emailVerified: t.Boolean({ description: 'Email verification status' }),
        createdAt: t.Date({ description: 'Account creation date' }),
      })),
      pagination: t.Object({
        page: t.Number({ description: 'Current page' }),
        limit: t.Number({ description: 'Items per page' }),
        total: t.Number({ description: 'Total items' }),
        totalPages: t.Number({ description: 'Total pages' }),
      }),
    }),
    detail: {
      summary: 'List all users',
      description: 'Returns a paginated list of users (requires authentication)',
      tags: ['Users'],
      security: [{ bearerAuth: [] }],
    }
  })

  // 获取单个用户
  .get("/:id", async ({ request, params }) => {
    await requireAuth(request);

    // TODO: 从数据库查询用户
    return {
      id: params.id,
      email: "user@example.com",
      name: "Example User",
      emailVerified: true,
      createdAt: new Date(),
      updatedAt: new Date(),
    };
  }, {
    params: t.Object({
      id: t.String({ description: 'User ID' }),
    }),
    response: t.Object({
      id: t.String({ description: 'User ID' }),
      email: t.String({ format: 'email', description: 'User email' }),
      name: t.String({ description: 'User full name' }),
      emailVerified: t.Boolean({ description: 'Email verification status' }),
      createdAt: t.Date({ description: 'Account creation date' }),
      updatedAt: t.Date({ description: 'Last update date' }),
    }),
    detail: {
      summary: 'Get user by ID',
      description: 'Returns detailed information about a specific user',
      tags: ['Users'],
      security: [{ bearerAuth: [] }],
    }
  })

  // 获取当前用户信息
  .get("/me", async ({ request }) => {
    const session = await requireAuth(request);

    return session.user;
  }, {
    response: t.Object({
      id: t.String({ description: 'User ID' }),
      email: t.String({ format: 'email', description: 'User email' }),
      name: t.String({ description: 'User full name' }),
      emailVerified: t.Boolean({ description: 'Email verification status' }),
      createdAt: t.Date({ description: 'Account creation date' }),
      updatedAt: t.Date({ description: 'Last update date' }),
    }),
    detail: {
      summary: 'Get current user',
      description: 'Returns information about the currently authenticated user',
      tags: ['Users'],
      security: [{ bearerAuth: [] }],
    }
  })

  // 更新用户信息
  .patch("/:id", async ({ request, params, body }) => {
    const session = await requireAuth(request);

    // 权限检查: 只能更新自己的信息
    if (session.user.id !== params.id) {
      throw new Error("Forbidden: You can only update your own profile");
    }

    // TODO: 更新数据库
    return {
      id: params.id,
      ...body,
      updatedAt: new Date(),
    };
  }, {
    params: t.Object({
      id: t.String({ description: 'User ID' }),
    }),
    body: t.Object({
      name: t.Optional(t.String({ minLength: 1, description: 'User full name' })),
      // 可以添加更多可更新字段
    }),
    response: t.Object({
      id: t.String(),
      name: t.Optional(t.String()),
      updatedAt: t.Date(),
    }),
    detail: {
      summary: 'Update user',
      description: 'Updates user information (users can only update their own profile)',
      tags: ['Users'],
      security: [{ bearerAuth: [] }],
    }
  })

  // 删除用户
  .delete("/:id", async ({ request, params }) => {
    const session = await requireAuth(request);

    // 权限检查: 只能删除自己的账号
    if (session.user.id !== params.id) {
      throw new Error("Forbidden: You can only delete your own account");
    }

    // TODO: 从数据库删除用户
    return {
      success: true,
      message: "User deleted successfully",
    };
  }, {
    params: t.Object({
      id: t.String({ description: 'User ID' }),
    }),
    response: t.Object({
      success: t.Boolean({ description: 'Operation status' }),
      message: t.String({ description: 'Success message' }),
    }),
    detail: {
      summary: 'Delete user',
      description: 'Permanently deletes a user account (users can only delete their own account)',
      tags: ['Users'],
      security: [{ bearerAuth: [] }],
    }
  });
