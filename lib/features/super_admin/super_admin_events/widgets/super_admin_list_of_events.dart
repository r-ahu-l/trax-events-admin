import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:trax_admin_portal/controller/auth_controller/auth_controller.dart';
import 'package:trax_admin_portal/controller/common_controllers/event_controller.dart';
import 'package:trax_admin_portal/controller/common_controllers/event_list_controller.dart';
import 'package:trax_admin_portal/controller/common_controllers/list_of_events_controller.dart';
import 'package:trax_admin_portal/controller/global_controllers/venues_controller.dart';
import 'package:trax_admin_portal/features/super_admin/super_admin_events/widgets/super_admin_event_card.dart';
import 'package:trax_admin_portal/helper/app_padding.dart';
import 'package:trax_admin_portal/helper/app_spacing.dart';
import 'package:trax_admin_portal/helper/screen_size.dart';
import 'package:trax_admin_portal/theme/app_colors.dart';
import 'package:trax_admin_portal/theme/styled_app_text.dart';
import 'package:trax_admin_portal/utils/enums/sizes.dart';
import 'package:trax_admin_portal/utils/enums/user_type.dart';
import 'package:trax_admin_portal/utils/navigation/app_routes.dart';
import 'package:trax_admin_portal/utils/navigation/routes.dart';
import 'package:trax_admin_portal/widgets/no_events_state.dart';

/// A widget that displays a scrollable list of events using EventCard widgets.
class SuperAdminListOfEvents extends StatefulWidget {
  const SuperAdminListOfEvents({super.key});

  @override
  State<SuperAdminListOfEvents> createState() => _SuperAdminListOfEventsState();
}

class _SuperAdminListOfEventsState extends State<SuperAdminListOfEvents> {
  late final AuthController authController;
  late final EventListController controller;
  late final EventController eventController;
  late final VenuesController venuesController;

  // If you might have multiple ListOfEvents in the tree, using a tag avoids conflicts.
  late final String _tag;
  late final ListOfEventsController paginationController;

  @override
  void initState() {
    super.initState();

    authController = Get.find<AuthController>();
    controller = Get.find<EventListController>();
    eventController = Get.find<EventController>();
    venuesController = Get.find<VenuesController>();

    _tag = 'ListOfEvents_${identityHashCode(this)}';

    // Put only once (initState), not on every build.
    paginationController = Get.isRegistered<ListOfEventsController>(tag: _tag)
        ? Get.find<ListOfEventsController>(tag: _tag)
        : Get.put(ListOfEventsController(), tag: _tag);
  }

  @override
  void dispose() {
    // Clean up only if this controller is meant to be owned by this widget.
    if (Get.isRegistered<ListOfEventsController>(tag: _tag)) {
      Get.delete<ListOfEventsController>(tag: _tag);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      // Show loading indicator while venues or events are loading
      if (venuesController.isLoading.value || controller.isLoading.value) {
        return const Center(child: CircularProgressIndicator());
      }

      if (controller.filteredEvents.isEmpty && controller.events.isEmpty) {
        // Super admins and sales persons have read-only access
        // Show no events state when there are no events in the selected organization
        return SizedBox(
          height: MediaQuery.of(context).size.height - 200,
          child: NoEventsState(
            organizationName: authController.organisation.value?.name,
          ),
        );
      }

      if (controller.filteredEvents.isEmpty) {
        final isPhone = ScreenSize.isPhone(context);

        return SizedBox(
          height: 300,
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.search_off,
                  size: isPhone ? 48 : 64,
                  color: AppColors.textMuted,
                ),
                AppSpacing.verticalMd(context),
                AppText.styledHeadingSmall(
                  context,
                  'No events found',
                  weight: FontWeight.w600,
                ),
                AppSpacing.verticalXs(context),
                AppText.styledBodyMedium(
                  context,
                  'Try adjusting your filters',
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ),
        );
      }

      final paginatedEvents =
          paginationController.getPaginatedEvents(controller.filteredEvents);
      final totalPages =
          paginationController.getTotalPages(controller.filteredEvents);

      return Column(
        children: [
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: paginatedEvents.length,
            itemBuilder: (context, index) {
              final event = paginatedEvents[index];
              final venue = venuesController.getVenueById(event.venueId);

              // Skip rendering if venue is not found
              if (venue == null) {
                print(
                  'Warning: Venue not found for event ${event.eventId} with venueId ${event.venueId}',
                );
                return const SizedBox.shrink();
              }

              return Padding(
                key: ValueKey(event.eventId), // Unique key for each event
                padding: AppPadding.bottom(context, paddingType: Sizes.xxs),
                child: SuperAdminEventCard(
                  venue: venue,
                  event: event,
                  onTap: () {
                    controller.selectedEvent.value = event;
                    eventController.setSelectedEvent(event);

                    // Navigate to appropriate event details route based on user role
                    if (authController.userRole.value == UserRole.superAdmin) {
                      pushAndRemoveAllRoute(
                        AppRoute.superAdminEventDetails,
                        context,
                        urlParam: event.eventId,
                      );
                    } else if (authController.userRole.value ==
                        UserRole.salesPerson) {
                      pushAndRemoveAllRoute(
                        AppRoute.salesPersonEventDetails,
                        context,
                        urlParam: event.eventId,
                      );
                    }
                  },
                ),
              );
            },
          ),
          if (totalPages > 1)
            Padding(
              padding: AppPadding.all(context, paddingType: Sizes.md),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: paginationController.hasPreviousPage
                        ? () => paginationController.previousPage()
                        : null,
                  ),
                  AppSpacing.horizontalMd(context),
                  AppText.styledBodyMedium(
                    context,
                    paginationController
                        .getPaginationText(controller.filteredEvents),
                  ),
                  AppSpacing.horizontalMd(context),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: paginationController
                            .hasNextPage(controller.filteredEvents)
                        ? () => paginationController.nextPage(
                              controller.filteredEvents,
                            )
                        : null,
                  ),
                ],
              ),
            ),
        ],
      );
    });
  }
}
