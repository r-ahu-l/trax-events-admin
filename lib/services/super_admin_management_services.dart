import 'package:cloud_functions/cloud_functions.dart';
import 'package:get/get.dart';
import 'package:trax_admin_portal/models/super_admin_model.dart';
import 'package:trax_admin_portal/services/cloud_functions_services.dart';

/// Service class for managing super admins via Cloud Functions.
///
/// This service handles all CRUD operations for super admins, including:
/// - Creating new super admins (via cloud function)
/// - Fetching super admins (all, by ID)
/// - Updating super admin information (via cloud function)
/// - Soft deleting super admins (marking as disabled via cloud function)
/// - Deleting super admins (soft delete via cloud function)
class SuperAdminManagementServices {
  final FirebaseFunctions _functions = FirebaseFunctions.instance;
  final CloudFunctionsService _cloudFunctionsService =
      Get.find<CloudFunctionsService>();

  /// Creates a new super admin via cloud function.
  ///
  /// This calls the manageSuperAdmin cloud function with action='create'
  /// The function will:
  /// 1. Create Firebase Auth account
  /// 2. Set custom claims (role: super_admin)
  /// 3. Create Firestore document in users collection
  /// 4. Send password setup email
  ///
  /// Parameters:
  /// - [superAdmin]: The SuperAdminModel to create
  ///
  /// Returns the created SuperAdminModel with the UID from Firebase Auth.
  /// Throws [FirebaseFunctionsException] if the operation fails.
  Future<SuperAdminModel> createSuperAdmin(SuperAdminModel superAdmin) async {
    try {
      final callable = _functions.httpsCallable('manageSuperAdmin');
      final result = await callable.call({
        'action': 'create',
        'email': superAdmin.email,
        'name': superAdmin.name,
        if (superAdmin.phoneNumber != null)
          'phoneNumber': superAdmin.phoneNumber,
      });

      print('Super admin created: ${result.data}');

      final uid = result.data['uid'] as String;

      // Return the created super admin with the UID
      return superAdmin.copyWith(
        docId: uid,
        superAdminId: uid,
      );
    } on FirebaseFunctionsException catch (e) {
      print('Error creating super admin: ${e.message}');
      rethrow;
    } catch (e) {
      print('Unknown error creating super admin: $e');
      rethrow;
    }
  }

  /// Fetches all super admins via cloud function.
  ///
  /// By default, excludes disabled and deleted super admins unless flags are set.
  ///
  /// Parameters:
  /// - [includeDisabled]: Whether to include disabled super admins (default: false)
  /// - [includeDeleted]: Whether to include deleted super admins (default: false)
  ///
  /// Returns a list of all SuperAdminModel objects.
  /// Throws [FirebaseFunctionsException] if the fetch operation fails.
  Future<List<SuperAdminModel>> getAllSuperAdmins({
    bool includeDisabled = false,
    bool includeDeleted = false,
  }) async {
    try {
      final superAdmins = await _cloudFunctionsService.getAllSuperAdmins(
        includeDisabled: includeDisabled,
        includeDeleted: includeDeleted,
      );
      print('Fetched ${superAdmins.length} super admins from cloud function');
      return superAdmins;
    } on FirebaseFunctionsException catch (e) {
      print('Cloud function error fetching super admins: ${e.message}');
      rethrow;
    } catch (e) {
      print('Unknown error fetching super admins: $e');
      rethrow;
    }
  }

  /// Fetches a single super admin by ID via cloud function.
  ///
  /// Parameters:
  /// - [superAdminId]: The document ID of the super admin to fetch
  ///
  /// Returns the SuperAdminModel if found, null otherwise.
  /// Throws [FirebaseFunctionsException] if the fetch operation fails.
  Future<SuperAdminModel?> getSuperAdminById(String superAdminId) async {
    try {
      return await _cloudFunctionsService.getSuperAdminById(superAdminId);
    } on FirebaseFunctionsException catch (e) {
      print('Cloud function error fetching super admin: ${e.message}');
      rethrow;
    } catch (e) {
      print('Unknown error fetching super admin: $e');
      rethrow;
    }
  }

  /// Updates an existing super admin via cloud function.
  ///
  /// This calls the manageSuperAdmin cloud function with action='edit'
  /// The function will update the Firestore document and Firebase Auth display name.
  ///
  /// Parameters:
  /// - [superAdmin]: The SuperAdminModel with updated information
  ///
  /// Returns the updated SuperAdminModel.
  /// Throws [FirebaseFunctionsException] if the operation fails.
  Future<SuperAdminModel> updateSuperAdmin(SuperAdminModel superAdmin) async {
    try {
      final callable = _functions.httpsCallable('manageSuperAdmin');
      final result = await callable.call({
        'action': 'edit',
        'email': superAdmin.email,
        'name': superAdmin.name,
        if (superAdmin.phoneNumber != null)
          'phoneNumber': superAdmin.phoneNumber,
      });

      print('Super admin updated: ${result.data}');
      return superAdmin;
    } on FirebaseFunctionsException catch (e) {
      print('Error updating super admin: ${e.message}');
      rethrow;
    } catch (e) {
      print('Unknown error updating super admin: $e');
      rethrow;
    }
  }

  /// Disables or enables a super admin via cloud function.
  ///
  /// This calls the manageSuperAdmin cloud function with action='disable'
  /// This is a soft delete - the document remains but isDisabled is set to true.
  ///
  /// Parameters:
  /// - [email]: The email of the super admin to disable/enable
  /// - [isDisabled]: true to disable, false to enable
  ///
  /// Throws [FirebaseFunctionsException] if the operation fails.
  Future<void> setDisabledStatus(String email, bool isDisabled) async {
    try {
      final callable = _functions.httpsCallable('manageSuperAdmin');
      final result = await callable.call({
        'action': 'disable',
        'email': email,
        'isDisabled': isDisabled,
      });

      print(
          'Super admin ${isDisabled ? "disabled" : "enabled"}: ${result.data}');
    } on FirebaseFunctionsException catch (e) {
      print(
          'Error ${isDisabled ? "disabling" : "enabling"} super admin: ${e.message}');
      rethrow;
    } catch (e) {
      print(
          'Unknown error ${isDisabled ? "disabling" : "enabling"} super admin: $e');
      rethrow;
    }
  }

  /// Deletes or restores a super admin via cloud function (soft delete).
  ///
  /// This calls the manageSuperAdmin cloud function with action='delete'
  /// When deleted, the user is hidden from the app but remains in Firestore.
  ///
  /// Parameters:
  /// - [email]: The email of the super admin to delete/restore
  /// - [isDeleted]: true to delete, false to restore
  ///
  /// Throws [FirebaseFunctionsException] if the operation fails.
  Future<void> setDeletedStatus(String email, bool isDeleted) async {
    try {
      final callable = _functions.httpsCallable('manageSuperAdmin');
      final result = await callable.call({
        'action': 'delete',
        'email': email,
        'isDeleted': isDeleted,
      });

      print(
          'Super admin ${isDeleted ? "deleted" : "restored"}: ${result.data}');
    } on FirebaseFunctionsException catch (e) {
      print(
          'Error ${isDeleted ? "deleting" : "restoring"} super admin: ${e.message}');
      rethrow;
    } catch (e) {
      print(
          'Unknown error ${isDeleted ? "deleting" : "restoring"} super admin: $e');
      rethrow;
    }
  }

  /// Streams all super admins by periodically refreshing cloud-function data.
  ///
  /// This provides a real-time stream of super admin updates.
  ///
  /// Parameters:
  /// - [includeDisabled]: Whether to include disabled super admins (default: false)
  /// - [includeDeleted]: Whether to include deleted super admins (default: false)
  ///
  /// Returns a `Stream<List<SuperAdminModel>>`.
  Stream<List<SuperAdminModel>> streamSuperAdmins({
    bool includeDisabled = false,
    bool includeDeleted = false,
  }) async* {
    while (true) {
      yield await getAllSuperAdmins(
        includeDisabled: includeDisabled,
        includeDeleted: includeDeleted,
      );
      await Future.delayed(const Duration(seconds: 20));
    }
  }

  /// Resends password setup email to a super admin.
  ///
  /// This calls the manageSuperAdmin cloud function with action='create'
  /// for an existing user, which will send a password reset email.
  ///
  /// Parameters:
  /// - [superAdmin]: The SuperAdminModel to resend email to
  ///
  /// Throws [FirebaseFunctionsException] if the operation fails.
  Future<void> resendPasswordSetupEmail(SuperAdminModel superAdmin) async {
    try {
      final callable = _functions.httpsCallable('manageSuperAdmin');
      await callable.call({
        'action': 'create',
        'email': superAdmin.email,
        'name': superAdmin.name,
      });

      print('Password setup email resent to: ${superAdmin.email}');
    } on FirebaseFunctionsException catch (e) {
      print('Error resending password setup email: ${e.message}');
      rethrow;
    } catch (e) {
      print('Unknown error resending password setup email: $e');
      rethrow;
    }
  }

  /// Reset password for a super admin
  ///
  /// Sends a password reset email to the super admin's email address.
  /// This allows them to reset their password if they forgot it or need to change it.
  ///
  /// Parameters:
  /// - [email]: The email address of the super admin
  ///
  /// Throws [FirebaseFunctionsException] if the operation fails.
  Future<void> resetPassword(String email) async {
    try {
      final callable = _functions.httpsCallable('manageSuperAdmin');
      await callable.call({
        'action': 'reset_password',
        'email': email,
      });

      print('Password reset email sent to: $email');
    } on FirebaseFunctionsException catch (e) {
      print('Error sending password reset email: ${e.message}');
      rethrow;
    } catch (e) {
      print('Unknown error sending password reset email: $e');
      rethrow;
    }
  }
}
