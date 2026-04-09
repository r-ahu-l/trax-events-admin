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
import 'package:trax_admin_portal/widgets/app_dropdown_menu.dart';
import 'package:trax_admin_portal/widgets/app_primary_button.dart';
import 'package:trax_admin_portal/widgets/app_secondary_button.dart';
import 'package:trax_admin_portal/widgets/app_text_input_field.dart';
import 'package:trax_admin_portal/widgets/dialogs/app_dialog.dart';

class EditBillingModelDialog extends StatefulWidget {
  final CompanySummary company;

  const EditBillingModelDialog({
    super.key,
    required this.company,
  });

  @override
  State<EditBillingModelDialog> createState() => _EditBillingModelDialogState();
}

class _EditBillingModelDialogState extends State<EditBillingModelDialog> {
  final _formKey = GlobalKey<FormState>();
  late final CompaniesController _companiesController;
  late final TextEditingController _monthlyAmountController;
  late String _selectedBillingModel;

  @override
  void initState() {
    super.initState();
    _companiesController = Get.find<CompaniesController>();
    _monthlyAmountController = TextEditingController(
      text: widget.company.monthlyBillingEditorValue,
    );
    _selectedBillingModel = widget.company.normalizedBillingModel;
  }

  @override
  void dispose() {
    _monthlyAmountController.dispose();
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
              color: AppColors.secondary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.tune_outlined,
              color: AppColors.secondary,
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
                  'Edit Billing Model',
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
            AppDropdownMenu<String>(
              label: 'Billing Model',
              value: _selectedBillingModel,
              width: double.infinity,
              hintText: 'Select billing model',
              helperText:
                  'Choose how this company should be billed each month.',
              items: const [
                DropdownMenuItem(
                  value: CompanySummary.usageBasedBillingModel,
                  child: Text('Usage based'),
                ),
                DropdownMenuItem(
                  value: CompanySummary.flatSubscriptionBillingModel,
                  child: Text('Flat subscription'),
                ),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() {
                  _selectedBillingModel = value;
                });
              },
              validator: (value) {
                if ((value ?? '').trim().isEmpty) {
                  return 'Select a billing model';
                }
                return null;
              },
            ),
            SizedBox(height: AppSpacing.sm(context)),
            AppTextInputField(
              label: 'Monthly Billing Amount',
              controller: _monthlyAmountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              hintText: '250.00',
              helperText: _monthlyAmountHelperText,
              width: double.infinity,
              onChanged: (_) => setState(() {}),
              validator: _validateAmount,
            ),
            if (_hasBillingSettingsChange) _buildWarningBanner(context),
          ],
        ),
      ),
    );
  }

  Widget _buildWarningBanner(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(top: AppSpacing.sm(context)),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFED7AA)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: Color(0xFFC2410C),
            size: 20,
          ),
          AppSpacing.horizontalSm(context),
          Expanded(
            child: AppText.styledBodySmall(
              context,
              _warningText,
              color: const Color(0xFF9A3412),
              weight: FontWeight.w600,
            ),
          ),
        ],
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

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final monthlyBillingAmountCents =
        _parseAmountToCents(_monthlyAmountController.text.trim());
    final billingModelChanged =
        _selectedBillingModel != widget.company.normalizedBillingModel;
    final monthlyBillingAmountChanged =
        monthlyBillingAmountCents != widget.company.monthlyBillingAmountCents;

    if (!billingModelChanged && !monthlyBillingAmountChanged) {
      if (mounted) {
        Navigator.of(context).pop(false);
      }
      return;
    }

    final success = await _companiesController.updateBillingSettings(
      widget.company.organisationId,
      billingModel: _selectedBillingModel,
      monthlyBillingAmountCents: monthlyBillingAmountCents,
      billingModelChanged: billingModelChanged,
      monthlyBillingAmountChanged: monthlyBillingAmountChanged,
    );

    if (success && mounted) {
      Navigator.of(context).pop(true);
    }
  }

  String get _warningText {
    if (_resolvedMonthlyBillingAmountLabel == null) {
      return 'No monthly billing amount is currently set. After changing the billing model, update Monthly billing so the correct fee is applied.';
    }

    if (_selectedBillingModel == CompanySummary.flatSubscriptionBillingModel) {
      return 'Flat subscription will use the current monthly billing amount of $_resolvedMonthlyBillingAmountLabel as the recurring monthly fee, regardless of how many events the company creates.';
    }

    return 'Usage based will keep event purchases usage-based, and when no event purchase is completed during the billing window the current monthly billing amount of $_resolvedMonthlyBillingAmountLabel will be charged as the fallback monthly fee.';
  }

  String get _monthlyAmountHelperText {
    return _selectedBillingModel == CompanySummary.flatSubscriptionBillingModel
        ? 'This amount is charged every month for flat-subscription companies.'
        : 'This amount is used as the fallback monthly fee when no event purchase is completed during the billing window.';
  }

  bool get _hasBillingSettingsChange {
    final amountCents =
        _tryParseAmountToCents(_monthlyAmountController.text.trim());
    return _selectedBillingModel != widget.company.normalizedBillingModel ||
        amountCents != widget.company.monthlyBillingAmountCents;
  }

  String? get _resolvedMonthlyBillingAmountLabel {
    final amountCents =
        _tryParseAmountToCents(_monthlyAmountController.text.trim()) ??
            widget.company.monthlyBillingAmountCents;
    if (amountCents == null) return null;
    return '${(amountCents / 100).toStringAsFixed(2)} ${widget.company.monthlyBillingCurrencyCode}';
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

  int _parseAmountToCents(String input) {
    final parts = input.split('.');
    final dollars = int.parse(parts[0]);
    final cents =
        parts.length > 1 ? parts[1].padRight(2, '0').substring(0, 2) : '00';
    return dollars * 100 + int.parse(cents);
  }

  int? _tryParseAmountToCents(String input) {
    if (input.isEmpty) return null;
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(input)) {
      return null;
    }
    return _parseAmountToCents(input);
  }
}
