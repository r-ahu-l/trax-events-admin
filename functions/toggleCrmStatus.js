import { HttpsError } from "firebase-functions/v2/https";
import { createInternalCallable } from "./internalCallable.js";
import { FieldValue, getFirestore } from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";

export const toggleCrmStatus = createInternalCallable(async (request) => {
  const { auth, data } = request;

  if (!auth) {
    throw new HttpsError("unauthenticated", "Authentication required");
  }

  const db = getFirestore();

  try {
    const userDoc = await db.collection("users").doc(auth.uid).get();
    if (!userDoc.exists || userDoc.data()?.role !== "super_admin") {
      throw new HttpsError(
        "permission-denied",
        "Only super admins can enable or disable CRM for organisations"
      );
    }
  } catch (error) {
    if (error instanceof HttpsError) {
      throw error;
    }

    logger.error("Error checking CRM toggle permissions:", error);
    throw new HttpsError("internal", "Failed to verify permissions");
  }

  const organisationId = (data?.organisationId ?? "").toString().trim();
  const action = (data?.action ?? "").toString().trim().toLowerCase();

  if (!organisationId) {
    throw new HttpsError("invalid-argument", "organisationId is required");
  }

  if (!["enable", "disable"].includes(action)) {
    throw new HttpsError(
      "invalid-argument",
      "action must be either 'enable' or 'disable'"
    );
  }

  const isCrmDisabled = action === "disable";
  let organisationRef = db.collection("organisations").doc(organisationId);
  let organisationDoc = await organisationRef.get();

  if (!organisationDoc.exists) {
    const byField = await db
      .collection("organisations")
      .where("organisationId", "==", organisationId)
      .limit(1)
      .get();

    if (!byField.empty) {
      organisationRef = byField.docs[0].ref;
      organisationDoc = byField.docs[0];
    }
  }

  if (!organisationDoc.exists) {
    throw new HttpsError("not-found", "Organization not found");
  }

  await organisationRef.update({
    isCrmDisabled,
    modifiedAt: FieldValue.serverTimestamp(),
    modifiedDate: FieldValue.serverTimestamp(),
  });

  logger.info(
    `CRM ${isCrmDisabled ? "disabled" : "enabled"} for organisation ${organisationId}`
  );

  return {
    success: true,
    organisationId,
    isCrmDisabled,
    message: `CRM ${isCrmDisabled ? "disabled" : "enabled"} successfully.`,
  };
});
