import { HttpsError } from "firebase-functions/v2/https";
import { createInternalCallable } from "./internalCallable.js";
import { getAuth } from "firebase-admin/auth";
import { getFirestore, FieldValue } from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";

/**
 * Cloud function to block/unblock organizations or events
 * 
 * When blocking an organization:
 * - Sets isDisabled = true on the organization document
 * - Disables all users (host/admin roles) in that organization in Firestore
 * - Disables those users in Firebase Auth
 * 
 * When blocking an event:
 * - Sets isDisabled = true on the event document
 * 
 * Expected request data:
 * - targetType: string (required) - 'organization' or 'event'
 * - targetId: string (required) - The ID of the organization or event
 * - action: string (required) - 'block' or 'unblock'
 * 
 * Returns:
 * - success: boolean
 * - message: string
 * - affectedUsers: number (for organizations only)
 */
export const toggleBlockStatus = createInternalCallable(async (request) => {
  const { auth, data } = request;

  // Security: Only super admins can block/unblock
  if (!auth) {
    throw new HttpsError("unauthenticated", "Authentication required");
  }

  try {
    const db = getFirestore();
    const userDoc = await db.collection("users").doc(auth.uid).get();

    if (!userDoc.exists || userDoc.data()?.role !== "super_admin") {
      throw new HttpsError(
        "permission-denied",
        "Only super admins can block/unblock organizations and events"
      );
    }
  } catch (error) {
    logger.error("Error checking admin permissions:", error);
    throw new HttpsError("internal", "Failed to verify permissions");
  }

  // Validate input
  const { targetType, targetId, action } = data;

  if (!targetType || !["organization", "event"].includes(targetType)) {
    throw new HttpsError(
      "invalid-argument",
      "Valid targetType is required ('organization' or 'event')"
    );
  }

  if (!targetId || typeof targetId !== "string") {
    throw new HttpsError("invalid-argument", "Valid targetId is required");
  }

  if (!action || !["block", "unblock"].includes(action)) {
    throw new HttpsError(
      "invalid-argument",
      "Valid action is required ('block' or 'unblock')"
    );
  }

  const isBlocking = action === "block";
  const db = getFirestore();
  const authService = getAuth();

  try {
    if (targetType === "organization") {
      return await handleOrganizationBlock(
        db,
        authService,
        targetId,
        isBlocking
      );
    } else {
      return await handleEventBlock(db, targetId, isBlocking);
    }
  } catch (error) {
    logger.error(`Error ${action}ing ${targetType}:`, error);
    throw new HttpsError(
      "internal",
      `Failed to ${action} ${targetType}: ${error.message}`
    );
  }
});

/**
 * Handle blocking/unblocking an organization
 * Cascades to all users with host/admin roles in the organization
 */
async function handleOrganizationBlock(db, authService, organisationId, isBlocking) {
  const actionText = isBlocking ? "blocking" : "unblocking";
  logger.info(`${actionText} organization: ${organisationId}`);

  // Step 1: Verify organization exists
  const orgDoc = await db.collection("organisations").doc(organisationId).get();
  
  if (!orgDoc.exists) {
    throw new HttpsError("not-found", "Organization not found");
  }

  // Step 2: Update organization status
  await db.collection("organisations").doc(organisationId).update({
    isDisabled: isBlocking,
    modifiedAt: FieldValue.serverTimestamp(),
  });

  logger.info(`Organization ${organisationId} ${actionText} status updated`);

  // Step 3: Find all users in this organization with host/admin roles
  const usersSnapshot = await db
    .collection("users")
    .where("organisationId", "==", organisationId)
    .get();

  let affectedUsersCount = 0;
  const updatePromises = [];

  for (const userDoc of usersSnapshot.docs) {
    const userData = userDoc.data();
    const userId = userDoc.id;
    const userRole = userData.role;

    // Only affect host and admin roles
    if (userRole === "host" || userRole === "admin") {
      affectedUsersCount++;

      // Update Firestore user document
      const firestoreUpdate = db.collection("users").doc(userId).update({
        isDisabled: isBlocking,
        modifiedAt: FieldValue.serverTimestamp(),
      });
      updatePromises.push(firestoreUpdate);

      // Update Firebase Auth user
      const authUpdate = authService.updateUser(userId, {
        disabled: isBlocking,
      }).catch((error) => {
        // Log auth errors but don't fail the whole operation
        logger.warn(`Failed to ${actionText} user ${userId} in Auth:`, error);
      });
      updatePromises.push(authUpdate);

      logger.info(`${actionText} user ${userId} (${userRole})`);
    }
  }

  // Wait for all updates to complete
  await Promise.all(updatePromises);

  logger.info(
    `Successfully ${isBlocking ? "blocked" : "unblocked"} organization ${organisationId} and ${affectedUsersCount} users`
  );

  return {
    success: true,
    message: `Organization ${isBlocking ? "blocked" : "unblocked"} successfully. ${affectedUsersCount} user(s) affected.`,
    affectedUsers: affectedUsersCount,
  };
}

/**
 * Handle blocking/unblocking an event
 * Only updates the event document
 */
async function handleEventBlock(db, eventId, isBlocking) {
  const actionText = isBlocking ? "blocking" : "unblocking";
  logger.info(`${actionText} event: ${eventId}`);

  // Step 1: Verify event exists
  const eventDoc = await db.collection("events").doc(eventId).get();
  
  if (!eventDoc.exists) {
    throw new HttpsError("not-found", "Event not found");
  }

  // Step 2: Update event status
  await db.collection("events").doc(eventId).update({
    isDisabled: isBlocking,
    modifiedAt: FieldValue.serverTimestamp(),
  });

  logger.info(`Event ${eventId} ${actionText} status updated`);

  return {
    success: true,
    message: `Event ${isBlocking ? "blocked" : "unblocked"} successfully.`,
    affectedUsers: 0,
  };
}
