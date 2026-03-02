import 'package:get/get.dart';
import 'package:trax_admin_portal/controller/auth_controller/auth_controller.dart';
import 'package:trax_admin_portal/models/event.dart';
import 'package:trax_admin_portal/services/cloud_functions_services.dart';

class EventsController extends GetxController {
  final CloudFunctionsService _cloudFunctionsService =
      Get.find<CloudFunctionsService>();
  final AuthController _authController = Get.find<AuthController>();

  // Observable list of events
  final events = <Event>[].obs;
  final isLoading = false.obs;

  @override
  void onInit() {
    super.onInit();
    loadEvents();
  }

  /// Loads all events from Firestore and updates the observable list
  Future<void> loadEvents() async {
    try {
      isLoading.value = true;
      final organisationId = _authController.organisationId.value;
      if (organisationId == null || organisationId.isEmpty) {
        events.clear();
        print('No organisation selected, skipping events loading');
        return;
      }
      print('Organisation ID in EventsController: $organisationId');
      final allEvents =
          await _cloudFunctionsService.getAllEvents(organisationId);
      events.assignAll(allEvents);
    } catch (e) {
      print('Error loading events: $e');
      // Handle error as needed
    } finally {
      isLoading.value = false;
    }
  }

  Event? getEventById(String eventId) {
    try {
      return events.firstWhere((event) => event.eventId == eventId);
    } catch (e) {
      print('Event with ID $eventId not found: $e');
      return null;
    }
  }

  /// Gets the invitationCode for an event by ID
  /// Returns null if event not found or invitationCode is not set
  String? getInvitationCodeByEventId(String eventId) {
    final event = getEventById(eventId);
    return event?.invitationCode;
  }

  /// Fetches an event by ID, tries local list first, then Firestore, and handles errors.
  Future<Event?> fetchEventById(String eventId) async {
    Event? event = getEventById(eventId);
    if (event != null) return event;
    try {
      event = await _cloudFunctionsService.getEventById(eventId);
      return event;
    } catch (e) {
      print('Error fetching event: $e');
      return null;
    }
  }

  /// Adds a new event to the observable list
  void addEvent(Event event) {
    events.add(event);
  }
}
