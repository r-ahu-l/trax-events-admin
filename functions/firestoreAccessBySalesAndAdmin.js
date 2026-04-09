import { HttpsError } from "firebase-functions/v2/https";
import { createInternalCallable } from "./internalCallable.js";
import { FieldPath, FieldValue, Timestamp } from "firebase-admin/firestore";
import { v4 as uuidv4 } from "uuid";
import { db } from "./admin.js";

const ALLOWED_ROLES = new Set(["super_admin", "sales_person", "admin"]);
const MAX_BATCH_ID_ATTEMPTS = 10;
const BATCH_WRITE_LIMIT = 450;
const BILLING_MODEL = Object.freeze({
  usageBased: "usage_based",
  flatSubscription: "flat_subscription",
});

function safeStr(value) {
  return (value ?? "").toString().trim();
}

function normalizeRole(rawRole) {
  const normalized = safeStr(rawRole).toLowerCase().replace(/[\s-]/g, "_");
  if (normalized === "superadmin") return "super_admin";
  if (normalized === "salesperson") return "sales_person";
  return normalized;
}

function serializeForCallable(value) {
  if (value === null || value === undefined) return null;

  if (value instanceof Timestamp) {
    return value.toDate().toISOString();
  }

  if (Array.isArray(value)) {
    return value.map((item) => serializeForCallable(item));
  }

  if (typeof value === "object") {
    // Handles GeoPoint-like values from Firestore
    if (
      typeof value.latitude === "number" &&
      typeof value.longitude === "number"
    ) {
      return {
        latitude: value.latitude,
        longitude: value.longitude,
      };
    }

    const out = {};
    for (const [key, nestedValue] of Object.entries(value)) {
      out[key] = serializeForCallable(nestedValue);
    }
    return out;
  }

  return value;
}

function parseOptionalNonNegativeInt(value) {
  if (value === null || value === undefined || value === "") return null;

  const parsed = Number.parseInt(value, 10);
  if (!Number.isFinite(parsed) || parsed < 0) {
    return null;
  }

  return parsed;
}

function parseBillingModel(value) {
  const normalized = safeStr(value).toLowerCase().replace(/[\s-]/g, "_");

  if (normalized === BILLING_MODEL.flatSubscription) {
    return BILLING_MODEL.flatSubscription;
  }
  if (normalized === BILLING_MODEL.usageBased) {
    return BILLING_MODEL.usageBased;
  }

  return null;
}

function formatMonthlyBillingDisplay(amountCents, currencyCode) {
  const parsedAmountCents = parseOptionalNonNegativeInt(amountCents);
  if (parsedAmountCents === null) return null;

  const normalizedCurrency = safeStr(currencyCode).toUpperCase() || "USD";
  return `${(parsedAmountCents / 100).toFixed(2)}${normalizedCurrency}`;
}

function getBillingSummary(organisationData) {
  const monthlyAmountCents = parseOptionalNonNegativeInt(
    organisationData?.monthlyBillingAmountCents
  );
  const legacyAmountCents = parseOptionalNonNegativeInt(
    organisationData?.subscriptionChargeAmountCents
  );
  const amountCents = monthlyAmountCents ?? legacyAmountCents;
  const storedDisplay =
    safeStr(organisationData?.monthlyBillingAmountDisplay) ||
    safeStr(organisationData?.subscriptionChargeDisplay);
  const billingModel =
    parseBillingModel(organisationData?.billingModel) ||
    BILLING_MODEL.usageBased;

  return {
    billingModel,
    monthlyBillingAmountCents: amountCents,
    monthlyBillingAmountDisplay:
      storedDisplay ||
      formatMonthlyBillingDisplay(amountCents, organisationData?.currency),
  };
}

function toTimestampIfDateLike(value) {
  if (value instanceof Timestamp) return value;
  if (value instanceof Date && !Number.isNaN(value.getTime())) {
    return Timestamp.fromDate(value);
  }
  if (typeof value === "string") {
    const parsed = new Date(value);
    if (!Number.isNaN(parsed.getTime())) {
      return Timestamp.fromDate(parsed);
    }
  }
  return value;
}

function requireAuthenticatedUid(request) {
  if (!request.auth?.uid) {
    throw new HttpsError("unauthenticated", "Authentication required");
  }
  return request.auth.uid;
}

async function requireSalesAndAdminUser(request) {
  // Backward-compatible alias:
  // resolve caller by uid/userId/email so sales accounts (docId != auth.uid)
  // can call all existing `...BySalesAndAdmin` functions.
  return requireSalesAndAdminUserByPortalContext(request);
}

function assertSuperAdminAccess(ctx) {
  if (!ctx.isSuperAdmin) {
    throw new HttpsError(
      "permission-denied",
      "Only super admins can perform this action"
    );
  }
}

function assertOrganisationAccess(ctx, organisationId) {
  const orgId = safeStr(organisationId);
  if (!orgId) {
    throw new HttpsError("permission-denied", "Organisation access denied");
  }

  // Super admins and sales people can access all organisations in this portal.
  if (ctx.isSuperAdmin || ctx.isSalesPerson) return;

  if (ctx.organisationId !== orgId) {
    throw new HttpsError("permission-denied", "Organisation access denied");
  }
}

async function findDocByIdOrField(collectionName, idOrFieldValue, fieldName) {
  const identifier = safeStr(idOrFieldValue);
  if (!identifier) return null;

  const byDoc = await db.collection(collectionName).doc(identifier).get();
  if (byDoc.exists) return byDoc;

  const byField = await db
    .collection(collectionName)
    .where(fieldName, "==", identifier)
    .limit(1)
    .get();

  if (!byField.empty) return byField.docs[0];
  return null;
}

async function findOrganisationDoc(organisationId) {
  return findDocByIdOrField("organisations", organisationId, "organisationId");
}

async function findEventDoc(eventIdOrDocId) {
  return findDocByIdOrField("events", eventIdOrDocId, "eventId");
}

async function findVenueDoc(venueIdOrDocId) {
  return findDocByIdOrField("venues", venueIdOrDocId, "venueID");
}

async function findGuestDoc(guestIdOrDocId) {
  return findDocByIdOrField("guests", guestIdOrDocId, "guestId");
}

async function findSalesPersonUserDoc(salesPersonIdOrUserId) {
  const identifier = safeStr(salesPersonIdOrUserId);
  if (!identifier) return null;

  const byDoc = await db.collection("users").doc(identifier).get();
  if (byDoc.exists) {
    const role = normalizeRole(byDoc.data()?.role);
    if (role === "sales_person") return byDoc;
  }

  const byUserId = await db
    .collection("users")
    .where("userId", "==", identifier)
    .limit(1)
    .get();
  if (!byUserId.empty) {
    const doc = byUserId.docs[0];
    const role = normalizeRole(doc.data()?.role);
    if (role === "sales_person") return doc;
  }

  return null;
}

async function findMenuDoc(menuIdOrDocId) {
  return findDocByIdOrField("menus", menuIdOrDocId, "menuId");
}

async function findMenuItemDoc(menuItemIdOrDocId) {
  return findDocByIdOrField("menu_items", menuItemIdOrDocId, "menuItemId");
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

  return {
    uid,
    role,
    userId: safeStr(profile.userId) || profileDoc.id,
    profileDocId: profileDoc.id,
    organisationId: safeStr(profile.organisationId),
    isSuperAdmin: role === "super_admin",
    isSalesPerson: role === "sales_person",
  };
}

function resolveOrganisationIdentifier(docSnap) {
  const data = docSnap.data() || {};
  return safeStr(data.organisationId) || docSnap.id;
}

function resolveEventIdentifier(docSnap) {
  const data = docSnap.data() || {};
  return safeStr(data.eventId) || docSnap.id;
}

function chunkArray(values, size) {
  if (!Array.isArray(values) || values.length === 0) return [];
  const out = [];
  for (let i = 0; i < values.length; i += size) {
    out.push(values.slice(i, i + size));
  }
  return out;
}

function normalizeBoolean(value, fallback = false) {
  return typeof value === "boolean" ? value : fallback;
}

async function resolveSalesPersonScopeId(ctx, requestedSalesPersonId) {
  const requestedId = safeStr(requestedSalesPersonId);

  if (ctx.isSalesPerson) {
    const allowed = new Set(
      [safeStr(ctx.userId), safeStr(ctx.profileDocId), safeStr(ctx.uid)].filter(
        Boolean
      )
    );

    if (requestedId && !allowed.has(requestedId)) {
      throw new HttpsError(
        "permission-denied",
        "Sales person access denied for requested salesPersonId"
      );
    }

    return safeStr(ctx.userId) || safeStr(ctx.profileDocId) || safeStr(ctx.uid);
  }

  if (!ctx.isSuperAdmin) {
    if (requestedId) {
      throw new HttpsError(
        "permission-denied",
        "Only super admins can query another salesperson scope"
      );
    }
    return null;
  }

  if (!requestedId) return null;

  const salesPersonDoc = await findSalesPersonUserDoc(requestedId);
  if (!salesPersonDoc?.exists) {
    throw new HttpsError("not-found", "Sales person not found");
  }

  const data = salesPersonDoc.data() || {};
  return safeStr(data.userId) || salesPersonDoc.id;
}

async function findSuperAdminUserDoc(superAdminIdOrUserId) {
  const identifier = safeStr(superAdminIdOrUserId);
  if (!identifier) return null;

  const byDoc = await db.collection("users").doc(identifier).get();
  if (byDoc.exists) {
    const role = normalizeRole(byDoc.data()?.role);
    if (role === "super_admin") return byDoc;
  }

  const byUserId = await db
    .collection("users")
    .where("userId", "==", identifier)
    .limit(2)
    .get();
  if (!byUserId.empty) {
    const doc = byUserId.docs.find(
      (entry) => normalizeRole(entry.data()?.role) === "super_admin"
    );
    if (doc) return doc;
  }

  const bySuperAdminId = await db
    .collection("users")
    .where("superAdminId", "==", identifier)
    .limit(2)
    .get();
  if (!bySuperAdminId.empty) {
    const doc = bySuperAdminId.docs.find(
      (entry) => normalizeRole(entry.data()?.role) === "super_admin"
    );
    if (doc) return doc;
  }

  return null;
}

async function countActiveEventsForOrganisationIds(organisationIds) {
  const scopedOrgIds = [
    ...new Set(
      (Array.isArray(organisationIds) ? organisationIds : [])
        .map((id) => safeStr(id))
        .filter(Boolean)
    ),
  ];

  if (scopedOrgIds.length === 0) return 0;

  let total = 0;
  for (const batch of chunkArray(scopedOrgIds, 30)) {
    const agg = await db
      .collection("events")
      .where("organisationId", "in", batch)
      .where("isDisabled", "==", false)
      .count()
      .get();
    total += agg.data().count || 0;
  }
  return total;
}

async function getActiveEventIdsForOrganisationIds(organisationIds) {
  const scopedOrgIds = [
    ...new Set(
      (Array.isArray(organisationIds) ? organisationIds : [])
        .map((id) => safeStr(id))
        .filter(Boolean)
    ),
  ];
  if (scopedOrgIds.length === 0) return [];

  const eventIds = [];
  for (const batch of chunkArray(scopedOrgIds, 30)) {
    const snapshot = await db
      .collection("events")
      .where("organisationId", "in", batch)
      .where("isDisabled", "==", false)
      .get();

    for (const doc of snapshot.docs) {
      const eventId = resolveEventIdentifier(doc);
      if (eventId) eventIds.push(eventId);
    }
  }

  return [...new Set(eventIds)];
}

async function countActiveGuestsForEventIds(eventIds) {
  const scopedEventIds = [
    ...new Set(
      (Array.isArray(eventIds) ? eventIds : [])
        .map((id) => safeStr(id))
        .filter(Boolean)
    ),
  ];
  if (scopedEventIds.length === 0) return 0;

  let total = 0;
  for (const batch of chunkArray(scopedEventIds, 30)) {
    const agg = await db
      .collection("guests")
      .where("eventId", "in", batch)
      .where("isDisabled", "==", false)
      .count()
      .get();
    total += agg.data().count || 0;
  }
  return total;
}

function serializeDocWithId(docSnap, overrides = {}) {
  return serializeForCallable({
    ...docSnap.data(),
    docId: docSnap.id,
    ...overrides,
  });
}

async function assertMenuAccess(ctx, menuDoc) {
  const menuData = menuDoc.data() || {};
  const menuOrganisationId = safeStr(menuData.organisationId);
  assertOrganisationAccess(ctx, menuOrganisationId);
}

async function assertMenuItemAccess(ctx, menuItemDoc) {
  const data = menuItemDoc.data() || {};
  let organisationId = safeStr(data.organisationId);

  if (!organisationId) {
    const menuId = safeStr(data.menuId);
    if (menuId) {
      const menuDoc = await findMenuDoc(menuId);
      if (menuDoc?.exists) {
        organisationId = safeStr(menuDoc.data()?.organisationId);
      }
    }
  }

  assertOrganisationAccess(ctx, organisationId);
}

async function commitWritesInBatches(writeOps) {
  if (!Array.isArray(writeOps) || writeOps.length === 0) return;

  let batch = db.batch();
  let opCount = 0;

  for (const op of writeOps) {
    if (op.type === "delete") {
      batch.delete(op.ref);
    } else if (op.type === "update") {
      batch.update(op.ref, op.data || {});
    } else if (op.type === "set") {
      batch.set(op.ref, op.data || {}, op.options || {});
    }

    opCount += 1;
    if (opCount >= BATCH_WRITE_LIMIT) {
      await batch.commit();
      batch = db.batch();
      opCount = 0;
    }
  }

  if (opCount > 0) {
    await batch.commit();
  }
}

async function ensureGuestAccess(ctx, guestDoc) {
  if (ctx.isSuperAdmin || ctx.isSalesPerson) return;

  const guest = guestDoc.data() || {};
  const eventId = safeStr(guest.eventId);
  if (!eventId) {
    throw new HttpsError("permission-denied", "Guest access denied");
  }

  const eventDoc = await findEventDoc(eventId);
  if (!eventDoc?.exists) {
    throw new HttpsError("permission-denied", "Guest access denied");
  }

  const eventData = eventDoc.data() || {};
  assertOrganisationAccess(ctx, safeStr(eventData.organisationId));
}

async function generateUniqueBatchId() {
  for (let i = 0; i < MAX_BATCH_ID_ATTEMPTS; i++) {
    const candidate = Math.floor(100000 + Math.random() * 900000).toString();
    const existing = await db
      .collection("guests")
      .where("batchId", "==", candidate)
      .limit(1)
      .get();

    if (existing.empty) return candidate;
  }

  throw new HttpsError(
    "internal",
    "Failed to generate unique batch ID after multiple attempts"
  );
}

export const getOrganisationBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const organisationId = safeStr(request.data?.organisationId);
  if (!organisationId) {
    throw new HttpsError("invalid-argument", "organisationId is required");
  }

  const orgDoc = await findOrganisationDoc(organisationId);
  if (!orgDoc?.exists) {
    throw new HttpsError("not-found", "Organisation not found");
  }

  const data = orgDoc.data() || {};
  const resolvedOrganisationId = safeStr(data.organisationId) || orgDoc.id;
  assertOrganisationAccess(ctx, resolvedOrganisationId);

  return {
    organisation: serializeForCallable({
      ...data,
      organisationId: resolvedOrganisationId,
      docId: orgDoc.id,
    }),
  };
});

export const getAllOrganisationsBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);

  // Super admins and sales people can see all organisations.
  if (ctx.isSuperAdmin || ctx.isSalesPerson) {
    const snapshot = await db.collection("organisations").get();
    const organisations = snapshot.docs.map((doc) =>
      serializeForCallable({
        ...doc.data(),
        organisationId: safeStr(doc.data()?.organisationId) || doc.id,
        docId: doc.id,
      })
    );
    return { organisations };
  }

  // Admin users are scoped to their organisation.
  if (!ctx.organisationId) {
    return { organisations: [] };
  }

  const orgDoc = await findOrganisationDoc(ctx.organisationId);
  if (!orgDoc?.exists) {
    return { organisations: [] };
  }

  return {
    organisations: [
      serializeForCallable({
        ...orgDoc.data(),
        organisationId: safeStr(orgDoc.data()?.organisationId) || orgDoc.id,
        docId: orgDoc.id,
      }),
    ],
  };
});

export const updateOrganisationBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const incoming = request.data?.organisation;
  if (!incoming || typeof incoming !== "object") {
    throw new HttpsError("invalid-argument", "organisation payload is required");
  }

  const organisationId = safeStr(incoming.organisationId);
  if (!organisationId) {
    throw new HttpsError("invalid-argument", "organisationId is required");
  }

  const orgDoc = await findOrganisationDoc(organisationId);
  if (!orgDoc?.exists) {
    throw new HttpsError("not-found", "Organisation not found");
  }

  const existing = orgDoc.data() || {};
  const resolvedOrganisationId = safeStr(existing.organisationId) || orgDoc.id;
  assertOrganisationAccess(ctx, resolvedOrganisationId);

  const updateData = { ...incoming };
  updateData.organisationId = resolvedOrganisationId;
  updateData.createdAt = existing.createdAt ?? FieldValue.serverTimestamp();
  updateData.modifiedDate = FieldValue.serverTimestamp();

  await orgDoc.ref.set(updateData, { merge: true });
  const updated = await orgDoc.ref.get();

  return {
    organisation: serializeForCallable({
      ...updated.data(),
      organisationId: safeStr(updated.data()?.organisationId) || updated.id,
      docId: updated.id,
    }),
  };
});

export const updateOrganisationMonthlyBillingBySalesAndAdmin = createInternalCallable(
  async (request) => {
    const ctx = await requireSalesAndAdminUserByPortalContext(request);
    assertSuperAdminAccess(ctx);

    const organisationId = safeStr(request.data?.organisationId);
    if (!organisationId) {
      throw new HttpsError("invalid-argument", "organisationId is required");
    }

    const monthlyBillingAmountCents = parseOptionalNonNegativeInt(
      request.data?.monthlyBillingAmountCents ??
        request.data?.subscriptionChargeAmountCents
    );
    if (monthlyBillingAmountCents === null) {
      throw new HttpsError(
        "invalid-argument",
        "monthlyBillingAmountCents must be a non-negative integer"
      );
    }

    const orgDoc = await findOrganisationDoc(organisationId);
    if (!orgDoc?.exists) {
      throw new HttpsError("not-found", "Organisation not found");
    }

    const existing = orgDoc.data() || {};
    const monthlyBillingAmountDisplay = formatMonthlyBillingDisplay(
      monthlyBillingAmountCents,
      existing.currency
    );

    await orgDoc.ref.set(
      {
        monthlyBillingAmountCents,
        monthlyBillingAmountDisplay,
        modifiedDate: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );

    return {
      organisationId: safeStr(existing.organisationId) || orgDoc.id,
      monthlyBillingAmountCents,
      monthlyBillingAmountDisplay,
    };
  }
);

export const updateOrganisationBillingModelBySalesAndAdmin = createInternalCallable(
  async (request) => {
    const ctx = await requireSalesAndAdminUserByPortalContext(request);
    assertSuperAdminAccess(ctx);

    const organisationId = safeStr(request.data?.organisationId);
    if (!organisationId) {
      throw new HttpsError("invalid-argument", "organisationId is required");
    }

    const billingModel = parseBillingModel(request.data?.billingModel);
    if (!billingModel) {
      throw new HttpsError(
        "invalid-argument",
        "billingModel must be usage_based or flat_subscription"
      );
    }

    const orgDoc = await findOrganisationDoc(organisationId);
    if (!orgDoc?.exists) {
      throw new HttpsError("not-found", "Organisation not found");
    }

    const existing = orgDoc.data() || {};
    await orgDoc.ref.set(
      {
        billingModel,
        modifiedDate: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );

    return {
      organisationId: safeStr(existing.organisationId) || orgDoc.id,
      billingModel,
    };
  }
);

export const getAllEventsBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const organisationId = safeStr(request.data?.organisationId);
  if (!organisationId) {
    throw new HttpsError("invalid-argument", "organisationId is required");
  }

  assertOrganisationAccess(ctx, organisationId);

  const snapshot = await db
    .collection("events")
    .where("organisationId", "==", organisationId)
    .get();

  const events = snapshot.docs.map((doc) =>
    serializeForCallable({
      ...doc.data(),
      docId: doc.id,
    })
  );

  return { events };
});

export const getEventByIdBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const eventId = safeStr(request.data?.eventId);
  if (!eventId) {
    throw new HttpsError("invalid-argument", "eventId is required");
  }

  const eventDoc = await findEventDoc(eventId);
  if (!eventDoc?.exists) {
    throw new HttpsError("not-found", "Event not found");
  }

  const eventData = eventDoc.data() || {};
  assertOrganisationAccess(ctx, safeStr(eventData.organisationId));

  return {
    event: serializeForCallable({
      ...eventData,
      docId: eventDoc.id,
    }),
  };
});

export const updateEventBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const eventPayload = request.data?.event;
  if (!eventPayload || typeof eventPayload !== "object") {
    throw new HttpsError("invalid-argument", "event payload is required");
  }

  const eventId = safeStr(eventPayload.eventId || request.data?.eventId);
  if (!eventId) {
    throw new HttpsError("invalid-argument", "eventId is required");
  }

  const eventDoc = await findEventDoc(eventId);
  if (!eventDoc?.exists) {
    throw new HttpsError("not-found", "Event not found");
  }

  const existing = eventDoc.data() || {};
  assertOrganisationAccess(ctx, safeStr(existing.organisationId));

  const updateData = { ...eventPayload };
  delete updateData.docId;
  updateData.createdAt = existing.createdAt ?? FieldValue.serverTimestamp();
  updateData.startDateTime = toTimestampIfDateLike(updateData.startDateTime);
  updateData.endDateTime = toTimestampIfDateLike(updateData.endDateTime);
  updateData.rsvpDeadline = toTimestampIfDateLike(updateData.rsvpDeadline);
  updateData.updatedAt = FieldValue.serverTimestamp();

  await eventDoc.ref.set(updateData, { merge: true });
  return { ok: true };
});

export const deleteEventBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const eventId = safeStr(request.data?.eventId);
  if (!eventId) {
    throw new HttpsError("invalid-argument", "eventId is required");
  }

  const eventDoc = await findEventDoc(eventId);
  if (!eventDoc?.exists) {
    throw new HttpsError("not-found", "Event not found");
  }

  const eventData = eventDoc.data() || {};
  assertOrganisationAccess(ctx, safeStr(eventData.organisationId));

  await eventDoc.ref.delete();
  return { ok: true };
});

export const updateEventFieldsBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const eventId = safeStr(request.data?.eventId);
  const fields = request.data?.fields;
  const deletedFields = Array.isArray(request.data?.deletedFields)
    ? request.data.deletedFields.map((f) => safeStr(f)).filter(Boolean)
    : [];

  if (!eventId) {
    throw new HttpsError("invalid-argument", "eventId is required");
  }
  if (!fields || typeof fields !== "object") {
    throw new HttpsError("invalid-argument", "fields payload is required");
  }

  const eventDoc = await findEventDoc(eventId);
  if (!eventDoc?.exists) {
    throw new HttpsError("not-found", "Event not found");
  }

  const eventData = eventDoc.data() || {};
  assertOrganisationAccess(ctx, safeStr(eventData.organisationId));

  const updateData = { ...fields, updatedAt: FieldValue.serverTimestamp() };
  for (const fieldName of deletedFields) {
    updateData[fieldName] = FieldValue.delete();
  }

  await eventDoc.ref.update(updateData);
  const updated = await eventDoc.ref.get();
  return {
    event: serializeForCallable({
      ...updated.data(),
      docId: updated.id,
    }),
  };
});

export const updateEventStatusBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const eventId = safeStr(request.data?.eventId);
  const status = safeStr(request.data?.status);
  if (!eventId || !status) {
    throw new HttpsError("invalid-argument", "eventId and status are required");
  }

  const eventDoc = await findEventDoc(eventId);
  if (!eventDoc?.exists) {
    throw new HttpsError("not-found", "Event not found");
  }

  const eventData = eventDoc.data() || {};
  assertOrganisationAccess(ctx, safeStr(eventData.organisationId));

  await eventDoc.ref.update({
    status,
    updatedAt: FieldValue.serverTimestamp(),
  });

  return { ok: true };
});

export const chooseDemographicSetForEventBySalesAndAdmin = createInternalCallable(
  async (request) => {
    const ctx = await requireSalesAndAdminUser(request);
    const eventId = safeStr(request.data?.eventId);
    const questionSetId = safeStr(request.data?.questionSetId);
    if (!eventId || !questionSetId) {
      throw new HttpsError(
        "invalid-argument",
        "eventId and questionSetId are required"
      );
    }

    const eventDoc = await findEventDoc(eventId);
    if (!eventDoc?.exists) {
      throw new HttpsError("not-found", "Event not found");
    }

    const eventData = eventDoc.data() || {};
    assertOrganisationAccess(ctx, safeStr(eventData.organisationId));

    await eventDoc.ref.update({
      selectedDemographicQuestionSetId: questionSetId,
      updatedAt: FieldValue.serverTimestamp(),
    });

    await eventDoc.ref.collection("guestResponses").add({
      type: "demographic_selection",
      questionSetId,
      actorUserId: ctx.uid,
      createdAt: FieldValue.serverTimestamp(),
    });

    return { ok: true };
  }
);

export const getVenuesBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const organisationId = safeStr(request.data?.organisationId);
  if (!organisationId) {
    throw new HttpsError("invalid-argument", "organisationId is required");
  }

  assertOrganisationAccess(ctx, organisationId);

  const snapshot = await db
    .collection("venues")
    .where("organisationId", "==", organisationId)
    .where("isDisabled", "==", false)
    .orderBy("name")
    .get();

  const venues = snapshot.docs.map((doc) => {
    const data = doc.data() || {};
    return serializeForCallable({
      ...data,
      venueID: safeStr(data.venueID) || doc.id,
      docId: doc.id,
    });
  });

  return { venues };
});

export const getVenueByIdBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const venueId = safeStr(request.data?.venueId);
  if (!venueId) {
    throw new HttpsError("invalid-argument", "venueId is required");
  }

  const venueDoc = await findVenueDoc(venueId);
  if (!venueDoc?.exists) {
    throw new HttpsError("not-found", "Venue not found");
  }

  const venueData = venueDoc.data() || {};
  assertOrganisationAccess(ctx, safeStr(venueData.organisationId));

  return {
    venue: serializeForCallable({
      ...venueData,
      venueID: safeStr(venueData.venueID) || venueDoc.id,
      docId: venueDoc.id,
    }),
  };
});

export const updateVenueBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const venuePayload = request.data?.venue;
  if (!venuePayload || typeof venuePayload !== "object") {
    throw new HttpsError("invalid-argument", "venue payload is required");
  }

  const venueId = safeStr(venuePayload.venueID || request.data?.venueId);
  if (!venueId) {
    throw new HttpsError("invalid-argument", "venueID is required");
  }

  const venueDoc = await findVenueDoc(venueId);
  if (!venueDoc?.exists) {
    throw new HttpsError("not-found", "Venue not found");
  }

  const existing = venueDoc.data() || {};
  assertOrganisationAccess(ctx, safeStr(existing.organisationId));

  const updateData = { ...venuePayload };
  delete updateData.docId;
  updateData.venueID = safeStr(existing.venueID) || venueDoc.id;
  updateData.organisationId =
    safeStr(updateData.organisationId) || safeStr(existing.organisationId);
  updateData.createdAt = existing.createdAt ?? FieldValue.serverTimestamp();
  updateData.modifiedAt = FieldValue.serverTimestamp();

  await venueDoc.ref.set(updateData, { merge: true });
  const updated = await venueDoc.ref.get();

  return {
    venue: serializeForCallable({
      ...updated.data(),
      venueID: safeStr(updated.data()?.venueID) || updated.id,
      docId: updated.id,
    }),
  };
});

export const deleteVenueBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const venueId = safeStr(request.data?.venueId);
  if (!venueId) {
    throw new HttpsError("invalid-argument", "venueId is required");
  }

  const venueDoc = await findVenueDoc(venueId);
  if (!venueDoc?.exists) {
    throw new HttpsError("not-found", "Venue not found");
  }

  const venueData = venueDoc.data() || {};
  assertOrganisationAccess(ctx, safeStr(venueData.organisationId));

  await venueDoc.ref.update({
    isDisabled: true,
    modifiedAt: FieldValue.serverTimestamp(),
  });

  return { ok: true };
});

export const saveGuestBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const guestPayload = request.data?.guest;
  if (!guestPayload || typeof guestPayload !== "object") {
    throw new HttpsError("invalid-argument", "guest payload is required");
  }

  const eventId = safeStr(guestPayload.eventId);
  if (!eventId) {
    throw new HttpsError("invalid-argument", "guest.eventId is required");
  }

  const eventDoc = await findEventDoc(eventId);
  if (!eventDoc?.exists) {
    throw new HttpsError("not-found", "Event not found");
  }

  const eventData = eventDoc.data() || {};
  assertOrganisationAccess(ctx, safeStr(eventData.organisationId));

  const guestId = safeStr(guestPayload.guestId) || uuidv4();
  const batchId = safeStr(guestPayload.batchId) || (await generateUniqueBatchId());

  const guestData = {
    ...guestPayload,
    guestId,
    batchId,
    isDisabled: guestPayload.isDisabled === true,
    isInvited: guestPayload.isInvited === true,
    isCompanion: guestPayload.isCompanion === true,
    createdAt: FieldValue.serverTimestamp(),
    modifiedAt: FieldValue.serverTimestamp(),
  };

  delete guestData.docId;

  const guestRef = db.collection("guests").doc(guestId);
  await guestRef.set(guestData);
  const saved = await guestRef.get();

  return {
    guest: serializeForCallable({
      ...saved.data(),
      docId: saved.id,
      guestId: safeStr(saved.data()?.guestId) || saved.id,
    }),
  };
});

export const updateGuestBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const guestPayload = request.data?.guest;
  if (!guestPayload || typeof guestPayload !== "object") {
    throw new HttpsError("invalid-argument", "guest payload is required");
  }

  const guestId = safeStr(guestPayload.guestId || request.data?.guestId);
  if (!guestId) {
    throw new HttpsError("invalid-argument", "guestId is required");
  }

  const guestDoc = await findGuestDoc(guestId);
  if (!guestDoc?.exists) {
    throw new HttpsError("not-found", "Guest not found");
  }

  await ensureGuestAccess(ctx, guestDoc);

  const existing = guestDoc.data() || {};
  const updateData = {
    ...guestPayload,
    createdAt: existing.createdAt ?? FieldValue.serverTimestamp(),
    modifiedAt: FieldValue.serverTimestamp(),
  };
  delete updateData.docId;

  await guestDoc.ref.set(updateData, { merge: true });
  const updated = await guestDoc.ref.get();

  return {
    guest: serializeForCallable({
      ...updated.data(),
      docId: updated.id,
      guestId: safeStr(updated.data()?.guestId) || updated.id,
    }),
  };
});

export const deleteGuestBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const guestId = safeStr(request.data?.guestId);
  if (!guestId) {
    throw new HttpsError("invalid-argument", "guestId is required");
  }

  const guestDoc = await findGuestDoc(guestId);
  if (!guestDoc?.exists) {
    throw new HttpsError("not-found", "Guest not found");
  }

  await ensureGuestAccess(ctx, guestDoc);
  await guestDoc.ref.delete();

  return { ok: true };
});

export const getCurrentUserProfileBySalesAndAdmin = createInternalCallable(async (request) => {
  const uid = requireAuthenticatedUid(request);
  const authEmail = safeStr(request.auth?.token?.email);
  const profileDoc = await findUserDocByUidOrEmail(uid, authEmail);

  if (!profileDoc?.exists) {
    return { profile: null };
  }

  return {
    profile: serializeDocWithId(profileDoc, {
      userId: safeStr(profileDoc.data()?.userId) || profileDoc.id,
    }),
  };
});

export const ensureCurrentUserProfileBySalesAndAdmin = createInternalCallable(
  async (request) => {
    const uid = requireAuthenticatedUid(request);
    const inputEmail = safeStr(request.data?.email || request.auth?.token?.email);
    const displayName = safeStr(
      request.data?.displayName || request.auth?.token?.name
    );

    const existingDoc = await findUserDocByUidOrEmail(uid, inputEmail);
    if (existingDoc?.exists) {
      return {
        profile: serializeDocWithId(existingDoc, {
          userId: safeStr(existingDoc.data()?.userId) || existingDoc.id,
        }),
      };
    }

    const userRef = db.collection("users").doc(uid);
    await userRef.set(
      {
        uid,
        userId: uid,
        email: inputEmail || null,
        name: displayName || null,
        displayName: displayName || null,
        role: "admin",
        organisationId: null,
        isDisabled: false,
        createdAt: FieldValue.serverTimestamp(),
        modifiedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );

    const saved = await userRef.get();
    return {
      profile: serializeDocWithId(saved, {
        userId: safeStr(saved.data()?.userId) || saved.id,
      }),
    };
  }
);

export const getMenusBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const requestedOrganisationId = safeStr(request.data?.organisationId);

  let query = db.collection("menus");

  if (requestedOrganisationId) {
    assertOrganisationAccess(ctx, requestedOrganisationId);
    query = query.where("organisationId", "==", requestedOrganisationId);
  } else if (!ctx.isSuperAdmin && !ctx.isSalesPerson) {
    if (!ctx.organisationId) {
      return { menus: [] };
    }
    query = query.where("organisationId", "==", ctx.organisationId);
  }

  const snapshot = await query.orderBy("createdAt", "desc").get();
  const menus = snapshot.docs.map((doc) =>
    serializeDocWithId(doc, {
      menuId: safeStr(doc.data()?.menuId) || doc.id,
    })
  );

  return { menus };
});

export const createMenuBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const menuPayload = request.data?.menu;
  if (!menuPayload || typeof menuPayload !== "object") {
    throw new HttpsError("invalid-argument", "menu payload is required");
  }

  const organisationId = safeStr(menuPayload.organisationId);
  const name = safeStr(menuPayload.name);
  if (!organisationId || !name) {
    throw new HttpsError(
      "invalid-argument",
      "menu.organisationId and menu.name are required"
    );
  }

  assertOrganisationAccess(ctx, organisationId);

  const requestedMenuId = safeStr(menuPayload.menuId);
  const menuRef = requestedMenuId
    ? db.collection("menus").doc(requestedMenuId)
    : db.collection("menus").doc();
  const menuId = menuRef.id;

  const description = safeStr(menuPayload.description);
  const coverImagePath = safeStr(menuPayload.coverImagePath);
  const imageUrl = safeStr(menuPayload.imageUrl);

  await menuRef.set({
    menuId,
    organisationId,
    name,
    description: description || null,
    coverImagePath: coverImagePath || "",
    imageUrl: imageUrl || null,
    isDisabled: menuPayload.isDisabled === true,
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  });

  const saved = await menuRef.get();
  return {
    menu: serializeDocWithId(saved, {
      menuId: safeStr(saved.data()?.menuId) || saved.id,
    }),
  };
});

export const updateMenuFieldsBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const menuId = safeStr(request.data?.menuId);
  const fields = request.data?.fields;

  if (!menuId) {
    throw new HttpsError("invalid-argument", "menuId is required");
  }
  if (!fields || typeof fields !== "object") {
    throw new HttpsError("invalid-argument", "fields payload is required");
  }

  const menuDoc = await findMenuDoc(menuId);
  if (!menuDoc?.exists) {
    throw new HttpsError("not-found", "Menu not found");
  }

  await assertMenuAccess(ctx, menuDoc);

  const updateData = {
    ...fields,
    updatedAt: FieldValue.serverTimestamp(),
  };

  await menuDoc.ref.update(updateData);
  const updated = await menuDoc.ref.get();

  return {
    menu: serializeDocWithId(updated, {
      menuId: safeStr(updated.data()?.menuId) || updated.id,
    }),
  };
});

export const deleteMenuAndItemsBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const menuId = safeStr(request.data?.menuId);
  if (!menuId) {
    throw new HttpsError("invalid-argument", "menuId is required");
  }

  const menuDoc = await findMenuDoc(menuId);
  if (!menuDoc?.exists) {
    throw new HttpsError("not-found", "Menu not found");
  }

  await assertMenuAccess(ctx, menuDoc);

  const resolvedMenuId = safeStr(menuDoc.data()?.menuId) || menuDoc.id;
  const menuItemsSnap = await db
    .collection("menu_items")
    .where("menuId", "==", resolvedMenuId)
    .get();

  const ops = menuItemsSnap.docs.map((doc) => ({ type: "delete", ref: doc.ref }));
  ops.push({ type: "delete", ref: menuDoc.ref });
  await commitWritesInBatches(ops);

  return {
    ok: true,
    deletedMenuId: resolvedMenuId,
    deletedMenuItemsCount: menuItemsSnap.size,
  };
});

export const getMenuItemsForMenuBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const menuId = safeStr(request.data?.menuId);
  if (!menuId) {
    throw new HttpsError("invalid-argument", "menuId is required");
  }

  const menuDoc = await findMenuDoc(menuId);
  if (!menuDoc?.exists) {
    throw new HttpsError("not-found", "Menu not found");
  }

  await assertMenuAccess(ctx, menuDoc);
  const resolvedMenuId = safeStr(menuDoc.data()?.menuId) || menuDoc.id;

  const snapshot = await db
    .collection("menu_items")
    .where("menuId", "==", resolvedMenuId)
    .orderBy("category")
    .orderBy("createdAt", "asc")
    .get();

  const menuItems = snapshot.docs.map((doc) =>
    serializeDocWithId(doc, {
      menuItemId: safeStr(doc.data()?.menuItemId) || doc.id,
    })
  );

  return { menuItems };
});

export const getMenuItemByIdBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const menuItemId = safeStr(request.data?.menuItemId);
  if (!menuItemId) {
    throw new HttpsError("invalid-argument", "menuItemId is required");
  }

  const menuItemDoc = await findMenuItemDoc(menuItemId);
  if (!menuItemDoc?.exists) {
    throw new HttpsError("not-found", "Menu item not found");
  }

  await assertMenuItemAccess(ctx, menuItemDoc);

  return {
    menuItem: serializeDocWithId(menuItemDoc, {
      menuItemId: safeStr(menuItemDoc.data()?.menuItemId) || menuItemDoc.id,
    }),
  };
});

export const getMenuItemsByIdsBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const requested = Array.isArray(request.data?.menuItemIds)
    ? request.data.menuItemIds
    : [];

  const ids = [...new Set(requested.map((v) => safeStr(v)).filter(Boolean))];
  if (ids.length === 0) {
    return { menuItems: [] };
  }

  const byId = new Map();
  const chunkSize = 10;

  for (let i = 0; i < ids.length; i += chunkSize) {
    const chunk = ids.slice(i, i + chunkSize);
    const snap = await db
      .collection("menu_items")
      .where(FieldPath.documentId(), "in", chunk)
      .get();

    for (const doc of snap.docs) {
      await assertMenuItemAccess(ctx, doc);
      byId.set(
        doc.id,
        serializeDocWithId(doc, {
          menuItemId: safeStr(doc.data()?.menuItemId) || doc.id,
        })
      );
    }
  }

  const menuItems = ids.map((id) => byId.get(id)).filter(Boolean);
  return { menuItems };
});

export const getDemographicQuestionSetsBySalesAndAdmin = createInternalCallable(
  async (request) => {
    const ctx = await requireSalesAndAdminUser(request);
    const organisationId = safeStr(request.data?.organisationId);
    const userId = safeStr(request.data?.userId);

    let query = db
      .collection("demographicQuestionSets")
      .where("isDisabled", "==", false);

    if (organisationId) {
      assertOrganisationAccess(ctx, organisationId);
      query = query.where("organisationId", "==", organisationId);
    } else {
      const scopedUserId =
        userId || (!ctx.isSuperAdmin && !ctx.isSalesPerson ? ctx.uid : "");

      if (!scopedUserId) {
        return { questionSets: [] };
      }
      if (!ctx.isSuperAdmin && !ctx.isSalesPerson && scopedUserId !== ctx.uid) {
        throw new HttpsError("permission-denied", "Question set access denied");
      }
      query = query.where("userId", "==", scopedUserId);
    }

    const snapshot = await query.get();
    const questionSets = snapshot.docs.map((doc) =>
      serializeDocWithId(doc, {
        questionSetId: safeStr(doc.data()?.questionSetId) || doc.id,
      })
    );

    return { questionSets };
  }
);

export const getGuestsByEventBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const eventId = safeStr(request.data?.eventId);
  if (!eventId) {
    throw new HttpsError("invalid-argument", "eventId is required");
  }

  const eventDoc = await findEventDoc(eventId);
  if (!eventDoc?.exists) {
    throw new HttpsError("not-found", "Event not found");
  }

  const eventData = eventDoc.data() || {};
  assertOrganisationAccess(ctx, safeStr(eventData.organisationId));

  const resolvedEventId = safeStr(eventData.eventId) || eventDoc.id;
  const snapshot = await db
    .collection("guests")
    .where("eventId", "==", resolvedEventId)
    .get();

  const guests = snapshot.docs.map((doc) =>
    serializeDocWithId(doc, {
      guestId: safeStr(doc.data()?.guestId) || doc.id,
    })
  );

  return { guests };
});

export const getGuestByIdBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const guestId = safeStr(request.data?.guestId);
  if (!guestId) {
    throw new HttpsError("invalid-argument", "guestId is required");
  }

  const guestDoc = await findGuestDoc(guestId);
  if (!guestDoc?.exists) {
    throw new HttpsError("not-found", "Guest not found");
  }

  await ensureGuestAccess(ctx, guestDoc);
  return {
    guest: serializeDocWithId(guestDoc, {
      guestId: safeStr(guestDoc.data()?.guestId) || guestDoc.id,
    }),
  };
});

export const markGuestsInvitedBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  const requestedGuestIds = Array.isArray(request.data?.guestIds)
    ? request.data.guestIds
    : [];
  const guestIds = [
    ...new Set(requestedGuestIds.map((v) => safeStr(v)).filter(Boolean)),
  ];

  if (guestIds.length === 0) {
    throw new HttpsError("invalid-argument", "guestIds are required");
  }

  const missingGuestIds = [];
  const updateOps = [];

  for (const guestId of guestIds) {
    const guestDoc = await findGuestDoc(guestId);
    if (!guestDoc?.exists) {
      missingGuestIds.push(guestId);
      continue;
    }

    await ensureGuestAccess(ctx, guestDoc);
    updateOps.push({
      type: "update",
      ref: guestDoc.ref,
      data: {
        isInvited: true,
        modifiedAt: FieldValue.serverTimestamp(),
      },
    });
  }

  await commitWritesInBatches(updateOps);

  return {
    ok: true,
    updatedCount: updateOps.length,
    missingGuestIds,
  };
});

export const checkSalesPersonRefCodeExistsBySalesAndAdmin = createInternalCallable(
  async (request) => {
    const ctx = await requireSalesAndAdminUser(request);
    assertSuperAdminAccess(ctx);

    const refCode = safeStr(request.data?.refCode);
    if (!refCode) {
      throw new HttpsError("invalid-argument", "refCode is required");
    }

    const snapshot = await db
      .collection("users")
      .where("refCode", "==", refCode)
      .where("role", "==", "sales_person")
      .limit(1)
      .get();

    return { exists: !snapshot.empty };
  }
);

export const getAllSalesPeopleBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  assertSuperAdminAccess(ctx);

  const includeDisabled = request.data?.includeDisabled === true;
  const snapshot = await db
    .collection("users")
    .where("role", "==", "sales_person")
    .get();

  const salesPeople = snapshot.docs
    .map((doc) => serializeDocWithId(doc, { userId: safeStr(doc.data()?.userId) || doc.id }))
    .filter((person) => includeDisabled || person.isDisabled !== true);

  return { salesPeople };
});

export const getSalesPersonByIdBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  assertSuperAdminAccess(ctx);

  const salesPersonId = safeStr(request.data?.salesPersonId);
  if (!salesPersonId) {
    throw new HttpsError("invalid-argument", "salesPersonId is required");
  }

  const salesPersonDoc = await findSalesPersonUserDoc(salesPersonId);
  if (!salesPersonDoc?.exists) {
    throw new HttpsError("not-found", `Sales person not found: ${salesPersonId}`);
  }

  return {
    salesPerson: serializeDocWithId(salesPersonDoc, {
      userId: safeStr(salesPersonDoc.data()?.userId) || salesPersonDoc.id,
    }),
  };
});

export const getSalesPersonByEmailBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  assertSuperAdminAccess(ctx);

  const email = safeStr(request.data?.email).toLowerCase();
  const includeDisabled = request.data?.includeDisabled === true;
  if (!email) {
    throw new HttpsError("invalid-argument", "email is required");
  }

  const snapshot = await db
    .collection("users")
    .where("role", "==", "sales_person")
    .where("email", "==", email)
    .limit(1)
    .get();

  if (snapshot.empty) {
    return { salesPerson: null };
  }

  const doc = snapshot.docs[0];
  const data = doc.data() || {};
  if (!includeDisabled && data.isDisabled === true) {
    return { salesPerson: null };
  }

  return {
    salesPerson: serializeDocWithId(doc, {
      userId: safeStr(data.userId) || doc.id,
    }),
  };
});

export const updateSalesPersonBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  assertSuperAdminAccess(ctx);

  const payload = request.data?.salesPerson;
  if (!payload || typeof payload !== "object") {
    throw new HttpsError("invalid-argument", "salesPerson payload is required");
  }

  const salesPersonId = safeStr(payload.userId || request.data?.salesPersonId);
  if (!salesPersonId) {
    throw new HttpsError("invalid-argument", "salesPerson.userId is required");
  }

  const salesPersonDoc = await findSalesPersonUserDoc(salesPersonId);
  if (!salesPersonDoc?.exists) {
    throw new HttpsError("not-found", `Sales person not found: ${salesPersonId}`);
  }

  const existing = salesPersonDoc.data() || {};
  const existingRole = normalizeRole(existing.role);
  if (existingRole !== "sales_person") {
    throw new HttpsError("failed-precondition", "Target user is not a sales person");
  }

  const incomingEmail = safeStr(payload.email).toLowerCase();
  if (incomingEmail && incomingEmail !== safeStr(existing.email).toLowerCase()) {
    const emailCheck = await db
      .collection("users")
      .where("email", "==", incomingEmail)
      .limit(2)
      .get();
    for (const doc of emailCheck.docs) {
      if (doc.id !== salesPersonDoc.id) {
        throw new HttpsError(
          "already-exists",
          "A user with this email already exists"
        );
      }
    }
  }

  const updateData = {
    userId: safeStr(existing.userId) || salesPersonDoc.id,
    name: safeStr(payload.name) || safeStr(existing.name),
    email: incomingEmail || safeStr(existing.email),
    role: "sales_person",
    country: safeStr(payload.country || existing.country) || null,
    address: safeStr(payload.address || existing.address) || null,
    city: safeStr(payload.city || existing.city) || null,
    state: safeStr(payload.state || existing.state) || null,
    refCode: safeStr(payload.refCode || existing.refCode) || null,
    isDisabled: payload.isDisabled === true,
    managedByOrgIds:
      Array.isArray(payload.managedByOrgIds) ? payload.managedByOrgIds : existing.managedByOrgIds ?? null,
    organisationId:
      safeStr(payload.organisationId || existing.organisationId) || null,
    createdAt: existing.createdAt ?? FieldValue.serverTimestamp(),
    modifiedAt: FieldValue.serverTimestamp(),
  };

  await salesPersonDoc.ref.set(updateData, { merge: true });
  const updated = await salesPersonDoc.ref.get();

  return {
    salesPerson: serializeDocWithId(updated, {
      userId: safeStr(updated.data()?.userId) || updated.id,
    }),
  };
});

export const restoreSalesPersonBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUser(request);
  assertSuperAdminAccess(ctx);

  const salesPersonId = safeStr(request.data?.salesPersonId);
  if (!salesPersonId) {
    throw new HttpsError("invalid-argument", "salesPersonId is required");
  }

  const salesPersonDoc = await findSalesPersonUserDoc(salesPersonId);
  if (!salesPersonDoc?.exists) {
    throw new HttpsError("not-found", `Sales person not found: ${salesPersonId}`);
  }

  const data = salesPersonDoc.data() || {};
  if (normalizeRole(data.role) !== "sales_person") {
    throw new HttpsError("failed-precondition", "Target user is not a sales person");
  }

  await salesPersonDoc.ref.update({
    isDisabled: false,
    modifiedAt: FieldValue.serverTimestamp(),
  });

  return { ok: true };
});

export const permanentlyDeleteSalesPersonBySalesAndAdmin = createInternalCallable(
  async (request) => {
    const ctx = await requireSalesAndAdminUser(request);
    assertSuperAdminAccess(ctx);

    const salesPersonId = safeStr(request.data?.salesPersonId);
    if (!salesPersonId) {
      throw new HttpsError("invalid-argument", "salesPersonId is required");
    }

    const salesPersonDoc = await findSalesPersonUserDoc(salesPersonId);
    if (!salesPersonDoc?.exists) {
      throw new HttpsError("not-found", `Sales person not found: ${salesPersonId}`);
    }

    const data = salesPersonDoc.data() || {};
    if (normalizeRole(data.role) !== "sales_person") {
      throw new HttpsError(
        "failed-precondition",
        "Target user is not a sales person"
      );
    }

    await salesPersonDoc.ref.delete();
    return { ok: true };
  }
);

export const getCompaniesWithEventCountsBySalesAndAdmin = createInternalCallable(
  async (request) => {
    const ctx = await requireSalesAndAdminUserByPortalContext(request);
    const scopedSalesPersonId = await resolveSalesPersonScopeId(
      ctx,
      request.data?.salesPersonId
    );

    let organisationDocs = [];

    if (scopedSalesPersonId) {
      const organisationsSnapshot = await db
        .collection("organisations")
        .where("assignedSalesPersonId", "==", scopedSalesPersonId)
        .get();
      organisationDocs = organisationsSnapshot.docs;
    } else if (!ctx.isSuperAdmin && !ctx.isSalesPerson) {
      if (!ctx.organisationId) return { companies: [] };
      const scopedOrganisationDoc = await findOrganisationDoc(ctx.organisationId);
      if (!scopedOrganisationDoc?.exists) return { companies: [] };
      organisationDocs = [scopedOrganisationDoc];
    } else {
      const organisationsSnapshot = await db.collection("organisations").get();
      organisationDocs = organisationsSnapshot.docs;
    }

    const organisationIds = [
      ...new Set(
        organisationDocs.map((doc) => resolveOrganisationIdentifier(doc)).filter(Boolean)
      ),
    ];

    const eventCountsByOrganisationId = {};
    for (const batch of chunkArray(organisationIds, 30)) {
      const eventsSnapshot = await db
        .collection("events")
        .where("organisationId", "in", batch)
        .where("isDisabled", "==", false)
        .get();

      for (const eventDoc of eventsSnapshot.docs) {
        const eventOrgId = safeStr(eventDoc.data()?.organisationId);
        if (!eventOrgId) continue;
        eventCountsByOrganisationId[eventOrgId] =
          (eventCountsByOrganisationId[eventOrgId] || 0) + 1;
      }
    }

    const salesPeopleSnapshot = await db
      .collection("users")
      .where("role", "==", "sales_person")
      .where("isDisabled", "==", false)
      .get();

    const salesPeopleById = new Map();
    for (const salesDoc of salesPeopleSnapshot.docs) {
      const salesData = salesDoc.data() || {};
      const userId = safeStr(salesData.userId) || salesDoc.id;
      const summary = {
        name: safeStr(salesData.name),
        email: safeStr(salesData.email).toLowerCase(),
      };
      salesPeopleById.set(userId, summary);
      salesPeopleById.set(salesDoc.id, summary);
    }

    const companies = organisationDocs.map((organisationDoc) => {
      const organisationData = organisationDoc.data() || {};
      const organisationId = resolveOrganisationIdentifier(organisationDoc);
      const assignedSalesPersonId =
        safeStr(organisationData.assignedSalesPersonId) || null;
      const salesPersonData = assignedSalesPersonId
        ? salesPeopleById.get(assignedSalesPersonId) || null
        : null;

      return serializeForCallable({
        organisationId,
        companyName: safeStr(organisationData.name) || "Unknown",
        eventCount: eventCountsByOrganisationId[organisationId] || 0,
        salesPersonId: assignedSalesPersonId,
        salesPersonName: salesPersonData?.name || null,
        salesPersonEmail: salesPersonData?.email || null,
        createdAt: organisationData.createdAt || null,
        isDisabled: organisationData.isDisabled === true,
        isCrmDisabled: organisationData.isCrmDisabled === true,
        ...getBillingSummary(organisationData),
      });
    });

    return { companies };
  }
);

export const getCompanySummaryBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUserByPortalContext(request);
  const organisationId = safeStr(request.data?.organisationId);

  if (!organisationId) {
    throw new HttpsError("invalid-argument", "organisationId is required");
  }

  const organisationDoc = await findOrganisationDoc(organisationId);
  if (!organisationDoc?.exists) {
    throw new HttpsError("not-found", "Organisation not found");
  }

  const organisationData = organisationDoc.data() || {};
  const resolvedOrganisationId = resolveOrganisationIdentifier(organisationDoc);
  assertOrganisationAccess(ctx, resolvedOrganisationId);

  const eventAggregate = await db
    .collection("events")
    .where("organisationId", "==", resolvedOrganisationId)
    .where("isDisabled", "==", false)
    .count()
    .get();

  const assignedSalesPersonId =
    safeStr(organisationData.assignedSalesPersonId) || null;
  let salesPersonName = null;
  let salesPersonEmail = null;

  if (assignedSalesPersonId) {
    const salesDoc = await findSalesPersonUserDoc(assignedSalesPersonId);
    if (salesDoc?.exists) {
      const salesData = salesDoc.data() || {};
      salesPersonName = safeStr(salesData.name) || null;
      salesPersonEmail = safeStr(salesData.email).toLowerCase() || null;
    }
  }

  return {
    company: serializeForCallable({
      organisationId: resolvedOrganisationId,
      companyName: safeStr(organisationData.name) || "Unknown",
      eventCount: eventAggregate.data().count || 0,
      salesPersonId: assignedSalesPersonId,
      salesPersonName,
      salesPersonEmail,
      createdAt: organisationData.createdAt || null,
      isDisabled: organisationData.isDisabled === true,
      isCrmDisabled: organisationData.isCrmDisabled === true,
      ...getBillingSummary(organisationData),
    }),
  };
});

export const assignSalesPersonToCompanyBySalesAndAdmin = createInternalCallable(
  async (request) => {
    const ctx = await requireSalesAndAdminUserByPortalContext(request);
    assertSuperAdminAccess(ctx);

    const organisationId = safeStr(request.data?.organisationId);
    const salesPersonId = safeStr(request.data?.salesPersonId);

    if (!organisationId) {
      throw new HttpsError("invalid-argument", "organisationId is required");
    }
    if (!salesPersonId) {
      throw new HttpsError("invalid-argument", "salesPersonId is required");
    }

    const organisationDoc = await findOrganisationDoc(organisationId);
    if (!organisationDoc?.exists) {
      throw new HttpsError("not-found", "Organisation not found");
    }

    const salesPersonDoc = await findSalesPersonUserDoc(salesPersonId);
    if (!salesPersonDoc?.exists) {
      throw new HttpsError("not-found", "Sales person not found");
    }

    const salesPersonData = salesPersonDoc.data() || {};
    if (normalizeRole(salesPersonData.role) !== "sales_person") {
      throw new HttpsError("failed-precondition", "Target user is not a sales person");
    }

    const resolvedSalesPersonId = safeStr(salesPersonData.userId) || salesPersonDoc.id;

    await organisationDoc.ref.update({
      assignedSalesPersonId: resolvedSalesPersonId,
      modifiedAt: FieldValue.serverTimestamp(),
    });

    return {
      ok: true,
      assignedSalesPersonId: resolvedSalesPersonId,
    };
  }
);

export const removeSalesPersonFromCompanyBySalesAndAdmin = createInternalCallable(
  async (request) => {
    const ctx = await requireSalesAndAdminUserByPortalContext(request);
    assertSuperAdminAccess(ctx);

    const organisationId = safeStr(request.data?.organisationId);
    if (!organisationId) {
      throw new HttpsError("invalid-argument", "organisationId is required");
    }

    const organisationDoc = await findOrganisationDoc(organisationId);
    if (!organisationDoc?.exists) {
      throw new HttpsError("not-found", "Organisation not found");
    }

    await organisationDoc.ref.update({
      assignedSalesPersonId: FieldValue.delete(),
      modifiedAt: FieldValue.serverTimestamp(),
    });

    return { ok: true };
  }
);

export const getDashboardMetricsBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUserByPortalContext(request);
  const scopedSalesPersonId = await resolveSalesPersonScopeId(
    ctx,
    request.data?.salesPersonId
  );

  let organisationsCount = 0;
  let scopedOrganisationIds = [];

  if (scopedSalesPersonId) {
    const organisationsSnapshot = await db
      .collection("organisations")
      .where("assignedSalesPersonId", "==", scopedSalesPersonId)
      .where("isDisabled", "==", false)
      .get();
    organisationsCount = organisationsSnapshot.docs.length;
    scopedOrganisationIds = organisationsSnapshot.docs
      .map((doc) => resolveOrganisationIdentifier(doc))
      .filter(Boolean);
  } else if (!ctx.isSuperAdmin && !ctx.isSalesPerson) {
    if (ctx.organisationId) {
      const orgDoc = await findOrganisationDoc(ctx.organisationId);
      if (orgDoc?.exists && orgDoc.data()?.isDisabled !== true) {
        organisationsCount = 1;
        scopedOrganisationIds = [resolveOrganisationIdentifier(orgDoc)];
      }
    }
  } else {
    const organisationsAgg = await db
      .collection("organisations")
      .where("isDisabled", "==", false)
      .count()
      .get();
    organisationsCount = organisationsAgg.data().count || 0;
  }

  let eventsCount = 0;
  let guestsCount = 0;

  const isScopedMetrics = scopedSalesPersonId || (!ctx.isSuperAdmin && !ctx.isSalesPerson);
  if (isScopedMetrics) {
    eventsCount = await countActiveEventsForOrganisationIds(scopedOrganisationIds);
    const eventIds = await getActiveEventIdsForOrganisationIds(scopedOrganisationIds);
    guestsCount = await countActiveGuestsForEventIds(eventIds);
  } else {
    const eventsAgg = await db
      .collection("events")
      .where("isDisabled", "==", false)
      .count()
      .get();
    const guestsAgg = await db
      .collection("guests")
      .where("isDisabled", "==", false)
      .count()
      .get();

    eventsCount = eventsAgg.data().count || 0;
    guestsCount = guestsAgg.data().count || 0;
  }

  let salesPeopleCount = 0;
  if (ctx.isSuperAdmin && !scopedSalesPersonId) {
    const salesPeopleAgg = await db
      .collection("users")
      .where("role", "==", "sales_person")
      .where("isDisabled", "==", false)
      .count()
      .get();
    salesPeopleCount = salesPeopleAgg.data().count || 0;
  }

  return {
    guests: guestsCount,
    events: eventsCount,
    organisations: organisationsCount,
    salesPeople: salesPeopleCount,
  };
});

export const getAllSuperAdminsBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUserByPortalContext(request);
  assertSuperAdminAccess(ctx);

  const includeDisabled = normalizeBoolean(request.data?.includeDisabled, false);
  const includeDeleted = normalizeBoolean(request.data?.includeDeleted, false);

  const snapshot = await db
    .collection("users")
    .where("role", "==", "super_admin")
    .get();

  const superAdmins = snapshot.docs
    .map((doc) => {
      const data = doc.data() || {};
      return serializeForCallable({
        ...data,
        docId: doc.id,
        userId: safeStr(data.userId) || doc.id,
        superAdminId: safeStr(data.superAdminId) || safeStr(data.userId) || doc.id,
      });
    })
    .filter((admin) => includeDisabled || admin.isDisabled !== true)
    .filter((admin) => includeDeleted || admin.isDeleted !== true);

  return { superAdmins };
});

export const getSuperAdminByIdBySalesAndAdmin = createInternalCallable(async (request) => {
  const ctx = await requireSalesAndAdminUserByPortalContext(request);
  assertSuperAdminAccess(ctx);

  const superAdminId = safeStr(request.data?.superAdminId);
  if (!superAdminId) {
    throw new HttpsError("invalid-argument", "superAdminId is required");
  }

  const superAdminDoc = await findSuperAdminUserDoc(superAdminId);
  if (!superAdminDoc?.exists) {
    throw new HttpsError("not-found", "Super admin not found");
  }

  const data = superAdminDoc.data() || {};
  return {
    superAdmin: serializeForCallable({
      ...data,
      docId: superAdminDoc.id,
      userId: safeStr(data.userId) || superAdminDoc.id,
      superAdminId: safeStr(data.superAdminId) || safeStr(data.userId) || superAdminDoc.id,
    }),
  };
});
