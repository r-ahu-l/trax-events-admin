import { onCall, HttpsError } from "firebase-functions/v2/https";
import { FieldValue } from "firebase-admin/firestore";
import { POSTMARK_SERVER_TOKEN } from "./secrets.js";

import { db } from "./admin.js";
import { saveCompanyInfo } from "./saveCompanyInfo.js";
import { checkOrganisationInfo } from "./checkOrganisationInfo.js";
import { signupAdmin } from "./signupAdmin.js";
import { createSalesPersonAccount } from "./createSalesPersonAccount.js";
import { disableSalesPersonAccount } from "./disableSalesPersonAccount.js";
import { manageSuperAdmin } from "./manageSuperAdmin.js";
import { loginBySalesAndAdmin } from "./authAccessBySalesAndAdmin.js";
import { assignFreeCredits } from "./assignFreeCredits.js";
import { getOrganisationPayments } from "./getOrganisationPayments.js";
import { toggleBlockStatus } from "./toggleBlockStatus.js";
import { toggleCrmStatus } from "./toggleCrmStatus.js";
import {
  uploadStorageObjectBySalesAndAdmin,
  getStorageDownloadUrlBySalesAndAdmin,
  getStorageDownloadUrlsBySalesAndAdmin,
  deleteStorageObjectBySalesAndAdmin,
} from "./storageAccessBySalesAndAdmin.js";
import {
  getOrganisationBySalesAndAdmin,
  getAllOrganisationsBySalesAndAdmin,
  updateOrganisationBySalesAndAdmin,
  getAllEventsBySalesAndAdmin,
  getEventByIdBySalesAndAdmin,
  updateEventBySalesAndAdmin,
  deleteEventBySalesAndAdmin,
  updateEventFieldsBySalesAndAdmin,
  updateEventStatusBySalesAndAdmin,
  chooseDemographicSetForEventBySalesAndAdmin,
  getVenuesBySalesAndAdmin,
  getVenueByIdBySalesAndAdmin,
  updateVenueBySalesAndAdmin,
  deleteVenueBySalesAndAdmin,
  saveGuestBySalesAndAdmin,
  updateGuestBySalesAndAdmin,
  deleteGuestBySalesAndAdmin,
  getCurrentUserProfileBySalesAndAdmin,
  ensureCurrentUserProfileBySalesAndAdmin,
  getMenusBySalesAndAdmin,
  createMenuBySalesAndAdmin,
  updateMenuFieldsBySalesAndAdmin,
  deleteMenuAndItemsBySalesAndAdmin,
  getMenuItemsForMenuBySalesAndAdmin,
  getMenuItemByIdBySalesAndAdmin,
  getMenuItemsByIdsBySalesAndAdmin,
  getDemographicQuestionSetsBySalesAndAdmin,
  getGuestsByEventBySalesAndAdmin,
  getGuestByIdBySalesAndAdmin,
  markGuestsInvitedBySalesAndAdmin,
  checkSalesPersonRefCodeExistsBySalesAndAdmin,
  getAllSalesPeopleBySalesAndAdmin,
  getSalesPersonByIdBySalesAndAdmin,
  getSalesPersonByEmailBySalesAndAdmin,
  updateSalesPersonBySalesAndAdmin,
  restoreSalesPersonBySalesAndAdmin,
  permanentlyDeleteSalesPersonBySalesAndAdmin,
  getCompaniesWithEventCountsBySalesAndAdmin,
  getCompanySummaryBySalesAndAdmin,
  updateOrganisationMonthlyBillingBySalesAndAdmin,
  updateOrganisationBillingModelBySalesAndAdmin,
  assignSalesPersonToCompanyBySalesAndAdmin,
  removeSalesPersonFromCompanyBySalesAndAdmin,
  getDashboardMetricsBySalesAndAdmin,
  getAllSuperAdminsBySalesAndAdmin,
  getSuperAdminByIdBySalesAndAdmin,
} from "./firestoreAccessBySalesAndAdmin.js";

function safeStr(value) {
  return (value ?? "").toString().trim();
}

function normalizeKey(value) {
  return safeStr(value).toLowerCase().replace(/[\s-]/g, "_");
}

function stripRouteFields(data) {
  const payload = data && typeof data === "object" ? { ...data } : {};
  delete payload.type;
  delete payload.operation;
  return payload;
}

function callableRequest(request, data) {
  return {
    auth: request.auth,
    data,
    rawRequest: request.rawRequest,
    acceptsStreaming: request.acceptsStreaming,
  };
}

async function runCallable(callable, request, dataOverride) {
  const payload = dataOverride ?? stripRouteFields(request.data);
  return callable.run(callableRequest(request, payload));
}

function resolveRoute(matrix, type, operation, collectionName) {
  const byType = matrix[type];
  if (!byType) {
    throw new HttpsError(
      "invalid-argument",
      `Unsupported type "${type}" for ${collectionName}`
    );
  }
  const callable = byType[operation];
  if (!callable) {
    throw new HttpsError(
      "invalid-argument",
      `Unsupported operation "${operation}" for ${collectionName}`
    );
  }
  return callable;
}

function resolveTypeAndOperation(request, collectionName) {
  const type = normalizeKey(request.data?.type);
  const operation = normalizeKey(request.data?.operation);

  if (!type) {
    throw new HttpsError("invalid-argument", `type is required for ${collectionName}`);
  }
  if (!operation) {
    throw new HttpsError(
      "invalid-argument",
      `operation is required for ${collectionName}`
    );
  }

  return { type, operation };
}

async function attachUserToExistingOrganisationHandler(request) {
  const uid = safeStr(request.auth?.uid);
  if (!uid) {
    throw new HttpsError("unauthenticated", "Authentication required");
  }

  const organisationId = safeStr(request.data?.organisationId);
  if (!organisationId) {
    throw new HttpsError("invalid-argument", "organisationId is required");
  }

  let orgDoc = await db.collection("organisations").doc(organisationId).get();
  if (!orgDoc.exists) {
    const byField = await db
      .collection("organisations")
      .where("organisationId", "==", organisationId)
      .limit(1)
      .get();
    if (!byField.empty) {
      orgDoc = byField.docs[0];
    }
  }

  if (!orgDoc.exists) {
    throw new HttpsError("not-found", "Organisation not found");
  }

  const orgData = orgDoc.data() || {};
  const resolvedOrganisationId = safeStr(orgData.organisationId) || orgDoc.id;

  await db
    .collection("users")
    .doc(uid)
    .set(
      {
        userId: uid,
        organisationId: resolvedOrganisationId,
        modifiedAt: FieldValue.serverTimestamp(),
      },
      { merge: true }
    );

  return {
    ok: true,
    organisationId: resolvedOrganisationId,
  };
}

const ORGANISATION_ROUTES = {
  select: {
    one: getOrganisationBySalesAndAdmin,
    all: getAllOrganisationsBySalesAndAdmin,
    companies_with_event_counts: getCompaniesWithEventCountsBySalesAndAdmin,
    company_summary: getCompanySummaryBySalesAndAdmin,
    dashboard_metrics: getDashboardMetricsBySalesAndAdmin,
    check_organisation_info: checkOrganisationInfo,
  },
  edit: {
    update: updateOrganisationBySalesAndAdmin,
    update_subscription_charge: updateOrganisationMonthlyBillingBySalesAndAdmin,
    update_monthly_billing: updateOrganisationMonthlyBillingBySalesAndAdmin,
    update_billing_model: updateOrganisationBillingModelBySalesAndAdmin,
    assign_sales_person: assignSalesPersonToCompanyBySalesAndAdmin,
    remove_sales_person: removeSalesPersonFromCompanyBySalesAndAdmin,
    save_company_info: saveCompanyInfo,
    block_status: toggleBlockStatus,
    crm_status: toggleCrmStatus,
  },
};

const EVENT_ROUTES = {
  select: {
    one: getEventByIdBySalesAndAdmin,
    all: getAllEventsBySalesAndAdmin,
  },
  edit: {
    update: updateEventBySalesAndAdmin,
    fields: updateEventFieldsBySalesAndAdmin,
    status: updateEventStatusBySalesAndAdmin,
    block_status: toggleBlockStatus,
  },
  delete: {
    one: deleteEventBySalesAndAdmin,
  },
  other: {
    choose_demographic_set: chooseDemographicSetForEventBySalesAndAdmin,
  },
};

const VENUE_ROUTES = {
  select: {
    one: getVenueByIdBySalesAndAdmin,
    all: getVenuesBySalesAndAdmin,
  },
  edit: {
    update: updateVenueBySalesAndAdmin,
  },
  delete: {
    one: deleteVenueBySalesAndAdmin,
  },
};

const GUEST_ROUTES = {
  select: {
    one: getGuestByIdBySalesAndAdmin,
    by_event: getGuestsByEventBySalesAndAdmin,
  },
  edit: {
    create: saveGuestBySalesAndAdmin,
    update: updateGuestBySalesAndAdmin,
    mark_invited: markGuestsInvitedBySalesAndAdmin,
  },
  delete: {
    one: deleteGuestBySalesAndAdmin,
  },
};

const MENU_ROUTES = {
  select: {
    menus: getMenusBySalesAndAdmin,
    menu_item: getMenuItemByIdBySalesAndAdmin,
    menu_items_for_menu: getMenuItemsForMenuBySalesAndAdmin,
    menu_items_by_ids: getMenuItemsByIdsBySalesAndAdmin,
  },
  edit: {
    create_menu: createMenuBySalesAndAdmin,
    update_menu_fields: updateMenuFieldsBySalesAndAdmin,
  },
  delete: {
    menu_and_items: deleteMenuAndItemsBySalesAndAdmin,
  },
};

const QUESTION_SET_ROUTES = {
  select: {
    all: getDemographicQuestionSetsBySalesAndAdmin,
  },
};

const USER_ROUTES = {
  select: {
    current_profile: getCurrentUserProfileBySalesAndAdmin,
    check_sales_ref_code_exists: checkSalesPersonRefCodeExistsBySalesAndAdmin,
    sales_people: getAllSalesPeopleBySalesAndAdmin,
    sales_person_by_id: getSalesPersonByIdBySalesAndAdmin,
    sales_person_by_email: getSalesPersonByEmailBySalesAndAdmin,
    super_admins: getAllSuperAdminsBySalesAndAdmin,
    super_admin_by_id: getSuperAdminByIdBySalesAndAdmin,
  },
  edit: {
    update_sales_person: updateSalesPersonBySalesAndAdmin,
    restore_sales_person: restoreSalesPersonBySalesAndAdmin,
  },
  delete: {
    permanently_delete_sales_person: permanentlyDeleteSalesPersonBySalesAndAdmin,
  },
  other: {
    ensure_current_profile: ensureCurrentUserProfileBySalesAndAdmin,
    login: loginBySalesAndAdmin,
    signup_admin: signupAdmin,
    create_sales_person_account: createSalesPersonAccount,
    disable_sales_person_account: disableSalesPersonAccount,
    manage_super_admin: manageSuperAdmin,
  },
};

const STORAGE_ROUTES = {
  upload: {
    object: uploadStorageObjectBySalesAndAdmin,
  },
  select: {
    download_url: getStorageDownloadUrlBySalesAndAdmin,
    download_urls: getStorageDownloadUrlsBySalesAndAdmin,
  },
  delete: {
    object: deleteStorageObjectBySalesAndAdmin,
  },
};

const PAYMENT_ROUTES = {
  select: {
    organisation_payments: getOrganisationPayments,
  },
  edit: {
    assign_free_credits: assignFreeCredits,
  },
};

export const organisationsBySalesAndAdmin = onCall(async (request) => {
  const { type, operation } = resolveTypeAndOperation(request, "organisations");

  if (type === "other" && operation === "attach_user_to_existing_organisation") {
    return attachUserToExistingOrganisationHandler(request);
  }

  const callable = resolveRoute(
    ORGANISATION_ROUTES,
    type,
    operation,
    "organisations"
  );
  return runCallable(callable, request);
});

export const eventsBySalesAndAdmin = onCall(async (request) => {
  const { type, operation } = resolveTypeAndOperation(request, "events");
  const callable = resolveRoute(EVENT_ROUTES, type, operation, "events");
  return runCallable(callable, request);
});

export const venuesBySalesAndAdmin = onCall(async (request) => {
  const { type, operation } = resolveTypeAndOperation(request, "venues");
  const callable = resolveRoute(VENUE_ROUTES, type, operation, "venues");
  return runCallable(callable, request);
});

export const guestsBySalesAndAdmin = onCall(async (request) => {
  const { type, operation } = resolveTypeAndOperation(request, "guests");
  const callable = resolveRoute(GUEST_ROUTES, type, operation, "guests");
  return runCallable(callable, request);
});

export const menusBySalesAndAdmin = onCall(async (request) => {
  const { type, operation } = resolveTypeAndOperation(request, "menus");
  const callable = resolveRoute(MENU_ROUTES, type, operation, "menus");
  return runCallable(callable, request);
});

export const demographicQuestionSetsBySalesAndAdmin = onCall(async (request) => {
  const { type, operation } = resolveTypeAndOperation(
    request,
    "demographicQuestionSets"
  );
  const callable = resolveRoute(
    QUESTION_SET_ROUTES,
    type,
    operation,
    "demographicQuestionSets"
  );
  return runCallable(callable, request);
});

export const usersBySalesAndAdmin = onCall(
  { secrets: [POSTMARK_SERVER_TOKEN] },
  async (request) => {
    const { type, operation } = resolveTypeAndOperation(request, "users");
    const callable = resolveRoute(USER_ROUTES, type, operation, "users");
    return runCallable(callable, request);
  }
);

export const storageBySalesAndAdmin = onCall(async (request) => {
  const { type, operation } = resolveTypeAndOperation(request, "storage");
  const callable = resolveRoute(STORAGE_ROUTES, type, operation, "storage");
  return runCallable(callable, request);
});

export const paymentsBySalesAndAdmin = onCall(async (request) => {
  const { type, operation } = resolveTypeAndOperation(request, "payments");
  const callable = resolveRoute(PAYMENT_ROUTES, type, operation, "payments");
  return runCallable(callable, request);
});
