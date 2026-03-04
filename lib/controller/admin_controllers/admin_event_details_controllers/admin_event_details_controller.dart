import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:trax_admin_portal/controller/auth_controller/auth_controller.dart';
import 'package:trax_admin_portal/controller/global_controllers/organisation_controller.dart';
import 'package:trax_admin_portal/controller/global_controllers/snackbar_message_controller.dart';
import 'package:trax_admin_portal/controller/global_controllers/venues_controller.dart';
import 'package:trax_admin_portal/models/event.dart';
import 'package:trax_admin_portal/models/menu_item.dart';
import 'package:trax_admin_portal/models/menu_model.dart';
import 'package:trax_admin_portal/models/organisation.dart';
import 'package:trax_admin_portal/models/question_set.dart';
import 'package:trax_admin_portal/models/venue.dart';
import 'package:trax_admin_portal/services/cloud_functions_services.dart';
import 'package:trax_admin_portal/services/storage_services.dart';
import 'package:trax_admin_portal/view/admin/event_details/admin_event_details.dart';

class AdminEventDetailsController {
  final VenuesController _venuesController = Get.find<VenuesController>();
  // OrganisationController is optional for super admins/sales persons
  OrganisationController? _organisationController;
  final AuthController _authController = Get.find<AuthController>();

  final Rxn<Event> event = Rxn<Event>();
  final Rxn<Venue> venue = Rxn<Venue>();
  // Venue? venue;
  Organisation? organisation;

  /// Read-only mode for sales persons (view only, no editing)
  bool get isReadOnly => _authController.isSalesPerson;

  /// Menus are ONLY for browsing in popup
  final availableMenus = <MenuModel>[].obs;

  /// Selected items are mixed across menus
  final selectedMenuItemIds = <String>[].obs;

  /// Cached selected item docs (for Event details card)
  final selectedMenuItems = <MenuItem>[].obs;

  /// Remember which menu user last browsed in popup (NOT persisted)
  final lastBrowsedMenuId = RxnString();

  final availableQuestionSets = <QuestionSet>[].obs;
  final selectedDemographicSetId = RxnString();

  final isLoading = true.obs;
  final isMenusLoading = true.obs;

  final CloudFunctionsService _cloudFunctionsService =
      Get.find<CloudFunctionsService>();
  final StorageServices _storageServices = StorageServices();
  final SnackbarMessageController _snackbarController =
      Get.find<SnackbarMessageController>();

  String _eventDocId = '';
  String get eventDocId => _eventDocId;

  Timer? _eventRefreshTimer;

  AdminEventDetailsController() {
    // Try to get OrganisationController if it exists (for regular admins)
    // Super admins and sales persons may not have it
    try {
      _organisationController = Get.find<OrganisationController>();
    } catch (_) {
      _organisationController = null;
    }
  }

  FoodType? _parseFoodType(dynamic v) {
    if (v == null) return null;
    final raw = v.toString().trim();
    final last = raw.split('.').last; // handles "FoodType.nonVeg"
    final norm = last
        .replaceAll(RegExp(r'[\s_\-]'), '')
        .toLowerCase(); // non-veg/nonVeg/non veg -> nonveg
    if (norm == 'veg') return FoodType.veg;
    if (norm == 'nonveg') return FoodType.nonVeg;
    return null;
  }

  MenuItem _hydrateFoodType(MenuItem item, Map<String, dynamic> data) {
    // Prefer model value if it already exists
    final current = item.foodType;

    final fromFoodType = _parseFoodType(data['foodType']);
    final fromIsVeg = (data['isVeg'] is bool)
        ? ((data['isVeg'] as bool) ? FoodType.veg : FoodType.nonVeg)
        : null;

    final resolved = current ?? fromFoodType ?? fromIsVeg;

    if (resolved == null || current == resolved) return item;

    // MenuItem in your codebase has copyWith (you use it elsewhere)
    return item.copyWith(foodType: resolved);
  }

  @visibleForTesting
  void setEventDocIdForTest(String id) => _eventDocId = id;

  void dispose() {
    _eventRefreshTimer?.cancel();
  }

  // =============================================================
  // LOAD EVENT + REALTIME LISTENER
  // =============================================================

  Future<void> loadEvent(String publicEventId) async {
    isLoading.value = true;
    try {
      final loadedEvent =
          await _cloudFunctionsService.getEventById(publicEventId);
      if (loadedEvent.eventId == null || loadedEvent.eventId!.trim().isEmpty) {
        event.value = null;
        return;
      }

      _eventDocId = loadedEvent.eventId!.trim();
      event.value = loadedEvent;
      // Load event image URL (with error handling to not lose event data)
      try {
        final e = await _loadEventImageUrl(event.value!);
        print(
            'LOADED event image URL for event ID: ${e.coverImageDownloadUrl}');
        event.value = e;
        print(
            'Event after loading image URL: ${event.value!.coverImageDownloadUrl}');
      } catch (e, st) {
        debugPrint(
            'Failed to load event image URL, continuing without it: $e\n$st');
        // Event remains with the data from Firestore, just without download URL
      }

      await _loadVenue(event.value!.venueId);
      await _loadOrganisation(event.value!.organisationId);
      await _loadAvailableMenus();

      // default browse menu
      lastBrowsedMenuId.value ??=
          availableMenus.isNotEmpty ? availableMenus.first.id : null;

      try {
        await _loadAvailableDemographicQuestionSets();
      } catch (_) {}

      // ✅ load selected item ids + cache the items
      selectedMenuItemIds
          .assignAll(event.value?.selectedMenuItemIds ?? const []);
      await _refreshSelectedMenuItems(ids: selectedMenuItemIds.toList());

      selectedDemographicSetId.value =
          event.value?.selectedDemographicQuestionSetId;
      _startEventRefresh(publicEventId);
    } catch (e, st) {
      debugPrint('loadEvent error: $e\n$st');
    } finally {
      isLoading.value = false;
    }
  }

  void _startEventRefresh(String publicEventId) {
    _eventRefreshTimer?.cancel();
    _eventRefreshTimer = Timer.periodic(const Duration(seconds: 15), (_) async {
      await _refreshEventFromServer(publicEventId);
    });
  }

  Future<void> _refreshEventFromServer(String publicEventId) async {
    try {
      final previousEvent = event.value;
      final next = await _cloudFunctionsService.getEventById(publicEventId);
      final resolved = await _ensureCoverImageDownloadUrl(
        nextEvent: next,
        previousEvent: previousEvent,
      );
      event.value = resolved;

      selectedDemographicSetId.value =
          resolved.selectedDemographicQuestionSetId;

      final nextIds =
          List<String>.from(resolved.selectedMenuItemIds ?? const []);
      final prevIds = selectedMenuItemIds.toList();

      if (!_sameList(prevIds, nextIds)) {
        selectedMenuItemIds.assignAll(nextIds);
        selectedMenuItemIds.refresh();
        await _refreshSelectedMenuItems(ids: nextIds);
      }
    } catch (e) {
      debugPrint('Event refresh error: $e');
    }
  }

  Future<Event> _ensureCoverImageDownloadUrl({
    required Event nextEvent,
    required Event? previousEvent,
  }) async {
    final nextDownloadUrl = nextEvent.coverImageDownloadUrl?.trim() ?? '';
    if (nextDownloadUrl.isNotEmpty) {
      return nextEvent;
    }

    final nextStoragePath = nextEvent.coverImageUrl?.trim() ?? '';
    if (nextStoragePath.isEmpty) {
      return nextEvent;
    }

    final prevStoragePath = previousEvent?.coverImageUrl?.trim() ?? '';
    final prevDownloadUrl = previousEvent?.coverImageDownloadUrl?.trim() ?? '';

    // Keep the currently loaded URL when the storage path hasn't changed.
    if (prevStoragePath.isNotEmpty &&
        prevDownloadUrl.isNotEmpty &&
        prevStoragePath == nextStoragePath) {
      nextEvent.coverImageDownloadUrl = prevDownloadUrl;
      return nextEvent;
    }

    // If the storage path changed (or URL was never loaded), resolve it again.
    final refreshedUrl = await _storageServices.loadImageURL(nextStoragePath);
    if (refreshedUrl != null && refreshedUrl.isNotEmpty) {
      nextEvent.coverImageDownloadUrl = refreshedUrl;
    }

    return nextEvent;
  }

  bool _sameList(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  // =============================================================
  // DEMOGRAPHIC SETS
  // =============================================================

  Future<void> _loadAvailableDemographicQuestionSets() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        availableQuestionSets.clear();
        return;
      }

      final list = <QuestionSet>[];

      // For super admins or sales persons viewing another org's event,
      // load question sets by the event's organisation ID
      if (_authController.isSuperAdmin || _authController.isSalesPerson) {
        final eventOrgId = event.value?.organisationId;
        if (eventOrgId != null && eventOrgId.isNotEmpty) {
          final fetched =
              await _cloudFunctionsService.getDemographicQuestionSets(
            organisationId: eventOrgId,
          );
          for (final qs in fetched) {
            if (qs.questionSetId.trim().isEmpty) continue;
            list.add(qs);
          }
        }
      } else {
        // For regular users (hosts/admins), load by userId
        final uid = user.uid;
        final fetched = await _cloudFunctionsService.getDemographicQuestionSets(
          userId: uid,
        );
        for (final qs in fetched) {
          if (qs.questionSetId.trim().isEmpty) continue;
          list.add(qs);
        }
      }

      availableQuestionSets.assignAll(list);
    } catch (e, st) {
      debugPrint("Error loading demographic sets: $e\n$st");
      availableQuestionSets.clear();
    }
  }

  // =============================================================
  // VENUE / ORG
  // =============================================================

  Future<void> _loadVenue(String venueId) async {
    try {
      venue.value = await _venuesController.fetchVenueById(venueId);
    } catch (e) {
      debugPrint('Error loading venue: $e');
      venue.value = null;
    }
  }

  Future<void> _loadOrganisation(String organisationId) async {
    try {
      // For regular admins, get from controller
      if (_organisationController != null) {
        organisation = _organisationController!.getOrganisation();
      } else {
        // For super admins/sales persons, load from callable
        organisation =
            await _cloudFunctionsService.getOrganisation(organisationId);
      }
    } catch (e) {
      debugPrint('Error loading organisation: $e');
      organisation = null;
    }
  }

  // =============================================================
  // MENUS (browse) + ITEMS FETCH HELPERS
  // =============================================================

  Future<void> _loadAvailableMenus() async {
    isMenusLoading.value = true;
    try {
      final list = await _cloudFunctionsService.getMenus(
        organisationId: organisation?.organisationId,
      );

      availableMenus.assignAll(list);
    } catch (e) {
      debugPrint('Error loading menus: $e');
      availableMenus.clear();
    } finally {
      isMenusLoading.value = false;
    }
  }

  /// Popup browsing: items for one menu
  Future<List<MenuItem>> fetchMenuItemsForMenu(String menuId) async {
    final items = await _cloudFunctionsService.getMenuItemsForMenu(menuId);
    return items.map((item) {
      final data = <String, dynamic>{
        'foodType': item.foodType == FoodType.veg
            ? 'veg'
            : item.foodType == FoodType.nonVeg
                ? 'non_veg'
                : null,
        'isVeg': item.foodType == FoodType.veg,
      };
      return _hydrateFoodType(item, data);
    }).toList();
  }

  Future<Event> _loadEventImageUrl(Event event) async {
    try {
      // Only attempt to load if there's a path and no download URL yet
      print('Event coverImageUrl: ${event.coverImageUrl}');
      if ((event.coverImageUrl != null && event.coverImageUrl!.isNotEmpty) ||
          (event.coverImageDownloadUrl == null ||
              event.coverImageDownloadUrl!.isEmpty)) {
        print('Loading image for event ID: ${event.eventId}');
        return await _storageServices.loadImage(event);
      }
      print('image URL is ${event.coverImageDownloadUrl}');
      return event;
    } catch (e) {
      debugPrint('Error loading event image URL: $e');
      // Return event as-is if loading fails
      return event;
    }
  }

  Future<void> updateEvent(Event updatedEvent) async {
    try {
      // Load image URL before assigning
      final eventWithImage = await _loadEventImageUrl(updatedEvent);
      event.value = eventWithImage;
      debugPrint(
          'Event updated in reactive variable: ${eventWithImage.eventId}');
    } catch (e, st) {
      debugPrint(
          'Error loading image in updateEvent, using event without image: $e\n$st');
      // Fallback: assign event without image URL if loading fails
      event.value = updatedEvent;
    }
  }

  /// ✅ Needed by popup (single id)
  Future<MenuItem?> fetchMenuItemById(String menuItemId) async {
    final id = menuItemId.trim();
    if (id.isEmpty) return null;

    try {
      final item = await _cloudFunctionsService.getMenuItemById(id);
      if (item == null) return null;
      final data = <String, dynamic>{
        'foodType': item.foodType == FoodType.veg
            ? 'veg'
            : item.foodType == FoodType.nonVeg
                ? 'non_veg'
                : null,
        'isVeg': item.foodType == FoodType.veg,
      };
      return _hydrateFoodType(item, data);
    } catch (e, st) {
      debugPrint('fetchMenuItemById($id) error: $e\n$st');
      return null;
    }
  }

  /// ✅ Needed by popup + event card (batch ids, preserves order)
  Future<List<MenuItem>> fetchMenuItemsByIds(List<String> menuItemIds) async {
    final ids = _normalizeIds(menuItemIds);
    if (ids.isEmpty) return const [];

    final fetched = await _cloudFunctionsService.getMenuItemsByIds(ids);
    final byId = <String, MenuItem>{};
    for (final item in fetched) {
      final itemId = item.menuItemId?.trim();
      if (itemId == null || itemId.isEmpty) continue;
      final data = <String, dynamic>{
        'foodType': item.foodType == FoodType.veg
            ? 'veg'
            : item.foodType == FoodType.nonVeg
                ? 'non_veg'
                : null,
        'isVeg': item.foodType == FoodType.veg,
      };
      byId[itemId] = _hydrateFoodType(item, data);
    }

    final out = <MenuItem>[];
    for (final id in ids) {
      final it = byId[id];
      if (it != null) out.add(it);
    }
    return out;
  }

  List<String> _normalizeIds(List<String> ids) {
    final out = <String>[];
    final seen = <String>{};
    for (final raw in ids) {
      final id = raw.trim();
      if (id.isEmpty) continue;
      if (seen.add(id)) out.add(id);
    }
    return out;
  }

  Future<void> _refreshSelectedMenuItems({required List<String> ids}) async {
    final cleaned = _normalizeIds(ids);
    if (cleaned.isEmpty) {
      selectedMenuItems.clear();
      selectedMenuItems.refresh();
      return;
    }

    final list = await fetchMenuItemsByIds(cleaned);
    selectedMenuItems.assignAll(list);
    selectedMenuItems.refresh();
  }

  // =============================================================
  // ✅ APPLY SELECTION (NO selectedMenuId ANYMORE)
  // =============================================================

  Future<void> applyMenuSelection(List<String> newItemIds) async {
    if (_eventDocId.isEmpty) return;

    final cleaned = _normalizeIds(newItemIds);

    // optimistic UI update
    selectedMenuItemIds.assignAll(cleaned);
    selectedMenuItemIds.refresh();
    await _refreshSelectedMenuItems(ids: cleaned);

    await _cloudFunctionsService.updateEventFields(_eventDocId, {
      'selectedMenuItemIds': cleaned,

      // delete legacy fields
      'selectedMenuId': FieldValue.delete(),
      'selectedMenus': FieldValue.delete(),
    });
  }

  // =============================================================
  // DEMOGRAPHIC METHODS (unchanged from your existing)
  // =============================================================

  Future<bool> _confirmDialog(
    BuildContext context, {
    required String title,
    required String message,
  }) async {
    final res = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Yes'),
          ),
        ],
      ),
    );
    return res == true;
  }

  Future<void> toggleDemographicSet(
      BuildContext context, String questionSetId) async {
    if (_eventDocId.isEmpty) return;

    final currentlySelected = selectedDemographicSetId.value;

    if (currentlySelected != null && currentlySelected == questionSetId) {
      final confirmed = await _confirmDialog(
        context,
        title: 'Remove selection?',
        message: 'Do you want to remove the selected demographic question set?',
      );
      if (!confirmed) return;

      await _cloudFunctionsService.updateEventFields(_eventDocId, {
        'selectedDemographicQuestionSetId': FieldValue.delete(),
      });

      selectedDemographicSetId.value = null;
      return;
    }

    selectedDemographicSetId.value = questionSetId;
    await _cloudFunctionsService.chooseDemographicSetForEvent(
      _eventDocId,
      questionSetId,
    );
  }

  Future<void> chooseDemographicSet(String? questionSetId) async {
    if (questionSetId == null || questionSetId.trim().isEmpty) return;
    if (_eventDocId.isEmpty) return;

    selectedDemographicSetId.value = questionSetId;
    await _cloudFunctionsService.chooseDemographicSetForEvent(
      _eventDocId,
      questionSetId,
    );
  }

  void openDemographicPicker(BuildContext context) {
    final sets = availableQuestionSets.toList();
    if (sets.isEmpty) return;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => DemographicSetPickerDialog(
        sets: sets,
        onSelected: (selected) async {
          await chooseDemographicSet(selected.questionSetId);
        },
      ),
    );
  }

  Future<void> updateEventCoreDetails({
    required String name,
    required String serviceType,
    required int maxInviteByGuest,
    String? address,
  }) async {
    if (_eventDocId.isEmpty) return;

    final payload = <String, dynamic>{
      'name': name,
      'serviceType': serviceType,
      'maxInviteByGuest': maxInviteByGuest,
      'address': address,
    };

    await _cloudFunctionsService.updateEventFields(_eventDocId, payload);
  }

  Future<void> updateEventVenueAndPhotos({
    required String venueId,
  }) async {
    if (_eventDocId.isEmpty) return;

    await _cloudFunctionsService.updateEventFields(_eventDocId, {
      'venueId': venueId,
    });

    if (event.value != null) {
      event.value = event.value!.copyWith(venueId: venueId);
    }

    await _loadVenue(venueId);
  }

  Future<void> pickAndUploadCoverImage() async {
    if (_eventDocId.isEmpty) return;

    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (image == null) {
        // User cancelled the picker
        return;
      }

      _snackbarController.showInfoMessage('Uploading cover image...');

      // Upload image to Firebase Storage and get the storage path
      final storagePath = await _storageServices.uploadImage(image);

      // Update Firestore with the storage path
      await _cloudFunctionsService.updateEventFields(_eventDocId, {
        'coverImageUrl': storagePath,
      });

      // Load the download URL
      final downloadUrl = await _storageServices.loadImageURL(storagePath);

      // Update local event object
      if (event.value != null) {
        event.value = event.value!.copyWith(
          coverImageUrl: storagePath,
          coverImageDownloadUrl: downloadUrl,
        );
      }

      debugPrint('Cover image uploaded successfully: $storagePath');
      _snackbarController
          .showSuccessMessage('Cover image uploaded successfully!');
    } catch (e, st) {
      debugPrint('Error uploading cover image: $e\n$st');
      _snackbarController.showErrorMessage('Failed to upload cover image');
      rethrow;
    }
  }
}
