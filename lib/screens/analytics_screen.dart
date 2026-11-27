import 'package:flutter/material.dart';
import '../models/task_model.dart';
import '../services/localization_service.dart';

class AnalyticsScreen extends StatelessWidget {
  final List<Task> tasks;
  final AppLanguage language;

  const AnalyticsScreen({
    super.key,
    required this.tasks,
    this.language = AppLanguage.khmer,
  });

  String _tr(String key, [Map<String, String>? p]) =>
      LocalizationService.tr(language, key, p);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final total = tasks.length;
    final done = tasks.where((t) => t.isCompleted).length;
    final pending = total - done;
    final overdue = tasks.where((t) => t.isOverdue).length;
    final score = total == 0 ? 100 : ((done / total) * 100).round();

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 30),
          children: [
            Text(
              _tr('analytics_title'),
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1E3A8A), Color(0xFF312E81)],
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _tr('productivity_score'),
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '$score / 100',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 30,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _tr('productivity_high'),
                          style:
                              const TextStyle(color: Color(0xFFFDE68A), fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.insights_rounded,
                      size: 48, color: Color(0xFFFBBF24)),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _tr('overview_kpis'),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildMetricTile(isDark, _tr('total_tasks'), '$total',
                      Icons.list_alt_rounded, const Color(0xFF2563EB)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildMetricTile(isDark, _tr('done_tasks'), '$done',
                      Icons.check_circle_rounded, const Color(0xFF059669)),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _buildMetricTile(isDark, _tr('pending_tasks'), '$pending',
                      Icons.pending_actions_rounded, const Color(0xFFD97706)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _buildMetricTile(isDark, _tr('overdue_tasks'), '$overdue',
                      Icons.warning_amber_rounded, const Color(0xFFDC2626)),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _buildWeeklyBar(isDark),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricTile(
      bool isDark, String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  color: isDark ? Colors.white60 : const Color(0xFF64748B),
                ),
              ),
              Text(
                value,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: isDark ? Colors.white : const Color(0xFF0F172A),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyBar(bool isDark) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _tr('category_breakdown'),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 10),
          ...TaskCategory.values.map((cat) {
            final count = tasks.where((t) => t.category == cat).length;
            final ratio = tasks.isEmpty ? 0.0 : (count / tasks.length);
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(cat.labelKm, style: const TextStyle(fontSize: 12)),
                      Text('$count',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: ratio,
                      minHeight: 6,
                      backgroundColor:
                          isDark ? Colors.white12 : const Color(0xFFE2E8F0),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                          Color(0xFF2563EB)),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
