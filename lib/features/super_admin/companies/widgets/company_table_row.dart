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

/// Table row widget for displaying company information in desktop view
class CompanyTableRow extends StatelessWidget {
  static const double _monthlyBillingColumnWidth = 180;
  static const double _billingModelColumnWidth = 196;
  static const double _crmColumnWidth = 84;
  static const double _superAdminActionsWidth = 104;
  static const double _defaultActionsWidth = 56;

  final CompanySummary company;
  final int index;
  final AuthController authController;
  final CloudFunctionsService cloudFunctionsService;
  final PaymentsController paymentsController;

  const CompanyTableRow({
    super.key,
    required this.company,
    required this.index,
    required this.authController,
    required this.cloudFunctionsService,
    required this.paymentsController,
  });

  @override
  Widget build(BuildContext context) {
    final isEven = index.isEven;
    final isBlocked = company.isDisabled;
    final isCrmDisabled = company.isCrmDisabled;

    return InkWell(
      onTap: () => _handleTap(context),
      child: Container(
        padding: AppPadding.symmetric(context,
            horizontalPadding: Sizes.lg, verticalPadding: Sizes.md),
        decoration: BoxDecoration(
          color: isBlocked
              ? const Color(0xFFFFF3E0) // Light amber/orange for blocked
              : isCrmDisabled
                  ? const Color(0xFFE8F1FF)
                  : isEven
                      ? Colors.white
                      : AppColors.surfaceCard.withOpacity(0.5),
          border: Border(
            bottom: BorderSide(
              color: AppColors.borderSubtle.withOpacity(0.3),
            ),
            left: isBlocked
                ? const BorderSide(
                    color: Color(0xFFFF9800), width: 3) // Orange left border
                : isCrmDisabled
                    ? const BorderSide(color: Color(0xFF1565C0), width: 3)
                    : BorderSide.none,
          ),
        ),
        child: Row(
          children: [
            // Company Name with status
            _buildCompanyName(context),

            // Salesperson
            _buildSalesperson(context),

            // Total Events
            _buildEventCount(context),

            // Purchased Events
            _buildPurchasedEvents(context),

            // Remaining Events
            _buildRemainingEvents(context),

            // Monthly billing
            if (authController.isSuperAdmin)
              _buildMonthlyBillingAmount(context),

            // Billing model
            if (authController.isSuperAdmin) _buildBillingModel(context),

            // CRM
            if (authController.isSuperAdmin) _buildCrmColumn(context),

            // Actions
            _buildActions(context),
          ],
        ),
      ),
    );
  }

  Widget _buildCompanyName(BuildContext context) {
    final isBlocked = company.isDisabled;
    final isCrmDisabled = company.isCrmDisabled;

    return Expanded(
      flex: 2,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: isBlocked
                  ? const Color(0xFFFFE0B2) // Light orange
                  : isCrmDisabled
                      ? const Color(0xFFD7E7FF)
                      : AppColors.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: AppText.styledBodyMedium(
                context,
                company.companyName.isNotEmpty
                    ? company.companyName[0].toUpperCase()
                    : '?',
                color: isBlocked
                    ? const Color(0xFFE65100)
                    : isCrmDisabled
                        ? const Color(0xFF0D47A1)
                        : AppColors.primary, // Dark orange
                weight: FontWeight.w600,
              ),
            ),
          ),
          AppSpacing.horizontalSm(context),
          Expanded(
            child: AppText.styledBodyMedium(
              context,
              company.companyName,
              weight: FontWeight.w500,
              color: isBlocked
                  ? const Color(0xFFE65100)
                  : isCrmDisabled
                      ? const Color(0xFF0D47A1)
                      : null,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (isBlocked) ...[
            AppSpacing.horizontalSm(context),
            _buildStatusBadge(
              context,
              label: 'BLOCKED',
              backgroundColor: const Color(0xFFFFE0B2),
              borderColor: const Color(0xFFFF9800),
              textColor: const Color(0xFFE65100),
            ),
          ],
          if (isCrmDisabled && !authController.isSuperAdmin) ...[
            AppSpacing.horizontalSm(context),
            _buildStatusBadge(
              context,
              label: 'CRM OFF',
              backgroundColor: const Color(0xFFD7E7FF),
              borderColor: const Color(0xFF64B5F6),
              textColor: const Color(0xFF0D47A1),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSalesperson(BuildContext context) {
    return Expanded(
      flex: 1,
      child: company.salesPersonName != null
          ? Row(
              children: [
                Icon(
                  Icons.person,
                  size: 16,
                  color: AppColors.textMuted,
                ),
                AppSpacing.horizontalXs(context),
                Expanded(
                  child: AppText.styledBodySmall(
                    context,
                    company.salesPersonName!,
                    color: AppColors.secondary,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            )
          : AppText.styledBodySmall(
              context,
              'Not assigned',
              color: AppColors.textMuted,
              style: FontStyle.italic,
            ),
    );
  }

  Widget _buildEventCount(BuildContext context) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.sm(context),
          vertical: AppSpacing.xxs(context),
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
          textAlign: TextAlign.center,
          weight: FontWeight.w600,
          color:
              company.eventCount > 0 ? AppColors.primary : AppColors.textMuted,
        ),
      ),
    );
  }

  Widget _buildPurchasedEvents(BuildContext context) {
    final purchasedEvents = paymentsController
        .getTotalEventsForOrganisation(company.organisationId);

    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.sm(context),
          vertical: AppSpacing.xxs(context),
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
          textAlign: TextAlign.center,
          weight: FontWeight.w600,
          color: purchasedEvents > 0 ? AppColors.success : AppColors.textMuted,
        ),
      ),
    );
  }

  Widget _buildRemainingEvents(BuildContext context) {
    final purchasedEvents = paymentsController
        .getTotalEventsForOrganisation(company.organisationId);
    final usedEvents = company.eventCount;
    final remainingEvents = purchasedEvents - usedEvents;

    // Determine color based on remaining events
    Color bgColor;
    Color textColor;
    if (remainingEvents > 10) {
      bgColor = AppColors.success.withOpacity(0.1);
      textColor = AppColors.success;
    } else if (remainingEvents > 0) {
      bgColor = Colors.orange.withOpacity(0.1);
      textColor = Colors.orange;
    } else if (remainingEvents == 0) {
      bgColor = AppColors.textMuted.withOpacity(0.1);
      textColor = AppColors.textMuted;
    } else {
      // Negative - exceeded limit
      bgColor = AppColors.inputError.withOpacity(0.1);
      textColor = AppColors.inputError;
    }

    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.sm(context),
          vertical: AppSpacing.xxs(context),
        ),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(12),
        ),
        child: AppText.styledBodySmall(
          context,
          remainingEvents.toString(),
          textAlign: TextAlign.center,
          weight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );
  }

  Widget _buildMonthlyBillingAmount(BuildContext context) {
    return SizedBox(
      width: _monthlyBillingColumnWidth,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.sm(context),
          vertical: AppSpacing.xxs(context),
        ),
        decoration: BoxDecoration(
          color: company.hasMonthlyBillingAmount
              ? AppColors.primaryAccent.withValues(alpha: 0.08)
              : AppColors.surfaceCard,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: company.hasMonthlyBillingAmount
                ? AppColors.primaryAccent.withValues(alpha: 0.2)
                : AppColors.borderSubtle,
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: AppText.styledBodySmall(
                context,
                company.monthlyBillingAmountLabel,
                color: company.hasMonthlyBillingAmount
                    ? AppColors.primary
                    : AppColors.textMuted,
                weight: FontWeight.w600,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            IconButton(
              onPressed: () => _showEditMonthlyBillingAmountDialog(context),
              tooltip: 'Edit monthly billing amount',
              icon: Icon(
                Icons.edit_outlined,
                size: 16,
                color: AppColors.primaryAccent,
              ),
              constraints: const BoxConstraints(
                minWidth: 28,
                minHeight: 28,
              ),
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBillingModel(BuildContext context) {
    final accentColor = company.isFlatSubscription
        ? const Color(0xFF0F766E)
        : const Color(0xFF9A3412);

    return SizedBox(
      width: _billingModelColumnWidth,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: AppSpacing.sm(context),
          vertical: AppSpacing.xxs(context),
        ),
        decoration: BoxDecoration(
          color: accentColor.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: accentColor.withValues(alpha: 0.2),
          ),
        ),
        child: Row(
          children: [
            Expanded(
              child: AppText.styledBodySmall(
                context,
                company.billingModelLabel,
                color: accentColor,
                weight: FontWeight.w600,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            IconButton(
              onPressed: () => _showEditBillingModelDialog(context),
              tooltip: 'Edit billing model',
              icon: Icon(
                Icons.edit_outlined,
                size: 16,
                color: AppColors.primaryAccent,
              ),
              constraints: const BoxConstraints(
                minWidth: 28,
                minHeight: 28,
              ),
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActions(BuildContext context) {
    final controller = Get.find<CompaniesController>();
    final canUseMainAppHandoff =
        authController.isSuperAdmin || authController.isSalesPerson;
    final isBlocked = company.isDisabled;

    return SizedBox(
      width: authController.isSuperAdmin
          ? _superAdminActionsWidth
          : _defaultActionsWidth,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          if (canUseMainAppHandoff) ...[
            IconButton(
              icon: const Icon(Icons.login, size: 20),
              onPressed: () =>
                  controller.openMainAppForOrganisation(company.organisationId),
              tooltip: 'Open in Main App',
            ),
          ],
          // Block/Unblock button (super admin only)
          if (authController.isSuperAdmin) ...[
            IconButton(
              icon: Icon(
                isBlocked ? Icons.lock_open : Icons.block,
                size: 20,
                color: isBlocked
                    ? const Color(0xFF4CAF50)
                    : const Color(0xFFFF9800), // Green : Orange
              ),
              onPressed: () => isBlocked
                  ? _showUnblockConfirmation(context)
                  : _showBlockConfirmation(context),
              tooltip:
                  isBlocked ? 'Unblock Organisation' : 'Block Organisation',
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildCrmColumn(BuildContext context) {
    final controller = Get.find<CompaniesController>();

    return SizedBox(
      width: _crmColumnWidth,
      child: _buildCrmSwitch(controller),
    );
  }

  Widget _buildCrmSwitch(CompaniesController controller) {
    return CrmStatusSwitch(
      key: ValueKey('row-crm-${company.organisationId}'),
      controller: controller,
      organisationId: company.organisationId,
      organisationName: company.companyName,
      isCrmDisabled: company.isCrmDisabled,
      compact: true,
    );
  }

  Widget _buildStatusBadge(
    BuildContext context, {
    required String label,
    required Color backgroundColor,
    required Color borderColor,
    required Color textColor,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppSpacing.sm(context),
        vertical: AppSpacing.xxs(context),
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: borderColor),
      ),
      child: AppText.styledBodySmall(
        context,
        label,
        color: textColor,
        weight: FontWeight.w600,
      ),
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

  void _showBlockConfirmation(BuildContext context) {
    final controller = Get.find<CompaniesController>();
    Dialogs.showConfirmationDialog(
      context,
      'Are you sure you want to block "${company.companyName}"?\n\nThis will prevent the organization from logging in and disable all host and admin users in this organization.',
      () async {
        await controller.blockOrganisation(company.organisationId);
      },
      title: 'Block Organization',
    );
  }

  void _showUnblockConfirmation(BuildContext context) {
    final controller = Get.find<CompaniesController>();
    Dialogs.showConfirmationDialog(
      context,
      'Are you sure you want to unblock "${company.companyName}"?\n\nThis will re-enable all host and admin users in this organization.',
      () async {
        await controller.unblockOrganisation(company.organisationId);
      },
      title: 'Unblock Organization',
    );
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
