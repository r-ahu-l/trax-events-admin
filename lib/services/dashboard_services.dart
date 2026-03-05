import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:trax_admin_portal/models/event.dart';
import 'package:trax_admin_portal/services/cloud_functions_services.dart';

class DashboardTrendBucket {
  final DateTime monthStart;
  final String monthLabel;
  final int eventsCount;
  final int guestCapacity;

  const DashboardTrendBucket({
    required this.monthStart,
    required this.monthLabel,
    required this.eventsCount,
    required this.guestCapacity,
  });
}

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

  /// Builds monthly event and guest-capacity trend buckets for the dashboard.
  ///
  /// - Uses organisations visible to the current caller (and optionally salesperson scope).
  /// - Aggregates events by their event date month.
  /// - Uses event capacity as guest trend weight.
  Future<List<DashboardTrendBucket>> getMonthlyEventTrend({
    String? salesPersonId,
    int monthCount = 6,
  }) async {
    final safeMonthCount = monthCount < 3 ? 3 : monthCount;
    final now = DateTime.now();
    final currentMonthStart = DateTime(now.year, now.month);

    final monthStarts = List<DateTime>.generate(
      safeMonthCount,
      (index) => DateTime(
        currentMonthStart.year,
        currentMonthStart.month - (safeMonthCount - 1 - index),
      ),
    );

    final monthFormatter = DateFormat('MMM');
    final monthKeyToStart = <String, DateTime>{
      for (final month in monthStarts) _monthKey(month): month,
    };

    final eventsByKey = <String, int>{
      for (final key in monthKeyToStart.keys) key: 0,
    };
    final guestCapacityByKey = <String, int>{
      for (final key in monthKeyToStart.keys) key: 0,
    };

    final companies = await _cloudFunctionsService.getCompaniesWithEventCounts(
      salesPersonId: salesPersonId,
    );
    final organisationIds = companies
        .map((company) => company.organisationId.trim())
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();

    if (organisationIds.isNotEmpty) {
      final eventsByOrganisation = await Future.wait(
        organisationIds.map((organisationId) async {
          try {
            return await _cloudFunctionsService.getAllEvents(organisationId);
          } catch (_) {
            return <Event>[];
          }
        }),
      );

      final allEvents = eventsByOrganisation.expand((events) => events);
      for (final event in allEvents) {
        if (event.isDisabled == true) continue;
        final eventDate = event.date;
        final key = _monthKey(DateTime(eventDate.year, eventDate.month));
        if (!eventsByKey.containsKey(key)) continue;
        eventsByKey[key] = (eventsByKey[key] ?? 0) + 1;
        final capacity = event.capacity < 0 ? 0 : event.capacity;
        guestCapacityByKey[key] = (guestCapacityByKey[key] ?? 0) + capacity;
      }
    }

    return monthStarts.map((monthStart) {
      final key = _monthKey(monthStart);
      return DashboardTrendBucket(
        monthStart: monthStart,
        monthLabel: monthFormatter.format(monthStart),
        eventsCount: eventsByKey[key] ?? 0,
        guestCapacity: guestCapacityByKey[key] ?? 0,
      );
    }).toList();
  }

  String _monthKey(DateTime value) {
    return '${value.year}-${value.month.toString().padLeft(2, '0')}';
  }
}
