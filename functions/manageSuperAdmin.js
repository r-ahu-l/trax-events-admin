import { HttpsError } from "firebase-functions/v2/https";
import { createInternalCallable } from "./internalCallable.js";
import { getAuth } from "firebase-admin/auth";
import { getFirestore, FieldValue } from "firebase-admin/firestore";
import * as logger from "firebase-functions/logger";
import postmark from "postmark";
import { POSTMARK_SERVER_TOKEN } from "./secrets.js";
const FROM_EMAIL = "developer@trax-event.com";
const FROM_NAME = "Trax Admin Portal";
const ADMIN_PORTAL_URL =
  process.env.ADMIN_PORTAL_URL ||
  process.env.SALES_PORTAL_URL ||
  "https://admin.trax-event.app";

function safeStr(x) {
  return (x ?? "").toString().trim();
}
function emailLower(x) {
  return safeStr(x).toLowerCase();
}

function buildInAppResetLink(firebaseResetLink) {
  try {
    const parsed = new URL(firebaseResetLink);
    const oobCode = safeStr(parsed.searchParams.get("oobCode"));
    if (!oobCode) return firebaseResetLink;
    return `${ADMIN_PORTAL_URL}/reset-password?oobCode=${encodeURIComponent(oobCode)}`;
  } catch (_) {
    return firebaseResetLink;
  }
}

function strictSuperAdminUserDoc({ uid, name, email, createdAt }) {
  return {
    userId: uid,
    name: name ?? null,
    email: email ?? null,
    role: "super_admin",

    country: null,
    isDisabled: false,

    managedByOrgIds: null,
    organisationId: null,
    refCode: null,

    createdAt: createdAt ?? FieldValue.serverTimestamp(),
    modifiedAt: FieldValue.serverTimestamp(),
  };
}

// Only super admins can manage super admins (based on Firestore role)
async function requireCallerIsSuperAdmin(db, uid) {
  const snap = await db.collection("users").doc(uid).get();
  if (!snap.exists) {
    throw new HttpsError("permission-denied", "User profile not found.");
  }
  const role = safeStr(snap.data()?.role);
  if (role !== "super_admin") {
    throw new HttpsError("permission-denied", "Only super admins can manage super admin accounts");
  }
}

async function handleCreate(authService, db, data) {
  const email = emailLower(data.email);
  const name = safeStr(data.name);

  if (!email) throw new HttpsError("invalid-argument", "Valid email is required");
  if (!name) throw new HttpsError("invalid-argument", "Valid name is required for create");

  const token = (POSTMARK_SERVER_TOKEN.value() || "").trim();
  if (!token) {
    throw new HttpsError("failed-precondition", "POSTMARK_SERVER_TOKEN missing/empty at runtime.");
  }
  const postmarkClient = new postmark.ServerClient(token);

  let userRecord;
  let isExistingUser = false;

  // 1) Get or create Auth user
  try {
    userRecord = await authService.getUserByEmail(email);
    isExistingUser = true;
    logger.info(`Auth user exists: ${userRecord.uid}`);

    // If this Auth user has a non-super_admin Firestore profile, block promotion
    const existingUserDoc = await db.collection("users").doc(userRecord.uid).get();
    if (existingUserDoc.exists) {
      const existingRole = safeStr(existingUserDoc.data()?.role);
      if (existingRole && existingRole !== "super_admin") {
        throw new HttpsError(
          "failed-precondition",
          `This email is already used by a non-super-admin account (role: ${existingRole}).`
        );
      }
    }
  } catch (e) {
    // If not found in auth, create
    if (String(e?.code) === "auth/user-not-found" || String(e?.message || "").includes("user-not-found")) {
      logger.info(`Creating new super admin Auth user for: ${email}`);
      userRecord = await authService.createUser({
        email,
        displayName: name,
        emailVerified: false,
      });
      logger.info(`Created Auth user: ${userRecord.uid}`);
    } else if (e instanceof HttpsError) {
      throw e;
    } else {
      throw e;
    }
  }

  const uid = userRecord.uid;

  // 2) Set custom claims
  await authService.setCustomUserClaims(uid, { role: "super_admin" });

  // 3) Create / update strict Firestore doc
  const userRef = db.collection("users").doc(uid);
  const snap = await userRef.get();
  const existing = snap.exists ? (snap.data() || {}) : {};

  await userRef.set(
    strictSuperAdminUserDoc({
      uid,
      name,
      email,
      createdAt: existing.createdAt,
    }),
    { merge: true }
  );

  // 4) Send password setup email
  const resetLink = await authService.generatePasswordResetLink(email);
  const customResetLink = buildInAppResetLink(resetLink);

  const subject = "Welcome to Trax Admin Portal - Set Up Your Password";
  const textBody =
    `Hello ${name},\n\n` +
    `Your Super Admin account has been created. Set your password here:\n\n` +
    `${customResetLink}\n\n` +
    `This link will expire in 1 hour.\n\n` +
    `— ${FROM_NAME}`;

  const htmlBody = `
    <div style="font-family: Arial, sans-serif; line-height: 1.6; color: #333;">
      <h2 style="color: #2563eb;">Welcome to Trax Admin Portal</h2>
      <p>Hello ${name},</p>
      <p>Please click the button below to set up your password:</p>
      <p style="margin: 24px 0;">
        <a href="${customResetLink}" style="display:inline-block;padding:12px 24px;background:#2563eb;color:#fff;text-decoration:none;border-radius:6px;font-weight:bold;">
          Set Up Password
        </a>
      </p>
      <p style="color:#6b7280;font-size:14px;">
        If the button doesn't work, copy and paste this link into your browser:<br/>
        <a href="${customResetLink}" style="color:#2563eb;">${customResetLink}</a>
      </p>
      <p style="margin: 24px 0;">
        <a href="${ADMIN_PORTAL_URL}" style="display:inline-block;padding:12px 24px;background:#10b981;color:#fff;text-decoration:none;border-radius:6px;font-weight:bold;">
          Open Admin Portal
        </a>
      </p>
      <p style="color:#6b7280;font-size:12px;">
        — ${FROM_NAME}<br/>
        <a href="mailto:${FROM_EMAIL}" style="color:#2563eb;">${FROM_EMAIL}</a>
      </p>
    </div>
  `;

  try {
    await postmarkClient.sendEmail({
      From: `${FROM_NAME} <${FROM_EMAIL}>`,
      To: email,
      Subject: subject,
      TextBody: textBody,
      HtmlBody: htmlBody,
      MessageStream: "outbound",
    });
  } catch (emailError) {
    logger.error(`Failed to send email to ${email}:`, emailError);
    throw new HttpsError("internal", `Account created but failed to send email: ${emailError.message}`);
  }

  return {
    uid,
    message: isExistingUser
      ? "User already exists. Updated to super admin and password setup email sent."
      : "Super admin account created successfully. Password setup email sent.",
    action: "create",
    alreadyExists: isExistingUser,
  };
}

async function handleEdit(authService, db, data) {
  const email = emailLower(data.email);
  const name = safeStr(data.name);

  if (!email) throw new HttpsError("invalid-argument", "Valid email is required");
  if (!name) throw new HttpsError("invalid-argument", "Valid name is required for edit");

  let userRecord;
  try {
    userRecord = await authService.getUserByEmail(email);
  } catch (_) {
    throw new HttpsError("not-found", `User with email ${email} not found`);
  }

  const uid = userRecord.uid;

  const userRef = db.collection("users").doc(uid);
  const userSnap = await userRef.get();

  if (!userSnap.exists || safeStr(userSnap.data()?.role) !== "super_admin") {
    throw new HttpsError("permission-denied", "User is not a super admin");
  }

  // keep createdAt
  const existing = userSnap.data() || {};
  await userRef.set(
    strictSuperAdminUserDoc({ uid, name, email, createdAt: existing.createdAt }),
    { merge: true }
  );

  // Update display name in Auth if changed
  if ((userRecord.displayName || "") !== name) {
    await authService.updateUser(uid, { displayName: name });
  }

  return { uid, message: "Super admin updated successfully", action: "edit" };
}

async function handleDisable(authService, db, data) {
  const email = emailLower(data.email);
  const isDisabled = data.isDisabled;

  if (!email) throw new HttpsError("invalid-argument", "Valid email is required");
  if (typeof isDisabled !== "boolean") {
    throw new HttpsError("invalid-argument", "isDisabled must be a boolean");
  }

  let userRecord;
  try {
    userRecord = await authService.getUserByEmail(email);
  } catch (_) {
    throw new HttpsError("not-found", `User with email ${email} not found`);
  }

  const uid = userRecord.uid;

  const userRef = db.collection("users").doc(uid);
  const userSnap = await userRef.get();

  if (!userSnap.exists || safeStr(userSnap.data()?.role) !== "super_admin") {
    throw new HttpsError("permission-denied", "User is not a super admin");
  }

  const existing = userSnap.data() || {};

  // update strict doc with isDisabled
  await userRef.set(
    {
      ...strictSuperAdminUserDoc({
        uid,
        name: existing.name ?? userRecord.displayName ?? null,
        email,
        createdAt: existing.createdAt,
      }),
      isDisabled: isDisabled,
      modifiedAt: FieldValue.serverTimestamp(),
    },
    { merge: true }
  );

  // disable/enable Auth
  await authService.updateUser(uid, { disabled: isDisabled });

  return {
    uid,
    message: `Super admin ${isDisabled ? "disabled" : "enabled"} successfully`,
    action: "disable",
    isDisabled,
  };
}

/**
 * ✅ Delete/Restore using strict schema:
 * - isDeleted=true  => disable Auth + delete Firestore users/{uid} doc
 * - isDeleted=false => enable Auth + recreate Firestore users/{uid} doc (strict)
 */
async function handleDelete(authService, db, data) {
  const email = emailLower(data.email);
  const isDeleted = data.isDeleted;

  if (!email) throw new HttpsError("invalid-argument", "Valid email is required");
  if (typeof isDeleted !== "boolean") {
    throw new HttpsError("invalid-argument", "isDeleted must be a boolean");
  }

  let userRecord;
  try {
    userRecord = await authService.getUserByEmail(email);
  } catch (_) {
    throw new HttpsError("not-found", `User with email ${email} not found in Authentication`);
  }

  const uid = userRecord.uid;
  const userRef = db.collection("users").doc(uid);

  if (isDeleted) {
    // Disable auth + remove Firestore doc (so it disappears from list)
    await authService.updateUser(uid, { disabled: true });
    await userRef.delete();

    return {
      uid,
      message: "Super admin deleted (Auth disabled, Firestore doc removed).",
      action: "delete",
      isDeleted: true,
    };
  }

  // Restore: enable auth + recreate strict Firestore doc
  await authService.updateUser(uid, { disabled: false });
  await authService.setCustomUserClaims(uid, { role: "super_admin" });

  const displayName = safeStr(userRecord.displayName) || "Super Admin";
  await userRef.set(
    strictSuperAdminUserDoc({
      uid,
      name: displayName,
      email,
      createdAt: null, // new createdAt on restore
    }),
    { merge: true }
  );

  return {
    uid,
    message: "Super admin restored (Auth enabled, Firestore doc recreated).",
    action: "delete",
    isDeleted: false,
  };
}

async function handleResetPassword(authService, db, data) {
  const email = emailLower(data.email);
  if (!email) throw new HttpsError("invalid-argument", "Valid email is required");

  let userRecord;
  try {
    userRecord = await authService.getUserByEmail(email);
  } catch (_) {
    throw new HttpsError("not-found", `User with email ${email} not found`);
  }

  // Verify super admin role exists in Firestore
  const userDocRef = db.collection("users").doc(userRecord.uid);
  const userDoc = await userDocRef.get();
  if (!userDoc.exists || safeStr(userDoc.data()?.role) !== "super_admin") {
    throw new HttpsError("permission-denied", "User is not a super admin");
  }

  const name = safeStr(userDoc.data()?.name) || "Admin";
  const resetLink = await authService.generatePasswordResetLink(email);
  const customResetLink = buildInAppResetLink(resetLink);

  const token = (POSTMARK_SERVER_TOKEN.value() || "").trim();
  if (!token) {
    throw new HttpsError("failed-precondition", "POSTMARK_SERVER_TOKEN is not configured");
  }

  const client = new postmark.ServerClient(token);

  await client.sendEmail({
    From: `${FROM_NAME} <${FROM_EMAIL}>`,
    To: email,
    Subject: "Reset Your Trax Admin Portal Password",
    TextBody:
      `Hello ${name},\n\n` +
      `Reset your password here:\n${customResetLink}\n\n` +
      `This link will expire in 1 hour.\n\n` +
      `— ${FROM_NAME}`,
    HtmlBody: `
      <div style="font-family: Arial, sans-serif; line-height: 1.6; color: #333;">
        <p>Hello ${name},</p>
        <p>Please click below to reset your password:</p>
        <p style="margin: 24px 0;">
          <a href="${customResetLink}" style="display:inline-block;padding:12px 24px;background:#2563eb;color:#fff;text-decoration:none;border-radius:6px;font-weight:bold;">
            Reset Password
          </a>
        </p>
        <p style="color:#6b7280;font-size:14px;">
          If the button doesn't work, copy and paste this link into your browser:<br/>
          <a href="${customResetLink}" style="color:#2563eb;">${customResetLink}</a>
        </p>
      </div>
    `,
  });

  return {
    uid: userRecord.uid,
    message: "Password reset email sent successfully",
    action: "reset_password",
    email,
  };
}

export const manageSuperAdmin = createInternalCallable(
  { secrets: [POSTMARK_SERVER_TOKEN] },
  async (request) => {
    const { auth, data } = request;

    if (!auth?.uid) {
      throw new HttpsError("unauthenticated", "Authentication required");
    }

    const db = getFirestore();
    await requireCallerIsSuperAdmin(db, auth.uid);

    const action = safeStr(data?.action);
    const email = safeStr(data?.email);

    const validActions = ["create", "edit", "disable", "delete", "reset_password"];
    if (!validActions.includes(action)) {
      throw new HttpsError("invalid-argument", `Invalid action. Must be one of: ${validActions.join(", ")}`);
    }

    if (!email) {
      throw new HttpsError("invalid-argument", "Valid email is required");
    }

    const emailRegex = /^[\w.+-]+@([\w-]+\.)+[\w-]{2,}$/;
    if (!emailRegex.test(emailLower(email))) {
      throw new HttpsError("invalid-argument", "Invalid email format");
    }

    const authService = getAuth();

    try {
      switch (action) {
        case "create":
          return await handleCreate(authService, db, data);
        case "edit":
          return await handleEdit(authService, db, data);
        case "disable":
          return await handleDisable(authService, db, data);
        case "delete":
          return await handleDelete(authService, db, data);
        case "reset_password":
          return await handleResetPassword(authService, db, data);
        default:
          throw new HttpsError("invalid-argument", "Invalid action");
      }
    } catch (error) {
      logger.error(`Error in manageSuperAdmin (${action}):`, error);

      if (error instanceof HttpsError) throw error;

      const code = String(error?.code || "");
      if (code === "auth/invalid-email") throw new HttpsError("invalid-argument", "Invalid email format");
      if (code === "auth/user-not-found") throw new HttpsError("not-found", "User not found");
      if (code === "auth/email-already-exists") throw new HttpsError("already-exists", "Email already exists");

      throw new HttpsError("internal", `Failed to ${action} super admin account: ${error?.message || String(error)}`);
    }
  }
);
