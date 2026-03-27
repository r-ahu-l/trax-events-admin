import 'package:flutter/material.dart';
import 'package:trax_admin_portal/helper/app_padding.dart';
import 'package:trax_admin_portal/helper/app_spacing.dart';
import 'package:trax_admin_portal/theme/app_colors.dart';
import 'package:trax_admin_portal/theme/styled_app_text.dart';
import 'package:trax_admin_portal/utils/constantsOld.dart';
import 'package:trax_admin_portal/utils/enums/sizes.dart';
import 'package:trax_admin_portal/widgets/app_primary_button.dart';
import 'package:trax_admin_portal/widgets/app_secondary_button.dart';
import 'package:trax_admin_portal/widgets/dialogs/app_dialog.dart';

class Dialogs {
  static Future<void> showConfirmationDialog(
    BuildContext context,
    String message,
    VoidCallback onConfirm, {
    String additionalExplanation = '',
    String title = 'Confirm',
  }) async {
    final confirmed = await showConfirmationDecisionDialog(
      context,
      message,
      additionalExplanation: additionalExplanation,
      title: title,
    );

    if (confirmed) {
      onConfirm();
    }
  }

  static Future<bool> showConfirmationDecisionDialog(
    BuildContext context,
    String message, {
    String additionalExplanation = '',
    String title = 'Confirm',
    String confirmLabel = 'Confirm',
    String cancelLabel = 'Cancel',
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AppDialog(
          header: Padding(
            padding: AppPadding.symmetric(
              dialogContext,
              horizontalPadding: Sizes.xl,
              verticalPadding: Sizes.xl,
            ),
            child: AppText.styledHeadingSmall(
              dialogContext,
              title,
              weight: FontWeight.bold,
              family: ConstantsOld.font2,
              color: AppColors.onSurface(dialogContext),
            ),
          ),
          content: Padding(
            padding: AppPadding.only(
              dialogContext,
              paddingType: Sizes.xl,
              left: true,
              right: true,
              bottom: true,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                AppText.styledBodyMedium(
                  dialogContext,
                  message,
                  color: AppColors.onSurface(dialogContext),
                ),
                if (additionalExplanation.trim().isNotEmpty) ...[
                  AppSpacing.verticalMd(dialogContext),
                  AppText.styledBodySmall(
                    dialogContext,
                    additionalExplanation,
                    color: AppColors.textMuted,
                  ),
                ],
              ],
            ),
          ),
          footer: Padding(
            padding: AppPadding.only(
              dialogContext,
              paddingType: Sizes.xl,
              left: true,
              right: true,
              bottom: true,
            ),
            child: Row(
              children: [
                Expanded(
                  child: AppSecondaryButton(
                    text: cancelLabel,
                    onPressed: () {
                      Navigator.of(dialogContext, rootNavigator: true)
                          .pop(false);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppPrimaryButton(
                    text: confirmLabel,
                    onPressed: () {
                      Navigator.of(dialogContext, rootNavigator: true)
                          .pop(true);
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    return result ?? false;
  }

  static void showInformationDialog(BuildContext context, String message) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text('Information'),
          content: Text(message),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                Navigator.of(context).pop();
              },
              child: Text('OK'),
            ),
          ],
        );
      },
    );
  }

  static Future<void> showInactivityWarningDialog(
    BuildContext context, {
    required Duration remaining,
    required VoidCallback onStaySignedIn,
    required VoidCallback onLogoutNow,
  }) {
    final remainingMinutes = remaining.inMinutes;
    final minuteLabel = remainingMinutes == 1 ? 'minute' : 'minutes';

    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (dialogContext) {
        return AppDialog(
          header: Padding(
            padding: AppPadding.symmetric(
              dialogContext,
              horizontalPadding: Sizes.xl,
              verticalPadding: Sizes.xl,
            ),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF7ED),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.timer_outlined,
                    color: Color(0xFFC2410C),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: AppText.styledHeadingSmall(
                    dialogContext,
                    'Session expiring soon',
                    color: AppColors.onSurface(dialogContext),
                    weight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          content: Padding(
            padding: AppPadding.only(
              dialogContext,
              paddingType: Sizes.xl,
              left: true,
              right: true,
              bottom: true,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                AppText.styledBodyMedium(
                  dialogContext,
                  'You will be logged out automatically in '
                  '$remainingMinutes $minuteLabel because the app has been inactive.',
                  color: AppColors.onSurface(dialogContext),
                ),
                AppSpacing.verticalMd(dialogContext),
                AppText.styledBodySmall(
                  dialogContext,
                  'Choose "Stay signed in" to continue your session.',
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ),
          footer: Padding(
            padding: AppPadding.only(
              dialogContext,
              paddingType: Sizes.xl,
              left: true,
              right: true,
              bottom: true,
            ),
            child: Row(
              children: [
                Expanded(
                  child: AppSecondaryButton(
                    text: 'Log out now',
                    onPressed: () {
                      Navigator.of(dialogContext, rootNavigator: true).pop();
                      onLogoutNow();
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AppPrimaryButton(
                    text: 'Stay signed in',
                    onPressed: () {
                      Navigator.of(dialogContext, rootNavigator: true).pop();
                      onStaySignedIn();
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
