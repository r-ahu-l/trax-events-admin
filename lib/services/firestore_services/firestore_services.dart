// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:trax_admin_portal/helper/firestore_helper.dart';
// import 'package:trax_admin_portal/models/organisation.dart';
// import 'package:trax_admin_portal/models/venue.dart';

// class FirestoreServices {
//   final _db = FirebaseFirestore.instance;

//   /// Reference to users collection in Firestore
//   late final CollectionReference<Map<String, dynamic>> usersRef;

//   /// Reference to events collection in Firestore
//   late final CollectionReference<Map<String, dynamic>> eventsRef;

//   /// Reference to guests collection in Firestore
//   late final CollectionReference<Map<String, dynamic>> guestsRef;

//   /// Reference to locations collection in Firestore
//   late final CollectionReference<Map<String, dynamic>> locationsRef;

//   /// Reference to organisations collection in Firestore
//   late final CollectionReference<Organisation> organisationsRef;

//   /// Reference to venues collection in Firestore
//   late final CollectionReference<Venue> venuesRef;

//   final CollectionReference<Map<String, dynamic>> menuItemsRef =
//       FirebaseFirestore.instance.collection('menu_items');

//   FirestoreServices() {
//     usersRef = _db.collection(usersCol);
//     eventsRef = _db.collection(eventsCol);
//     locationsRef = _db.collection(locationsCol);
//     guestsRef = _db.collection(guestsCol);
//     organisationsRef =
//         _db.collection(organisationCol).withConverter<Organisation>(
//               fromFirestore: (snap, _) => Organisation.fromFirestore(snap),
//               toFirestore: (value, _) => value.toFirestore(),
//             );
//     venuesRef = _db.collection(venuesCol).withConverter<Venue>(
//           fromFirestore: (snap, _) => Venue.fromFirestore(snap),
//           toFirestore: (value, _) => value.toFirestore(),
//         );
//   }

//   /*
//    * All FirestoreServices methods are intentionally commented out.
//    *
//    * This app now uses CloudFunctionsService + callable functions named
//    * with the ...BySalesAndAdmin suffix to access Firestore through backend.
//    *
//    * Migrated methods:
//    * addOrganisation, getOrganisation, getAllOrganisations, updateOrganisation,
//    * saveEvent, updateEvent, getAllEvents, getEventById, deleteEvent,
//    * saveSetQuestions, fetchAllSetQuestions, getMenus,
//    * saveGuest, updateGuest, deleteGuest, inviteGuest,
//    * saveGuestResponses, fetchGuestResponses, fetchAllGuestResponses,
//    * createVenue, getVenues, updateVenue, deleteVenue, getVenueById,
//    * createMenuItem, getAllMenus, updateMenuItem, deleteMenuItem,
//    * updateEventFields, updateEventStatus, writeResponseAudit,
//    * chooseMenuForEvent, addMenuItemToEvent, removeMenuItemFromEvent,
//    * chooseDemographicSetForEvent,
//    * createCompanionsWithGroupId, createCompanionAndLinkToInvitation,
//    * updateGuestsInvitedStatus, getGroupIdForMainGuest,
//    * getCompanionCountByGroupId, getInvitationById, validateGuestLogin.
//    */
// }
