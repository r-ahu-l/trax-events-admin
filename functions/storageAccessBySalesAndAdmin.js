import { HttpsError } from "firebase-functions/v2/https";
import { createInternalCallable } from "./internalCallable.js";
import { getStorage } from "firebase-admin/storage";
import { db } from "./admin.js";

const ALLOWED_ROLES = new Set(["super_admin", "sales_person", "admin"]);
const SIGNED_URL_TTL_MS = 60 * 60 * 1000; // 1 hour
const SIGNED_URL_TTL_SECONDS = Math.floor(SIGNED_URL_TTL_MS / 1000);
const MAX_BATCH_PATHS = 200;
const MAX_UPLOAD_BYTES = 6 * 1024 * 1024; // keep below callable payload limits

function safeStr(value) {
  return (value ?? "").toString().trim();
}

function normalizeRole(rawRole) {
  const normalized = safeStr(rawRole).toLowerCase().replace(/[\s-]/g, "_");
  if (normalized === "superadmin") return "super_admin";
  if (normalized === "salesperson") return "sales_person";
  return normalized;
}

function requireAuthenticatedUid(request) {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Authentication required");
  }
  return request.auth.uid;
}

async function findUserDocByUidOrEmail(uid, email) {
  const safeUid = safeStr(uid);
  const safeEmail = safeStr(email);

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

async function requireSalesAndAdminUserByPortalContext(request) {
  const uid = requireAuthenticatedUid(request);
  const authEmail = safeStr(request.auth?.token?.email).toLowerCase();
  const profileDoc = await findUserDocByUidOrEmail(uid, authEmail);

  if (!profileDoc?.exists) {
    throw new HttpsError("permission-denied", "User profile not found");
  }

  const profile = profileDoc.data() || {};
  const role = normalizeRole(profile.role);

  if (!ALLOWED_ROLES.has(role)) {
    throw new HttpsError(
      "permission-denied",
      "Only sales, admin, or super admin users can perform this action"
    );
  }
}

function normalizeStoragePath(rawPath) {
  const input = safeStr(rawPath);
  if (!input) {
    throw new HttpsError("invalid-argument", "path is required");
  }

  if (input.startsWith("gs://")) {
    const withoutScheme = input.slice(5);
    const slashIndex = withoutScheme.indexOf("/");
    if (slashIndex < 0 || slashIndex === withoutScheme.length - 1) {
      throw new HttpsError("invalid-argument", "Invalid gs:// storage path");
    }
    return withoutScheme.slice(slashIndex + 1);
  }

  if (input.startsWith("http://") || input.startsWith("https://")) {
    try {
      const url = new URL(input);
      const marker = "/o/";
      const markerIndex = url.pathname.indexOf(marker);
      if (markerIndex < 0) {
        throw new HttpsError("invalid-argument", "Unsupported storage URL");
      }

      const encodedPath = url.pathname.slice(markerIndex + marker.length);
      const decoded = decodeURIComponent(encodedPath);
      if (!decoded) {
        throw new HttpsError("invalid-argument", "Invalid storage URL path");
      }
      return decoded;
    } catch (error) {
      if (error instanceof HttpsError) throw error;
      throw new HttpsError("invalid-argument", "Invalid storage URL");
    }
  }

  const cleaned = input.replace(/^\/+/, "");
  if (!cleaned || cleaned.includes("..")) {
    throw new HttpsError("invalid-argument", "Invalid storage path");
  }
  return cleaned;
}

async function getSignedReadUrlForPath(path) {
  const objectPath = normalizeStoragePath(path);
  const file = getStorage().bucket().file(objectPath);
  const [exists] = await file.exists();
  if (!exists) {
    throw new HttpsError("not-found", "Storage object not found");
  }

  const [downloadUrl] = await file.getSignedUrl({
    action: "read",
    expires: Date.now() + SIGNED_URL_TTL_MS,
  });

  return {
    path: objectPath,
    downloadUrl,
    expiresInSeconds: SIGNED_URL_TTL_SECONDS,
  };
}

function decodeBytesBase64(rawBytesBase64) {
  const encoded = safeStr(rawBytesBase64);
  if (!encoded) {
    throw new HttpsError("invalid-argument", "bytesBase64 is required");
  }

  let bytes;
  try {
    bytes = Buffer.from(encoded, "base64");
  } catch (error) {
    throw new HttpsError("invalid-argument", "bytesBase64 must be valid base64");
  }

  if (!bytes || bytes.length === 0) {
    throw new HttpsError("invalid-argument", "Decoded upload bytes are empty");
  }

  if (bytes.length > MAX_UPLOAD_BYTES) {
    throw new HttpsError(
      "invalid-argument",
      `Upload exceeds maximum size of ${MAX_UPLOAD_BYTES} bytes`
    );
  }

  return bytes;
}

export const uploadStorageObjectBySalesAndAdmin = createInternalCallable(async (request) => {
  await requireSalesAndAdminUserByPortalContext(request);

  const path = normalizeStoragePath(request.data?.path);
  const bytes = decodeBytesBase64(request.data?.bytesBase64);
  const contentType =
    safeStr(request.data?.contentType) || "application/octet-stream";

  const file = getStorage().bucket().file(path);
  await file.save(bytes, {
    resumable: false,
    metadata: {
      contentType,
    },
  });

  const signed = await getSignedReadUrlForPath(path);
  return {
    ok: true,
    path: signed.path,
    sizeBytes: bytes.length,
    downloadUrl: signed.downloadUrl,
    expiresInSeconds: signed.expiresInSeconds,
  };
});

export const getStorageDownloadUrlBySalesAndAdmin = createInternalCallable(async (request) => {
  await requireSalesAndAdminUserByPortalContext(request);
  const path = safeStr(request.data?.path);
  const result = await getSignedReadUrlForPath(path);
  return result;
});

export const getStorageDownloadUrlsBySalesAndAdmin = createInternalCallable(async (request) => {
  await requireSalesAndAdminUserByPortalContext(request);

  const rawPaths = Array.isArray(request.data?.paths) ? request.data.paths : [];
  const uniquePaths = [
    ...new Set(rawPaths.map((value) => safeStr(value)).filter(Boolean)),
  ];

  if (uniquePaths.length > MAX_BATCH_PATHS) {
    throw new HttpsError(
      "invalid-argument",
      `Maximum ${MAX_BATCH_PATHS} paths are allowed per request`
    );
  }

  const urls = {};
  for (const path of uniquePaths) {
    try {
      const result = await getSignedReadUrlForPath(path);
      urls[result.path] = result.downloadUrl;
    } catch (error) {
      if (error instanceof HttpsError && error.code === "not-found") {
        const normalized = normalizeStoragePath(path);
        urls[normalized] = null;
        continue;
      }
      throw error;
    }
  }

  return {
    urls,
    expiresInSeconds: SIGNED_URL_TTL_SECONDS,
  };
});

export const deleteStorageObjectBySalesAndAdmin = createInternalCallable(async (request) => {
  await requireSalesAndAdminUserByPortalContext(request);

  const path = normalizeStoragePath(request.data?.path);
  const file = getStorage().bucket().file(path);

  await file.delete({ ignoreNotFound: true });
  return { ok: true, path };
});
