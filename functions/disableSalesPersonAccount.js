import { HttpsError } from "firebase-functions/v2/https";
import { createInternalCallable } from "./internalCallable.js";
import { getAuth } from "firebase-admin/auth";
import { getFirestore, FieldValue } from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";

/**
 * Cloud function to disable a sales person account
 * Disables both Firebase Auth user and marks Firestore document as disabled
 * 
 * Expected request data:
 * - salesPersonId: string (required) - The user ID to disable
 * 
 * Returns:
 * - success: boolean
 * - message: Success message
 * - salesPersonId: The disabled user ID
 */
export const disableSalesPersonAccount = createInternalCallable(async (request) => {
  const { auth, data } = request;

  // Security: Only super admins can disable sales person accounts
  if (!auth) {
    throw new HttpsError("unauthenticated", "Authentication required");
  }

  try {
    const db = getFirestore();
    const userDoc = await db.collection("users").doc(auth.uid).get();

    if (!userDoc.exists || userDoc.data()?.role !== "super_admin") {
      throw new HttpsError(
        "permission-denied",
        "Only super admins can disable sales person accounts"
      );
    }
  } catch (error) {
    logger.error("Error checking admin permissions:", error);
    throw new HttpsError("internal", "Failed to verify permissions");
  }

  // Validate input
  const { salesPersonId } = data;

  if (!salesPersonId || typeof salesPersonId !== "string") {
    throw new HttpsError("invalid-argument", "Valid salesPersonId is required");
  }

  try {
    const authService = getAuth();
    const db = getFirestore();

    // Step 1: Get the sales person document from Firestore
    logger.info(`Fetching sales person document: ${salesPersonId}`);
    const salesPersonDoc = await db.collection("users").doc(salesPersonId).get();

    if (!salesPersonDoc.exists) {
      throw new HttpsError(
        "not-found",
        `Sales person not found with ID: ${salesPersonId}`
      );
    }

    const salesPersonData = salesPersonDoc.data();

    // Verify this is a sales person
    if (salesPersonData.role !== "sales_person") {
      throw new HttpsError(
        "invalid-argument",
        "User is not a sales person"
      );
    }

    // Prevent disabling already disabled accounts
    if (salesPersonData.isDisabled === true) {
      logger.info(`Sales person ${salesPersonId} is already disabled`);
      return {
        success: true,
        message: "Sales person is already disabled",
        salesPersonId,
      };
    }

    const email = salesPersonData.email;

    if (!email) {
      throw new HttpsError(
        "invalid-argument",
        "Sales person email not found in Firestore"
      );
    }

    // Step 2: Get the Firebase Auth user by email
    logger.info(`Looking up Firebase Auth user with email: ${email}`);
    let authUser;
    try {
      authUser = await authService.getUserByEmail(email);
    } catch (authError) {
      // If user doesn't exist in Auth, that's okay - just log and continue
      if (authError.code === "auth/user-not-found") {
        logger.warn(`No Firebase Auth user found for email: ${email}`);
        authUser = null;
      } else {
        throw authError;
      }
    }

    // Step 3: Disable the Firebase Auth account if it exists
    if (authUser) {
      logger.info(`Disabling Firebase Auth user: ${authUser.uid}`);
      await authService.updateUser(authUser.uid, {
        disabled: true,
      });
      logger.info(`Firebase Auth user disabled: ${authUser.uid}`);
    }

    // Step 4: Update Firestore document to mark as disabled
    logger.info(`Marking Firestore document as disabled: ${salesPersonId}`);
    await db.collection("users").doc(salesPersonId).update({
      isDisabled: true,
      modifiedAt: FieldValue.serverTimestamp(),
    });

    logger.info(`Sales person successfully disabled: ${salesPersonId}`);

    return {
      success: true,
      message: "Sales person disabled successfully",
      salesPersonId,
      authDisabled: !!authUser,
    };
  } catch (error) {
    logger.error("Error disabling sales person:", error);

    // Re-throw HttpsErrors as-is
    if (error instanceof HttpsError) {
      throw error;
    }

    // Handle specific Firebase Auth errors
    if (error.code === "auth/user-not-found") {
      throw new HttpsError(
        "not-found",
        "Firebase Auth user not found"
      );
    }

    if (error.code === "auth/invalid-email") {
      throw new HttpsError(
        "invalid-argument",
        "Invalid email address"
      );
    }

    // Generic error
    throw new HttpsError(
      "internal",
      `Failed to disable sales person: ${error.message}`
    );
  }
});
