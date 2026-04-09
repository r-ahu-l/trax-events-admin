import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:trax_admin_portal/controller/auth_controller/auth_controller.dart';
import 'package:trax_admin_portal/controller/global_controllers/payments_controller.dart';
import 'package:trax_admin_portal/features/super_admin/companies/controllers/companies_controller.dart';
import 'package:trax_admin_portal/features/super_admin/companies/widgets/crm_status_switch.dart';
import 'package:trax_admin_portal/features/super_admin/companies/widgets/edit_billing_model_dialog.dart';
import 'package:trax_admin_portal/features/super_admin/companies/widgets/edit_monthly_billing_amount_dialog.dart';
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
    final isCrmDisabled = company.isCrmDisabled;
    final showActionButtons =
        authController.isSuperAdmin || authController.isSalesPerson;

    return Card(
      margin: EdgeInsets.only(bottom: AppSpacing.sm(context)),
      elevation: 2,
      color: isBlocked
          ? const Color(0xFFFFF3E0)
          : isCrmDisabled
              ? const Color(0xFFE8F1FF)
              : null, // Light amber/orange for blocked
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: isBlocked
            ? const BorderSide(
                color: Color(0xFFFF9800), width: 2) // Orange border
            : isCrmDisabled
                ? const BorderSide(color: Color(0xFF1565C0), width: 2)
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
              if (authController.isSuperAdmin) ...[
                _buildMonthlyBillingAmountRow(context),
                AppSpacing.verticalXs(context),
                _buildBillingModelRow(context),
                AppSpacing.verticalXs(context),
              ],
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
    final isCrmDisabled = company.isCrmDisabled;

    return Row(
      children: [
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: isBlocked
                ? const Color(0xFFFFE0B2) // Light orange
                : isCrmDisabled
                    ? const Color(0xFFD7E7FF)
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
                  : isCrmDisabled
                      ? const Color(0xFF0D47A1)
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
                color: isBlocked
                    ? const Color(0xFFE65100)
                    : isCrmDisabled
                        ? const Color(0xFF0D47A1)
                        : AppColors.primary,
                weight: FontWeight.w600,
              ),
              if (isBlocked || isCrmDisabled) ...[
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (isBlocked)
                      _buildStatusBadge(
                        label: 'BLOCKED',
                        backgroundColor: const Color(0xFFFFE0B2),
                        borderColor: const Color(0xFFFF9800),
                        textColor: const Color(0xFFE65100),
                      ),
                    if (isCrmDisabled)
                      _buildStatusBadge(
                        label: 'CRM OFF',
                        backgroundColor: const Color(0xFFD7E7FF),
                        borderColor: const Color(0xFF64B5F6),
                        textColor: const Color(0xFF0D47A1),
                      ),
                  ],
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

  Widget _buildMonthlyBillingAmountRow(BuildContext context) {
    return Row(
      children: [
        Icon(
          Icons.payments_outlined,
          size: 18,
          color: AppColors.textMuted,
        ),
        AppSpacing.horizontalXs(context),
        Expanded(
          child: AppText.styledMetaSmall(
            context,
            'Monthly billing',
            color: AppColors.textMuted,
            weight: FontWeight.w500,
          ),
        ),
        Flexible(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: AppText.styledBodySmall(
                  context,
                  company.monthlyBillingAmountLabel,
                  color: company.hasMonthlyBillingAmount
                      ? AppColors.primary
                      : AppColors.textMuted,
                  weight: FontWeight.w600,
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                onPressed: () => _showEditMonthlyBillingAmountDialog(context),
                icon: Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: AppColors.primaryAccent,
                ),
                tooltip: 'Edit monthly billing amount',
                constraints: const BoxConstraints(
                  minWidth: 32,
                  minHeight: 32,
                ),
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildBillingModelRow(BuildContext context) {
    final accentColor = company.isFlatSubscription
        ? const Color(0xFF0F766E)
        : const Color(0xFF9A3412);

    return Row(
      children: [
        Icon(
          Icons.tune_outlined,
          size: 18,
          color: AppColors.textMuted,
        ),
        AppSpacing.horizontalXs(context),
        Expanded(
          child: AppText.styledMetaSmall(
            context,
            'Billing model',
            color: AppColors.textMuted,
            weight: FontWeight.w500,
          ),
        ),
        Flexible(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: AppText.styledBodySmall(
                  context,
                  company.billingModelLabel,
                  color: accentColor,
                  weight: FontWeight.w600,
                  textAlign: TextAlign.right,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                onPressed: () => _showEditBillingModelDialog(context),
                icon: Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: AppColors.primaryAccent,
                ),
                tooltip: 'Edit billing model',
                constraints: const BoxConstraints(
                  minWidth: 32,
                  minHeight: 32,
                ),
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
              ),
            ],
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

    return Wrap(
      spacing: AppSpacing.sm(context),
      runSpacing: AppSpacing.sm(context),
      children: [
        if (authController.isSuperAdmin) ...[
          isBlocked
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
                  onPressed: () => _showBlockConfirmation(context, controller),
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
          _buildCrmSwitch(controller),
        ],
        if (canUseMainAppHandoff)
          FilledButton.icon(
            onPressed: () =>
                controller.openMainAppForOrganisation(company.organisationId),
            icon: const Icon(Icons.login, size: 16),
            label: const Text('Open App'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
          ),
      ],
    );
  }

  Widget _buildCrmSwitch(CompaniesController controller) {
    return CrmStatusSwitch(
      key: ValueKey('card-crm-${company.organisationId}'),
      controller: controller,
      organisationId: company.organisationId,
      organisationName: company.companyName,
      isCrmDisabled: company.isCrmDisabled,
    );
  }

  Widget _buildStatusBadge({
    required String label,
    required Color backgroundColor,
    required Color borderColor,
    required Color textColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: textColor,
        ),
      ),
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

  Future<void> _showEditMonthlyBillingAmountDialog(BuildContext context) async {
    await showDialog<bool>(
      context: context,
      builder: (_) => EditMonthlyBillingAmountDialog(company: company),
    );
  }

  Future<void> _showEditBillingModelDialog(BuildContext context) async {
    await showDialog<bool>(
      context: context,
      builder: (_) => EditBillingModelDialog(company: company),
    );
  }
}
