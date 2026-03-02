import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:get/get.dart';
import 'package:trax_admin_portal/models/organisation.dart';
import 'package:trax_admin_portal/models/user_model.dart';
import 'package:go_router/go_router.dart';
import 'package:trax_admin_portal/services/firestore_services/firestore_services.dart';
// Removed unused import for SharedPrefServices
import 'package:trax_admin_portal/services/cloud_functions_services.dart';
import 'package:trax_admin_portal/controller/global_controllers/snackbar_message_controller.dart';
import 'package:trax_admin_portal/utils/enums/user_type.dart';

class AuthController extends GetxController {
  /// Snackbar controller for showing global messages
  SnackbarMessageController? _snackbarController;
  late final FirestoreServices _firestoreServices;
  // Removed unused _sharedPrefServices
  late final CloudFunctionsService _cloudFunctionsService;

  final RxBool _isAuthenticated = false.obs;
  final RxBool _companyInfoExists = false.obs;

  bool get isAuthenticated => _isAuthenticated.value;
  bool get companyInfoExists => _companyInfoExists.value;

  var organisationId = RxnString();
  var userName = 'User'.obs;
  var isLoading = true.obs;
  var userRole = Rx<UserRole?>(null);
  var organisation = Rxn<Organisation>();
  var organisations =
      <Organisation>[].obs; // For super admin - all organisations
  var salesPerson =
      Rxn<UserModel>(); // ✅ Cached sales person data (with role = salesPerson)

  final FirebaseAuth firebaseAuth = FirebaseAuth.instance;

  AuthController()
      : _firestoreServices = Get.find<FirestoreServices>(),
        _cloudFunctionsService = Get.find<CloudFunctionsService>();

  @override
  void onInit() {
    super.onInit();

    // Get Snackbar controller if registered
    if (Get.isRegistered<SnackbarMessageController>()) {
      _snackbarController = Get.find<SnackbarMessageController>();
    }

    FirebaseAuth.instance.authStateChanges().listen((user) async {
      _isAuthenticated.value = user != null;

      if (user != null) {
        await loadUserProfile(user);
        // After loading profile, check if user is allowed
        if (!(isSuperAdmin || isSalesPerson)) {
          // Not allowed: logout, show message, and redirect
          await logout();
          _snackbarController?.showErrorMessage(
              'This portal is only for Super Admin and Sales Person accounts.');
          // Redirect to welcome page using GoRouter
          final context = Get.context;
          if (context != null) {
            // Use context.go to force navigation
            // ignore: use_build_context_synchronously
            Future.delayed(Duration.zero, () {
              // ignore: use_build_context_synchronously
              context.go('/welcome');
            });
          }
        }
      } else {
        organisationId.value = null;
        userRole.value = null;
        organisation.value = null;
        organisations.clear();
        salesPerson.value = null; // ✅ Clear cached sales person data
      }

      isLoading.value = false;
    });
  }

  void setOrganisationInfoExists(bool value) {
    _companyInfoExists.value = value;
  }

  void setAuthenticated(bool value) {
    _isAuthenticated.value = value;
  }

  Future<void> fetchOrganisation() async {
    if (organisationId.value == null || organisationId.value!.isEmpty) {
      print('Organisation ID is null or empty, cannot fetch organisation');
      organisation.value = null;
      return;
    }

    try {
      print('Fetching organisation with ID: ${organisationId.value}');
      final org =
          await _firestoreServices.getOrganisation(organisationId.value!);
      organisation.value = org;
      print('Organisation fetched successfully: ${org.name}');
    } catch (e) {
      print('Error fetching organisation: $e');
      organisation.value = null;
    }
  }

  // ───────────────────────────────────────────────────────────────
  // NEW: check org by looking at Firestore users/{uid}
  // ───────────────────────────────────────────────────────────────

  Future<void> checkOrganisationForCurrentUser() async {
    final user = firebaseAuth.currentUser;
    print('Current user: ${user?.uid}');
    if (user == null) {
      _companyInfoExists.value = false;
      organisationId.value = null;
      return;
    }

    // Prefer Firestore users/{uid}.organisationId
    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .get();
    final data = userDoc.data();
    final orgIdFromUser = data?['organisationId'] as String?;

    if (orgIdFromUser != null && orgIdFromUser.isNotEmpty) {
      organisationId.value = orgIdFromUser;
      _companyInfoExists.value = true;
      print('✅ Found organisationId on users/${user.uid}: $orgIdFromUser');
      return;
    }

    // Optional cloud function fallback (can also be removed later)
    final response = await _cloudFunctionsService.checkOrganisationInfo();
    _companyInfoExists.value = response.hasOrganisation;
    organisationId.value = response.organisationId;
  }

  bool get isAuthenticatedAndVerified {
    final currentUser = FirebaseAuth.instance.currentUser;
    return currentUser != null && currentUser.emailVerified;
  }

  Future<void> loadUserProfile([User? user]) async {
    print('🔍 loadUserProfile: Starting...');
    final currentUser = user ?? firebaseAuth.currentUser;
    if (currentUser == null) {
      print('⚠️ loadUserProfile: No current user, exiting');
      return;
    }

    print('🔍 loadUserProfile: Current user: ${currentUser.email}');
    print('🔍 loadUserProfile: Firebase Auth UID: ${currentUser.uid}');

    try {
      // First try to find user document by UID (preferred)
      print('🔍 loadUserProfile: Fetching user document by UID...');
      var userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(currentUser.uid)
          .get();

      // If not found by UID, try to find by email
      if (!userDoc.exists && currentUser.email != null) {
        print('🔍 loadUserProfile: Not found by UID, searching by email...');
        final querySnapshot = await FirebaseFirestore.instance
            .collection('users')
            .where('email', isEqualTo: currentUser.email)
            .limit(1)
            .get();

        if (querySnapshot.docs.isNotEmpty) {
          userDoc = querySnapshot.docs.first;
          print(
              '🔍 loadUserProfile: Found user document by email at: ${userDoc.id}');
        }
      }

      print('🔍 loadUserProfile: User document exists: ${userDoc.exists}');
      print('🔍 loadUserProfile: Document ID: ${userDoc.id}');

      if (userDoc.exists) {
        final data = userDoc.data()!;
        final roleString = data['role'] as String? ?? '';
        final orgId = data['organisationId'] as String?;
        final userIdField = data['userId'] as String?;

        print('🔍 loadUserProfile: Role: $roleString, OrgId: $orgId');
        print('🔍 loadUserProfile: userId field in doc: $userIdField');

        // Use the extension method to properly convert from Firestore format
        userRole.value = UserRoleExtension.fromFirestore(roleString);
        organisationId.value = orgId;

        print('🔍 loadUserProfile: Parsed UserRole: ${userRole.value}');

        // Check if user is a super admin
        if (userRole.value == UserRole.superAdmin) {
          print('✅ User is a super admin: ${data['name']}');
          salesPerson.value = null; // Clear any cached sales person data

          // Super admin: fetch all organisations
          try {
            organisations.value =
                await _firestoreServices.getAllOrganisations();
            _companyInfoExists.value = organisations.isNotEmpty;
            organisation.value =
                organisations.isNotEmpty ? organisations.first : null;
            print(
                '✅ Loaded ${organisations.length} organisations for super admin');
          } catch (e) {
            print('❌ Error fetching organisations for super admin: $e');
            organisations.clear();
            organisation.value = null;
            _companyInfoExists.value = false;
          }
          return; // Exit early for super admin
        }

        // Check if user is a sales person
        if (userRole.value == UserRole.salesPerson) {
          final isDisabled = data['isDisabled'] as bool? ?? false;

          if (!isDisabled) {
            // User is an active sales person
            print('✅ User is an active sales person: ${data['name']}');

            // Create UserModel from the data we already have
            salesPerson.value = UserModel.fromFirestore(data, currentUser.uid);
            organisationId.value = null;
            _companyInfoExists.value = false;
            organisation.value = null;

            // Sales people can view all organisations (like super admins)
            try {
              organisations.value =
                  await _firestoreServices.getAllOrganisations();
              print(
                  '✅ Loaded ${organisations.length} organisations for sales person');
            } catch (e) {
              print('❌ Error fetching organisations for sales person: $e');
              organisations.clear();
            }
            return; // Exit early for sales person
          } else {
            // Sales person is disabled
            print('⚠️ Sales person account is disabled');
            salesPerson.value = null;
            userRole.value = null;
            _snackbarController
                ?.showErrorMessage('Your account has been disabled.');
            return;
          }
        }
      }

      // User exists in Firestore but has no supported role
      if (userDoc.exists) {
        // Not a supported role
        userRole.value = null;
        organisationId.value = null;
        _companyInfoExists.value = false;
        organisation.value = null;
        organisations.clear();
        // Show friendly error message
        _snackbarController?.showErrorMessage(
            'This portal is only for Super Admin and Sales Person accounts.');
      } else {
        // User exists in Firebase Auth but not in Firestore yet.
        // This only happens for FIRST signup before handleNewUser runs.
        userRole.value = null;
        organisationId.value = null;
        _companyInfoExists.value = false;
        organisation.value = null;
      }
    } catch (e) {
      // Catch any Firestore or other exceptions and show a friendly message
      print('Error loading user profile: $e');
      userRole.value = null;
      organisationId.value = null;
      _companyInfoExists.value = false;
      organisation.value = null;
      organisations.clear();
      _snackbarController?.showErrorMessage(
          'This portal is only for Super Admin and Sales Person accounts.');
    }
  }

// ...existing code...
  bool get isVerified =>
      firebaseAuth.currentUser != null &&
      firebaseAuth.currentUser!.emailVerified;

  bool get isSuperAdmin => userRole.value == UserRole.superAdmin;
  bool get isSalesPerson => userRole.value == UserRole.salesPerson;

  /// Super admin: Set selected organisation
  void setSelectedOrganisation(Organisation org) {
    organisation.value = org;
    organisationId.value = org.organisationId;
    print(
        '✅ Super admin selected organisation: ${org.name} (ID: ${org.organisationId})');
  }

  /// Super admin: Clear selected organisation
  void clearSelectedOrganisation() {
    organisation.value = organisations.isNotEmpty ? organisations.first : null;
    organisationId.value = null;
    print('🧹 Cleared selected organisation for super admin');
  }

  Future<void> logout() async {
    await firebaseAuth.signOut();

    organisationId.value = null;
    userRole.value = null;
    organisation.value = null;
    organisations.clear();
    salesPerson.value = null; // ✅ Clear cached sales person data
  }
}
