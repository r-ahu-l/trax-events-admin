import {initializeApp, getApps} from "firebase-admin/app";
import { setGlobalOptions } from "firebase-functions/v2";

setGlobalOptions({ timeoutSeconds: 120, memory: "256MB" });

if (!getApps().length) {
  initializeApp();
}

export {signupAdmin} from "./signupAdmin.js";
export {saveCompanyInfo} from "./saveCompanyInfo.js";
export {checkOrganisationInfo} from "./checkOrganisationInfo.js";
export { sendInvitations } from "./sendInvitationForEvent.js";
export { submitDemographics } from "./submitDemographics.js";
export { getSelectedMenuItemsForInvitation } from "./getSelectedMenuItemsForInvitation.js";
export { submitMenuSelection } from "./submitMenuSelection.js";
export { getEventAnalytics } from "./getEventAnalytics.js";
export { createSalesPersonAccount } from "./createSalesPersonAccount.js";
export { disableSalesPersonAccount } from "./disableSalesPersonAccount.js";
export { manageSuperAdmin } from "./manageSuperAdmin.js";
export { getOrganisationPayments } from "./getOrganisationPayments.js";
export { assignFreeCredits } from "./assignFreeCredits.js";
export { verifyPasswordResetCode, confirmPasswordReset } from "./passwordReset.js";
export { toggleBlockStatus } from "./toggleBlockStatus.js";
export { loginBySalesAndAdmin } from "./authAccessBySalesAndAdmin.js";
export {
  uploadStorageObjectBySalesAndAdmin,
  getStorageDownloadUrlBySalesAndAdmin,
  getStorageDownloadUrlsBySalesAndAdmin,
  deleteStorageObjectBySalesAndAdmin,
} from "./storageAccessBySalesAndAdmin.js";
export {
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
  assignSalesPersonToCompanyBySalesAndAdmin,
  removeSalesPersonFromCompanyBySalesAndAdmin,
  getDashboardMetricsBySalesAndAdmin,
  getAllSuperAdminsBySalesAndAdmin,
  getSuperAdminByIdBySalesAndAdmin,
} from "./firestoreAccessBySalesAndAdmin.js";
