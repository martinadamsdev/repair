import { Elysia, t } from "elysia";
import { requireAuth } from "./middleware";
import * as userService from "./service";

export const userPlugin = new Elysia({
  prefix: "/api/users",
  detail: {
    tags: ['Users'],
    description: 'User management operations',
  }
})
  // Get users list
  .get("/", async ({ request, query }) => {
    // Verify authentication
    await requireAuth(request);

    const result = await userService.listUsers({
      page: query.page,
      limit: query.limit,
    });

    return result;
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
        image: t.Optional(t.Nullable(t.String({ description: 'User avatar image URL' }))),
        createdAt: t.Date({ description: 'Account creation date' }),
        updatedAt: t.Date({ description: 'Last update date' }),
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

  // Get single user
  .get("/:id", async ({ request, params }) => {
    await requireAuth(request);

    const user = await userService.getUserById(params.id);
    return user;
  }, {
    params: t.Object({
      id: t.String({ description: 'User ID' }),
    }),
    response: t.Object({
      id: t.String({ description: 'User ID' }),
      email: t.String({ format: 'email', description: 'User email' }),
      name: t.String({ description: 'User full name' }),
      emailVerified: t.Boolean({ description: 'Email verification status' }),
      image: t.Optional(t.Nullable(t.String({ description: 'User avatar image URL' }))),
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

  // Get current user info
  .get("/me", async ({ request }) => {
    const session = await requireAuth(request);
    return session;
  }, {
    response: t.Object({
      id: t.String({ description: 'User ID' }),
      email: t.String({ format: 'email', description: 'User email' }),
      name: t.String({ description: 'User full name' }),
      emailVerified: t.Boolean({ description: 'Email verification status' }),
    }),
    detail: {
      summary: 'Get current user',
      description: 'Returns information about the currently authenticated user',
      tags: ['Users'],
      security: [{ bearerAuth: [] }],
    }
  })

  // Update user info
  .patch("/:id", async ({ request, params, body }) => {
    const session = await requireAuth(request);

    // Permission check: can only update own profile
    if (session.id !== params.id) {
      throw new Error("Forbidden: You can only update your own profile");
    }

    const updatedUser = await userService.updateUser(params.id, body);
    return updatedUser;
  }, {
    params: t.Object({
      id: t.String({ description: 'User ID' }),
    }),
    body: t.Object({
      name: t.Optional(t.String({ minLength: 1, description: 'User full name' })),
    }),
    response: t.Object({
      id: t.String({ description: 'User ID' }),
      email: t.String({ format: 'email', description: 'User email' }),
      name: t.String({ description: 'User full name' }),
      emailVerified: t.Boolean({ description: 'Email verification status' }),
      image: t.Optional(t.Nullable(t.String({ description: 'User avatar image URL' }))),
      createdAt: t.Date({ description: 'Account creation date' }),
      updatedAt: t.Date({ description: 'Last update date' }),
    }),
    detail: {
      summary: 'Update user',
      description: 'Updates user information (users can only update their own profile)',
      tags: ['Users'],
      security: [{ bearerAuth: [] }],
    }
  })

  // Delete user
  .delete("/:id", async ({ request, params }) => {
    const session = await requireAuth(request);

    // Permission check: can only delete own account
    if (session.id !== params.id) {
      throw new Error("Forbidden: You can only delete your own account");
    }

    const result = await userService.deleteUser(params.id);
    return result;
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
