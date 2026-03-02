import 'package:get/get.dart';
import 'package:trax_admin_portal/controller/auth_controller/auth_controller.dart';
import 'package:trax_admin_portal/controller/global_controllers/snackbar_message_controller.dart';
import 'package:trax_admin_portal/models/venue.dart';
import 'package:trax_admin_portal/services/cloud_functions_services.dart';
import 'package:trax_admin_portal/services/storage_services.dart';
import 'package:trax_admin_portal/utils/loader.dart';

class VenuesController extends GetxController {
  final CloudFunctionsService _cloudFunctionsService =
      Get.find<CloudFunctionsService>();
  final AuthController _authController = Get.find<AuthController>();
  final StorageServices _storageServices = Get.find<StorageServices>();
  final SnackbarMessageController snackbarMessageController =
      Get.find<SnackbarMessageController>();

  // Observable list of venues
  final venues = <Venue>[].obs;
  // final Map<String, List<Ven>> menusByVenue = {};
  final isLoading = false.obs;

  @override
  void onInit() {
    super.onInit();

    // Listen to organisationId changes and reload venues
    ever(_authController.organisationId, (orgId) {
      if (orgId != null) {
        print('🔄 Organisation changed, reloading venues for: $orgId');
        loadVenues();
      } else {
        // Clear venues when no organisation is selected
        print('🧹 Clearing venues - no organisation selected');
        venues.clear();
      }
    });

    // Initial load
    loadVenues();
  }

  Future<List<Venue>> _withPhotoUrls(List<Venue> venueList) async {
    return Future.wait(venueList.map((v) async {
      String? singlePhotoUrl = v.photoUrl;
      Map<String, String>? photoPathToUrlMap = v.photoPathToUrlMap;

      // Load single photoUrl if not already set
      if (singlePhotoUrl == null && v.photoPath != null) {
        singlePhotoUrl = await _storageServices.loadImageURL(v.photoPath);
      }

      // Load multiple photoUrls if photoPaths exist and map not set
      if (photoPathToUrlMap == null &&
          v.photoPaths != null &&
          v.photoPaths!.isNotEmpty) {
        photoPathToUrlMap = {};
        for (final path in v.photoPaths!) {
          final url = await _storageServices.loadImageURL(path);
          if (url != null) {
            photoPathToUrlMap[path] = url;
          }
        }
      }

      // Return updated venue only if we actually fetched something new
      if (singlePhotoUrl != v.photoUrl ||
          photoPathToUrlMap != v.photoPathToUrlMap) {
        return v.copyWith(
          photoUrl: singlePhotoUrl,
          photoPathToUrlMap: photoPathToUrlMap,
        );
      }

      return v;
    }));
  }

  /// Loads all venues from Firestore and updates the observable list
  Future<void> loadVenues() async {
    try {
      isLoading.value = true;

      // Check if organisationId is available
      final organisationId = _authController.organisationId.value;
      if (organisationId == null) {
        print('⚠️ No organisation selected, skipping venue loading');
        venues.clear();
        isLoading.value = false;
        return;
      }

      final allVenues = await _cloudFunctionsService.getVenues(organisationId);
      final withUrls = await _withPhotoUrls(allVenues);
      venues.assignAll(withUrls);
      print(
          '✅ Loaded ${venues.length} venues for organisation: $organisationId');
      isLoading.value = false;
    } catch (e) {
      isLoading.value = false;
      print('Error loading venues: $e');
      // Handle error as needed
    }
  }

  Venue? getVenueById(String venueId) {
    try {
      return venues.firstWhere((venue) => venue.venueID == venueId);
    } catch (e) {
      print('Venue with ID $venueId not found: $e');
      return null;
    }
  }

  /// Fetches a venue by ID, tries local list first, then Firestore, and handles errors.
  Future<Venue?> fetchVenueById(String venueId) async {
    Venue? venue = getVenueById(venueId);
    if (venue != null) return venue;
    try {
      final fetchedVenue = await _cloudFunctionsService.getVenueById(venueId);

      // Load photo URLs from storage
      final venuesWithUrls = await _withPhotoUrls([fetchedVenue]);
      return venuesWithUrls.isNotEmpty ? venuesWithUrls.first : fetchedVenue;
    } catch (e) {
      print('Error fetching venue: $e');
      return null;
    }
  }

  /// Adds a new venue to the observable list
  Future<void> addVenue(Venue venue) async {
    // _withPhotoUrls returns copies with photoUrl set when possible.
    final updatedList = await _withPhotoUrls([venue]);
    final updated = updatedList.isNotEmpty ? updatedList.first : venue;
    venues.add(updated);
  }

  /// Deletes a venue from Firestore and updates local cache
  Future<bool> removeVenue(String venueId) async {
    try {
      showLoadingIndicator();

      // Delete the document in Firestore
      await _cloudFunctionsService.deleteVenue(venueId);
      venues.removeWhere((venue) => venue.venueID == venueId);

      // Clear from any cached menu lists (menusByVenue)
      // menusByVenue.forEach((key, list) {
      //   list.removeWhere((m) => m.venueId == venueId);
      // });

      // If you keep other local lists of menu items elsewhere, remove from them too.
      // print('Menu item $menuItemId deleted and cache cleared.');
      snackbarMessageController
          .showSuccessMessage('Venue deleted successfully!');
      return true;
    } catch (e) {
      // print('Failed to remove menu item $menuItemId: $e');
      snackbarMessageController.showErrorMessage('Failed to delete venue: $e');
      return false;
    } finally {
      hideLoadingIndicator();
    }
  }

  Future<Venue> updateVenue(Venue updatedVenue) async {
    try {
      print('Updating venue in local list: ${updatedVenue.venueID}');
      // Find the index of the existing venue
      final index =
          venues.indexWhere((venue) => venue.venueID == updatedVenue.venueID);

      // Check if venue exists
      if (index == -1) {
        throw Exception(
            'Venue with ID ${updatedVenue.venueID} not found in local list');
      }

      // Load photo URLs if needed
      Venue venueToUpdate = updatedVenue;
      String? singlePhotoUrl = updatedVenue.photoUrl;
      Map<String, String>? photoPathToUrlMap = updatedVenue.photoPathToUrlMap;

      // Load single photoUrl if not already set
      if (updatedVenue.photoPath != null && singlePhotoUrl == null) {
        print('Loading single photo URL for venue ID: ${updatedVenue.venueID}');
        singlePhotoUrl =
            await _storageServices.loadImageURL(updatedVenue.photoPath!);
      }

      // Load multiple photoUrls if photoPaths exist and map not set
      if (updatedVenue.photoPaths != null &&
          updatedVenue.photoPaths!.isNotEmpty &&
          photoPathToUrlMap == null) {
        print(
            'Loading multiple photo URLs for venue ID: ${updatedVenue.venueID}');
        photoPathToUrlMap = {};
        for (final path in updatedVenue.photoPaths!) {
          final url = await _storageServices.loadImageURL(path);
          if (url != null) {
            photoPathToUrlMap[path] = url;
          }
        }
      }

      // Update venue with loaded URLs
      if (singlePhotoUrl != updatedVenue.photoUrl ||
          photoPathToUrlMap != updatedVenue.photoPathToUrlMap) {
        venueToUpdate = updatedVenue.copyWith(
          photoUrl: singlePhotoUrl,
          photoPathToUrlMap: photoPathToUrlMap,
        );
      }

      // Update the venue in the observable list
      venues[index] = venueToUpdate;

      // Optional: Force UI update by reassigning the list
      // venues.value = List.from(venues);
      print('venue updated successfully');
      return venueToUpdate;
    } catch (e) {
      print('Failed to update venue in local list: $e');
      rethrow;
    }
  }
}
