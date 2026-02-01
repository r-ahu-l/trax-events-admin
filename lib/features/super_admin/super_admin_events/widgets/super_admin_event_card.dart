import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:trax_admin_portal/controller/auth_controller/auth_controller.dart';
import 'package:trax_admin_portal/controller/common_controllers/event_list_controller.dart';
import 'package:trax_admin_portal/helper/app_spacing.dart';
import 'package:trax_admin_portal/helper/screen_size.dart';
import 'package:trax_admin_portal/models/event.dart';
import 'package:trax_admin_portal/models/venue.dart';
import 'package:trax_admin_portal/theme/app_colors.dart';
import 'package:trax_admin_portal/theme/styled_app_text.dart';
import 'package:trax_admin_portal/view/common/widgets/event_card_sections/first_section.dart';
import 'package:trax_admin_portal/view/common/widgets/event_card_sections/second_section.dart';
import 'package:trax_admin_portal/view/common/widgets/event_card_sections/third_section.dart';
import 'package:trax_admin_portal/view/common/widgets/event_card_sections/fourth_section.dart';
import 'package:trax_admin_portal/widgets/dialogs/dialogs.dart';

/// Enhanced event card for super admins with block/unblock functionality
class SuperAdminEventCard extends StatelessWidget {
  final Venue venue;
  final Event event;
  final VoidCallback? onTap;

  const SuperAdminEventCard({
    super.key,
    required this.event,
    required this.venue,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final authController = Get.find<AuthController>();
    final eventListController = Get.find<EventListController>();
    final isBlocked = event.isDisabled ?? false;
    final isSuperAdmin = authController.isSuperAdmin;

    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Container(
        decoration: BoxDecoration(
          color: isBlocked
              ? const Color(0xFFFFF3E0)
              : AppColors.white, // Light amber for blocked
          border: Border(
            left: BorderSide(
              color: isBlocked
                  ? const Color(0xFFFF9800)
                  : AppColors.borderInput, // Orange for blocked
              width: isBlocked ? 4 : 1,
            ),
            top: BorderSide(color: AppColors.borderInput, width: 1),
            right: BorderSide(color: AppColors.borderInput, width: 1),
            bottom: BorderSide(color: AppColors.borderInput, width: 1),
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.shadow(context).withAlpha(50),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        height: 88,
        child: InkWell(
          onTap: onTap,
          child: Row(
            children: [
              Expanded(flex: 2, child: _buildFirstSectionWithBadge(context)),
              if (ScreenSize.isDesktop(context))
                Expanded(
                    flex: 3, child: SecondSection(event: event, venue: venue)),
              if (ScreenSize.isDesktop(context) || ScreenSize.isTablet(context))
                Expanded(flex: 2, child: ThirdSection(event: event)),
              Expanded(flex: 1, child: FourthSection(event: event)),
              // Block/Unblock button for super admins
              if (isSuperAdmin)
                SizedBox(
                  width: 56,
                  child: IconButton(
                    icon: Icon(
                      isBlocked ? Icons.lock_open : Icons.block,
                      size: 20,
                      color: isBlocked
                          ? const Color(0xFF4CAF50)
                          : const Color(0xFFFF9800), // Green : Orange
                    ),
                    onPressed: () => isBlocked
                        ? _showUnblockConfirmation(context, eventListController)
                        : _showBlockConfirmation(context, eventListController),
                    tooltip: isBlocked ? 'Unblock Event' : 'Block Event',
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFirstSectionWithBadge(BuildContext context) {
    final isBlocked = event.isDisabled ?? false;

    return Stack(
      children: [
        FirstSection(event: event),
        if (isBlocked)
          Positioned(
            top: 8,
            left: 8,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: AppSpacing.xs(context),
                vertical: AppSpacing.xxs(context),
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFFFE0B2), // Light orange
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0xFFFF9800)), // Orange
              ),
              child: AppText.styledBodySmall(
                context,
                'BLOCKED',
                color: const Color(0xFFE65100), // Dark orange
                weight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }

  void _showBlockConfirmation(
    BuildContext context,
    EventListController controller,
  ) {
    Dialogs.showConfirmationDialog(
      context,
      'Are you sure you want to block "${event.name}"?\n\nThis event will no longer be accessible to hosts and admins.',
      () async {
        try {
          await controller.blockEvent(event.eventId!);
        } catch (e) {
          print('Error blocking event: $e');
        }
      },
      title: 'Block Event',
    );
  }

  void _showUnblockConfirmation(
    BuildContext context,
    EventListController controller,
  ) {
    Dialogs.showConfirmationDialog(
      context,
      'Are you sure you want to unblock "${event.name}"?\n\nThis event will become accessible to hosts and admins again.',
      () async {
        try {
          await controller.unblockEvent(event.eventId!);
        } catch (e) {
          print('Error unblocking event: $e');
        }
      },
      title: 'Unblock Event',
    );
  }
}
