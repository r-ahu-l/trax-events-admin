import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:trax_admin_portal/controller/auth_controller/auth_controller.dart';
import 'package:trax_admin_portal/controller/global_controllers/payments_controller.dart';
import 'package:trax_admin_portal/features/super_admin/companies/controllers/companies_controller.dart';
import 'package:trax_admin_portal/features/super_admin/companies/widgets/company_card.dart';
import 'package:trax_admin_portal/features/super_admin/companies/widgets/company_table_row.dart';
import 'package:trax_admin_portal/helper/app_padding.dart';
import 'package:trax_admin_portal/helper/screen_size.dart';
import 'package:trax_admin_portal/services/cloud_functions_services.dart';
import 'package:trax_admin_portal/theme/app_colors.dart';
import 'package:trax_admin_portal/theme/styled_app_text.dart';
import 'package:trax_admin_portal/utils/enums/sizes.dart';

/// Content area widget displaying companies as either a table or card list
class CompaniesContent extends StatelessWidget {
  static const double _monthlyBillingColumnWidth = 180;
  static const double _billingModelColumnWidth = 196;
  final CompaniesController controller;
  final bool isPhone;
  final AuthController authController;
  final CloudFunctionsService cloudFunctionsService;

  const CompaniesContent({
    super.key,
    required this.controller,
    required this.isPhone,
    required this.authController,
    required this.cloudFunctionsService,
  });

  static const double _crmColumnWidth = 84;
  static const double _superAdminActionsWidth = 104;
  static const double _defaultActionsWidth = 56;

  @override
  Widget build(BuildContext context) {
    // Use card list for phones and tablets, table for desktop
    final bool useCards = isPhone || ScreenSize.isTablet(context);
    return useCards ? _buildCardList(context) : _buildDataTable(context);
  }

  Widget _buildCardList(BuildContext context) {
    final paymentsController = Get.find<PaymentsController>();

    return Obx(() {
      return ListView.builder(
        itemCount: controller.filteredCompanies.length,
        itemBuilder: (context, index) {
          final company = controller.filteredCompanies[index];
          return CompanyCard(
            company: company,
            authController: authController,
            cloudFunctionsService: cloudFunctionsService,
            paymentsController: paymentsController,
          );
        },
      );
    });
  }

  Widget _buildDataTable(BuildContext context) {
    final paymentsController = Get.find<PaymentsController>();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildTableHeader(context),
          Expanded(
            child: Obx(() {
              return ListView.builder(
                itemCount: controller.filteredCompanies.length,
                itemBuilder: (context, index) {
                  final company = controller.filteredCompanies[index];
                  return CompanyTableRow(
                    company: company,
                    index: index,
                    authController: authController,
                    cloudFunctionsService: cloudFunctionsService,
                    paymentsController: paymentsController,
                  );
                },
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildTableHeader(BuildContext context) {
    return Container(
      padding: AppPadding.symmetric(context,
          horizontalPadding: Sizes.lg, verticalPadding: Sizes.md),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(12),
          topRight: Radius.circular(12),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: _buildSortableHeader(
              context,
              'Company Name',
              'name',
            ),
          ),
          Expanded(
            flex: 1,
            child: _buildSortableHeader(
              context,
              'Salesperson',
              'salesperson',
              disableSort: authController.isSalesPerson,
            ),
          ),
          Expanded(
            child: _buildSortableHeader(
              context,
              'Total Events',
              'events',
              textAlign: TextAlign.center,
            ),
          ),
          Expanded(
            child: AppText.styledLabelMedium(
              context,
              'Purchased',
              color: AppColors.primary,
              weight: FontWeight.w600,
              textAlign: TextAlign.center,
            ),
          ),
          Expanded(
            child: AppText.styledLabelMedium(
              context,
              'Remaining',
              color: AppColors.primary,
              weight: FontWeight.w600,
              textAlign: TextAlign.center,
            ),
          ),
          if (authController.isSuperAdmin)
            SizedBox(
              width: _monthlyBillingColumnWidth,
              child: AppText.styledLabelMedium(
                context,
                'Monthly Billing',
                color: AppColors.primary,
                weight: FontWeight.w600,
                textAlign: TextAlign.center,
              ),
            ),
          if (authController.isSuperAdmin)
            SizedBox(
              width: _billingModelColumnWidth,
              child: AppText.styledLabelMedium(
                context,
                'Billing Model',
                color: AppColors.primary,
                weight: FontWeight.w600,
                textAlign: TextAlign.center,
              ),
            ),
          if (authController.isSuperAdmin)
            SizedBox(
              width: _crmColumnWidth,
              child: AppText.styledLabelMedium(
                context,
                'CRM',
                color: AppColors.primary,
                weight: FontWeight.w600,
                textAlign: TextAlign.center,
              ),
            ),
          SizedBox(
            width: authController.isSuperAdmin
                ? _superAdminActionsWidth
                : _defaultActionsWidth,
          ),
        ],
      ),
    );
  }

  Widget _buildSortableHeader(
    BuildContext context,
    String label,
    String column, {
    TextAlign textAlign = TextAlign.start,
    bool disableSort = false,
  }) {
    return Obx(() {
      final isActive = controller.sortColumn.value == column;
      final isAscending = controller.sortAscending.value;

      return InkWell(
        onTap: disableSort ? null : () => controller.toggleSort(column),
        child: Row(
          mainAxisAlignment: textAlign == TextAlign.center
              ? MainAxisAlignment.center
              : MainAxisAlignment.start,
          children: [
            AppText.styledLabelMedium(
              context,
              label,
              color: isActive ? AppColors.primaryAccent : AppColors.primary,
              weight: FontWeight.w600,
            ),
            if (!disableSort) ...[
              const SizedBox(width: 4),
              Icon(
                isActive
                    ? (isAscending ? Icons.arrow_upward : Icons.arrow_downward)
                    : Icons.unfold_more,
                size: 16,
                color: isActive ? AppColors.primaryAccent : AppColors.textMuted,
              ),
            ],
          ],
        ),
      );
    });
  }
}
