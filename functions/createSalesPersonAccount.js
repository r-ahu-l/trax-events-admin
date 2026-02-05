import { onCall, HttpsError } from "firebase-functions/v2/https";
import { defineSecret } from "firebase-functions/params";
import * as logger from "firebase-functions/logger";
import { getAuth } from "firebase-admin/auth";
import { getFirestore, FieldValue } from "firebase-admin/firestore";
import postmark from "postmark";

const POSTMARK_SERVER_TOKEN = defineSecret("POSTMARK_SERVER_TOKEN");

const FROM_EMAIL = "developer@trax-event.com";
const FROM_NAME = process.env.FROM_NAME || "Trax Events";

// Sales portal base
const SALES_PORTAL_URL = process.env.SALES_PORTAL_URL || "https://admin.trax-event.app";

function safeStr(x) {
  return (x ?? "").toString().trim();
}
function emailLower(x) {
  return safeStr(x).toLowerCase();
}

// Only super admins can create sales people
async function requireSuperAdmin(request) {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Authentication required");
  }

  const db = getFirestore();
  const callerSnap = await db.collection("users").doc(request.auth.uid).get();
  if (!callerSnap.exists) {
    throw new HttpsError("permission-denied", "User profile not found");
  }

  const role = safeStr(callerSnap.data()?.role);
  const ok = role === "super_admin" || role === "superAdmin" || role === "superadmin";
  if (!ok) {
    throw new HttpsError("permission-denied", "Only super admins can create sales person accounts");
  }
}

export const createSalesPersonAccount = onCall(
  { secrets: [POSTMARK_SERVER_TOKEN] },
  async (request) => {
    const { data } = request;

    await requireSuperAdmin(request);

    // Validate input
    const emailRaw = safeStr(data?.email);
    const nameRaw = safeStr(data?.name);
    const salesPersonIdRaw = safeStr(data?.salesPersonId);
    const refCodeRaw = safeStr(data?.refCode);
    const countryRaw = safeStr(data?.country);
    const isResend = data?.isResend === true;

    if (!emailRaw) throw new HttpsError("invalid-argument", "Valid email is required");
    if (!nameRaw) throw new HttpsError("invalid-argument", "Valid name is required");
    if (!salesPersonIdRaw) throw new HttpsError("invalid-argument", "Valid salesPersonId is required");
    if (!refCodeRaw) throw new HttpsError("invalid-argument", "Valid refCode is required");

    const email = emailLower(emailRaw);
    const name = nameRaw;
    const salesPersonId = salesPersonIdRaw; // ✅ we will use this as users docId + userId
    const refCode = refCodeRaw;
    const country = countryRaw || null;

    // Email format
    const emailRegex = /^[\w.+-]+@([\w-]+\.)+[\w-]{2,}$/;
    if (!emailRegex.test(email)) {
      throw new HttpsError("invalid-argument", "Invalid email format");
    }

    const token = (POSTMARK_SERVER_TOKEN.value() || "").trim();
    if (!token) {
      throw new HttpsError("failed-precondition", "POSTMARK_SERVER_TOKEN missing/empty at runtime.");
    }

    const db = getFirestore();
    const auth = getAuth();
    const postmarkClient = new postmark.ServerClient(token);

    try {
      // 1) Check if email already exists in users collection
      const emailSnap = await db
        .collection("users")
        .where("email", "==", email)
        .limit(2)
        .get();

      if (!emailSnap.empty) {
        const doc = emailSnap.docs[0];
        const existing = doc.data() || {};
        const existingRole = safeStr(existing.role);

        // If email exists under a non-sales role -> block always
        if (existingRole && existingRole !== "sales_person") {
          throw new HttpsError(
            "already-exists",
            `This email is already registered as ${existingRole}. Cannot create a sales person account.`
          );
        }

        // If it exists as sales_person but different docId -> conflict
        if (doc.id !== salesPersonId) {
          throw new HttpsError(
            "already-exists",
            "This email is already registered as a sales person under a different ID."
          );
        }

        // If this is not resend and doc exists -> block
        if (!isResend) {
          throw new HttpsError(
            "already-exists",
            "Sales person already exists. Use resend to send password setup email again."
          );
        }
      }

      // 2) Ensure Auth user exists
      let userRecord;
      let wasAlreadyInAuth = false;

      try {
        userRecord = await auth.getUserByEmail(email);
        wasAlreadyInAuth = true;
        logger.info(`SalesPerson Auth exists: ${userRecord.uid}`);
      } catch (err) {
        if (String(err?.code) === "auth/user-not-found") {
          userRecord = await auth.createUser({
            email,
            displayName: name,
            emailVerified: false,
          });
          logger.info(`Created SalesPerson Auth user: ${userRecord.uid}`);
        } else {
          throw err;
        }
      }

      // 3) Set custom claims
      await auth.setCustomUserClaims(userRecord.uid, {
        role: "sales_person",
        salesPersonId: salesPersonId,
      });

      // 4) Write strict users schema at users/{salesPersonId}
      const userRef = db.collection("users").doc(salesPersonId);
      const existingSnap = await userRef.get();
      const existing = existingSnap.exists ? (existingSnap.data() || {}) : {};

      // If doc exists but not sales_person -> block
      const existingRole = safeStr(existing.role);
      if (existingSnap.exists && existingRole && existingRole !== "sales_person") {
        throw new HttpsError(
          "failed-precondition",
          `users/${salesPersonId} exists but role is '${existingRole}', not 'sales_person'.`
        );
      }

      const finalCountry = country ?? (safeStr(existing.country) ? safeStr(existing.country) : null);
      const finalIsDisabled = existing.isDisabled === true; // keep if previously disabled, else false

      const finalRefCode = safeStr(existing.refCode) ? safeStr(existing.refCode) : refCode;

      await userRef.set(
        {
          userId: salesPersonId,
          name: name,
          email: email,
          role: "sales_person",
          country: finalCountry,

          createdAt: existing.createdAt ?? FieldValue.serverTimestamp(),
          modifiedAt: FieldValue.serverTimestamp(),

          isDisabled: finalIsDisabled,

          managedByOrgIds: null,
          organisationId: null,

          refCode: finalRefCode,
        },
        { merge: true }
      );


      // 5) Generate password reset link and convert to your domain
      const resetLink = await auth.generatePasswordResetLink(email);
      const url = new URL(resetLink);
      const oobCode = url.searchParams.get("oobCode");

      const customResetLink = oobCode
        ? `${SALES_PORTAL_URL}/reset-password?oobCode=${encodeURIComponent(oobCode)}`
        : resetLink;

      // 6) Send email via Postmark
      const subject = "Set Up Your Trax Sales Portal Password";

      const textBody =
        `Hello ${name},\n\n` +
        `Your Trax Sales Portal account is ready. Click the link below to set up your password:\n\n` +
        `${customResetLink}\n\n` +
        `This link will expire in 1 hour.\n\n` +
        `— ${FROM_NAME}`;

      const htmlBody = `
        <div style="font-family: Arial, sans-serif; line-height: 1.6; color: #333;">
          <h2 style="color: #2563eb;">Welcome to Trax Sales Portal</h2>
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

          <hr style="border:none;border-top:1px solid #e5e7eb;margin:24px 0;">

          <p>Open Sales Portal:</p>
          <p style="margin: 24px 0;">
            <a href="${SALES_PORTAL_URL}" style="display:inline-block;padding:12px 24px;background:#10b981;color:#fff;text-decoration:none;border-radius:6px;font-weight:bold;">
              Open Sales Portal
            </a>
          </p>

          <p style="color:#6b7280;font-size:12px;">
            — ${FROM_NAME}<br/>
            <a href="mailto:${FROM_EMAIL}" style="color:#2563eb;">${FROM_EMAIL}</a>
          </p>
        </div>
      `;

      await postmarkClient.sendEmail({
        From: `${FROM_NAME} <${FROM_EMAIL}>`,
        To: email,
        Subject: subject,
        TextBody: textBody,
        HtmlBody: htmlBody,
        MessageStream: "outbound",
      });

      return {
        ok: true,
        uid: userRecord.uid,           // Auth UID (kept for your logs)
        userId: salesPersonId,         // ✅ Firestore users doc id + userId
        email,
        refCode: finalRefCode,
        wasAlreadyInAuth,
        wasResend: isResend || false,
        message: isResend
          ? "Password setup email resent successfully."
          : wasAlreadyInAuth
            ? "Sales person added. Auth user already existed. Email sent."
            : "Sales person created in Auth + Firestore. Email sent.",
      };
    } catch (error) {
      logger.error("Error creating sales person account:", error);

      if (String(error?.code) === "auth/email-already-exists") {
        throw new HttpsError("already-exists", "An account with this email already exists");
      }
      if (String(error?.code) === "auth/invalid-email") {
        throw new HttpsError("invalid-argument", "Invalid email format");
      }
      if (error instanceof HttpsError) {
        throw error;
      }

      throw new HttpsError(
        "internal",
        `Failed to create sales person account: ${error?.message || String(error)}`
      );
    }
  }
);

