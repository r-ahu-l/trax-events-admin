import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:trax_admin_portal/controller/auth_controller/auth_controller.dart';
import 'package:trax_admin_portal/controller/global_controllers/snackbar_message_controller.dart';
import 'package:trax_admin_portal/models/company_summary.dart';
import 'package:trax_admin_portal/services/company_services.dart';
import 'package:trax_admin_portal/services/cloud_functions_services.dart';

/// Controller for managing companies list and operations
class CompaniesController extends GetxController {
  final CompanyServices _companyServices = CompanyServices();
  final CloudFunctionsService _cloudFunctionsService =
      Get.find<CloudFunctionsService>();
  final SnackbarMessageController _snackbarController =
      Get.find<SnackbarMessageController>();
  final AuthController _authController = Get.find<AuthController>();

  var isLoading = false.obs;
  RxList<CompanySummary> allCompanies = <CompanySummary>[].obs;
  RxList<CompanySummary> filteredCompanies = <CompanySummary>[].obs;

  var searchQuery = ''.obs;
  var selectedSalesPersonFilter = Rx<String?>(null);

  // Sorting state
  var sortColumn = Rx<String?>(null); // 'name', 'salesperson', 'events'
  var sortAscending = true.obs;

  @override
  void onInit() {
    super.onInit();
    loadCompanies();
  }

  /// Load all companies with their event counts
  /// If user is a salesperson, only loads their assigned companies
  Future<void> loadCompanies() async {
    try {
      isLoading.value = true;

      // Determine if we need to filter by salesperson
      String? salesPersonId;
      if (_authController.isSalesPerson &&
          _authController.salesPerson.value != null) {
        salesPersonId = _authController.salesPerson.value!.userId;
        print('🔍 Loading companies for salesperson: $salesPersonId');
      } else {
        print('🔍 Loading all companies (user is super admin or other role)');
      }

      final companies = await _companyServices.getAllCompaniesWithEventCounts(
        salesPersonId: salesPersonId,
      );
      allCompanies.value = companies;
      _applyFilters();
      print('Loaded ${companies.length} companies');
    } catch (e) {
      print('Error loading companies: $e');
      // _snackbarController.showErrorMessage('Failed to load companies');
    } finally {
      isLoading.value = false;
    }
  }

  /// Refresh companies list
  Future<void> refreshCompanies() async {
    await loadCompanies();
  }

  /// Filter companies by search query and salesperson
  void _applyFilters() {
    var filtered = allCompanies.toList();

    // Apply search filter
    if (searchQuery.value.isNotEmpty) {
      final query = searchQuery.value.toLowerCase();
      filtered = filtered.where((company) {
        return company.companyName.toLowerCase().contains(query);
      }).toList();
    }

    // Apply salesperson filter
    if (selectedSalesPersonFilter.value != null) {
      filtered = filtered.where((company) {
        return company.salesPersonId == selectedSalesPersonFilter.value;
      }).toList();
    }

    // Apply sorting
    if (sortColumn.value != null) {
      _sortCompanies(filtered);
    }

    filteredCompanies.value = filtered;
  }

  /// Sort companies by specified column
  void _sortCompanies(List<CompanySummary> companies) {
    switch (sortColumn.value) {
      case 'name':
        companies.sort((a, b) {
          final comparison = a.companyName
              .toLowerCase()
              .compareTo(b.companyName.toLowerCase());
          return sortAscending.value ? comparison : -comparison;
        });
        break;
      case 'salesperson':
        companies.sort((a, b) {
          final aName = a.salesPersonName?.toLowerCase() ?? '';
          final bName = b.salesPersonName?.toLowerCase() ?? '';
          final comparison = aName.compareTo(bName);
          return sortAscending.value ? comparison : -comparison;
        });
        break;
      case 'events':
        companies.sort((a, b) {
          final comparison = a.eventCount.compareTo(b.eventCount);
          return sortAscending.value ? comparison : -comparison;
        });
        break;
    }
  }

  /// Toggle sort for a column
  void toggleSort(String column) {
    if (sortColumn.value == column) {
      // Same column - toggle direction
      sortAscending.value = !sortAscending.value;
    } else {
      // New column - set to ascending
      sortColumn.value = column;
      sortAscending.value = true;
    }
    _applyFilters();
  }

  /// Update search query
  void updateSearchQuery(String query) {
    searchQuery.value = query;
    _applyFilters();
  }

  /// Update salesperson filter
  void updateSalesPersonFilter(String? salesPersonId) {
    selectedSalesPersonFilter.value = salesPersonId;
    _applyFilters();
  }

  /// Clear all filters
  void clearFilters() {
    searchQuery.value = '';
    selectedSalesPersonFilter.value = null;
    sortColumn.value = null;
    sortAscending.value = true;
    _applyFilters();
  }

  /// Get unique salespeople from companies
  List<Map<String, String>> getUniqueSalesPeople() {
    final Set<String> seen = {};
    final List<Map<String, String>> salesPeople = [];

    for (var company in allCompanies) {
      if (company.salesPersonId != null &&
          company.salesPersonName != null &&
          !seen.contains(company.salesPersonId)) {
        seen.add(company.salesPersonId!);
        salesPeople.add({
          'id': company.salesPersonId!,
          'name': company.salesPersonName!,
        });
      }
    }

    return salesPeople;
  }

  /// Get total number of events across all companies
  int getTotalEventCount() {
    return allCompanies.fold(0, (sum, company) => sum + company.eventCount);
  }

  /// Assign salesperson to company
  Future<void> assignSalesPerson(
      String organisationId, String salesPersonId) async {
    try {
      isLoading.value = true;
      await _companyServices.assignSalesPersonToCompany(
          organisationId, salesPersonId);
      await refreshCompanies();
      _snackbarController
          .showSuccessMessage('Salesperson assigned successfully');
    } catch (e) {
      print('Error assigning salesperson: $e');
      _snackbarController.showErrorMessage('Failed to assign salesperson');
    } finally {
      isLoading.value = false;
    }
  }

  /// Remove salesperson from company
  Future<void> removeSalesPerson(String organisationId) async {
    try {
      isLoading.value = true;
      await _companyServices.removeSalesPersonFromCompany(organisationId);
      await refreshCompanies();
      _snackbarController
          .showSuccessMessage('Salesperson removed successfully');
    } catch (e) {
      print('Error removing salesperson: $e');
      _snackbarController.showErrorMessage('Failed to remove salesperson');
    } finally {
      isLoading.value = false;
    }
  }

  /// Updates the monthly billing amount for a company.
  Future<bool> updateMonthlyBillingAmount(
    String organisationId,
    int monthlyBillingAmountCents,
  ) async {
    try {
      isLoading.value = true;
      await _companyServices.updateMonthlyBillingAmount(
        organisationId,
        monthlyBillingAmountCents,
      );
      await refreshCompanies();
      _snackbarController.showSuccessMessage('Monthly billing amount updated');
      return true;
    } catch (e) {
      _snackbarController.showErrorMessage(
        e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Updates the billing model for a company.
  Future<bool> updateBillingModel(
    String organisationId,
    String billingModel,
  ) async {
    try {
      isLoading.value = true;
      await _companyServices.updateBillingModel(
        organisationId,
        billingModel,
      );
      await refreshCompanies();
      _snackbarController.showSuccessMessage('Billing model updated');
      return true;
    } catch (e) {
      _snackbarController.showErrorMessage(
        e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  /// Updates billing model and monthly billing amount in one flow.
  Future<bool> updateBillingSettings(
    String organisationId, {
    required String billingModel,
    required int monthlyBillingAmountCents,
    required bool billingModelChanged,
    required bool monthlyBillingAmountChanged,
  }) async {
    if (!billingModelChanged && !monthlyBillingAmountChanged) {
      return true;
    }

    try {
      isLoading.value = true;

      if (monthlyBillingAmountChanged) {
        await _companyServices.updateMonthlyBillingAmount(
          organisationId,
          monthlyBillingAmountCents,
        );
      }

      if (billingModelChanged) {
        await _companyServices.updateBillingModel(
          organisationId,
          billingModel,
        );
      }

      await refreshCompanies();

      final message = billingModelChanged && monthlyBillingAmountChanged
          ? 'Billing model and monthly billing updated'
          : billingModelChanged
              ? 'Billing model updated'
              : 'Monthly billing amount updated';
      _snackbarController.showSuccessMessage(message);
      return true;
    } catch (e) {
      _snackbarController.showErrorMessage(
        e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> openMainAppForOrganisation(String organisationId) async {
    try {
      isLoading.value = true;

      final redirectUrl = await _cloudFunctionsService
          .createSalesAndAdminHandoffRedirectUrl(organisationId);
      final redirectUri = Uri.tryParse(redirectUrl);

      if (redirectUri == null) {
        throw Exception('Invalid redirect URL returned by the server');
      }

      final launched = await launchUrl(
        redirectUri,
        webOnlyWindowName: '_blank',
      );

      if (!launched) {
        throw Exception('Failed to redirect to the main app');
      }
    } catch (e) {
      _snackbarController.showErrorMessage(
        e.toString().replaceAll('Exception: ', ''),
      );
    } finally {
      isLoading.value = false;
    }
  }

  /// Block an organization (super admin only)
  /// This will also disable all host/admin users in the organization
  Future<void> blockOrganisation(String organisationId) async {
    try {
      isLoading.value = true;
      final result =
          await _cloudFunctionsService.blockOrganisation(organisationId);

      final affectedUsers = result['affectedUsers'] ?? 0;
      await refreshCompanies();

      _snackbarController.showSuccessMessage(
        'Organization blocked successfully. $affectedUsers user(s) disabled.',
      );
    } catch (e) {
      print('Error blocking organization: $e');
      _snackbarController.showErrorMessage(
        e.toString().replaceAll('Exception: ', ''),
      );
    } finally {
      isLoading.value = false;
    }
  }

  /// Unblock an organization (super admin only)
  /// This will also re-enable all host/admin users in the organization
  Future<void> unblockOrganisation(String organisationId) async {
    try {
      isLoading.value = true;
      final result =
          await _cloudFunctionsService.unblockOrganisation(organisationId);

      final affectedUsers = result['affectedUsers'] ?? 0;
      await refreshCompanies();

      _snackbarController.showSuccessMessage(
        'Organization unblocked successfully. $affectedUsers user(s) enabled.',
      );
    } catch (e) {
      print('Error unblocking organization: $e');
      _snackbarController.showErrorMessage(
        e.toString().replaceAll('Exception: ', ''),
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> setOrganisationCrmEnabled(
    String organisationId, {
    required bool enabled,
  }) async {
    try {
      isLoading.value = true;
      final result = enabled
          ? await _cloudFunctionsService.enableOrganisationCrm(organisationId)
          : await _cloudFunctionsService.disableOrganisationCrm(organisationId);

      await refreshCompanies();
      _snackbarController.showSuccessMessage(
        result['message']?.toString() ??
            'CRM ${enabled ? 'enabled' : 'disabled'} successfully.',
      );
      return true;
    } catch (e) {
      print('Error updating CRM status: $e');
      _snackbarController.showErrorMessage(
        e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> disableOrganisationCrm(String organisationId) =>
      setOrganisationCrmEnabled(organisationId, enabled: false);

  Future<bool> enableOrganisationCrm(String organisationId) =>
      setOrganisationCrmEnabled(organisationId, enabled: true);
}
