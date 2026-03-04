import 'package:cloud_functions/cloud_functions.dart';
import 'package:trax_admin_portal/helper/ref_code_generator.dart';
import 'package:trax_admin_portal/models/user_model.dart';
import 'package:trax_admin_portal/utils/enums/user_type.dart';
import 'package:uuid/uuid.dart';

/// Service class for managing sales people in Firestore.
///
/// This service handles all CRUD operations for sales people, including:
/// - Creating new sales people
/// - Fetching sales people (all, by ID, by organisation)
/// - Updating sales person information
/// - Soft deleting sales people (marking as disabled)
///
/// Note: Sales people are now stored in the 'users' collection with role = salesPerson
class SalesPeopleManagementServices {
  final FirebaseFunctions _functions = FirebaseFunctions.instance;

  Map<String, String>? _routeLegacyFunction(String name) {
    switch (name) {
      case 'checkSalesPersonRefCodeExistsBySalesAndAdmin':
        return {
          'callable': 'usersBySalesAndAdmin',
          'type': 'select',
          'operation': 'check_sales_ref_code_exists',
        };
      case 'getAllSalesPeopleBySalesAndAdmin':
        return {
          'callable': 'usersBySalesAndAdmin',
          'type': 'select',
          'operation': 'sales_people',
        };
      case 'getSalesPersonByIdBySalesAndAdmin':
        return {
          'callable': 'usersBySalesAndAdmin',
          'type': 'select',
          'operation': 'sales_person_by_id',
        };
      case 'getSalesPersonByEmailBySalesAndAdmin':
        return {
          'callable': 'usersBySalesAndAdmin',
          'type': 'select',
          'operation': 'sales_person_by_email',
        };
      case 'updateSalesPersonBySalesAndAdmin':
        return {
          'callable': 'usersBySalesAndAdmin',
          'type': 'edit',
          'operation': 'update_sales_person',
        };
      case 'restoreSalesPersonBySalesAndAdmin':
        return {
          'callable': 'usersBySalesAndAdmin',
          'type': 'edit',
          'operation': 'restore_sales_person',
        };
      case 'permanentlyDeleteSalesPersonBySalesAndAdmin':
        return {
          'callable': 'usersBySalesAndAdmin',
          'type': 'delete',
          'operation': 'permanently_delete_sales_person',
        };
      case 'createSalesPersonAccount':
        return {
          'callable': 'usersBySalesAndAdmin',
          'type': 'other',
          'operation': 'create_sales_person_account',
        };
      case 'disableSalesPersonAccount':
        return {
          'callable': 'usersBySalesAndAdmin',
          'type': 'other',
          'operation': 'disable_sales_person_account',
        };
      default:
        return null;
    }
  }

  Future<Map<String, dynamic>> _callMapFunction(
    String name,
    Map<String, dynamic> payload,
  ) async {
    final route = _routeLegacyFunction(name);
    final callableName = route?['callable'] ?? name;
    final routedPayload = route == null
        ? Map<String, dynamic>.from(payload)
        : <String, dynamic>{
            'type': route['type'],
            'operation': route['operation'],
            ...payload,
          };

    final callable = _functions.httpsCallable(callableName);
    final result = await callable.call(routedPayload);
    if (result.data is! Map) {
      throw Exception('Cloud function $callableName returned invalid response');
    }
    return Map<String, dynamic>.from(result.data as Map);
  }

  UserModel _userFromCallableMap(Map<String, dynamic> raw) {
    final data = Map<String, dynamic>.from(raw);
    final id = data['docId']?.toString();
    return UserModel.fromFirestore(data, id);
  }

  Map<String, dynamic> _salesPersonToCallablePayload(UserModel salesPerson) {
    return <String, dynamic>{
      if (salesPerson.userId != null && salesPerson.userId!.isNotEmpty)
        'userId': salesPerson.userId,
      'name': salesPerson.name,
      'email': salesPerson.email.toLowerCase(),
      'role': 'sales_person',
      'country': salesPerson.country,
      'isDisabled': salesPerson.isDisabled,
      'managedByOrgIds': salesPerson.managedByOrgIds,
      'organisationId': salesPerson.organisationId,
      'refCode': salesPerson.refCode,
      'address': salesPerson.address,
      'city': salesPerson.city,
      'state': salesPerson.state,
    };
  }

  /// Checks if a reference code already exists in Firestore
  /// Returns true if the code exists, false otherwise
  Future<bool> _refCodeExists(String refCode) async {
    try {
      final response = await _callMapFunction(
        'checkSalesPersonRefCodeExistsBySalesAndAdmin',
        {'refCode': refCode},
      );
      return response['exists'] == true;
    } catch (e) {
      print('Error checking refCode existence: $e');
      return false; // If check fails, assume it doesn't exist
    }
  }

  /// Generates a unique reference code for a sales person
  /// Checks for collisions and regenerates if necessary
  /// Max attempts: 10 (to prevent infinite loops)
  Future<String> _generateUniqueRefCode(String name) async {
    const maxAttempts = 10;

    for (int attempt = 0; attempt < maxAttempts; attempt++) {
      final refCode = attempt == 0
          ? RefCodeGenerator.generate(name)
          : RefCodeGenerator.regenerateDigits(RefCodeGenerator.generate(name));

      final exists = await _refCodeExists(refCode);

      if (!exists) {
        print('Generated unique refCode: $refCode (attempt ${attempt + 1})');
        return refCode;
      }

      print('RefCode $refCode already exists, trying again...');
    }

    // Fallback: if we still have collision after 10 attempts,
    // use timestamp-based suffix
    final timestamp = DateTime.now().millisecondsSinceEpoch % 1000;
    final fallbackCode =
        '${RefCodeGenerator.generate(name).substring(0, 3)}$timestamp';
    print('Using fallback refCode: $fallbackCode');
    return fallbackCode;
  }

  /// Creates a new sales person in Firestore.
  ///
  /// Generates a unique userId using UUID v4 if not provided.
  /// Generates a unique reference code (refCode) based on the person's name.
  /// Uses the userId as the Firestore document ID for consistency.
  /// Also creates a Firebase Auth account and sends password setup email.
  ///
  /// Parameters:
  /// - [salesPerson]: The UserModel to create (must have role = salesPerson)
  ///
  /// Returns the created UserModel with generated IDs and refCode.
  /// Throws [FirebaseFunctionsException] if the create operation fails.
  /// Throws [FirebaseFunctionsException] if account creation fails.
  Future<UserModel> createSalesPerson(UserModel salesPerson) async {
    try {
      if (salesPerson.role != UserRole.salesPerson) {
        throw Exception('User must have salesPerson role');
      }

      final uuid = Uuid();
      final userId =
          (salesPerson.userId != null && salesPerson.userId!.isNotEmpty)
              ? salesPerson.userId!
              : uuid.v4();

      // Generate unique reference code
      final refCode = await _generateUniqueRefCode(salesPerson.name);

      final toCreate = salesPerson.copyWith(
        userId: userId,
        refCode: refCode,
        isDisabled: false, // Sales people are enabled by default
      );

      // Step 1: Call cloud function FIRST to check for duplicates, create Auth, and Firestore doc
      // The cloud function will:
      // - Check if email already exists in Firestore
      // - Create Firebase Auth account
      // - Create Firestore document
      // - Send password reset email
      try {
        final result = await _callMapFunction('createSalesPersonAccount', {
          'email': toCreate.email,
          'name': toCreate.name,
          'salesPersonId': userId,
          'refCode': refCode, // Pass refCode to cloud function
          'address': toCreate.address,
          'city': toCreate.city,
          'state': toCreate.state,
          'country': toCreate.country,
        });

        print('Cloud function response: $result');
        print('Sales person created successfully via cloud function');
      } on FirebaseFunctionsException catch (e) {
        print('Error from cloud function: ${e.message}');
        // If cloud function fails, throw the error
        throw Exception('Failed to create sales person: ${e.message}');
      }

      print('Sales person created successfully: $userId');
      return toCreate;
    } on FirebaseFunctionsException catch (e) {
      print('Cloud function error creating sales person: ${e.message}');
      rethrow;
    } catch (e) {
      print('Unknown error creating sales person: $e');
      rethrow;
    }
  }

  /// Fetches all sales people from Firestore.
  ///
  /// By default, excludes disabled sales people unless [includeDisabled] is true.
  ///
  /// Parameters:
  /// - [includeDisabled]: Whether to include disabled sales people (default: false)
  ///
  /// Returns a list of all UserModel objects with role = salesPerson.
  /// Throws [FirebaseFunctionsException] if the fetch operation fails.
  Future<List<UserModel>> getAllSalesPeople({
    bool includeDisabled = false,
  }) async {
    try {
      final response = await _callMapFunction(
        'getAllSalesPeopleBySalesAndAdmin',
        {'includeDisabled': includeDisabled},
      );
      final salesPeople = (response['salesPeople'] as List? ?? const [])
          .whereType<Map>()
          .map((raw) => _userFromCallableMap(Map<String, dynamic>.from(raw)))
          .toList();

      print('Fetched ${salesPeople.length} sales people');
      return salesPeople;
    } on FirebaseFunctionsException catch (e) {
      print('Cloud function error fetching all sales people: ${e.message}');
      rethrow;
    } catch (e) {
      print('Unknown error fetching all sales people: $e');
      rethrow;
    }
  }

  /// Fetches a single sales person by their salesPersonId (userId).
  ///
  /// Parameters:
  /// - [salesPersonId]: The userId to search for
  ///
  /// Returns the UserModel if found.
  /// Throws [FirebaseFunctionsException] if the fetch operation fails.
  /// Throws [Exception] if the sales person is not found.
  Future<UserModel> getSalesPersonById(String salesPersonId) async {
    try {
      final response = await _callMapFunction(
        'getSalesPersonByIdBySalesAndAdmin',
        {'salesPersonId': salesPersonId},
      );
      final salesPersonRaw = response['salesPerson'];
      if (salesPersonRaw is! Map) {
        throw Exception('Sales person not found with ID: $salesPersonId');
      }
      final salesPerson =
          _userFromCallableMap(Map<String, dynamic>.from(salesPersonRaw));

      print('Fetched sales person: ${salesPerson.name}');
      return salesPerson;
    } on FirebaseFunctionsException catch (e) {
      print('Cloud function error fetching sales person: ${e.message}');
      rethrow;
    } catch (e) {
      print('Unknown error fetching sales person: $e');
      rethrow;
    }
  }

  /// Updates an existing sales person in Firestore.
  ///
  /// Uses the userId from the model to locate the document.
  /// Preserves createdAt timestamp and updates modifiedAt automatically.
  ///
  /// Parameters:
  /// - [salesPerson]: The updated UserModel (must have role = salesPerson)
  ///
  /// Returns the updated UserModel.
  /// Throws [FirebaseFunctionsException] if the update operation fails.
  /// Throws [Exception] if the sales person is not found.
  Future<UserModel> updateSalesPerson(UserModel salesPerson) async {
    try {
      if (salesPerson.role != UserRole.salesPerson) {
        throw Exception('User must have salesPerson role');
      }

      if (salesPerson.userId == null || salesPerson.userId!.isEmpty) {
        throw Exception('User ID is required for update');
      }

      final userId = salesPerson.userId!;
      final response = await _callMapFunction(
        'updateSalesPersonBySalesAndAdmin',
        {
          'salesPersonId': userId,
          'salesPerson': _salesPersonToCallablePayload(salesPerson),
        },
      );
      final updatedRaw = response['salesPerson'];
      if (updatedRaw is! Map) {
        throw Exception('Failed to update sales person: $userId');
      }
      final updated =
          _userFromCallableMap(Map<String, dynamic>.from(updatedRaw));

      print('Sales person updated successfully: $userId');
      return updated;
    } on FirebaseFunctionsException catch (e) {
      print('Cloud function error updating sales person: ${e.message}');
      rethrow;
    } catch (e) {
      print('Unknown error updating sales person: $e');
      rethrow;
    }
  }

  /// Soft deletes a sales person by marking them as disabled.
  ///
  /// This method uses a cloud function to:
  /// - Disable the Firebase Auth account
  /// - Mark the Firestore document as disabled
  ///
  /// This ensures the user cannot log in anymore and won't appear in normal queries.
  ///
  /// Parameters:
  /// - [salesPersonId]: The userId of the person to delete
  ///
  /// Throws [FirebaseFunctionsException] if the delete operation fails.
  /// Throws [Exception] if the sales person is not found.
  Future<void> deleteSalesPerson(String salesPersonId) async {
    try {
      // Call cloud function to disable both Auth and Firestore
      final result = await _callMapFunction('disableSalesPersonAccount', {
        'salesPersonId': salesPersonId,
      });

      print('Sales person disabled successfully: $result');
    } on FirebaseFunctionsException catch (e) {
      print('Error from cloud function: ${e.message}');

      // Re-throw with appropriate error message
      if (e.code == 'not-found') {
        throw Exception('Sales person not found with ID: $salesPersonId');
      } else if (e.code == 'invalid-argument') {
        throw Exception('Invalid sales person: ${e.message}');
      } else if (e.code == 'permission-denied') {
        throw Exception('Permission denied: ${e.message}');
      } else {
        throw Exception('Failed to disable sales person: ${e.message}');
      }
    } catch (e) {
      print('Unknown error deleting sales person: $e');
      rethrow;
    }
  }

  /// Permanently deletes a sales person from Firestore.
  ///
  /// WARNING: This operation cannot be undone. Use [deleteSalesPerson]
  /// for soft delete instead in most cases.
  ///
  /// Parameters:
  /// - [salesPersonId]: The userId of the person to permanently delete
  ///
  /// Throws [FirebaseFunctionsException] if the delete operation fails.
  Future<void> permanentlyDeleteSalesPerson(String salesPersonId) async {
    try {
      await _callMapFunction(
        'permanentlyDeleteSalesPersonBySalesAndAdmin',
        {'salesPersonId': salesPersonId},
      );
      print('Sales person permanently deleted: $salesPersonId');
    } on FirebaseFunctionsException catch (e) {
      print(
          'Cloud function error permanently deleting sales person: ${e.message}');
      rethrow;
    } catch (e) {
      print('Unknown error permanently deleting sales person: $e');
      rethrow;
    }
  }

  /// Gets a sales person by their email address.
  ///
  /// Parameters:
  /// - [email]: The email address to search for
  ///
  /// Returns the UserModel if found, null otherwise.
  /// Throws [FirebaseFunctionsException] if the query fails.
  Future<UserModel?> getSalesPersonByEmail(String email) async {
    try {
      final response = await _callMapFunction(
        'getSalesPersonByEmailBySalesAndAdmin',
        {
          'email': email.toLowerCase(),
          'includeDisabled': false,
        },
      );
      final salesPersonRaw = response['salesPerson'];
      if (salesPersonRaw == null) {
        return null;
      }
      if (salesPersonRaw is! Map) return null;

      final salesPerson =
          _userFromCallableMap(Map<String, dynamic>.from(salesPersonRaw));

      print('Found sales person: ${salesPerson.name} (${salesPerson.email})');
      return salesPerson;
    } on FirebaseFunctionsException catch (e) {
      print(
          'Cloud function error fetching sales person by email: ${e.message}');
      rethrow;
    } catch (e) {
      print('Unknown error fetching sales person by email: $e');
      rethrow;
    }
  }

  /// Searches for sales people by name or email.
  ///
  /// This performs a client-side filter since Firestore doesn't support
  /// full-text search natively. For better performance with large datasets,
  /// consider using Algolia or similar service.
  ///
  /// Parameters:
  /// - [query]: The search query string
  /// - [includeDisabled]: Whether to include disabled sales people (default: false)
  ///
  /// Returns a list of matching UserModel objects.
  Future<List<UserModel>> searchSalesPeople(
    String query, {
    bool includeDisabled = false,
  }) async {
    try {
      final allSalesPeople = await getAllSalesPeople(
        includeDisabled: includeDisabled,
      );

      if (query.isEmpty) {
        return allSalesPeople;
      }

      final lowerQuery = query.toLowerCase();
      return allSalesPeople.where((person) {
        return person.name.toLowerCase().contains(lowerQuery) ||
            person.email.toLowerCase().contains(lowerQuery);
      }).toList();
    } catch (e) {
      print('Error searching sales people: $e');
      rethrow;
    }
  }

  /// Restores a soft-deleted sales person by setting isDisabled to false.
  ///
  /// Parameters:
  /// - [salesPersonId]: The userId of the person to restore
  ///
  /// Throws [FirebaseFunctionsException] if the restore operation fails.
  /// Throws [Exception] if the sales person is not found.
  Future<void> restoreSalesPerson(String salesPersonId) async {
    try {
      await _callMapFunction(
        'restoreSalesPersonBySalesAndAdmin',
        {'salesPersonId': salesPersonId},
      );
      print('Sales person restored successfully: $salesPersonId');
    } on FirebaseFunctionsException catch (e) {
      print('Cloud function error restoring sales person: ${e.message}');
      rethrow;
    } catch (e) {
      print('Unknown error restoring sales person: $e');
      rethrow;
    }
  }

  /// Resends the password setup email to a sales person.
  /// Resends password setup email to an existing sales person.
  ///
  /// This can be used if:
  /// - Initial account creation failed
  /// - User lost the original email
  /// - User needs to reset their password
  ///
  /// Parameters:
  /// - [salesPerson]: The UserModel to send email to (must have role = salesPerson)
  ///
  /// Throws [FirebaseFunctionsException] if the operation fails.
  Future<void> resendPasswordSetupEmail(UserModel salesPerson) async {
    try {
      if (salesPerson.email.isEmpty) {
        throw Exception('Sales person email is required');
      }

      if (salesPerson.userId == null || salesPerson.userId!.isEmpty) {
        throw Exception('Sales person ID is required');
      }

      if (salesPerson.role != UserRole.salesPerson) {
        throw Exception('User must have salesPerson role');
      }

      // Call the same cloud function - it will handle existing users
      final result = await _callMapFunction('createSalesPersonAccount', {
        'email': salesPerson.email,
        'name': salesPerson.name,
        'salesPersonId': salesPerson.userId!,
        'refCode': salesPerson.refCode ?? '', // Pass existing refCode
        'address': salesPerson.address,
        'city': salesPerson.city,
        'state': salesPerson.state,
        'country': salesPerson.country,
        'isResend': true, // Mark this as a resend operation
      });

      print('Password setup email sent: $result');
    } on FirebaseFunctionsException catch (e) {
      print('Error sending password setup email: ${e.message}');
      rethrow;
    } catch (e) {
      print('Unknown error sending password setup email: $e');
      rethrow;
    }
  }
}
