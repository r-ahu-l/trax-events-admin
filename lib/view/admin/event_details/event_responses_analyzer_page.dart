import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:trax_admin_portal/services/cloud_functions_services.dart';
import 'package:trax_admin_portal/theme/app_colors.dart';

enum EventAnalyzerType {
  demographic,
  menu,
}

class EventResponsesAnalyzerPage extends StatefulWidget {
  final String eventId;
  final EventAnalyzerType analyzerType;

  const EventResponsesAnalyzerPage({
    super.key,
    required this.eventId,
    required this.analyzerType,
  });

  @override
  State<EventResponsesAnalyzerPage> createState() =>
      _EventResponsesAnalyzerPageState();
}

class _EventResponsesAnalyzerPageState
    extends State<EventResponsesAnalyzerPage> {
  late final CloudFunctionsService _cloudFunctionsService;
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic>? _analytics;

  @override
  void initState() {
    super.initState();
    _cloudFunctionsService = Get.find<CloudFunctionsService>();
    _loadAnalytics();
  }

  Future<void> _loadAnalytics() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final data = await _cloudFunctionsService.getEventAnalytics(
        eventId: widget.eventId,
      );
      if (!mounted) return;
      setState(() {
        _analytics = data;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString()) ?? 0;
  }

  String _toStringSafe(dynamic value) {
    return (value ?? '').toString().trim();
  }

  Map<String, dynamic> _asMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return <String, dynamic>{};
  }

  List<Map<String, dynamic>> _asMapList(dynamic value) {
    if (value is! List) return <Map<String, dynamic>>[];
    return value
        .whereType<Map>()
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
  }

  Map<String, int> _asStringIntMap(dynamic value) {
    if (value is! Map) return <String, int>{};
    final map = <String, int>{};
    value.forEach((key, raw) {
      map[(key ?? '').toString()] = _toInt(raw);
    });
    return map;
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.analyzerType == EventAnalyzerType.demographic
        ? 'Demographic Responses'
        : 'Menu Responses';
    final subtitle = widget.analyzerType == EventAnalyzerType.demographic
        ? 'Breakdown of demographic answers from invited guests.'
        : 'Most selected menu items across submitted responses.';

    return RefreshIndicator(
      onRefresh: _loadAnalytics,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 18, 24, 28),
        children: [
          _buildTopBar(title, subtitle),
          const SizedBox(height: 16),
          if (_isLoading) _buildLoading(),
          if (!_isLoading && _error != null) _buildError(),
          if (!_isLoading && _error == null) _buildContent(),
        ],
      ),
    );
  }

  Widget _buildTopBar(String title, String subtitle) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded),
            tooltip: 'Back',
            style: IconButton.styleFrom(
              backgroundColor: AppColors.surfaceCard,
              foregroundColor: AppColors.primary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: GoogleFonts.poppins(
                    fontSize: 13,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLoading() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 48),
      child: Center(
        child: CircularProgressIndicator(),
      ),
    );
  }

  Widget _buildError() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF1F2),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFDA4AF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Could not load analyzer data',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: const Color(0xFF9F1239),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _error!,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: const Color(0xFF9F1239),
            ),
          ),
          const SizedBox(height: 12),
          TextButton.icon(
            onPressed: _loadAnalytics,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _buildContent() {
    if (widget.analyzerType == EventAnalyzerType.demographic) {
      return _buildDemographicContent();
    }
    return _buildMenuContent();
  }

  Widget _buildDemographicContent() {
    final demographics = _asMap(_analytics?['demographics']);
    final totalResponses = _toInt(demographics['responses']);
    final questions = _asMapList(demographics['questions']);

    return Column(
      children: [
        _buildSummaryCard(
          label: 'Total demographic submissions',
          value: totalResponses.toString(),
          icon: Icons.assignment_outlined,
          color: const Color(0xFF2563EB),
        ),
        const SizedBox(height: 12),
        if (questions.isEmpty)
          _buildEmptyState('No demographic responses submitted yet.'),
        ...questions.map(_buildDemographicQuestionCard),
      ],
    );
  }

  Widget _buildDemographicQuestionCard(Map<String, dynamic> question) {
    final questionText = _toStringSafe(question['questionText']).isEmpty
        ? 'Untitled question'
        : _toStringSafe(question['questionText']);
    final questionType = _toStringSafe(question['type']);
    final answeredCount = _toInt(question['answeredCount']);
    final optionCounts = _asStringIntMap(question['optionCounts']);
    final sortedOptions = optionCounts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final freeTextSamples = (question['freeTextSamples'] as List?)
            ?.map((entry) => _toStringSafe(entry))
            .where((entry) => entry.isNotEmpty)
            .toList() ??
        <String>[];

    final maxOptionCount =
        sortedOptions.isEmpty ? 1 : sortedOptions.first.value;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  questionText,
                  style: GoogleFonts.poppins(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
              ),
              _badge('$answeredCount answered'),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Type: ${questionType.isEmpty ? 'unknown' : questionType}',
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: AppColors.textMuted,
            ),
          ),
          if (sortedOptions.isNotEmpty) ...[
            const SizedBox(height: 10),
            ...sortedOptions.take(6).map((entry) {
              final ratio =
                  maxOptionCount == 0 ? 0.0 : entry.value / maxOptionCount;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            entry.key,
                            style: GoogleFonts.poppins(
                              fontSize: 12,
                              color: AppColors.primary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Text(
                          '${entry.value}',
                          style: GoogleFonts.poppins(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: ratio,
                        minHeight: 6,
                        backgroundColor: const Color(0xFFE5E7EB),
                        color: const Color(0xFF2563EB),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
          if (freeTextSamples.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Free-text samples',
              style: GoogleFonts.poppins(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 6),
            ...freeTextSamples.take(3).map((text) {
              return Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  text,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppColors.primary,
                  ),
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _buildMenuContent() {
    final menu = _asMap(_analytics?['menu']);
    final totalResponses = _toInt(menu['responses']);
    final items = _asMapList(menu['items']);
    final sorted = items
      ..sort((a, b) => _toInt(b['count']).compareTo(_toInt(a['count'])));
    final maxCount = sorted.isEmpty ? 1 : _toInt(sorted.first['count']);

    return Column(
      children: [
        _buildSummaryCard(
          label: 'Total menu submissions',
          value: totalResponses.toString(),
          icon: Icons.restaurant_menu,
          color: const Color(0xFF10B981),
        ),
        const SizedBox(height: 12),
        if (sorted.isEmpty)
          _buildEmptyState('No menu selections submitted yet.'),
        ...sorted.map((item) {
          final name = _toStringSafe(item['name']).isEmpty
              ? 'Menu item'
              : _toStringSafe(item['name']);
          final category = _toStringSafe(item['category']);
          final count = _toInt(item['count']);
          final ratio = maxCount == 0 ? 0.0 : count / maxCount;
          final isVeg = item['isVeg'] == true;

          return Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                    _badge('$count selections'),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (category.isNotEmpty) _badge(category),
                    _badge(isVeg ? 'Veg' : 'Non-veg'),
                  ],
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: LinearProgressIndicator(
                    value: ratio,
                    minHeight: 7,
                    backgroundColor: const Color(0xFFE5E7EB),
                    color: const Color(0xFF10B981),
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildSummaryCard({
    required String label,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 21),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.borderSubtle),
      ),
      child: Text(
        message,
        style: GoogleFonts.poppins(
          fontSize: 13,
          color: AppColors.textMuted,
        ),
      ),
    );
  }

  Widget _badge(String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: AppColors.surfaceCard,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        value,
        style: GoogleFonts.poppins(
          fontSize: 11,
          color: AppColors.secondary,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
