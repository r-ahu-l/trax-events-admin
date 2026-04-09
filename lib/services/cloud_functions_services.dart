import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:get/get.dart';
import 'package:trax_admin_portal/models/company_summary.dart';
import 'package:trax_admin_portal/models/event.dart';
import 'package:trax_admin_portal/models/guest_model.dart';
import 'package:trax_admin_portal/models/menu_item.dart';
import 'package:trax_admin_portal/models/menu_model.dart';
import 'package:trax_admin_portal/models/organisation.dart';
import 'package:trax_admin_portal/models/organisation_check_response.dart';
import 'package:trax_admin_portal/models/question_set.dart';
import 'package:trax_admin_portal/models/super_admin_model.dart';
import 'package:trax_admin_portal/models/venue.dart';
import 'package:trax_admin_portal/utils/enums/event_status.dart';

class _FunctionDocSnapshotAdapter {
  final Map<String, dynamic> _data;
  _FunctionDocSnapshotAdapter(this._data);

  Map<String, dynamic> data() => _data;
}

class _FunctionRoute {
  final String callableName;
  final String type;
  final String operation;

  const _FunctionRoute(this.callableName, this.type, this.operation);
}

const Map<String, _FunctionRoute> _legacyFunctionRoutes = {
  'saveCompanyInfo': _FunctionRoute(
      'organisationsBySalesAndAdmin', 'edit', 'save_company_info'),
  'checkOrganisationInfo': _FunctionRoute(
      'organisationsBySalesAndAdmin', 'select', 'check_organisation_info'),
  'attachUserToExistingOrganisation': _FunctionRoute(
      'organisationsBySalesAndAdmin',
      'other',
      'attach_user_to_existing_organisation'),
  'getOrganisationBySalesAndAdmin':
      _FunctionRoute('organisationsBySalesAndAdmin', 'select', 'one'),
  'getAllOrganisationsBySalesAndAdmin':
      _FunctionRoute('organisationsBySalesAndAdmin', 'select', 'all'),
  'updateOrganisationBySalesAndAdmin':
      _FunctionRoute('organisationsBySalesAndAdmin', 'edit', 'update'),
  'updateOrganisationMonthlyBillingBySalesAndAdmin': _FunctionRoute(
      'organisationsBySalesAndAdmin', 'edit', 'update_monthly_billing'),
  'updateOrganisationBillingModelBySalesAndAdmin': _FunctionRoute(
      'organisationsBySalesAndAdmin', 'edit', 'update_billing_model'),
  'updateOrganisationSubscriptionChargeBySalesAndAdmin': _FunctionRoute(
      'organisationsBySalesAndAdmin', 'edit', 'update_subscription_charge'),
  'getCompaniesWithEventCountsBySalesAndAdmin': _FunctionRoute(
      'organisationsBySalesAndAdmin', 'select', 'companies_with_event_counts'),
  'getCompanySummaryBySalesAndAdmin': _FunctionRoute(
      'organisationsBySalesAndAdmin', 'select', 'company_summary'),
  'assignSalesPersonToCompanyBySalesAndAdmin': _FunctionRoute(
      'organisationsBySalesAndAdmin', 'edit', 'assign_sales_person'),
  'removeSalesPersonFromCompanyBySalesAndAdmin': _FunctionRoute(
      'organisationsBySalesAndAdmin', 'edit', 'remove_sales_person'),
  'getDashboardMetricsBySalesAndAdmin': _FunctionRoute(
      'organisationsBySalesAndAdmin', 'select', 'dashboard_metrics'),
  'getAllEventsBySalesAndAdmin':
      _FunctionRoute('eventsBySalesAndAdmin', 'select', 'all'),
  'getEventByIdBySalesAndAdmin':
      _FunctionRoute('eventsBySalesAndAdmin', 'select', 'one'),
  'updateEventBySalesAndAdmin':
      _FunctionRoute('eventsBySalesAndAdmin', 'edit', 'update'),
  'deleteEventBySalesAndAdmin':
      _FunctionRoute('eventsBySalesAndAdmin', 'delete', 'one'),
  'updateEventFieldsBySalesAndAdmin':
      _FunctionRoute('eventsBySalesAndAdmin', 'edit', 'fields'),
  'updateEventStatusBySalesAndAdmin':
      _FunctionRoute('eventsBySalesAndAdmin', 'edit', 'status'),
  'chooseDemographicSetForEventBySalesAndAdmin': _FunctionRoute(
      'eventsBySalesAndAdmin', 'other', 'choose_demographic_set'),
  'getVenuesBySalesAndAdmin':
      _FunctionRoute('venuesBySalesAndAdmin', 'select', 'all'),
  'getVenueByIdBySalesAndAdmin':
      _FunctionRoute('venuesBySalesAndAdmin', 'select', 'one'),
  'updateVenueBySalesAndAdmin':
      _FunctionRoute('venuesBySalesAndAdmin', 'edit', 'update'),
  'deleteVenueBySalesAndAdmin':
      _FunctionRoute('venuesBySalesAndAdmin', 'delete', 'one'),
  'saveGuestBySalesAndAdmin':
      _FunctionRoute('guestsBySalesAndAdmin', 'edit', 'create'),
  'updateGuestBySalesAndAdmin':
      _FunctionRoute('guestsBySalesAndAdmin', 'edit', 'update'),
  'deleteGuestBySalesAndAdmin':
      _FunctionRoute('guestsBySalesAndAdmin', 'delete', 'one'),
  'getGuestsByEventBySalesAndAdmin':
      _FunctionRoute('guestsBySalesAndAdmin', 'select', 'by_event'),
  'getGuestByIdBySalesAndAdmin':
      _FunctionRoute('guestsBySalesAndAdmin', 'select', 'one'),
  'markGuestsInvitedBySalesAndAdmin':
      _FunctionRoute('guestsBySalesAndAdmin', 'edit', 'mark_invited'),
  'getMenusBySalesAndAdmin':
      _FunctionRoute('menusBySalesAndAdmin', 'select', 'menus'),
  'createMenuBySalesAndAdmin':
      _FunctionRoute('menusBySalesAndAdmin', 'edit', 'create_menu'),
  'updateMenuFieldsBySalesAndAdmin':
      _FunctionRoute('menusBySalesAndAdmin', 'edit', 'update_menu_fields'),
  'deleteMenuAndItemsBySalesAndAdmin':
      _FunctionRoute('menusBySalesAndAdmin', 'delete', 'menu_and_items'),
  'getMenuItemsForMenuBySalesAndAdmin':
      _FunctionRoute('menusBySalesAndAdmin', 'select', 'menu_items_for_menu'),
  'getMenuItemByIdBySalesAndAdmin':
      _FunctionRoute('menusBySalesAndAdmin', 'select', 'menu_item'),
  'getMenuItemsByIdsBySalesAndAdmin':
      _FunctionRoute('menusBySalesAndAdmin', 'select', 'menu_items_by_ids'),
  'getDemographicQuestionSetsBySalesAndAdmin':
      _FunctionRoute('demographicQuestionSetsBySalesAndAdmin', 'select', 'all'),
  'getCurrentUserProfileBySalesAndAdmin':
      _FunctionRoute('usersBySalesAndAdmin', 'select', 'current_profile'),
  'ensureCurrentUserProfileBySalesAndAdmin':
      _FunctionRoute('usersBySalesAndAdmin', 'other', 'ensure_current_profile'),
  'loginBySalesAndAdmin':
      _FunctionRoute('usersBySalesAndAdmin', 'other', 'login'),
  'checkSalesPersonRefCodeExistsBySalesAndAdmin': _FunctionRoute(
      'usersBySalesAndAdmin', 'select', 'check_sales_ref_code_exists'),
  'getAllSalesPeopleBySalesAndAdmin':
      _FunctionRoute('usersBySalesAndAdmin', 'select', 'sales_people'),
  'getSalesPersonByIdBySalesAndAdmin':
      _FunctionRoute('usersBySalesAndAdmin', 'select', 'sales_person_by_id'),
  'getSalesPersonByEmailBySalesAndAdmin':
      _FunctionRoute('usersBySalesAndAdmin', 'select', 'sales_person_by_email'),
  'updateSalesPersonBySalesAndAdmin':
      _FunctionRoute('usersBySalesAndAdmin', 'edit', 'update_sales_person'),
  'restoreSalesPersonBySalesAndAdmin':
      _FunctionRoute('usersBySalesAndAdmin', 'edit', 'restore_sales_person'),
  'permanentlyDeleteSalesPersonBySalesAndAdmin': _FunctionRoute(
      'usersBySalesAndAdmin', 'delete', 'permanently_delete_sales_person'),
  'getAllSuperAdminsBySalesAndAdmin':
      _FunctionRoute('usersBySalesAndAdmin', 'select', 'super_admins'),
  'getSuperAdminByIdBySalesAndAdmin':
      _FunctionRoute('usersBySalesAndAdmin', 'select', 'super_admin_by_id'),
  'createSalesPersonAccount': _FunctionRoute(
      'usersBySalesAndAdmin', 'other', 'create_sales_person_account'),
  'disableSalesPersonAccount': _FunctionRoute(
      'usersBySalesAndAdmin', 'other', 'disable_sales_person_account'),
  'manageSuperAdmin':
      _FunctionRoute('usersBySalesAndAdmin', 'other', 'manage_super_admin'),
  'signupAdmin':
      _FunctionRoute('usersBySalesAndAdmin', 'other', 'signup_admin'),
  'uploadStorageObjectBySalesAndAdmin':
      _FunctionRoute('storageBySalesAndAdmin', 'upload', 'object'),
  'getStorageDownloadUrlBySalesAndAdmin':
      _FunctionRoute('storageBySalesAndAdmin', 'select', 'download_url'),
  'getStorageDownloadUrlsBySalesAndAdmin':
      _FunctionRoute('storageBySalesAndAdmin', 'select', 'download_urls'),
  'deleteStorageObjectBySalesAndAdmin':
      _FunctionRoute('storageBySalesAndAdmin', 'delete', 'object'),
  'getOrganisationPayments': _FunctionRoute(
      'paymentsBySalesAndAdmin', 'select', 'organisation_payments'),
  'assignFreeCredits':
      _FunctionRoute('paymentsBySalesAndAdmin', 'edit', 'assign_free_credits'),
};

class CloudFunctionsService extends GetxService {
  late final FirebaseFunctions _functions;

  @override
  void onInit() {
    super.onInit();
    _functions = FirebaseFunctions.instance;
  }

  /// Saves organisation data through the cloud function
  /// The cloud function will assign organisationId and handle server-side validation
  Future<Organisation> saveCompanyInfo(Organisation organisation) async {
    final data = organisation.toJson();
    print('Calling saveCompanyInfo cloud function with data: $data');
    final response = await _callMapFunction(
      'saveCompanyInfo',
      data,
      timeout: const Duration(seconds: 30),
    );
    print('Cloud function response: $response');

    // You already parse this into Organisation
    return organisation.copyWith(
      organisationId: response['organisationId'] as String?,
    );
  }

  Future<void> attachUserToExistingOrganisation(String organisationId) async {
    await _callMapFunction(
      'attachUserToExistingOrganisation',
      {
        'organisationId': organisationId,
      },
      timeout: const Duration(seconds: 30),
    );
  }

  /// Checks if organisation info already exists for the current user
  /// Returns OrganisationCheckResponse with hasOrganisation, organisationId, and role
  Future<OrganisationCheckResponse> checkOrganisationInfo() async {
    try {
      // Ensure user is authenticated
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser == null) {
        throw Exception('User must be authenticated to check organisation');
      }

      print(
          'Checking if organisation info exists for user: ${currentUser.uid}');

      final responseData = await _callMapFunction(
        'checkOrganisationInfo',
        const <String, dynamic>{},
        timeout: const Duration(seconds: 30),
      );

      print('Check organisation response: $responseData');

      if (responseData.isEmpty) {
        throw Exception('Cloud function returned null data');
      }

      final response = OrganisationCheckResponse.fromJson(responseData);

      print('Organisation check response: $response');
      return response;
    } on FirebaseFunctionsException catch (e) {
      print('Firebase Functions Error: ${e.code} - ${e.message}');
      print('Details: ${e.details}');

      // Handle specific error codes
      switch (e.code) {
        case 'permission-denied':
          throw Exception(
              'Permission denied: You are not authorized to check organisation data');
        case 'unauthenticated':
          throw Exception('User must be authenticated to check organisation');
        case 'not-found':
          // If organisation is not found, return false response
          print('Organisation not found for user');
          return const OrganisationCheckResponse(
            hasOrganisation: false,
            organisationId: null,
            role: null,
          );
        default:
          throw Exception('Cloud function error: ${e.message}');
      }
    } catch (e) {
      print('Error calling checkOrganisationInfo cloud function: $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _callMapFunction(
    String name,
    Map<String, dynamic> payload, {
    Duration? timeout,
  }) async {
    final route = _legacyFunctionRoutes[name];
    final callableName = route?.callableName ?? name;
    final routedPayload = route == null
        ? Map<String, dynamic>.from(payload)
        : <String, dynamic>{
            'type': route.type,
            'operation': route.operation,
            ...payload,
          };

    final callable = timeout == null
        ? _functions.httpsCallable(callableName)
        : _functions.httpsCallable(
            callableName,
            options: HttpsCallableOptions(timeout: timeout),
          );

    final result = await callable.call(routedPayload);
    if (result.data is! Map) {
      throw Exception('Cloud function $callableName returned invalid response');
    }
    return Map<String, dynamic>.from(result.data as Map);
  }

  Future<Map<String, dynamic>> loginBySalesAndAdmin({
    required String email,
    required String password,
  }) async {
    final apiKey = Firebase.app().options.apiKey.trim();
    if (apiKey.isEmpty) {
      throw Exception('Firebase API key is missing from app configuration');
    }

    return _callMapFunction(
      'loginBySalesAndAdmin',
      {
        'email': email.trim().toLowerCase(),
        'password': password,
        'apiKey': apiKey,
      },
      timeout: const Duration(seconds: 30),
    );
  }

  Map<String, dynamic> _asMap(dynamic value, String label) {
    if (value is Map) return Map<String, dynamic>.from(value);
    throw Exception('Expected map for $label');
  }

  List<Map<String, dynamic>> _asMapList(dynamic value) {
    if (value is! List) return <Map<String, dynamic>>[];
    return value
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is Timestamp) return value.toDate();
    if (value is String) return DateTime.tryParse(value);
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is Map) {
      final map = Map<String, dynamic>.from(value);
      final seconds = map['_seconds'] ?? map['seconds'];
      final nanoseconds = map['_nanoseconds'] ?? map['nanoseconds'] ?? 0;
      if (seconds is int) {
        return DateTime.fromMillisecondsSinceEpoch(
          seconds * 1000 + (nanoseconds is int ? nanoseconds ~/ 1000000 : 0),
        );
      }
    }
    return null;
  }

  dynamic _toCallableData(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate().toIso8601String();
    if (value is DateTime) return value.toIso8601String();
    if (value is List) return value.map(_toCallableData).toList();
    if (value is Map) {
      return value.map(
        (key, v) => MapEntry(key.toString(), _toCallableData(v)),
      );
    }
    return value;
  }

  Event _eventFromCallableMap(Map<String, dynamic> raw) {
    final data = Map<String, dynamic>.from(raw);

    for (final key in ['startDateTime', 'endDateTime', 'rsvpDeadline']) {
      final parsed = _parseDate(data[key]);
      if (parsed != null) {
        data[key] = parsed;
      }
    }

    return Event.fromFirestore(_FunctionDocSnapshotAdapter(data));
  }

  Venue _venueFromCallableMap(Map<String, dynamic> raw) {
    final data = Map<String, dynamic>.from(raw);
    final address = data['address'] is Map
        ? Map<String, dynamic>.from(data['address'] as Map)
        : <String, dynamic>{};

    return Venue(
      venueID: (data['venueID'] ?? data['docId'])?.toString(),
      organisationId: (data['organisationId'] ?? '').toString(),
      name: (data['name'] ?? '').toString(),
      description: data['description'] as String?,
      photoPath: data['photoPath'] as String?,
      photoPaths:
          (data['photoPaths'] as List?)?.map((e) => e.toString()).toList(),
      createdAt: _parseDate(data['createdAt']),
      modifiedAt: _parseDate(data['modifiedAt']),
      isDisabled: data['isDisabled'] == true,
      street: (address['street'] ?? '').toString(),
      city: (address['city'] ?? '').toString(),
      zip: (address['zip'] ?? '').toString(),
      state: (address['state'] ?? '').toString(),
      country: (address['country'] ?? '').toString(),
    );
  }

  GuestModel _guestFromCallableMap(Map<String, dynamic> raw) {
    final data = Map<String, dynamic>.from(raw);
    final createdAt = _parseDate(data['createdAt']);
    final modifiedAt = _parseDate(data['modifiedAt']);
    if (createdAt != null) data['createdAt'] = createdAt;
    if (modifiedAt != null) data['modifiedAt'] = modifiedAt;
    return GuestModel.fromFirestore(data, data['docId']?.toString());
  }

  MenuModel _menuFromCallableMap(Map<String, dynamic> raw) {
    final data = Map<String, dynamic>.from(raw);
    data['createdAt'] = _parseDate(data['createdAt']);
    data['updatedAt'] = _parseDate(data['updatedAt']);
    final id = (data['menuId'] ?? data['docId'] ?? '').toString();
    return MenuModel(
      id: id,
      organisationId: (data['organisationId'] ?? '').toString(),
      name: (data['name'] ?? data['title'] ?? '').toString(),
      description: data['description']?.toString(),
      coverImagePath: data['coverImagePath']?.toString(),
      imageUrl: data['imageUrl']?.toString(),
      isDisabled: data['isDisabled'] == true,
      createdAt: data['createdAt'] as DateTime?,
      updatedAt: data['updatedAt'] as DateTime?,
    );
  }

  MenuItem _menuItemFromCallableMap(Map<String, dynamic> raw) {
    final data = Map<String, dynamic>.from(raw);
    final createdAt = _parseDate(data['createdAt']);
    final updatedAt = _parseDate(data['updatedAt']);
    if (createdAt != null) data['createdAt'] = createdAt;
    if (updatedAt != null) data['updatedAt'] = updatedAt;
    return MenuItem.fromFirestore(
      data,
      (data['menuItemId'] ?? data['docId'])?.toString(),
    );
  }

  QuestionSet _questionSetFromCallableMap(Map<String, dynamic> raw) {
    final data = Map<String, dynamic>.from(raw);
    return QuestionSet(
      id: (data['docId'] ?? data['questionSetId'] ?? '').toString(),
      questionSetId: (data['questionSetId'] ?? data['docId'] ?? '').toString(),
      title: (data['title'] ?? '').toString(),
      celebrationType: (data['celebrationType'] ?? '').toString(),
      description: (data['description'] ?? '').toString(),
      userId: (data['userId'] ?? '').toString(),
      isDisabled: data['isDisabled'] == true,
      createdDate: _parseDate(data['createdDate']),
      modifiedDate: _parseDate(data['modifiedDate']),
    );
  }

  CompanySummary _companySummaryFromCallableMap(Map<String, dynamic> raw) {
    final data = Map<String, dynamic>.from(raw);
    final eventCountRaw = data['eventCount'];
    final monthlyBillingAmountCentsRaw = data['monthlyBillingAmountCents'] ??
        data['subscriptionChargeAmountCents'];
    final monthlyBillingAmountDisplayRaw =
        data['monthlyBillingAmountDisplay'] ??
            data['subscriptionChargeDisplay'];

    return CompanySummary(
      organisationId:
          (data['organisationId'] ?? data['docId'] ?? '').toString(),
      companyName:
          (data['companyName'] ?? data['name'] ?? 'Unknown').toString(),
      eventCount: eventCountRaw is int
          ? eventCountRaw
          : int.tryParse(eventCountRaw?.toString() ?? '0') ?? 0,
      salesPersonId: data['salesPersonId']?.toString(),
      salesPersonName: data['salesPersonName']?.toString(),
      salesPersonEmail: data['salesPersonEmail']?.toString(),
      monthlyBillingAmountCents: monthlyBillingAmountCentsRaw is int
          ? monthlyBillingAmountCentsRaw
          : int.tryParse(
              monthlyBillingAmountCentsRaw?.toString() ?? '',
            ),
      monthlyBillingAmountDisplay: monthlyBillingAmountDisplayRaw?.toString(),
      billingModel: data['billingModel']?.toString(),
      createdAt: _parseDate(data['createdAt']),
      isDisabled: data['isDisabled'] == true,
      isCrmDisabled: data['isCrmDisabled'] == true,
    );
  }

  SuperAdminModel _superAdminFromCallableMap(Map<String, dynamic> raw) {
    final data = Map<String, dynamic>.from(raw);
    return SuperAdminModel(
      docId: (data['docId'] ?? data['userId'] ?? '').toString(),
      superAdminId:
          (data['superAdminId'] ?? data['userId'] ?? data['docId'])?.toString(),
      name: (data['name'] ?? '').toString(),
      email: (data['email'] ?? '').toString(),
      phoneNumber: data['phoneNumber']?.toString(),
      createdAt: _parseDate(data['createdAt']),
      modifiedAt: _parseDate(data['modifiedAt']),
      isDisabled: data['isDisabled'] == true,
      isDeleted: data['isDeleted'] == true,
    );
  }

  int _toInt(dynamic value) {
    if (value is int) return value;
    return int.tryParse(value?.toString() ?? '0') ?? 0;
  }

  Map<String, dynamic> _eventToCallablePayload(Event event) {
    final map = Map<String, dynamic>.from(event.toJson());
    map.remove('createdAt');
    map.remove('updatedAt');
    return _toCallableData(map) as Map<String, dynamic>;
  }

  Map<String, dynamic> _guestToCallablePayload(GuestModel guest) {
    return <String, dynamic>{
      if (guest.guestId != null && guest.guestId!.isNotEmpty)
        'guestId': guest.guestId,
      'name': guest.name,
      'email': guest.email,
      'eventId': guest.eventId,
      if (guest.address != null) 'address': guest.address,
      if (guest.city != null) 'city': guest.city,
      if (guest.state != null) 'state': guest.state,
      if (guest.country != null) 'country': guest.country,
      if (guest.gender != null) 'gender': guest.gender!.name,
      'isDisabled': guest.isDisabled,
      'isInvited': guest.isInvited,
      'maxGuestInvite': guest.maxGuestInvite,
      if (guest.groupId != null && guest.groupId!.isNotEmpty)
        'groupId': guest.groupId,
      'isCompanion': guest.isCompanion,
      if (guest.batchId != null && guest.batchId!.isNotEmpty)
        'batchId': guest.batchId,
    };
  }

  Map<String, dynamic> _venueToCallablePayload(Venue venue) {
    return <String, dynamic>{
      if (venue.venueID != null && venue.venueID!.isNotEmpty)
        'venueID': venue.venueID,
      'organisationId': venue.organisationId,
      'name': venue.name,
      'description': venue.description,
      'photoPath': venue.photoPath,
      if (venue.photoPaths != null) 'photoPaths': venue.photoPaths,
      'isDisabled': venue.isDisabled,
      'address': {
        'street': venue.street,
        'city': venue.city,
        'zip': venue.zip,
        'state': venue.state,
        'country': venue.country,
      },
      if (venue.createdAt != null)
        'createdAt': venue.createdAt!.toIso8601String(),
      if (venue.modifiedAt != null)
        'modifiedAt': venue.modifiedAt!.toIso8601String(),
    };
  }

  Future<Organisation> getOrganisation(String organisationId) async {
    final response = await _callMapFunction(
      'getOrganisationBySalesAndAdmin',
      {'organisationId': organisationId},
      timeout: const Duration(seconds: 30),
    );
    final organisationMap = _asMap(response['organisation'], 'organisation');
    return Organisation.fromJson(organisationMap);
  }

  Future<List<Organisation>> getAllOrganisations() async {
    final response = await _callMapFunction(
      'getAllOrganisationsBySalesAndAdmin',
      const <String, dynamic>{},
      timeout: const Duration(seconds: 30),
    );

    return _asMapList(response['organisations'])
        .map(Organisation.fromJson)
        .toList();
  }

  Future<Organisation> updateOrganisation(Organisation organisation) async {
    final response = await _callMapFunction(
      'updateOrganisationBySalesAndAdmin',
      {'organisation': organisation.toJson()},
      timeout: const Duration(seconds: 30),
    );

    final organisationMap = _asMap(response['organisation'], 'organisation');
    return Organisation.fromJson(organisationMap);
  }

  Future<void> updateOrganisationMonthlyBilling({
    required String organisationId,
    required int monthlyBillingAmountCents,
  }) async {
    await _callMapFunction(
      'updateOrganisationMonthlyBillingBySalesAndAdmin',
      {
        'organisationId': organisationId,
        'monthlyBillingAmountCents': monthlyBillingAmountCents,
      },
      timeout: const Duration(seconds: 30),
    );
  }

  Future<void> updateOrganisationBillingModel({
    required String organisationId,
    required String billingModel,
  }) async {
    await _callMapFunction(
      'updateOrganisationBillingModelBySalesAndAdmin',
      {
        'organisationId': organisationId,
        'billingModel': billingModel,
      },
      timeout: const Duration(seconds: 30),
    );
  }

  Future<List<CompanySummary>> getCompaniesWithEventCounts({
    String? salesPersonId,
  }) async {
    final response = await _callMapFunction(
      'getCompaniesWithEventCountsBySalesAndAdmin',
      {
        if (salesPersonId != null && salesPersonId.trim().isNotEmpty)
          'salesPersonId': salesPersonId.trim(),
      },
      timeout: const Duration(seconds: 45),
    );

    return _asMapList(response['companies'])
        .map(_companySummaryFromCallableMap)
        .toList();
  }

  Future<CompanySummary?> getCompanySummary(String organisationId) async {
    try {
      final response = await _callMapFunction(
        'getCompanySummaryBySalesAndAdmin',
        {'organisationId': organisationId},
        timeout: const Duration(seconds: 30),
      );
      return _companySummaryFromCallableMap(
        _asMap(response['company'], 'company'),
      );
    } on FirebaseFunctionsException catch (e) {
      if (e.code == 'not-found') return null;
      rethrow;
    }
  }

  Future<void> assignSalesPersonToCompany(
    String organisationId,
    String salesPersonId,
  ) async {
    await _callMapFunction(
      'assignSalesPersonToCompanyBySalesAndAdmin',
      {
        'organisationId': organisationId,
        'salesPersonId': salesPersonId,
      },
      timeout: const Duration(seconds: 30),
    );
  }

  Future<void> removeSalesPersonFromCompany(String organisationId) async {
    await _callMapFunction(
      'removeSalesPersonFromCompanyBySalesAndAdmin',
      {'organisationId': organisationId},
      timeout: const Duration(seconds: 30),
    );
  }

  Future<Map<String, int>> getDashboardMetrics({String? salesPersonId}) async {
    final response = await _callMapFunction(
      'getDashboardMetricsBySalesAndAdmin',
      {
        if (salesPersonId != null && salesPersonId.trim().isNotEmpty)
          'salesPersonId': salesPersonId.trim(),
      },
      timeout: const Duration(seconds: 45),
    );

    return {
      'guests': _toInt(response['guests']),
      'events': _toInt(response['events']),
      'organisations': _toInt(response['organisations']),
      'salesPeople': _toInt(response['salesPeople']),
    };
  }

  Future<List<SuperAdminModel>> getAllSuperAdmins({
    bool includeDisabled = false,
    bool includeDeleted = false,
  }) async {
    final response = await _callMapFunction(
      'getAllSuperAdminsBySalesAndAdmin',
      {
        'includeDisabled': includeDisabled,
        'includeDeleted': includeDeleted,
      },
      timeout: const Duration(seconds: 30),
    );

    return _asMapList(response['superAdmins'])
        .map(_superAdminFromCallableMap)
        .toList();
  }

  Future<SuperAdminModel?> getSuperAdminById(String superAdminId) async {
    try {
      final response = await _callMapFunction(
        'getSuperAdminByIdBySalesAndAdmin',
        {'superAdminId': superAdminId},
        timeout: const Duration(seconds: 30),
      );
      return _superAdminFromCallableMap(
        _asMap(response['superAdmin'], 'superAdmin'),
      );
    } on FirebaseFunctionsException catch (e) {
      if (e.code == 'not-found') return null;
      rethrow;
    }
  }

  Future<List<Event>> getAllEvents(String organisationId) async {
    final response = await _callMapFunction(
      'getAllEventsBySalesAndAdmin',
      {'organisationId': organisationId},
      timeout: const Duration(seconds: 45),
    );

    return _asMapList(response['events']).map(_eventFromCallableMap).toList();
  }

  Future<Event> getEventById(String eventId) async {
    final response = await _callMapFunction(
      'getEventByIdBySalesAndAdmin',
      {'eventId': eventId},
      timeout: const Duration(seconds: 30),
    );
    final eventMap = _asMap(response['event'], 'event');
    return _eventFromCallableMap(eventMap);
  }

  Future<void> updateEvent(Event event) async {
    await _callMapFunction(
      'updateEventBySalesAndAdmin',
      {
        'eventId': event.eventId,
        'event': _eventToCallablePayload(event),
      },
      timeout: const Duration(seconds: 30),
    );
  }

  Future<void> deleteEvent(String eventId) async {
    await _callMapFunction(
      'deleteEventBySalesAndAdmin',
      {'eventId': eventId},
      timeout: const Duration(seconds: 30),
    );
  }

  Future<void> updateEventFields(
    String eventId,
    Map<String, dynamic> fields,
  ) async {
    final payloadFields = <String, dynamic>{};
    final deletedFields = <String>[];

    fields.forEach((key, value) {
      if (value is FieldValue) {
        deletedFields.add(key);
      } else {
        payloadFields[key] = _toCallableData(value);
      }
    });

    await _callMapFunction(
      'updateEventFieldsBySalesAndAdmin',
      {
        'eventId': eventId,
        'fields': payloadFields,
        'deletedFields': deletedFields,
      },
      timeout: const Duration(seconds: 30),
    );
  }

  Future<void> updateEventStatus(String eventId, EventStatus status) async {
    await _callMapFunction(
      'updateEventStatusBySalesAndAdmin',
      {
        'eventId': eventId,
        'status': status.name,
      },
      timeout: const Duration(seconds: 30),
    );
  }

  Future<void> chooseDemographicSetForEvent(
    String eventId,
    String questionSetId,
  ) async {
    await _callMapFunction(
      'chooseDemographicSetForEventBySalesAndAdmin',
      {
        'eventId': eventId,
        'questionSetId': questionSetId,
      },
      timeout: const Duration(seconds: 30),
    );
  }

  Future<List<Venue>> getVenues(String organisationId) async {
    final response = await _callMapFunction(
      'getVenuesBySalesAndAdmin',
      {'organisationId': organisationId},
      timeout: const Duration(seconds: 30),
    );
    return _asMapList(response['venues']).map(_venueFromCallableMap).toList();
  }

  Future<Venue> getVenueById(String venueId) async {
    final response = await _callMapFunction(
      'getVenueByIdBySalesAndAdmin',
      {'venueId': venueId},
      timeout: const Duration(seconds: 30),
    );
    final venueMap = _asMap(response['venue'], 'venue');
    return _venueFromCallableMap(venueMap);
  }

  Future<Venue> updateVenue(Venue venue) async {
    final response = await _callMapFunction(
      'updateVenueBySalesAndAdmin',
      {
        'venueId': venue.venueID,
        'venue': _venueToCallablePayload(venue),
      },
      timeout: const Duration(seconds: 30),
    );
    final venueMap = _asMap(response['venue'], 'venue');
    return _venueFromCallableMap(venueMap);
  }

  Future<void> deleteVenue(String venueId) async {
    await _callMapFunction(
      'deleteVenueBySalesAndAdmin',
      {'venueId': venueId},
      timeout: const Duration(seconds: 30),
    );
  }

  Future<GuestModel> saveGuest(GuestModel guest) async {
    final response = await _callMapFunction(
      'saveGuestBySalesAndAdmin',
      {'guest': _guestToCallablePayload(guest)},
      timeout: const Duration(seconds: 30),
    );
    final guestMap = _asMap(response['guest'], 'guest');
    return _guestFromCallableMap(guestMap);
  }

  Future<GuestModel> updateGuest(GuestModel guest) async {
    final response = await _callMapFunction(
      'updateGuestBySalesAndAdmin',
      {
        'guestId': guest.guestId,
        'guest': _guestToCallablePayload(guest),
      },
      timeout: const Duration(seconds: 30),
    );
    final guestMap = _asMap(response['guest'], 'guest');
    return _guestFromCallableMap(guestMap);
  }

  Future<void> deleteGuest(String guestId) async {
    await _callMapFunction(
      'deleteGuestBySalesAndAdmin',
      {'guestId': guestId},
      timeout: const Duration(seconds: 30),
    );
  }

  Future<Map<String, dynamic>?> getCurrentUserProfile() async {
    final response = await _callMapFunction(
      'getCurrentUserProfileBySalesAndAdmin',
      const <String, dynamic>{},
      timeout: const Duration(seconds: 30),
    );
    final profile = response['profile'];
    if (profile == null) return null;
    return _asMap(profile, 'profile');
  }

  Future<Map<String, dynamic>> ensureCurrentUserProfile({
    String? email,
    String? displayName,
  }) async {
    final response = await _callMapFunction(
      'ensureCurrentUserProfileBySalesAndAdmin',
      {
        if (email != null) 'email': email,
        if (displayName != null) 'displayName': displayName,
      },
      timeout: const Duration(seconds: 30),
    );
    return _asMap(response['profile'], 'profile');
  }

  Future<List<MenuModel>> getMenus({String? organisationId}) async {
    final response = await _callMapFunction(
      'getMenusBySalesAndAdmin',
      {
        if (organisationId != null && organisationId.isNotEmpty)
          'organisationId': organisationId,
      },
      timeout: const Duration(seconds: 30),
    );
    return _asMapList(response['menus']).map(_menuFromCallableMap).toList();
  }

  Future<MenuModel> createMenu({
    required String organisationId,
    required String name,
    String? description,
    String? coverImagePath,
    String? imageUrl,
    bool isDisabled = false,
  }) async {
    final response = await _callMapFunction(
      'createMenuBySalesAndAdmin',
      {
        'menu': {
          'organisationId': organisationId,
          'name': name,
          'description': description,
          'coverImagePath': coverImagePath,
          'imageUrl': imageUrl,
          'isDisabled': isDisabled,
        },
      },
      timeout: const Duration(seconds: 30),
    );
    return _menuFromCallableMap(_asMap(response['menu'], 'menu'));
  }

  Future<MenuModel> updateMenuFields(
    String menuId,
    Map<String, dynamic> fields,
  ) async {
    final response = await _callMapFunction(
      'updateMenuFieldsBySalesAndAdmin',
      {
        'menuId': menuId,
        'fields': _toCallableData(fields),
      },
      timeout: const Duration(seconds: 30),
    );
    return _menuFromCallableMap(_asMap(response['menu'], 'menu'));
  }

  Future<void> deleteMenuAndItems(String menuId) async {
    await _callMapFunction(
      'deleteMenuAndItemsBySalesAndAdmin',
      {'menuId': menuId},
      timeout: const Duration(seconds: 30),
    );
  }

  Future<List<MenuItem>> getMenuItemsForMenu(String menuId) async {
    final response = await _callMapFunction(
      'getMenuItemsForMenuBySalesAndAdmin',
      {'menuId': menuId},
      timeout: const Duration(seconds: 30),
    );
    return _asMapList(response['menuItems'])
        .map(_menuItemFromCallableMap)
        .toList();
  }

  Future<MenuItem?> getMenuItemById(String menuItemId) async {
    try {
      final response = await _callMapFunction(
        'getMenuItemByIdBySalesAndAdmin',
        {'menuItemId': menuItemId},
        timeout: const Duration(seconds: 30),
      );
      return _menuItemFromCallableMap(_asMap(response['menuItem'], 'menuItem'));
    } on FirebaseFunctionsException catch (e) {
      if (e.code == 'not-found') return null;
      rethrow;
    }
  }

  Future<List<MenuItem>> getMenuItemsByIds(List<String> menuItemIds) async {
    final cleaned = menuItemIds
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    if (cleaned.isEmpty) return const [];

    final response = await _callMapFunction(
      'getMenuItemsByIdsBySalesAndAdmin',
      {'menuItemIds': cleaned},
      timeout: const Duration(seconds: 30),
    );
    return _asMapList(response['menuItems'])
        .map(_menuItemFromCallableMap)
        .toList();
  }

  Future<List<QuestionSet>> getDemographicQuestionSets({
    String? organisationId,
    String? userId,
  }) async {
    final response = await _callMapFunction(
      'getDemographicQuestionSetsBySalesAndAdmin',
      {
        if (organisationId != null && organisationId.isNotEmpty)
          'organisationId': organisationId,
        if (userId != null && userId.isNotEmpty) 'userId': userId,
      },
      timeout: const Duration(seconds: 30),
    );
    return _asMapList(response['questionSets'])
        .map(_questionSetFromCallableMap)
        .toList();
  }

  Future<List<GuestModel>> getGuestsByEvent(String eventId) async {
    final response = await _callMapFunction(
      'getGuestsByEventBySalesAndAdmin',
      {'eventId': eventId},
      timeout: const Duration(seconds: 30),
    );
    return _asMapList(response['guests']).map(_guestFromCallableMap).toList();
  }

  Future<GuestModel> getGuestById(String guestId) async {
    final response = await _callMapFunction(
      'getGuestByIdBySalesAndAdmin',
      {'guestId': guestId},
      timeout: const Duration(seconds: 30),
    );
    return _guestFromCallableMap(_asMap(response['guest'], 'guest'));
  }

  Future<int> markGuestsInvited(List<String> guestIds) async {
    final response = await _callMapFunction(
      'markGuestsInvitedBySalesAndAdmin',
      {'guestIds': guestIds},
      timeout: const Duration(seconds: 30),
    );
    final rawCount = response['updatedCount'];
    if (rawCount is int) return rawCount;
    return int.tryParse(rawCount?.toString() ?? '0') ?? 0;
  }

  Future<Map<String, dynamic>> sendInvitationsForEvent(
    Event event, {
    required List<GuestModel> guests,
    String? invitationCode,
    String? batchId,
  }) async {
    if (event.eventId == null || event.eventId!.isEmpty) {
      throw ArgumentError('event.eventId is required');
    }
    if (guests.isEmpty) {
      throw ArgumentError('guests must not be empty');
    }

    final invitations = guests
        .where((g) => g.email.trim().isNotEmpty)
        .map((g) => {
              'guestEmail': g.email.trim(),
              'guestId': g.guestId,
              'guestName': g.name,
              if (g.batchId != null && g.batchId!.trim().isNotEmpty)
                'batchId': g.batchId,
            })
        .toList();

    if (invitations.isEmpty) {
      throw ArgumentError('No guest email addresses found');
    }

    try {
      final callable = _functions.httpsCallable('sendInvitations');

      final result = await callable.call(<String, dynamic>{
        'eventId': event.eventId,
        'organisationId': event.organisationId,
        'invitations': invitations,
        'demographicQuestionSetId': event.selectedDemographicQuestionSetId,
        if (invitationCode != null && invitationCode.trim().isNotEmpty)
          'invitationCode': invitationCode,
      });

      final data = result.data;
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      } else {
        return {'data': data};
      }
    } on FirebaseFunctionsException {
      rethrow;
    } catch (e) {
      rethrow;
    }
  }

  Future<Map<String, dynamic>> submitDemographics({
    required String invitationId,
    required String token,
    required List<Map<String, dynamic>> answers,
    int? companionIndex,
  }) async {
    final callable = _functions.httpsCallable(
      'submitDemographics',
      options: HttpsCallableOptions(timeout: const Duration(seconds: 60)),
    );

    final result = await callable.call(<String, dynamic>{
      'invitationId': invitationId,
      'token': token.trim(),
      'answers': answers,
      if (companionIndex != null) 'companionIndex': companionIndex,
    });

    final data = result.data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return {'data': data};
  }

  Future<Map<String, dynamic>> getSelectedMenuItemsForInvitation({
    required String invitationId,
    required String token,
  }) async {
    final callable = _functions.httpsCallable(
      'getSelectedMenuItemsForInvitation',
      options: HttpsCallableOptions(timeout: const Duration(seconds: 60)),
    );

    final result = await callable.call(<String, dynamic>{
      'invitationId': invitationId,
      'token': token.trim(),
    });

    final data = result.data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return {'data': data};
  }

  Future<Map<String, dynamic>> submitMenuSelection({
    required String invitationId,
    required String token,
    required List<String> selectedMenuItemIds,
    int? companionIndex,
  }) async {
    final callable = _functions.httpsCallable(
      'submitMenuSelection',
      options: HttpsCallableOptions(timeout: const Duration(seconds: 60)),
    );

    final result = await callable.call(<String, dynamic>{
      'invitationId': invitationId,
      'token': token.trim(),
      'selectedMenuItemIds': selectedMenuItemIds,
      if (companionIndex != null) 'companionIndex': companionIndex,
    });

    final data = result.data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return {'data': data};
  }

  Future<Map<String, dynamic>> getEventAnalytics({
    required String eventId,
  }) async {
    try {
      final callable = _functions.httpsCallable(
        'getEventAnalytics',
        options: HttpsCallableOptions(timeout: const Duration(seconds: 60)),
      );

      final result = await callable.call(<String, dynamic>{
        'eventId': eventId.trim(),
      });

      final data = result.data;
      if (data is Map) return Map<String, dynamic>.from(data);
      return {'data': data};
    } on FirebaseFunctionsException catch (e) {
      print('Firebase Functions Error: ${e.code} - ${e.message}');
      print('Details: ${e.details}');

      // Provide more helpful error messages
      switch (e.code) {
        case 'unauthenticated':
          throw Exception('Please sign in to view analytics');
        case 'permission-denied':
          throw Exception(
              'You don\'t have permission to view this event\'s analytics. Make sure you belong to the same organization as the event.');
        case 'not-found':
          throw Exception('Event not found');
        case 'invalid-argument':
          throw Exception('Invalid event ID');
        case 'deadline-exceeded':
          throw Exception('Request timed out. Please try again.');
        case 'unavailable':
          throw Exception(
              'Service temporarily unavailable. Please try again later.');
        default:
          throw Exception(
              'Failed to load analytics: ${e.message ?? e.code}. If this persists, please contact support.');
      }
    } catch (e) {
      print('Error getting event analytics: $e');
      rethrow;
    }
  }

  /// Assigns free event credits to an organisation (Super Admin only)
  /// Returns a map with success status, paymentId, and message
  Future<Map<String, dynamic>> assignFreeCredits({
    required String organisationId,
    required int events,
    String? note,
  }) async {
    try {
      final data = await _callMapFunction(
        'assignFreeCredits',
        <String, dynamic>{
          'organisationId': organisationId.trim(),
          'events': events,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
        timeout: const Duration(seconds: 30),
      );

      return data;
    } on FirebaseFunctionsException catch (e) {
      print('Firebase Functions Error: ${e.code} - ${e.message}');
      print('Details: ${e.details}');

      switch (e.code) {
        case 'unauthenticated':
          throw Exception('Please sign in to assign credits');
        case 'permission-denied':
          throw Exception('Only super admins can assign free credits');
        case 'not-found':
          throw Exception('Organisation not found');
        case 'invalid-argument':
          throw Exception(e.message ??
              'Invalid input: Please check the organisation ID and number of events');
        default:
          throw Exception('Failed to assign credits: ${e.message ?? e.code}');
      }
    } catch (e) {
      print('Error assigning free credits: $e');
      rethrow;
    }
  }

  /// Gets payments/transactions for specified organisations
  Future<Map<String, dynamic>> getOrganisationPayments({
    required List<String> organisationIds,
  }) async {
    try {
      final data = await _callMapFunction(
        'getOrganisationPayments',
        <String, dynamic>{
          'organisationIds': organisationIds,
        },
        timeout: const Duration(seconds: 60),
      );

      return data;
    } on FirebaseFunctionsException catch (e) {
      print('Firebase Functions Error: ${e.code} - ${e.message}');
      print('Details: ${e.details}');

      switch (e.code) {
        case 'unauthenticated':
          throw Exception('Please sign in to view payments');
        case 'permission-denied':
          throw Exception('You don\'t have permission to view these payments');
        case 'invalid-argument':
          throw Exception('Invalid organisation IDs');
        default:
          throw Exception('Failed to load payments: ${e.message ?? e.code}');
      }
    } catch (e) {
      print('Error getting organisation payments: $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>> uploadStorageObject({
    required String path,
    required Uint8List bytes,
    String? contentType,
  }) async {
    final cleanedPath = path.trim();
    if (cleanedPath.isEmpty) {
      throw Exception('Storage path is required');
    }
    if (bytes.isEmpty) {
      throw Exception('Upload bytes are empty');
    }

    final response = await _callMapFunction(
      'uploadStorageObjectBySalesAndAdmin',
      {
        'path': cleanedPath,
        'bytesBase64': base64Encode(bytes),
        if (contentType != null && contentType.trim().isNotEmpty)
          'contentType': contentType.trim(),
      },
      timeout: const Duration(seconds: 120),
    );

    return response;
  }

  Future<String?> getStorageDownloadUrl(String? path) async {
    if (path == null || path.trim().isEmpty) return null;

    try {
      final response = await _callMapFunction(
        'getStorageDownloadUrlBySalesAndAdmin',
        {'path': path.trim()},
        timeout: const Duration(seconds: 30),
      );

      final rawUrl = response['downloadUrl'];
      if (rawUrl == null) return null;
      return rawUrl.toString();
    } on FirebaseFunctionsException catch (e) {
      if (e.code == 'not-found') return null;
      rethrow;
    }
  }

  Future<Map<String, String?>> getStorageDownloadUrls(
      List<String> paths) async {
    final cleaned = paths
        .map((path) => path.trim())
        .where((path) => path.isNotEmpty)
        .toSet()
        .toList();

    if (cleaned.isEmpty) return const {};

    final response = await _callMapFunction(
      'getStorageDownloadUrlsBySalesAndAdmin',
      {'paths': cleaned},
      timeout: const Duration(seconds: 60),
    );

    final rawUrls = response['urls'];
    if (rawUrls is! Map) return const {};

    final result = <String, String?>{};
    rawUrls.forEach((key, value) {
      result[key.toString()] = value?.toString();
    });
    return result;
  }

  Future<bool> deleteStorageObject(String path) async {
    if (path.trim().isEmpty) return false;

    try {
      final response = await _callMapFunction(
        'deleteStorageObjectBySalesAndAdmin',
        {'path': path.trim()},
        timeout: const Duration(seconds: 30),
      );

      return response['ok'] == true;
    } on FirebaseFunctionsException catch (e) {
      print(
          'Firebase Functions Error deleting storage object: ${e.code} - ${e.message}');
      return false;
    } catch (e) {
      print('Error deleting storage object: $e');
      return false;
    }
  }

  Future<String> createSalesAndAdminHandoffRedirectUrl(
      String organisationId) async {
    final response = await _callMapFunction(
      'createSuperAdminHandoffBySalesAndAdmin',
      {'organisationId': organisationId},
      timeout: const Duration(seconds: 30),
    );

    final redirectUrl = response['redirectUrl']?.toString().trim() ?? '';
    if (redirectUrl.isEmpty) {
      throw Exception(
          'createSuperAdminHandoffBySalesAndAdmin did not return a valid redirectUrl');
    }

    return redirectUrl;
  }

  /// Blocks an organization (and all its host/admin users)
  /// Only super admins can call this
  Future<Map<String, dynamic>> blockOrganisation(String organisationId) async {
    return await _toggleBlockStatus(
      targetType: 'organization',
      targetId: organisationId,
      action: 'block',
    );
  }

  /// Unblocks an organization (and all its host/admin users)
  /// Only super admins can call this
  Future<Map<String, dynamic>> unblockOrganisation(
      String organisationId) async {
    return await _toggleBlockStatus(
      targetType: 'organization',
      targetId: organisationId,
      action: 'unblock',
    );
  }

  Future<Map<String, dynamic>> disableOrganisationCrm(
      String organisationId) async {
    return await _toggleCrmStatus(
      organisationId: organisationId,
      action: 'disable',
    );
  }

  Future<Map<String, dynamic>> enableOrganisationCrm(
      String organisationId) async {
    return await _toggleCrmStatus(
      organisationId: organisationId,
      action: 'enable',
    );
  }

  /// Blocks an event
  /// Only super admins can call this
  Future<Map<String, dynamic>> blockEvent(String eventId) async {
    return await _toggleBlockStatus(
      targetType: 'event',
      targetId: eventId,
      action: 'block',
    );
  }

  /// Unblocks an event
  /// Only super admins can call this
  Future<Map<String, dynamic>> unblockEvent(String eventId) async {
    return await _toggleBlockStatus(
      targetType: 'event',
      targetId: eventId,
      action: 'unblock',
    );
  }

  /// Internal method to toggle block status for organizations or events
  Future<Map<String, dynamic>> _toggleBlockStatus({
    required String targetType,
    required String targetId,
    required String action,
  }) async {
    try {
      final isEvent = targetType.toLowerCase() == 'event';
      final callable = isEvent
          ? _functions.httpsCallable('eventsBySalesAndAdmin')
          : _functions.httpsCallable('organisationsBySalesAndAdmin');

      final result = await callable.call(<String, dynamic>{
        'type': 'edit',
        'operation': 'block_status',
        'targetType': targetType,
        'targetId': targetId,
        'action': action,
      });

      final data = result.data;
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      return {'success': true};
    } on FirebaseFunctionsException catch (e) {
      print('Firebase Functions Error: ${e.code} - ${e.message}');
      print('Details: ${e.details}');

      switch (e.code) {
        case 'unauthenticated':
          throw Exception('Please sign in to perform this action');
        case 'permission-denied':
          throw Exception('Only super admins can block/unblock ${targetType}s');
        case 'not-found':
          throw Exception('${targetType.capitalize} not found');
        case 'invalid-argument':
          throw Exception('Invalid request parameters');
        default:
          throw Exception(
              'Failed to $action $targetType: ${e.message ?? e.code}');
      }
    } catch (e) {
      print('Error toggling block status: $e');
      rethrow;
    }
  }

  Future<Map<String, dynamic>> _toggleCrmStatus({
    required String organisationId,
    required String action,
  }) async {
    try {
      final result =
          await _functions.httpsCallable('organisationsBySalesAndAdmin').call(
        <String, dynamic>{
          'type': 'edit',
          'operation': 'crm_status',
          'organisationId': organisationId,
          'action': action,
        },
      );

      final data = result.data;
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      return {'success': true};
    } on FirebaseFunctionsException catch (e) {
      print(
          'Firebase Functions Error toggling CRM status: ${e.code} - ${e.message}');
      print('Details: ${e.details}');

      switch (e.code) {
        case 'unauthenticated':
          throw Exception('Please sign in to perform this action');
        case 'permission-denied':
          throw Exception(
              'Only super admins can enable or disable CRM for organisations');
        case 'not-found':
          throw Exception('Organization not found');
        case 'invalid-argument':
          throw Exception('Invalid CRM toggle request');
        default:
          throw Exception(
              'Failed to ${action == 'disable' ? 'disable' : 'enable'} CRM: ${e.message ?? e.code}');
      }
    } catch (e) {
      print('Error toggling CRM status: $e');
      rethrow;
    }
  }
}
