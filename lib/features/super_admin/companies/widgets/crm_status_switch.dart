import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:trax_admin_portal/features/super_admin/companies/controllers/companies_controller.dart';
import 'package:trax_admin_portal/theme/app_colors.dart';
import 'package:trax_admin_portal/theme/styled_app_text.dart';
import 'package:trax_admin_portal/widgets/dialogs/dialogs.dart';

class CrmStatusSwitch extends StatefulWidget {
  final CompaniesController controller;
  final String organisationId;
  final String organisationName;
  final bool isCrmDisabled;
  final bool compact;

  const CrmStatusSwitch({
    super.key,
    required this.controller,
    required this.organisationId,
    required this.organisationName,
    required this.isCrmDisabled,
    this.compact = false,
  });

  @override
  State<CrmStatusSwitch> createState() => _CrmStatusSwitchState();
}

class _CrmStatusSwitchState extends State<CrmStatusSwitch> {
  late bool _isEnabled;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _syncFromWidget();
  }

  @override
  void didUpdateWidget(covariant CrmStatusSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isCrmDisabled != widget.isCrmDisabled ||
        oldWidget.organisationId != widget.organisationId) {
      _syncFromWidget();
    }
  }

  void _syncFromWidget() {
    _isEnabled = !widget.isCrmDisabled;
  }

  Future<void> _handleChanged(bool value) async {
    if (_isSubmitting) {
      return;
    }

    final isEnabling = value;
    final confirmed = await Dialogs.showConfirmationDecisionDialog(
      context,
      '${isEnabling ? 'Enable' : 'Disable'} CRM for "${widget.organisationName}"?',
      additionalExplanation: isEnabling
          ? 'This organisation will regain access to CRM features.'
          : 'This organisation will no longer be able to use CRM features until CRM is enabled again.',
      title: isEnabling ? 'Enable CRM' : 'Disable CRM',
      confirmLabel: isEnabling ? 'Enable' : 'Disable',
    );

    if (!confirmed || !mounted) {
      return;
    }

    final previousValue = _isEnabled;
    setState(() {
      _isEnabled = value;
      _isSubmitting = true;
    });

    final success = await widget.controller.setOrganisationCrmEnabled(
      widget.organisationId,
      enabled: value,
    );

    if (!mounted) {
      return;
    }

    setState(() {
      if (!success) {
        _isEnabled = previousValue;
      }
      _isSubmitting = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isBusy = _isSubmitting || widget.controller.isLoading.value;
      final switchControl = Transform.scale(
        scale: widget.compact ? 0.92 : 1,
        child: Switch(
          value: _isEnabled,
          onChanged: isBusy ? null : _handleChanged,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          thumbColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return AppColors.primaryAccent;
            }
            return AppColors.skeletonHighlight;
          }),
          trackColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return AppColors.primaryAccent.withValues(alpha: 0.18);
            }
            return AppColors.white;
          }),
          trackOutlineColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) {
              return AppColors.primaryAccent;
            }
            return AppColors.borderInput;
          }),
          trackOutlineWidth: WidgetStateProperty.all(1.6),
        ),
      );

      if (widget.compact) {
        return AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: isBusy ? 0.6 : 1,
          child: IgnorePointer(
            ignoring: isBusy,
            child: Center(child: switchControl),
          ),
        );
      }

      return AnimatedOpacity(
        duration: const Duration(milliseconds: 160),
        opacity: isBusy ? 0.6 : 1,
        child: IgnorePointer(
          ignoring: isBusy,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppText.styledBodySmall(
                context,
                'CRM',
                color: AppColors.secondary,
                weight: FontWeight.w600,
              ),
              const SizedBox(width: 8),
              switchControl,
            ],
          ),
        ),
      );
    });
  }
}
