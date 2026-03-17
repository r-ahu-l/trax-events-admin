import {initializeApp, getApps} from "firebase-admin/app";
import { setGlobalOptions } from "firebase-functions/v2";

setGlobalOptions({ timeoutSeconds: 120, memory: "256MB" });

if (!getApps().length) {
  initializeApp();
}

export { sendInvitations } from "./sendInvitationForEvent.js";
export { submitDemographics } from "./submitDemographics.js";
export { getSelectedMenuItemsForInvitation } from "./getSelectedMenuItemsForInvitation.js";
export { submitMenuSelection } from "./submitMenuSelection.js";
export { getEventAnalytics } from "./getEventAnalytics.js";
export { createSuperAdminHandoffBySalesAndAdmin } from "./createSuperAdminHandoff.js";
export { verifyPasswordResetCode, confirmPasswordReset } from "./passwordReset.js";
export {
  organisationsBySalesAndAdmin,
  eventsBySalesAndAdmin,
  venuesBySalesAndAdmin,
  guestsBySalesAndAdmin,
  menusBySalesAndAdmin,
  demographicQuestionSetsBySalesAndAdmin,
  usersBySalesAndAdmin,
  storageBySalesAndAdmin,
  paymentsBySalesAndAdmin,
} from "./collectionAccessBySalesAndAdmin.js";
