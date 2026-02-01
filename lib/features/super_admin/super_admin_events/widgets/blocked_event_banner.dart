import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:trax_admin_portal/controller/auth_controller/auth_controller.dart';
import 'package:trax_admin_portal/controller/global_controllers/snackbar_message_controller.dart';
import 'package:trax_admin_portal/helper/app_spacing.dart';
import 'package:trax_admin_portal/helper/screen_size.dart';
import 'package:trax_admin_portal/services/cloud_functions_services.dart';
import 'package:trax_admin_portal/widgets/dialogs/dialogs.dart';

/// Banner widget displayed when viewing a blocked event
/// Shows prominently at the top of event details
class BlockedEventBanner extends StatelessWidget {
  final String eventId;
  final String eventName;
  final VoidCallback? onUnblocked;

  const BlockedEventBanner({
    super.key,
    required this.eventId,
    required this.eventName,
    this.onUnblocked,
  });

  @override
  Widget build(BuildContext context) {
    final isPhone = ScreenSize.isPhone(context);
    final authController = Get.find<AuthController>();
    final isSuperAdmin = authController.isSuperAdmin;

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(AppSpacing.md(context)),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E0), // Light amber
        border: Border.all(color: const Color(0xFFFF9800), width: 2), // Orange
        borderRadius: BorderRadius.circular(8),
      ),
      child: isPhone
          ? _buildMobileLayout(context, isSuperAdmin)
          : _buildDesktopLayout(context, isSuperAdmin),
    );
  }

  Widget _buildMobileLayout(BuildContext context, bool isSuperAdmin) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.block,
                color: Color(0xFFE65100), size: 24), // Dark orange
            AppSpacing.horizontalMd(context),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Event Blocked',
                    style: TextStyle(
                      color: Color(0xFFE65100), // Dark orange
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'This event is currently blocked and not accessible to hosts and admins.',
                    style: TextStyle(
                      color: Color(0xFFE65100), // Dark orange
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (isSuperAdmin) ...[
          AppSpacing.verticalSm(context),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () => _showUnblockConfirmation(context),
              icon: const Icon(Icons.lock_open, size: 18),
              label: const Text('Unblock Event'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4CAF50), // Green
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDesktopLayout(BuildContext context, bool isSuperAdmin) {
    return Row(
      children: [
        const Icon(Icons.block,
            color: Color(0xFFE65100), size: 28), // Dark orange
        AppSpacing.horizontalMd(context),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Event Blocked',
                style: TextStyle(
                  color: Color(0xFFE65100), // Dark orange
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'This event is currently blocked and not accessible to hosts and admins.',
                style: TextStyle(
                  color: Color(0xFFE65100), // Dark orange
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
        if (isSuperAdmin) ...[
          AppSpacing.horizontalMd(context),
          ElevatedButton.icon(
            onPressed: () => _showUnblockConfirmation(context),
            icon: const Icon(Icons.lock_open, size: 18),
            label: const Text('Unblock Event'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4CAF50), // Green
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            ),
          ),
        ],
      ],
    );
  }

  void _showUnblockConfirmation(BuildContext context) {
    final cloudFunctionsService = Get.find<CloudFunctionsService>();
    final snackbarController = Get.find<SnackbarMessageController>();

    Dialogs.showConfirmationDialog(
      context,
      'Are you sure you want to unblock "$eventName"?\n\nThis event will become accessible to hosts and admins again.',
      () async {
        try {
          await cloudFunctionsService.unblockEvent(eventId);
          snackbarController.showSuccessMessage('Event unblocked successfully');

          // Call the callback if provided
          if (onUnblocked != null) {
            onUnblocked!();
          }
        } catch (e) {
          print('❌ Error unblocking event: $e');
          snackbarController.showErrorMessage('Failed to unblock event');
        }
      },
      title: 'Unblock Event',
    );
  }
}
