import { HttpsError } from "firebase-functions/v2/https";
import { createInternalCallable } from "./internalCallable.js";
import { getAuth } from "firebase-admin/auth";
import { db } from "./admin.js";

const ALLOWED_ROLES = new Set(["super_admin", "sales_person", "admin"]);

function safeStr(value) {
  return (value ?? "").toString().trim();
}

function normalizeRole(rawRole) {
  const normalized = safeStr(rawRole).toLowerCase().replace(/[\s-]/g, "_");
  if (normalized === "superadmin") return "super_admin";
  if (normalized === "salesperson") return "sales_person";
  return normalized;
}

async function findUserDocByUidOrEmail(uid, email) {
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

function mapIdentityErrorCodeToHttpsError(code) {
  switch (code) {
    case "INVALID_LOGIN_CREDENTIALS":
    case "EMAIL_NOT_FOUND":
    case "INVALID_PASSWORD":
      return new HttpsError("unauthenticated", "Invalid email or password");
    case "USER_DISABLED":
      return new HttpsError("permission-denied", "User account is disabled");
    case "TOO_MANY_ATTEMPTS_TRY_LATER":
      return new HttpsError(
        "resource-exhausted",
        "Too many login attempts. Try again later."
      );
    default:
      return new HttpsError(
        "unauthenticated",
        "Unable to authenticate with provided credentials"
      );
  }
}

async function verifyEmailPasswordWithIdentityToolkit(email, password, apiKey) {
  const endpoint =
    "https://identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=" +
    encodeURIComponent(apiKey);

  let response;
  try {
    response = await fetch(endpoint, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        email,
        password,
        returnSecureToken: true,
      }),
    });
  } catch (error) {
    throw new HttpsError(
      "unavailable",
      "Authentication service is currently unavailable"
    );
  }

  const payload = await response.json();
  if (!response.ok) {
    const code = safeStr(payload?.error?.message);
    throw mapIdentityErrorCodeToHttpsError(code);
  }

  return payload;
}

export const loginBySalesAndAdmin = createInternalCallable(async (request) => {
  const email = safeStr(request.data?.email).toLowerCase();
  const password = safeStr(request.data?.password);
  const apiKey = safeStr(request.data?.apiKey);

  if (!email || !password) {
    throw new HttpsError("invalid-argument", "email and password are required");
  }
  if (!apiKey) {
    throw new HttpsError("invalid-argument", "apiKey is required");
  }

  const identityResult = await verifyEmailPasswordWithIdentityToolkit(
    email,
    password,
    apiKey
  );
  const uid = safeStr(identityResult?.localId);
  if (!uid) {
    throw new HttpsError("unauthenticated", "Authentication failed");
  }

  let authUser;
  try {
    authUser = await getAuth().getUser(uid);
  } catch (error) {
    throw new HttpsError("unauthenticated", "Authentication failed");
  }

  if (authUser.disabled) {
    throw new HttpsError("permission-denied", "User account is disabled");
  }

  const profileDoc = await findUserDocByUidOrEmail(uid, email);
  if (!profileDoc?.exists) {
    throw new HttpsError("permission-denied", "User profile not found");
  }

  const profile = profileDoc.data() || {};
  const role = normalizeRole(profile.role);

  if (!ALLOWED_ROLES.has(role)) {
    throw new HttpsError(
      "permission-denied",
      "This portal is only for Super Admin and Sales Person accounts."
    );
  }

  if (profile.isDisabled === true) {
    throw new HttpsError("permission-denied", "User account is disabled");
  }

  const customToken = await getAuth().createCustomToken(uid);
  return {
    customToken,
    uid,
    role,
    userId: safeStr(profile.userId) || profileDoc.id,
    emailVerified: authUser.emailVerified,
  };
});
