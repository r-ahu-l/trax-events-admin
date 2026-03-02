import 'package:get/get.dart';
import 'package:trax_admin_portal/services/cloud_functions_services.dart';

/// Service for fetching dashboard metrics and statistics
class DashboardServices {
  final CloudFunctionsService _cloudFunctionsService =
      Get.find<CloudFunctionsService>();

  /// Get total count of guests
  /// If [salesPersonId] is provided, only counts guests for events belonging to organisations assigned to that salesperson
  Future<int> getGuestsCount({String? salesPersonId}) async {
    try {
      final metrics = await _cloudFunctionsService.getDashboardMetrics(
        salesPersonId: salesPersonId,
      );
      return metrics['guests'] ?? 0;
    } catch (e) {
      print('Error getting guests count: $e');
      rethrow;
    }
  }

  /// Get total count of events
  /// If [salesPersonId] is provided, only counts events for organisations assigned to that salesperson
  Future<int> getEventsCount({String? salesPersonId}) async {
    try {
      final metrics = await _cloudFunctionsService.getDashboardMetrics(
        salesPersonId: salesPersonId,
      );
      return metrics['events'] ?? 0;
    } catch (e) {
      print('Error getting events count: $e');
      rethrow;
    }
  }

  /// Get total count of organisations
  /// If [salesPersonId] is provided, only counts organisations assigned to that salesperson
  Future<int> getOrganisationsCount({String? salesPersonId}) async {
    try {
      final metrics = await _cloudFunctionsService.getDashboardMetrics(
        salesPersonId: salesPersonId,
      );
      return metrics['organisations'] ?? 0;
    } catch (e) {
      print('Error getting organisations count: $e');
      rethrow;
    }
  }

  /// Get total count of sales people
  /// Only fetched when [salesPersonId] is null (not needed for salesperson view)
  Future<int> getSalesPeopleCount() async {
    try {
      final metrics = await _cloudFunctionsService.getDashboardMetrics();
      return metrics['salesPeople'] ?? 0;
    } catch (e) {
      print('Error getting sales people count: $e');
      rethrow;
    }
  }

  /// Get all dashboard metrics at once
  /// If [salesPersonId] is provided, metrics are filtered to that salesperson's assigned organisations
  Future<Map<String, int>> getAllMetrics({String? salesPersonId}) async {
    try {
      return await _cloudFunctionsService.getDashboardMetrics(
        salesPersonId: salesPersonId,
      );
    } catch (e) {
      print('Error getting all metrics: $e');
      rethrow;
    }
  }
}
