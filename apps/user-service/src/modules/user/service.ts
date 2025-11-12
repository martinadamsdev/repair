import { db } from "../../database";
import { user } from "../../database/schema";
import { eq } from "drizzle-orm";

/**
 * User Service
 * Handles all business logic for user operations
 */

export interface UserListParams {
  page?: number;
  limit?: number;
}

export interface UserUpdateData {
  name?: string;
}

/**
 * Get paginated list of users
 */
export async function listUsers(params: UserListParams = {}) {
  const page = params.page || 1;
  const limit = params.limit || 10;
  const offset = (page - 1) * limit;

  const users = await db.query.user.findMany({
    limit,
    offset,
    orderBy: (user, { desc }) => [desc(user.createdAt)],
  });

  // Get total count for pagination
  const totalResult = await db.$count(user);
  const total = totalResult || 0;
  const totalPages = Math.ceil(total / limit);

  return {
    users,
    pagination: {
      page,
      limit,
      total,
      totalPages,
    },
  };
}

/**
 * Get user by ID
 */
export async function getUserById(userId: string) {
  const userRecord = await db.query.user.findFirst({
    where: eq(user.id, userId),
  });

  if (!userRecord) {
    throw new Error("User not found");
  }

  return userRecord;
}

/**
 * Update user information
 */
export async function updateUser(userId: string, data: UserUpdateData) {
  const [updatedUser] = await db
    .update(user)
    .set({
      ...data,
      updatedAt: new Date(),
    })
    .where(eq(user.id, userId))
    .returning();

  if (!updatedUser) {
    throw new Error("User not found");
  }

  return updatedUser;
}

/**
 * Delete user
 */
export async function deleteUser(userId: string) {
  const [deletedUser] = await db
    .delete(user)
    .where(eq(user.id, userId))
    .returning();

  if (!deletedUser) {
    throw new Error("User not found");
  }

  return { success: true, message: "User deleted successfully" };
}
