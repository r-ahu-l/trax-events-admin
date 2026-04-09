import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:trax_admin_portal/features/super_admin/companies/controllers/companies_controller.dart';
import 'package:trax_admin_portal/helper/app_padding.dart';
import 'package:trax_admin_portal/helper/app_spacing.dart';
import 'package:trax_admin_portal/models/company_summary.dart';
import 'package:trax_admin_portal/theme/app_colors.dart';
import 'package:trax_admin_portal/theme/styled_app_text.dart';
import 'package:trax_admin_portal/utils/enums/sizes.dart';
import 'package:trax_admin_portal/widgets/app_primary_button.dart';
import 'package:trax_admin_portal/widgets/app_secondary_button.dart';
import 'package:trax_admin_portal/widgets/app_text_input_field.dart';
import 'package:trax_admin_portal/widgets/dialogs/app_dialog.dart';

class EditMonthlyBillingAmountDialog extends StatefulWidget {
  final CompanySummary company;

  const EditMonthlyBillingAmountDialog({
    super.key,
    required this.company,
  });

  @override
  State<EditMonthlyBillingAmountDialog> createState() =>
      _EditMonthlyBillingAmountDialogState();
}

class _EditMonthlyBillingAmountDialogState
    extends State<EditMonthlyBillingAmountDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late final CompaniesController _companiesController;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController(
      text: widget.company.monthlyBillingEditorValue,
    );
    _companiesController = Get.find<CompaniesController>();
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      header: _buildHeader(context),
      content: _buildContent(context),
      footer: _buildFooter(context),
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: AppPadding.all(context, paddingType: Sizes.lg),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.primaryAccent.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.payments_outlined,
              color: AppColors.primaryAccent,
              size: 24,
            ),
          ),
          AppSpacing.horizontalMd(context),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText.styledHeadingSmall(
                  context,
                  'Edit Monthly Billing',
                  color: AppColors.primary,
                ),
                AppText.styledBodySmall(
                  context,
                  widget.company.companyName,
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(Icons.close, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    final helperText = widget.company.hasMonthlyBillingAmount
        ? widget.company.isFlatSubscription
            ? 'This amount is charged every month for flat-subscription companies.'
            : 'This amount is used as the fallback monthly fee when no event purchase is completed during the billing window.'
        : 'This company does not have a stored monthly billing amount yet.';

    return Padding(
      padding: AppPadding.symmetric(
        context,
        horizontalPadding: Sizes.lg,
        verticalPadding: Sizes.md,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppTextInputField(
              label: 'Monthly Billing Amount',
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              hintText: '250.00',
              helperText: helperText,
              width: double.infinity,
              autofocus: true,
              validator: _validateAmount,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter(BuildContext context) {
    return Padding(
      padding: AppPadding.all(context, paddingType: Sizes.lg),
      child: Obx(
        () => Row(
          children: [
            Expanded(
              child: AppSecondaryButton(
                text: 'Cancel',
                onPressed: _companiesController.isLoading.value
                    ? null
                    : () => Navigator.of(context).pop(),
                enabled: !_companiesController.isLoading.value,
              ),
            ),
            AppSpacing.horizontalMd(context),
            Expanded(
              child: AppPrimaryButton(
                text: 'Save',
                icon: Icons.save_outlined,
                onPressed: _handleSubmit,
                isLoading: _companiesController.isLoading.value,
                enabled: !_companiesController.isLoading.value,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String? _validateAmount(String? value) {
    final input = value?.trim() ?? '';
    if (input.isEmpty) {
      return 'Enter a monthly billing amount';
    }

    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(input)) {
      return 'Use a valid amount with up to 2 decimal places';
    }

    return null;
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final amountCents = _parseAmountToCents(_amountController.text.trim());
    final success = await _companiesController.updateMonthlyBillingAmount(
      widget.company.organisationId,
      amountCents,
    );

    if (success && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  int _parseAmountToCents(String input) {
    final parts = input.split('.');
    final dollars = int.parse(parts[0]);
    final cents =
        parts.length > 1 ? parts[1].padRight(2, '0').substring(0, 2) : '00';
    return dollars * 100 + int.parse(cents);
  }
}
