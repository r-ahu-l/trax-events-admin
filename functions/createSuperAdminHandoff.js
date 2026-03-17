import { createHash, randomBytes } from "node:crypto";
import { FieldValue, Timestamp, getFirestore } from "firebase-admin/firestore";
import { HttpsError } from "firebase-functions/v2/https";
import * as logger from "firebase-functions/logger";
import { createInternalCallable } from "./internalCallable.js";

const HANDOFF_COLLECTION = "superAdminHandoffs";
const HANDOFF_LOGIN_PATH = "/superadmin-login";
const HANDOFF_TTL_MS = 5 * 60 * 1000;
const DEFAULT_MAIN_APP_BASE_URL = "https://trax-event.app";
const ALLOWED_HANDOFF_ROLES = new Set(["super_admin", "sales_person"]);

function safeStr(value) {
  return (value ?? "").toString().trim();
}

function normalizeRole(rawRole) {
  const normalized = safeStr(rawRole).toLowerCase().replace(/[\s-]/g, "_");
  if (normalized === "superadmin") return "super_admin";
  if (normalized === "salesperson") return "sales_person";
  return normalized;
}

function hashCode(code) {
  return createHash("sha256").update(code).digest("hex");
}

function generateOpaqueCode() {
  return randomBytes(32).toString("base64url");
}

function resolveMainAppBaseUrl() {
  return (
    safeStr(process.env.MAIN_APP_BASE_URL) ||
    safeStr(process.env.APP_BASE_URL) ||
    DEFAULT_MAIN_APP_BASE_URL
  );
}

function buildRedirect(code) {
  const redirectPath = `${HANDOFF_LOGIN_PATH}?code=${encodeURIComponent(code)}`;

  try {
    const redirectUrl = new URL(
      redirectPath,
      `${resolveMainAppBaseUrl()}/`
    ).toString();
    return { redirectPath, redirectUrl };
  } catch (error) {
    throw new HttpsError(
      "failed-precondition",
      "Main app base URL is invalid"
    );
  }
}

async function findUserDocByUidOrEmail(db, uid, email) {
  const safeUid = safeStr(uid);
  const safeEmail = safeStr(email).toLowerCase();

  if (safeUid) {
    const byDoc = await db.collection("users").doc(safeUid).get();
    if (byDoc.exists) return byDoc;

    const byUserId = await db
      .collection("users")
      .where("userId", "==", safeUid)
      .limit(1)
      .get();
    if (!byUserId.empty) return byUserId.docs[0];
  }

  if (safeEmail) {
    const byEmail = await db
      .collection("users")
      .where("email", "==", safeEmail)
      .limit(1)
      .get();
    if (!byEmail.empty) return byEmail.docs[0];
  }

  return null;
}

async function resolveCallerAccessContext(db, request) {
  const uid = safeStr(request.auth?.uid);
  if (!uid) {
    throw new HttpsError("unauthenticated", "Authentication required");
  }

  const authEmail = safeStr(request.auth?.token?.email).toLowerCase();
  const profileDoc = await findUserDocByUidOrEmail(db, uid, authEmail);
  if (!profileDoc?.exists) {
    throw new HttpsError("permission-denied", "User profile not found");
  }

  const profile = profileDoc.data() || {};
  const role = normalizeRole(profile.role);
  if (!ALLOWED_HANDOFF_ROLES.has(role)) {
    throw new HttpsError(
      "permission-denied",
      "Only super admins and sales people can create handoff codes"
    );
  }

  if (profile.isDisabled === true) {
    throw new HttpsError("permission-denied", "User account is disabled");
  }

  return {
    uid,
    role,
    userId: safeStr(profile.userId) || profileDoc.id,
    profileDocId: profileDoc.id,
    isSuperAdmin: role === "super_admin",
    isSalesPerson: role === "sales_person",
  };
}

function assertOrganisationHandoffAccess(ctx, organisationData) {
  if (ctx.isSuperAdmin) return;

  const assignedSalesPersonId = safeStr(organisationData.assignedSalesPersonId);
  const allowedSalesPersonIds = new Set(
    [safeStr(ctx.userId), safeStr(ctx.profileDocId), safeStr(ctx.uid)].filter(
      Boolean
    )
  );

  if (!assignedSalesPersonId || !allowedSalesPersonIds.has(assignedSalesPersonId)) {
    throw new HttpsError(
      "permission-denied",
      "You do not have access to create a handoff for this organisation"
    );
  }
}

async function findOrganisationDoc(db, organisationId) {
  const byDocId = await db
    .collection("organisations")
    .doc(organisationId)
    .get();
  if (byDocId.exists) return byDocId;

  const byField = await db
    .collection("organisations")
    .where("organisationId", "==", organisationId)
    .limit(1)
    .get();

  if (!byField.empty) {
    return byField.docs[0];
  }

  return null;
}

export const createSuperAdminHandoffBySalesAndAdmin = createInternalCallable(
  async (request) => {
    const requestedOrganisationId = safeStr(request.data?.organisationId);
    if (!requestedOrganisationId) {
      throw new HttpsError("invalid-argument", "organisationId is required");
    }

    const db = getFirestore();
    const ctx = await resolveCallerAccessContext(db, request);

    const organisationDoc = await findOrganisationDoc(
      db,
      requestedOrganisationId
    );
    if (!organisationDoc?.exists) {
      throw new HttpsError("not-found", "Organisation not found");
    }

    const organisationData = organisationDoc.data() || {};
    const resolvedOrganisationId =
      safeStr(organisationData.organisationId) || organisationDoc.id;
    assertOrganisationHandoffAccess(ctx, organisationData);

    const rawCode = generateOpaqueCode();
    const codeHash = hashCode(rawCode);
    const expiresAt = Timestamp.fromMillis(Date.now() + HANDOFF_TTL_MS);
    const redirect = buildRedirect(rawCode);

    await db.collection(HANDOFF_COLLECTION).doc(codeHash).set({
      uid: ctx.uid,
      role: ctx.role,
      organisationId: resolvedOrganisationId,
      expiresAt,
      used: false,
      createdAt: FieldValue.serverTimestamp(),
    });

    logger.info("Created sales/admin handoff code", {
      uid: ctx.uid,
      role: ctx.role,
      organisationId: resolvedOrganisationId,
      expiresAt: expiresAt.toDate().toISOString(),
    });

    return {
      role: ctx.role,
      organisationId: resolvedOrganisationId,
      redirectPath: redirect.redirectPath,
      redirectUrl: redirect.redirectUrl,
      expiresAt: expiresAt.toDate().toISOString(),
    };
  }
);
