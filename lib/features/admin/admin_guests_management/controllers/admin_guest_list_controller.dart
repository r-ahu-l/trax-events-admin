import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:trax_admin_portal/controller/global_controllers/events_controller.dart';
import 'package:trax_admin_portal/models/guest_model.dart';
import 'package:trax_admin_portal/services/cloud_functions_services.dart';
import 'package:trax_admin_portal/services/parsers/file_parser/guest_model_csv_parser.dart';
import 'package:trax_admin_portal/services/parsers/file_parser/guest_model_xlsx_parser.dart';
import 'package:trax_admin_portal/utils/enums/genders.dart';

class AdminGuestListController extends GetxController {
  final formKey = GlobalKey<FormState>();

  final CloudFunctionsService _cloudFunctionsService =
      Get.find<CloudFunctionsService>();

  final name = TextEditingController();
  final email = TextEditingController();
  final address = TextEditingController();
  final city = TextEditingController();

  /// Controller for a search input used to filter guests by name or email.
  final searchController = TextEditingController();

  final selectedCountry = RxnString();
  final selectedState = RxnString();
  final selectedGender = Rxn<Gender>();

  /// Maximum number of guests this guest can invite (0 by default)
  final maxGuestInvite = 0.obs;

  /// Whether the guest is disabled. Defaults to false (enabled).
  final isDisabled = false.obs;

  final guests = <GuestModel>[].obs;
  final filteredGuests = <GuestModel>[].obs;

  /// Paginated subset of [filteredGuests] for the current page.
  final pagedGuests = <GuestModel>[].obs;

  /// Current page index (0-based).
  final currentPage = 0.obs;

  /// Number of items per page.
  final int pageSize = 50;

  final isInitialized = false.obs;

  late String eventId;
  Timer? _guestsRefreshTimer;

  void setEventId(String id) {
    eventId = id;
    _listenToGuestChanges();
  }

  // ---------------------------
  // Realtime listener
  // ---------------------------

  void _listenToGuestChanges() {
    _guestsRefreshTimer?.cancel();
    _loadGuestsOnce();
    _guestsRefreshTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      _loadGuestsOnce();
    });
  }

  Future<void> _loadGuestsOnce() async {
    try {
      final list = await _cloudFunctionsService.getGuestsByEvent(eventId);
      guests.assignAll(list);
      filteredGuests.assignAll(list);
      currentPage.value = 0;
      _updatePagination();
      isInitialized.value = true;
    } catch (e, st) {
      debugPrint('Failed to load guests for event $eventId: $e\n$st');
      isInitialized.value = true;
    }
  }

  // ---------------------------
  // Add Guest
  // ---------------------------

  /// Returns true on success, false on failure.
  /// Create (returns true on success)
  Future<bool> submitForm() async {
    if (!validateForm()) return false;

    try {
      // Create GuestModel and save through Cloud Functions (server generates batch ID)
      final guest = GuestModel(
        name: name.text.trim(),
        email: email.text.trim(),
        eventId: eventId,
        address: address.text.trim().isNotEmpty ? address.text.trim() : null,
        city: city.text.trim().isNotEmpty ? city.text.trim() : null,
        country: selectedCountry.value,
        state: selectedState.value,
        gender: selectedGender.value,
        isDisabled: isDisabled.value,
        isInvited: false, // Default to not invited
        maxGuestInvite: maxGuestInvite.value,
      );

      final savedGuest = await _cloudFunctionsService.saveGuest(guest);
      debugPrint(
          'submitForm: guest created with batch ID, id=${savedGuest.guestId}, batchId=${savedGuest.batchId}');
      return true;
    } catch (e, st) {
      debugPrint('submitForm error: $e\n$st');
      return false;
    }
  }

  /// Update (returns true on success). If the document doesn't exist it will create it.
  Future<bool> updateGuest() async {
    if (!validateForm()) return false;

    if (_currentGuestId == null || _currentGuestId!.isEmpty) {
      debugPrint('updateGuest: _currentGuestId is null/empty — cannot update');
      return false;
    }

    try {
      // Create GuestModel with current form values
      final guest = GuestModel(
        guestId: _currentGuestId,
        name: name.text.trim(),
        email: email.text.trim(),
        eventId: eventId,
        address: address.text.trim().isNotEmpty ? address.text.trim() : null,
        city: city.text.trim().isNotEmpty ? city.text.trim() : null,
        country: selectedCountry.value,
        state: selectedState.value,
        gender: selectedGender.value,
        isDisabled: isDisabled.value,
        maxGuestInvite: maxGuestInvite.value,
        isInvited: false, // Keep existing or default
      );

      // Update through Cloud Functions (preserves batchId and immutable fields)
      await _cloudFunctionsService.updateGuest(guest);
      debugPrint('updateGuest: updated guest id=$_currentGuestId');
      return true;
    } catch (e, st) {
      debugPrint('updateGuest error: $e\n$st');
      return false;
    }
  }

  /// Updates a guest directly using a GuestModel object (for inline edits)
  Future<bool> updateGuestDirectly(GuestModel guest) async {
    if (guest.guestId == null || guest.guestId!.isEmpty) {
      debugPrint('updateGuestDirectly: guestId is null/empty — cannot update');
      return false;
    }

    try {
      // Update through Cloud Functions (preserves batchId and immutable fields)
      await _cloudFunctionsService.updateGuest(guest);
      debugPrint('updateGuestDirectly: updated guest id=${guest.guestId}');
      return true;
    } catch (e, st) {
      debugPrint('updateGuestDirectly error: $e\n$st');
      return false;
    }
  }

  String? _currentGuestId;

  // ---------------------------
  // Prepare form for Edit
  // ---------------------------

  void updateAllFields(GuestModel guest) {
    _currentGuestId = guest.guestId;

    // Basic string fields
    name.text = guest.name;
    email.text = guest.email;
    address.text = guest.address ?? '';
    city.text = guest.city ?? '';

    // Country / State (nullable)
    selectedCountry.value = guest.country;
    selectedState.value = guest.state;

    selectedGender.value = guest.gender;

    // isDisabled flag
    // GuestModel.isDisabled is non-nullable in current model, assign directly
    isDisabled.value = guest.isDisabled;

    // maxGuestInvite
    maxGuestInvite.value = guest.maxGuestInvite;

    // // Gender: map from stored String to Gender enum safely (case-insensitive)
    // if (guest.gender != null && guest.gender!.isNotEmpty) {
    //   final genderStr = guest.gender!.toLowerCase().trim();
    //   // Try matching by enum name (case-insensitive), otherwise fallback to preferNotToSay
    //   try {
    //     selectedGender.value = Gender.values.firstWhere(
    //       (g) => g.name.toLowerCase() == genderStr,
    //       orElse: () {
    //         // Additional mapping if you saved values differently (e.g. 'male','female','other')
    //         if (genderStr == 'm' || genderStr == 'male') return Gender.male;
    //         if (genderStr == 'f' || genderStr == 'female') return Gender.female;
    //         if (genderStr == 'prefer_not_to_say' ||
    //             genderStr == 'prefernotto' ||
    //             genderStr == 'prefer not to say') {
    //           return Gender.preferNotToSay;
    //         }
    //         // Last resort fallback
    //         return Gender.preferNotToSay;
    //       },
    //     );
    //   } catch (_) {
    //     // Shouldn't reach here because of orElse, but keep defensive fallback
    //     selectedGender.value = Gender.preferNotToSay;
    //   }
    // } else {
    //   selectedGender.value = null;
    // }
  }

  // ---------------------------
  // Delete Guest
  // ---------------------------

  Future<void> deleteGuest(String guestId) async {
    await _cloudFunctionsService.deleteGuest(guestId);
  }

  // ---------------------------
  // File Upload (CSV/XLSX)
  // ---------------------------

  /// Uploads guests from a CSV or XLSX file.
  ///
  /// This method parses the file, validates the data, filters out duplicate emails,
  /// and saves unique guests to Firestore in a batch operation. Returns the number
  /// of guests added on success, or throws an exception on error.
  ///
  /// Expected file format:
  /// - Required columns: Name, Email
  /// - Optional columns: Address, City, State, Country, Gender
  ///
  /// @param file The PlatformFile to parse (CSV or XLSX)
  /// @returns A map with 'added' count and 'skipped' count
  /// @throws FormatException if file format is invalid
  /// @throws Exception if Firestore operation fails
  Future<Map<String, int>> uploadGuestsFromFile(PlatformFile file) async {
    try {
      final List<GuestModel> parsedGuests;

      // Parse file based on extension
      if (file.extension?.toLowerCase() == 'csv') {
        final parser = GuestModelCsvParser(eventId: eventId);
        parsedGuests = parser.parseFile(file);
      } else if (file.extension?.toLowerCase() == 'xlsx') {
        final parser = GuestModelXlsxParser(eventId: eventId);
        parsedGuests = parser.parseFile(file);
      } else {
        throw FormatException(
            'Unsupported file type. Please upload a CSV or XLSX file.');
      }

      if (parsedGuests.isEmpty) {
        return {'added': 0, 'skipped': 0};
      }

      // Get existing guest emails for this event to check for duplicates
      final existingEmails = guests.map((g) => g.email.toLowerCase()).toSet();

      // Filter out guests with duplicate emails and track skipped rows
      final List<GuestModel> uniqueGuests = [];
      int skippedCount = 0;

      for (final guest in parsedGuests) {
        final emailLower = guest.email.toLowerCase();
        if (existingEmails.contains(emailLower)) {
          skippedCount++;
        } else {
          uniqueGuests.add(guest);
          existingEmails
              .add(emailLower); // Add to set to catch duplicates within file
        }
      }

      if (uniqueGuests.isEmpty) {
        return {'added': 0, 'skipped': skippedCount};
      }

      // Save all unique guests to Firestore using the service layer
      // Note: We can't use batch writes here because batch ID generation requires async queries
      int count = 0;

      for (final guest in uniqueGuests) {
        try {
          // Save through Cloud Functions, which will generate a unique batch ID
          await _cloudFunctionsService.saveGuest(guest);
          count++;
        } catch (e) {
          debugPrint('Failed to save guest ${guest.email}: $e');
          // Continue with next guest even if one fails
        }
      }

      debugPrint(
          'uploadGuestsFromFile: uploaded $count guests, skipped $skippedCount duplicates');
      return {'added': count, 'skipped': skippedCount};
    } catch (e, st) {
      debugPrint('uploadGuestsFromFile error: $e\n$st');
      rethrow;
    }
  }

  // ---------------------------
  // Invitation methods
  // ---------------------------

  Future<bool> inviteGuest(String guestId) async {
    try {
      GuestModel? guestFromList;
      for (final g in guests) {
        if (g.guestId == guestId || g.docId == guestId) {
          guestFromList = g;
          break;
        }
      }
      final guest =
          guestFromList ?? await _cloudFunctionsService.getGuestById(guestId);

      if (guest.isDisabled == true) return false;
      if (guest.isInvited == true) return true;
      if (guest.email.trim().isEmpty) return false;

      // Get invitation code from EventsController
      final eventsController = Get.find<EventsController>();
      final invitationCode =
          eventsController.getInvitationCodeByEventId(eventId);
      final event = await _cloudFunctionsService.getEventById(eventId);
      final data = await _cloudFunctionsService.sendInvitationsForEvent(
        event,
        guests: [guest],
        invitationCode: invitationCode,
        batchId: guest.batchId,
      );
      final invited = (data['invited'] is int)
          ? data['invited'] as int
          : int.tryParse((data['invited'] ?? '0').toString()) ?? 0;

      if (invited <= 0) return false;

      final resolvedGuestId =
          (guest.guestId != null && guest.guestId!.trim().isNotEmpty)
              ? guest.guestId!.trim()
              : guest.docId.trim();
      if (resolvedGuestId.isEmpty) return false;

      await _cloudFunctionsService.markGuestsInvited([resolvedGuestId]);
      await _loadGuestsOnce();
      return true;
    } catch (e, st) {
      debugPrint('inviteGuest email error: $e\n$st');
      return false;
    }
  }

  Future<int> inviteAllGuests() async {
    try {
      final guestsToInvite = guests
          .where((g) => !g.isDisabled && !g.isInvited)
          .where((g) => g.email.trim().isNotEmpty)
          .toList();

      if (guestsToInvite.isEmpty) return 0;

      // Get invitation code from EventsController
      final eventsController = Get.find<EventsController>();
      final invitationCode =
          eventsController.getInvitationCodeByEventId(eventId);
      final event = await _cloudFunctionsService.getEventById(eventId);
      final data = await _cloudFunctionsService.sendInvitationsForEvent(
        event,
        guests: guestsToInvite,
        invitationCode: invitationCode,
      );
      final results = (data['results'] as List?) ?? [];

      final sentEmails = results
          .where((r) => r is Map && r['status'] == 'sent')
          .map((r) => (r['guestEmail'] ?? '').toString().trim().toLowerCase())
          .where((e) => e.isNotEmpty)
          .toSet();

      if (sentEmails.isEmpty) return 0;

      final invitedGuestIds = guestsToInvite
          .where((g) => sentEmails.contains(g.email.trim().toLowerCase()))
          .map((g) => (g.guestId != null && g.guestId!.trim().isNotEmpty)
              ? g.guestId!.trim()
              : g.docId.trim())
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();

      if (invitedGuestIds.isEmpty) return 0;
      final count =
          await _cloudFunctionsService.markGuestsInvited(invitedGuestIds);
      await _loadGuestsOnce();
      return count;
    } catch (e, st) {
      debugPrint('inviteAllGuests email error: $e\n$st');
      return 0;
    }
  }

  // ---------------------------
  // Form Validation
  // ---------------------------

  bool validateForm() {
    return formKey.currentState?.validate() ?? false;
  }

  void clearForm() {
    name.clear();
    email.clear();
    address.clear();
    city.clear();

    selectedCountry.value = null;
    selectedState.value = null;
    selectedGender.value = null;

    isDisabled.value = false;
    maxGuestInvite.value = 0;
    _currentGuestId = null;
  }

  // ---------------------------
  // Guest filtering (search)
  // ---------------------------

  /// Filters the guests list by [query], matching against name and email
  /// (case-insensitive). If [query] is empty the full guests list is restored.
  void filterGuests(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      // restore full list
      filteredGuests.assignAll(guests);
      currentPage.value = 0;
      _updatePagination();
      return;
    }

    final results = guests.where((g) {
      final nameValue = g.name.toLowerCase();
      // GuestModel.email is non-nullable in current model, use toLowerCase directly
      final emailValue = g.email.toLowerCase();
      return nameValue.contains(q) || emailValue.contains(q);
    }).toList();

    filteredGuests.assignAll(results);
    // Reset to first page after filtering.
    currentPage.value = 0;
    _updatePagination();
  }

  /// Clears any active filter and resets the search controller.
  void clearFilter() {
    searchController.clear();
    filteredGuests.assignAll(guests);
    currentPage.value = 0;
    _updatePagination();
  }

  // ---------------------------
  // Pagination helpers
  // ---------------------------

  /// Update [pagedGuests] based on [currentPage] and [pageSize].
  void _updatePagination() {
    final total = filteredGuests.length;
    if (total == 0) {
      pagedGuests.clear();
      return;
    }

    final pages = (total + pageSize - 1) ~/ pageSize;
    if (currentPage.value >= pages) {
      currentPage.value = pages - 1;
    }

    final start = currentPage.value * pageSize;
    final items = filteredGuests.skip(start).take(pageSize).toList();
    pagedGuests.assignAll(items);
  }

  /// Total number of pages (at least 1 if there are items, otherwise 0).
  int get totalPages {
    final total = filteredGuests.length;
    if (total == 0) return 0;
    return (total + pageSize - 1) ~/ pageSize;
  }

  /// Move to the next page if possible.
  void nextPage() {
    final pages = totalPages;
    if (pages == 0) return;
    if (currentPage.value < pages - 1) {
      currentPage.value++;
      _updatePagination();
    }
  }

  /// Move to the previous page if possible.
  void prevPage() {
    if (filteredGuests.isEmpty) return;
    if (currentPage.value > 0) {
      currentPage.value--;
      _updatePagination();
    }
  }

  /// Jump to a specific page (0-based). Clamps to valid range.
  void goToPage(int page) {
    final pages = totalPages;
    if (pages == 0) return;
    final p = page.clamp(0, pages - 1);
    currentPage.value = p;
    _updatePagination();
  }

  @override
  void onClose() {
    _guestsRefreshTimer?.cancel();
    // Dispose controllers to avoid leaks
    name.dispose();
    email.dispose();
    address.dispose();
    city.dispose();
    searchController.dispose();
    super.onClose();
  }
}
