import 'package:get/get.dart';
import 'package:trax_admin_portal/models/company_summary.dart';
import 'package:trax_admin_portal/services/cloud_functions_services.dart';

/// Service class for managing company-related operations
class CompanyServices {
  final CloudFunctionsService _cloudFunctionsService =
      Get.find<CloudFunctionsService>();

  /// Fetches all companies with their event counts and assigned salespeople
  ///
  /// If [salesPersonId] is provided, only returns companies assigned to that salesperson.
  /// If [salesPersonId] is null, returns all companies.
  ///
  /// Returns a list of CompanySummary objects containing:
  /// - Company information (name, id)
  /// - Total number of events for that company
  /// - Assigned salesperson information (if any)
  Future<List<CompanySummary>> getAllCompaniesWithEventCounts({
    String? salesPersonId,
  }) async {
    try {
      print(
          '📊 Fetching companies with event counts${salesPersonId != null ? " for salesperson: $salesPersonId" : ""}...');

      final companies =
          await _cloudFunctionsService.getCompaniesWithEventCounts(
        salesPersonId: salesPersonId,
      );

      print('✅ Fetched ${companies.length} companies');
      return companies;
    } catch (e) {
      print('❌ Error fetching companies: $e');
      rethrow;
    }
  }

  /// Gets a single company summary by organisation ID
  Future<CompanySummary?> getCompanySummary(String organisationId) async {
    try {
      print('📊 Fetching company summary for: $organisationId');
      final summary = await _cloudFunctionsService.getCompanySummary(
        organisationId,
      );

      if (summary == null) {
        print('❌ Organisation not found: $organisationId');
        return null;
      }

      print('✅ Company summary fetched: ${summary.companyName}');
      return summary;
    } catch (e) {
      print('❌ Error fetching company summary: $e');
      rethrow;
    }
  }

  /// Assigns a salesperson to a company
  Future<void> assignSalesPersonToCompany(
    String organisationId,
    String salesPersonId,
  ) async {
    try {
      print(
          '👤 Assigning salesperson $salesPersonId to company $organisationId');

      await _cloudFunctionsService.assignSalesPersonToCompany(
        organisationId,
        salesPersonId,
      );

      print('✅ Salesperson assigned successfully');
    } catch (e) {
      print('❌ Error assigning salesperson: $e');
      rethrow;
    }
  }

  /// Removes a salesperson assignment from a company
  Future<void> removeSalesPersonFromCompany(String organisationId) async {
    try {
      print('👤 Removing salesperson assignment from company $organisationId');

      await _cloudFunctionsService.removeSalesPersonFromCompany(organisationId);

      print('✅ Salesperson assignment removed');
    } catch (e) {
      print('❌ Error removing salesperson assignment: $e');
      rethrow;
    }
  }

  /// Updates the monthly billing amount for a company.
  Future<void> updateMonthlyBillingAmount(
    String organisationId,
    int monthlyBillingAmountCents,
  ) async {
    try {
      await _cloudFunctionsService.updateOrganisationMonthlyBilling(
        organisationId: organisationId,
        monthlyBillingAmountCents: monthlyBillingAmountCents,
      );
    } catch (e) {
      rethrow;
    }
  }

  /// Updates the billing model for a company.
  Future<void> updateBillingModel(
    String organisationId,
    String billingModel,
  ) async {
    try {
      await _cloudFunctionsService.updateOrganisationBillingModel(
        organisationId: organisationId,
        billingModel: billingModel,
      );
    } catch (e) {
      rethrow;
    }
  }
}
