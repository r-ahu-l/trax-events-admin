import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:trax_admin_portal/controller/auth_controller/auth_controller.dart';
import 'package:trax_admin_portal/controller/global_controllers/payments_controller.dart';
import 'package:trax_admin_portal/features/super_admin/companies/controllers/companies_controller.dart';
import 'package:trax_admin_portal/helper/app_padding.dart';
import 'package:trax_admin_portal/helper/app_spacing.dart';
import 'package:trax_admin_portal/models/company_summary.dart';
import 'package:trax_admin_portal/services/cloud_functions_services.dart';
import 'package:trax_admin_portal/theme/app_colors.dart';
import 'package:trax_admin_portal/theme/styled_app_text.dart';
import 'package:trax_admin_portal/utils/enums/sizes.dart';
import 'package:trax_admin_portal/utils/navigation/app_routes.dart';
import 'package:trax_admin_portal/utils/navigation/routes.dart';
import 'package:trax_admin_portal/widgets/dialogs/dialogs.dart';

/// Card widget for displaying company information in mobile view
class CompanyCard extends StatelessWidget {
  final CompanySummary company;
  final AuthController authController;
  final CloudFunctionsService cloudFunctionsService;
  final PaymentsController paymentsController;

  const CompanyCard({
    super.key,
    required this.company,
    required this.authController,
    required this.cloudFunctionsService,
    required this.paymentsController,
  });

  @override
  Widget build(BuildContext context) {
    final isBlocked = company.isDisabled;
    final showActionButtons =
        authController.isSuperAdmin || authController.isSalesPerson;

    return Card(
      margin: EdgeInsets.only(bottom: AppSpacing.sm(context)),
      elevation: 2,
      color: isBlocked
          ? const Color(0xFFFFF3E0)
          : null, // Light amber/orange for blocked
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isBlocked
            ? const BorderSide(
                color: Color(0xFFFF9800), width: 2) // Orange border
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: () => _handleTap(context),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: AppPadding.all(context, paddingType: Sizes.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Company name with avatar and status
              _buildHeader(context),
              AppSpacing.verticalMd(context),
              const Divider(height: 1),
              AppSpacing.verticalSm(context),
              // Salesperson info
              _buildSalespersonInfo(context),
              AppSpacing.verticalXs(context),
              // Event count
              _buildEventCount(context),
              AppSpacing.verticalXs(context),
              // Purchased and Remaining events row
              _buildPurchasedAndRemainingRow(context),
              // Action buttons for super admin and sales person
              if (showActionButtons) ...[
                AppSpacing.verticalSm(context),
                _buildActionButtons(context),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final isBlocked = company.isDisabled;

    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: isBlocked
                ? const Color(0xFFFFE0B2) // Light orange
                : AppColors.primary.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Center(
            child: AppText.styledHeadingSmall(
              context,
              company.companyName.isNotEmpty
                  ? company.companyName[0].toUpperCase()
                  : '?',
              color: isBlocked
                  ? const Color(0xFFE65100)
                  : AppColors.primary, // Dark orange
              weight: FontWeight.w700,
            ),
          ),
        ),
        AppSpacing.horizontalSm(context),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText.styledBodyMedium(
                context,
                company.companyName,
                color: AppColors.primary,
                weight: FontWeight.w600,
              ),
              if (isBlocked) ...[
                const SizedBox(height: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFE0B2), // Light orange
                    borderRadius: BorderRadius.circular(12),
                    border:
                        Border.all(color: const Color(0xFFFF9800)), // Orange
                  ),
                  child: const Text(
                    'BLOCKED',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFFE65100), // Dark orange
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        Icon(
          Icons.arrow_forward_ios,
          size: 16,
          color: AppColors.textMuted,
        ),
      ],
    );
  }

  Widget _buildSalespersonInfo(BuildContext context) {
    return Row(
      children: [
        Icon(
          Icons.person_outline,
          size: 18,
          color: AppColors.textMuted,
        ),
        AppSpacing.horizontalXs(context),
        Expanded(
          child: AppText.styledMetaSmall(
            context,
            'Salesperson',
            color: AppColors.textMuted,
            weight: FontWeight.w500,
          ),
        ),
        Expanded(
          flex: 2,
          child: AppText.styledBodySmall(
            context,
            company.salesPersonName ?? 'Not assigned',
            color: company.salesPersonName != null
                ? AppColors.secondary
                : AppColors.textMuted,
            style: company.salesPersonName != null
                ? FontStyle.normal
                : FontStyle.italic,
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }

  Widget _buildEventCount(BuildContext context) {
    return Row(
      children: [
        Icon(
          Icons.event,
          size: 18,
          color: AppColors.textMuted,
        ),
        AppSpacing.horizontalXs(context),
        Expanded(
          child: AppText.styledMetaSmall(
            context,
            'Total Events',
            color: AppColors.textMuted,
            weight: FontWeight.w500,
          ),
        ),
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: AppSpacing.sm(context),
            vertical: AppSpacing.xxxs(context),
          ),
          decoration: BoxDecoration(
            color: company.eventCount > 0
                ? AppColors.primary.withOpacity(0.1)
                : AppColors.textMuted.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: AppText.styledBodySmall(
            context,
            company.eventCount.toString(),
            color: company.eventCount > 0
                ? AppColors.primary
                : AppColors.textMuted,
            weight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildPurchasedAndRemainingRow(BuildContext context) {
    final purchasedEvents = paymentsController
        .getTotalEventsForOrganisation(company.organisationId);
    final usedEvents = company.eventCount;
    final remainingEvents = purchasedEvents - usedEvents;

    // Determine remaining color
    Color remainingBgColor;
    Color remainingTextColor;
    if (remainingEvents > 10) {
      remainingBgColor = AppColors.success.withOpacity(0.1);
      remainingTextColor = AppColors.success;
    } else if (remainingEvents > 0) {
      remainingBgColor = Colors.orange.withOpacity(0.1);
      remainingTextColor = Colors.orange;
    } else if (remainingEvents == 0) {
      remainingBgColor = AppColors.textMuted.withOpacity(0.1);
      remainingTextColor = AppColors.textMuted;
    } else {
      remainingBgColor = AppColors.inputError.withOpacity(0.1);
      remainingTextColor = AppColors.inputError;
    }

    return Row(
      children: [
        // Purchased Events
        Expanded(
          child: Row(
            children: [
              Icon(
                Icons.shopping_cart_outlined,
                size: 18,
                color: AppColors.textMuted,
              ),
              AppSpacing.horizontalXs(context),
              Expanded(
                child: AppText.styledMetaSmall(
                  context,
                  'Purchased',
                  color: AppColors.textMuted,
                  weight: FontWeight.w500,
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm(context),
                  vertical: AppSpacing.xxxs(context),
                ),
                decoration: BoxDecoration(
                  color: purchasedEvents > 0
                      ? AppColors.success.withOpacity(0.1)
                      : AppColors.textMuted.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: AppText.styledBodySmall(
                  context,
                  purchasedEvents.toString(),
                  color: purchasedEvents > 0
                      ? AppColors.success
                      : AppColors.textMuted,
                  weight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        AppSpacing.horizontalMd(context),
        // Remaining Events
        Expanded(
          child: Row(
            children: [
              Icon(
                Icons.inventory_2_outlined,
                size: 18,
                color: AppColors.textMuted,
              ),
              AppSpacing.horizontalXs(context),
              Expanded(
                child: AppText.styledMetaSmall(
                  context,
                  'Remaining',
                  color: AppColors.textMuted,
                  weight: FontWeight.w500,
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm(context),
                  vertical: AppSpacing.xxxs(context),
                ),
                decoration: BoxDecoration(
                  color: remainingBgColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: AppText.styledBodySmall(
                  context,
                  remainingEvents.toString(),
                  color: remainingTextColor,
                  weight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActionButtons(BuildContext context) {
    final controller = Get.find<CompaniesController>();
    final canUseMainAppHandoff =
        authController.isSuperAdmin || authController.isSalesPerson;
    final isBlocked = company.isDisabled;

    return Row(
      children: [
        if (authController.isSuperAdmin) ...[
          Expanded(
            child: isBlocked
                ? OutlinedButton.icon(
                    onPressed: () =>
                        _showUnblockConfirmation(context, controller),
                    icon: const Icon(Icons.lock_open, size: 16),
                    label: const Text('Unblock'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF2E7D32),
                      side: const BorderSide(color: Color(0xFF4CAF50)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                    ),
                  )
                : OutlinedButton.icon(
                    onPressed: () =>
                        _showBlockConfirmation(context, controller),
                    icon: const Icon(Icons.block, size: 16),
                    label: const Text('Block'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFE65100),
                      side: const BorderSide(color: Color(0xFFFF9800)),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                    ),
                  ),
          ),
          if (canUseMainAppHandoff) AppSpacing.horizontalSm(context),
        ],
        if (canUseMainAppHandoff)
          Expanded(
            child: FilledButton.icon(
              onPressed: () =>
                  controller.openMainAppForOrganisation(company.organisationId),
              icon: const Icon(Icons.login, size: 16),
              label: const Text('Open App'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
            ),
          ),
      ],
    );
  }

  void _showBlockConfirmation(
      BuildContext context, CompaniesController controller) {
    Dialogs.showConfirmationDialog(
      context,
      'Are you sure you want to block "${company.companyName}"?\n\nThis will prevent the organization from logging in and disable all host and admin users in this organization.',
      () async {
        await controller.blockOrganisation(company.organisationId);
      },
      title: 'Block Organization',
    );
  }

  void _showUnblockConfirmation(
      BuildContext context, CompaniesController controller) {
    Dialogs.showConfirmationDialog(
      context,
      'Are you sure you want to unblock "${company.companyName}"?\n\nThis will allow the organization to log in again and re-enable all host and admin users.',
      () async {
        await controller.unblockOrganisation(company.organisationId);
      },
      title: 'Unblock Organization',
    );
  }

  Future<void> _handleTap(BuildContext context) async {
    try {
      final org =
          await cloudFunctionsService.getOrganisation(company.organisationId);
      authController.setSelectedOrganisation(org);
      if (context.mounted) {
        // Redirect based on user role
        if (authController.isSuperAdmin) {
          pushAndRemoveAllRoute(AppRoute.superAdminEvents, context);
        } else if (authController.isSalesPerson) {
          pushAndRemoveAllRoute(AppRoute.salesPersonEvents, context);
        }
      }
    } catch (e) {
      print('Error fetching organisation: $e');
    }
  }
}
