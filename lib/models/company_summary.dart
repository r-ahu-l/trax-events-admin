/// Model representing a company summary with event counts and salesperson info
class CompanySummary {
  static const String usageBasedBillingModel = 'usage_based';
  static const String flatSubscriptionBillingModel = 'flat_subscription';

  final String organisationId;
  final String companyName;
  final int eventCount;
  final String? salesPersonId;
  final String? salesPersonName;
  final String? salesPersonEmail;
  final int? monthlyBillingAmountCents;
  final String? monthlyBillingAmountDisplay;
  final String? billingModel;
  final DateTime? createdAt;
  final bool isDisabled;
  final bool isCrmDisabled;

  CompanySummary({
    required this.organisationId,
    required this.companyName,
    required this.eventCount,
    this.salesPersonId,
    this.salesPersonName,
    this.salesPersonEmail,
    this.monthlyBillingAmountCents,
    this.monthlyBillingAmountDisplay,
    this.billingModel,
    this.createdAt,
    this.isDisabled = false,
    this.isCrmDisabled = false,
  });

  static int? _parseNullableInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    return int.tryParse(value.toString());
  }

  factory CompanySummary.fromMap(Map<String, dynamic> map) {
    return CompanySummary(
      organisationId: map['organisationId'] as String,
      companyName: map['companyName'] as String,
      eventCount: map['eventCount'] as int? ?? 0,
      salesPersonId: map['salesPersonId'] as String?,
      salesPersonName: map['salesPersonName'] as String?,
      salesPersonEmail: map['salesPersonEmail'] as String?,
      monthlyBillingAmountCents: _parseNullableInt(
        map['monthlyBillingAmountCents'] ??
            map['subscriptionChargeAmountCents'],
      ),
      monthlyBillingAmountDisplay: (map['monthlyBillingAmountDisplay'] ??
          map['subscriptionChargeDisplay']) as String?,
      billingModel: map['billingModel'] as String?,
      createdAt: map['createdAt'] != null
          ? DateTime.parse(map['createdAt'] as String)
          : null,
      isDisabled: map['isDisabled'] as bool? ?? false,
      isCrmDisabled: map['isCrmDisabled'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'organisationId': organisationId,
      'companyName': companyName,
      'eventCount': eventCount,
      'salesPersonId': salesPersonId,
      'salesPersonName': salesPersonName,
      'salesPersonEmail': salesPersonEmail,
      'monthlyBillingAmountCents': monthlyBillingAmountCents,
      'monthlyBillingAmountDisplay': monthlyBillingAmountDisplay,
      'billingModel': billingModel,
      'createdAt': createdAt?.toIso8601String(),
      'isDisabled': isDisabled,
      'isCrmDisabled': isCrmDisabled,
    };
  }

  CompanySummary copyWith({
    String? organisationId,
    String? companyName,
    int? eventCount,
    String? salesPersonId,
    String? salesPersonName,
    String? salesPersonEmail,
    int? monthlyBillingAmountCents,
    String? monthlyBillingAmountDisplay,
    String? billingModel,
    DateTime? createdAt,
    bool? isDisabled,
    bool? isCrmDisabled,
  }) {
    return CompanySummary(
      organisationId: organisationId ?? this.organisationId,
      companyName: companyName ?? this.companyName,
      eventCount: eventCount ?? this.eventCount,
      salesPersonId: salesPersonId ?? this.salesPersonId,
      salesPersonName: salesPersonName ?? this.salesPersonName,
      salesPersonEmail: salesPersonEmail ?? this.salesPersonEmail,
      monthlyBillingAmountCents:
          monthlyBillingAmountCents ?? this.monthlyBillingAmountCents,
      monthlyBillingAmountDisplay:
          monthlyBillingAmountDisplay ?? this.monthlyBillingAmountDisplay,
      billingModel: billingModel ?? this.billingModel,
      createdAt: createdAt ?? this.createdAt,
      isDisabled: isDisabled ?? this.isDisabled,
      isCrmDisabled: isCrmDisabled ?? this.isCrmDisabled,
    );
  }

  bool get hasMonthlyBillingAmount {
    return monthlyBillingAmountCents != null ||
        (monthlyBillingAmountDisplay?.trim().isNotEmpty ?? false);
  }

  String get monthlyBillingAmountLabel {
    final display = monthlyBillingAmountDisplay?.trim();
    if (display != null && display.isNotEmpty) {
      final compactMatch =
          RegExp(r'^(-?\d+(?:\.\d+)?)([A-Za-z]{3})$').firstMatch(display);
      if (compactMatch != null) {
        return '${compactMatch.group(1)} ${compactMatch.group(2)!.toUpperCase()}';
      }
      return display;
    }

    if (monthlyBillingAmountCents == null) {
      return 'Not set';
    }

    return (monthlyBillingAmountCents! / 100).toStringAsFixed(2);
  }

  String get monthlyBillingEditorValue {
    if (monthlyBillingAmountCents != null) {
      return (monthlyBillingAmountCents! / 100).toStringAsFixed(2);
    }

    final display = monthlyBillingAmountDisplay?.trim() ?? '';
    final match = RegExp(r'(-?\d+(?:\.\d{1,2})?)').firstMatch(display);
    return match?.group(1) ?? '';
  }

  String get normalizedBillingModel {
    return billingModel == flatSubscriptionBillingModel
        ? flatSubscriptionBillingModel
        : usageBasedBillingModel;
  }

  bool get isFlatSubscription {
    return normalizedBillingModel == flatSubscriptionBillingModel;
  }

  String get billingModelLabel {
    return isFlatSubscription ? 'Flat subscription' : 'Usage based';
  }

  String get billingModelDescription {
    return isFlatSubscription
        ? 'Fixed monthly fee regardless of event volume'
        : 'Per-event billing with a fallback monthly fee when inactive';
  }

  String get monthlyBillingAmountWarningLabel {
    if (monthlyBillingAmountCents == null) {
      return 'No monthly billing amount is currently set.';
    }

    return '$monthlyBillingAmountLabel (${monthlyBillingAmountCents!} cents)';
  }

  String get monthlyBillingCurrencyCode {
    final display = monthlyBillingAmountDisplay?.trim() ?? '';
    final compactMatch = RegExp(r'([A-Za-z]{3})$').firstMatch(display);
    return compactMatch?.group(1)?.toUpperCase() ?? 'USD';
  }

  @override
  String toString() {
    return 'CompanySummary(organisationId: $organisationId, companyName: $companyName, eventCount: $eventCount, salesPersonName: $salesPersonName, monthlyBillingAmountCents: $monthlyBillingAmountCents, billingModel: $billingModel)';
  }
}
