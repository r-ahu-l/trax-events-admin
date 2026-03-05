import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:trax_admin_portal/controller/auth_controller/auth_controller.dart';
import 'package:trax_admin_portal/features/super_admin/dashboard/controllers/dashboard_controller.dart';
import 'package:trax_admin_portal/features/super_admin/dashboard/widgets/dashboard_empty_state.dart';
import 'package:trax_admin_portal/features/super_admin/dashboard/widgets/metric_card.dart';
import 'package:trax_admin_portal/helper/screen_size.dart';
import 'package:trax_admin_portal/services/dashboard_services.dart';
import 'package:trax_admin_portal/theme/app_colors.dart';

/// Main dashboard page for super admin
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late final DashboardController controller;
  late final AuthController authController;

  @override
  void initState() {
    super.initState();
    controller = Get.put(DashboardController());
    authController = Get.find<AuthController>();
  }

  @override
  void dispose() {
    Get.delete<DashboardController>();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPhone = ScreenSize.isPhone(context);

    return Scaffold(
      backgroundColor: AppColors.surfaceCard,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFFF8FAFF),
              AppColors.white,
              const Color(0xFFF1F5FF),
            ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: isPhone ? 14 : 24,
              vertical: isPhone ? 14 : 20,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeader(context),
                SizedBox(height: isPhone ? 14 : 20),
                Expanded(
                  child: Obx(() {
                    if (controller.isLoading.value && !_hasAnyDashboardData()) {
                      return const Center(
                        child: CircularProgressIndicator(),
                      );
                    }

                    if (!controller.isLoading.value &&
                        !_hasAnyDashboardData()) {
                      return DashboardEmptyState(
                        onRefresh: controller.refreshDashboard,
                      );
                    }

                    return _buildDashboardContent(context);
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool _hasAnyDashboardData() {
    final hasMetrics = controller.guestsCount.value > 0 ||
        controller.eventsCount.value > 0 ||
        controller.organisationsCount.value > 0 ||
        controller.salesPeopleCount.value > 0;

    final hasTrendValues = controller.monthlyTrend.any(
      (bucket) => bucket.eventsCount > 0 || bucket.guestCapacity > 0,
    );

    return hasMetrics || hasTrendValues || controller.monthlyTrend.isNotEmpty;
  }

  Widget _buildHeader(BuildContext context) {
    final isSalesPerson = authController.isSalesPerson;
    final isPhone = ScreenSize.isPhone(context);
    final subtitle = isSalesPerson
        ? 'Track progress across your portfolio in one place.'
        : 'High-level view of growth, engagement, and monthly trends.';

    final roleLabel = isSalesPerson ? 'Sales Dashboard' : 'Super Admin';

    final refreshButton = Obx(
      () => IconButton(
        onPressed:
            controller.isLoading.value ? null : controller.refreshDashboard,
        icon: const Icon(Icons.refresh_rounded),
        tooltip: 'Refresh dashboard',
        style: IconButton.styleFrom(
          backgroundColor: Colors.white.withValues(alpha: 0.16),
          foregroundColor: Colors.white,
          disabledBackgroundColor: Colors.white.withValues(alpha: 0.08),
          disabledForegroundColor: Colors.white70,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(isPhone ? 14 : 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppColors.primary,
            AppColors.primaryAccent,
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.24),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: isPhone
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHeaderTitle(subtitle, roleLabel, isPhone),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _buildPeriodBadge(),
                    const SizedBox(width: 8),
                    refreshButton,
                  ],
                ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildHeaderTitle(subtitle, roleLabel, isPhone),
                ),
                const SizedBox(width: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _buildPeriodBadge(),
                    refreshButton,
                  ],
                ),
              ],
            ),
    );
  }

  Widget _buildHeaderTitle(String subtitle, String roleLabel, bool isPhone) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Dashboard',
          style: GoogleFonts.poppins(
            fontSize: isPhone ? 24 : 30,
            fontWeight: FontWeight.w700,
            color: Colors.white,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: GoogleFonts.poppins(
            fontSize: isPhone ? 12.5 : 14,
            color: Colors.white.withValues(alpha: 0.88),
            fontWeight: FontWeight.w400,
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.17),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white.withValues(alpha: 0.26)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.admin_panel_settings_outlined,
                size: 14,
                color: Colors.white,
              ),
              const SizedBox(width: 6),
              Text(
                roleLabel,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPeriodBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.calendar_today_rounded,
            size: 14,
            color: Colors.white,
          ),
          const SizedBox(width: 6),
          Text(
            'Last 6 months',
            style: GoogleFonts.poppins(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDashboardContent(BuildContext context) {
    final trend = controller.monthlyTrend.toList(growable: false);
    final isPhone = ScreenSize.isPhone(context);
    final hasTrendValues = trend.any(
      (bucket) => bucket.eventsCount > 0 || bucket.guestCapacity > 0,
    );

    return RefreshIndicator(
      onRefresh: controller.refreshDashboard,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildKpiSection(context),
            SizedBox(height: isPhone ? 16 : 22),
            _buildChartsSection(context, trend, hasTrendValues),
            SizedBox(height: isPhone ? 16 : 22),
            _buildInsightsSection(context, trend, hasTrendValues),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildKpiSection(BuildContext context) {
    final isMobile = ScreenSize.isPhone(context);
    final isTablet = ScreenSize.isTablet(context);
    final isSalesPerson = authController.isSalesPerson;

    final cards = <_MetricCardData>[
      _MetricCardData(
        icon: Icons.people_alt_outlined,
        label: 'Total Guests',
        value: controller.guestsCount.value,
        color: const Color(0xFF2563EB),
      ),
      _MetricCardData(
        icon: Icons.event_note_outlined,
        label: 'Total Events',
        value: controller.eventsCount.value,
        color: const Color(0xFF16A34A),
      ),
      _MetricCardData(
        icon: Icons.apartment_outlined,
        label: 'Total Organisations',
        value: controller.organisationsCount.value,
        color: const Color(0xFFF59E0B),
      ),
      if (!isSalesPerson)
        _MetricCardData(
          icon: Icons.badge_outlined,
          label: 'Total Sales People',
          value: controller.salesPeopleCount.value,
          color: const Color(0xFF7C3AED),
        ),
    ];

    return Container(
      padding: EdgeInsets.all(isMobile ? 14 : 18),
      decoration: _sectionDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Key Metrics',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = isMobile ? 1 : (isTablet ? 2 : cards.length);
              final totalSpacing = (columns - 1) * 14.0;
              final width = (constraints.maxWidth - totalSpacing) / columns;

              return Wrap(
                spacing: 14,
                runSpacing: 14,
                children: cards
                    .map(
                      (card) => SizedBox(
                        width: isMobile ? constraints.maxWidth : width,
                        child: MetricCard(
                          icon: card.icon,
                          label: card.label,
                          value: card.value,
                          iconColor: card.color,
                          isLoading: controller.isLoading.value,
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildChartsSection(
    BuildContext context,
    List<DashboardTrendBucket> trend,
    bool hasTrendValues,
  ) {
    final isPhone = ScreenSize.isPhone(context);
    final labels =
        trend.map((entry) => entry.monthLabel).toList(growable: false);
    final eventsValues = trend
        .map((entry) => entry.eventsCount.toDouble())
        .toList(growable: false);
    final guestsValues = trend
        .map((entry) => entry.guestCapacity.toDouble())
        .toList(growable: false);

    final eventsCard = _ChartCard(
      title: 'Events Per Month',
      subtitle: 'Rolling 6-month trend',
      child: _LineTrendChart(
        values: eventsValues,
        labels: labels,
        color: const Color(0xFF2563EB),
      ),
    );

    final guestsCard = _ChartCard(
      title: 'Guests Per Month',
      subtitle: 'Based on event capacity',
      child: _BarTrendChart(
        values: guestsValues,
        labels: labels,
        color: const Color(0xFF14B8A6),
      ),
    );

    final dataHint = !hasTrendValues
        ? Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: Color(0xFFB45309),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'No monthly activity yet. Trends will populate as events are created.',
                    style: GoogleFonts.poppins(
                      fontSize: 12,
                      color: const Color(0xFF92400E),
                    ),
                  ),
                ),
              ],
            ),
          )
        : const SizedBox.shrink();

    return Container(
      padding: EdgeInsets.all(isPhone ? 14 : 18),
      decoration: _sectionDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Monthly Analytics',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 12),
          if (isPhone)
            Column(
              children: [
                eventsCard,
                const SizedBox(height: 12),
                guestsCard,
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: eventsCard),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: guestsCard),
              ],
            ),
          dataHint,
        ],
      ),
    );
  }

  Widget _buildInsightsSection(
    BuildContext context,
    List<DashboardTrendBucket> trend,
    bool hasTrendValues,
  ) {
    final isPhone = ScreenSize.isPhone(context);

    String peakEventsLabel = 'No activity';
    String peakGuestsLabel = 'No activity';
    String avgEventsLabel = '0 / month';

    if (trend.isNotEmpty) {
      final peakEvents = trend.reduce(
        (a, b) => a.eventsCount >= b.eventsCount ? a : b,
      );
      final peakGuests = trend.reduce(
        (a, b) => a.guestCapacity >= b.guestCapacity ? a : b,
      );

      final totalEvents = trend.fold<int>(
        0,
        (sum, bucket) => sum + bucket.eventsCount,
      );
      final avgEvents =
          trend.isEmpty ? 0 : (totalEvents / trend.length).toStringAsFixed(1);

      peakEventsLabel = '${peakEvents.monthLabel}: ${peakEvents.eventsCount}';
      peakGuestsLabel = '${peakGuests.monthLabel}: ${peakGuests.guestCapacity}';
      avgEventsLabel = '$avgEvents / month';
    }

    final cards = [
      _InsightCardData(
        title: 'Peak Events Month',
        value: hasTrendValues ? peakEventsLabel : 'No activity',
        icon: Icons.trending_up_rounded,
        color: const Color(0xFF2563EB),
      ),
      _InsightCardData(
        title: 'Peak Guests Month',
        value: hasTrendValues ? peakGuestsLabel : 'No activity',
        icon: Icons.groups_rounded,
        color: const Color(0xFF0891B2),
      ),
      _InsightCardData(
        title: 'Average Events',
        value: hasTrendValues ? avgEventsLabel : '0 / month',
        icon: Icons.insights_rounded,
        color: const Color(0xFF7C3AED),
      ),
    ];

    return Container(
      padding: EdgeInsets.all(isPhone ? 14 : 18),
      decoration: _sectionDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Insights',
            style: GoogleFonts.poppins(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final columns =
                  isPhone ? 1 : (constraints.maxWidth < 980 ? 2 : 3);
              final spacing = 12.0;
              final width =
                  (constraints.maxWidth - (columns - 1) * spacing) / columns;

              return Wrap(
                spacing: spacing,
                runSpacing: spacing,
                children: cards
                    .map(
                      (card) => SizedBox(
                        width: isPhone ? constraints.maxWidth : width,
                        child: _InsightCard(data: card),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      ),
    );
  }

  BoxDecoration _sectionDecoration() {
    return BoxDecoration(
      color: AppColors.white,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: AppColors.borderSubtle),
      boxShadow: [
        BoxShadow(
          color: AppColors.primary.withValues(alpha: 0.045),
          blurRadius: 18,
          offset: const Offset(0, 10),
        ),
      ],
    );
  }
}

class _ChartCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget child;

  const _ChartCard({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: GoogleFonts.poppins(
              fontSize: 12,
              fontWeight: FontWeight.w400,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _MetricCardData {
  final IconData icon;
  final String label;
  final int value;
  final Color color;

  const _MetricCardData({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });
}

class _LineTrendChart extends StatelessWidget {
  final List<double> values;
  final List<String> labels;
  final Color color;

  const _LineTrendChart({
    required this.values,
    required this.labels,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 210,
          child: CustomPaint(
            painter: _LineTrendPainter(
              values: values,
              color: color,
            ),
            child: const SizedBox.expand(),
          ),
        ),
        const SizedBox(height: 10),
        _MonthLabels(labels: labels),
      ],
    );
  }
}

class _BarTrendChart extends StatelessWidget {
  final List<double> values;
  final List<String> labels;
  final Color color;

  const _BarTrendChart({
    required this.values,
    required this.labels,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: 210,
          child: CustomPaint(
            painter: _BarTrendPainter(
              values: values,
              color: color,
            ),
            child: const SizedBox.expand(),
          ),
        ),
        const SizedBox(height: 10),
        _MonthLabels(labels: labels),
      ],
    );
  }
}

class _MonthLabels extends StatelessWidget {
  final List<String> labels;

  const _MonthLabels({required this.labels});

  @override
  Widget build(BuildContext context) {
    if (labels.isEmpty) {
      return const SizedBox.shrink();
    }

    return Row(
      children: labels
          .map(
            (label) => Expanded(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textMuted,
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}

class _LineTrendPainter extends CustomPainter {
  final List<double> values;
  final Color color;

  const _LineTrendPainter({
    required this.values,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const horizontalPadding = 10.0;
    const topPadding = 12.0;
    const bottomPadding = 16.0;

    final left = horizontalPadding;
    final right = size.width - horizontalPadding;
    final top = topPadding;
    final bottom = size.height - bottomPadding;
    final chartHeight = bottom - top;
    final chartWidth = right - left;

    final gridPaint = Paint()
      ..color = AppColors.borderSubtle.withValues(alpha: 0.9)
      ..strokeWidth = 1;

    for (int i = 0; i <= 4; i++) {
      final y = top + (chartHeight / 4) * i;
      canvas.drawLine(Offset(left, y), Offset(right, y), gridPaint);
    }

    if (values.isEmpty) return;

    final maxValue = values.fold<double>(0, math.max);
    final safeMax = maxValue <= 0 ? 1.0 : maxValue;
    final stepX = values.length == 1 ? 0.0 : chartWidth / (values.length - 1);

    final points = <Offset>[];
    for (int i = 0; i < values.length; i++) {
      final normalized = (values[i] / safeMax).clamp(0.0, 1.0);
      final x = left + (stepX * i);
      final y = bottom - (chartHeight * normalized);
      points.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(points.first.dx, points.first.dy);
    for (int i = 1; i < points.length; i++) {
      final previous = points[i - 1];
      final current = points[i];
      final midPoint = Offset(
        (previous.dx + current.dx) / 2,
        (previous.dy + current.dy) / 2,
      );
      linePath.quadraticBezierTo(
          previous.dx, previous.dy, midPoint.dx, midPoint.dy);
    }
    linePath.lineTo(points.last.dx, points.last.dy);

    final areaPath = Path.from(linePath)
      ..lineTo(points.last.dx, bottom)
      ..lineTo(points.first.dx, bottom)
      ..close();

    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: 0.26),
          color.withValues(alpha: 0.04),
        ],
      ).createShader(
        Rect.fromLTRB(left, top, right, bottom),
      );

    canvas.drawPath(areaPath, areaPaint);

    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(linePath, linePaint);

    final pointFill = Paint()..color = color;
    final pointStroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final point in points) {
      canvas.drawCircle(point, 4, pointFill);
      canvas.drawCircle(point, 4, pointStroke);
    }
  }

  @override
  bool shouldRepaint(covariant _LineTrendPainter oldDelegate) {
    return oldDelegate.color != color ||
        !listEquals(oldDelegate.values, values);
  }
}

class _BarTrendPainter extends CustomPainter {
  final List<double> values;
  final Color color;

  const _BarTrendPainter({
    required this.values,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const horizontalPadding = 10.0;
    const topPadding = 12.0;
    const bottomPadding = 16.0;

    final left = horizontalPadding;
    final right = size.width - horizontalPadding;
    final top = topPadding;
    final bottom = size.height - bottomPadding;
    final chartHeight = bottom - top;
    final chartWidth = right - left;

    final gridPaint = Paint()
      ..color = AppColors.borderSubtle.withValues(alpha: 0.9)
      ..strokeWidth = 1;
    for (int i = 0; i <= 4; i++) {
      final y = top + (chartHeight / 4) * i;
      canvas.drawLine(Offset(left, y), Offset(right, y), gridPaint);
    }

    if (values.isEmpty) return;

    final maxValue = values.fold<double>(0, math.max);
    final safeMax = maxValue <= 0 ? 1.0 : maxValue;
    final step = chartWidth / values.length;
    final barWidth = math.min(30.0, step * 0.56);

    for (int i = 0; i < values.length; i++) {
      final normalized = (values[i] / safeMax).clamp(0.0, 1.0);
      final barHeight = math.max(2.0, chartHeight * normalized);
      final x = left + (step * i) + ((step - barWidth) / 2);
      final y = bottom - barHeight;

      final barRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y, barWidth, barHeight),
        const Radius.circular(10),
      );

      final barPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.95),
            color.withValues(alpha: 0.45),
          ],
        ).createShader(Rect.fromLTWH(x, y, barWidth, barHeight));

      canvas.drawRRect(barRect, barPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _BarTrendPainter oldDelegate) {
    return oldDelegate.color != color ||
        !listEquals(oldDelegate.values, values);
  }
}

class _InsightCardData {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _InsightCardData({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });
}

class _InsightCard extends StatelessWidget {
  final _InsightCardData data;

  const _InsightCard({required this.data});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: data.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              data.icon,
              size: 20,
              color: data.color,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.title,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  data.value,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    color: AppColors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
