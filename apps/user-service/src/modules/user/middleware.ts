import { Context } from "elysia";

/**
 * JWT Authentication Middleware
 * Verifies the Bearer token from the Authorization header
 * In a production environment, this should verify JWT tokens issued by the auth-service
 */
export async function requireAuth(request: Request) {
  const authHeader = request.headers.get("authorization");

  if (!authHeader || !authHeader.startsWith("Bearer ")) {
    throw new Error("Unauthorized: Missing or invalid authorization header");
  }

  const token = authHeader.substring(7); // Remove 'Bearer ' prefix

  if (!token) {
    throw new Error("Unauthorized: Token is required");
  }

  // TODO: Implement JWT verification with the auth-service's public key
  // For now, we'll return a mock user object
  // In production, decode and verify the JWT token here

  try {
    // Placeholder for JWT verification
    // const decoded = await verifyJWT(token);
    // return decoded.user;

    // Mock user for development
    return {
      id: "user-123",
      email: "user@example.com",
      name: "Example User",
      emailVerified: true,
    };
  } catch (error) {
    throw new Error("Unauthorized: Invalid token");
  }
}
