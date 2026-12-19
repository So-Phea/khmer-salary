import 'package:flutter/material.dart';
import '../models/task_model.dart';
import '../models/user_model.dart';
import '../services/localization_service.dart';
import '../widgets/productivity_card.dart';
import '../widgets/task_card.dart';
import 'add_task_sheet.dart';

class DashboardScreen extends StatefulWidget {
  final AppUser user;
  final List<Task> tasks;
  final AppLanguage language;
  final ValueChanged<Task> onSaveTask;
  final ValueChanged<String> onToggleTask;
  final ValueChanged<String> onDeleteTask;

  const DashboardScreen({
    super.key,
    required this.user,
    required this.tasks,
    this.language = AppLanguage.khmer,
    required this.onSaveTask,
    required this.onToggleTask,
    required this.onDeleteTask,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  TaskFilter _filter = TaskFilter.all;
  String _searchQuery = '';

  String _tr(String key, [Map<String, String>? params]) =>
      LocalizationService.tr(widget.language, key, params);

  List<Task> get _filteredTasks {
    return widget.tasks.where((t) {
      if (_searchQuery.isNotEmpty &&
          !t.title.toLowerCase().contains(_searchQuery.toLowerCase())) {
        return false;
      }
      switch (_filter) {
        case TaskFilter.all:
          return true;
        case TaskFilter.today:
          return t.isDueToday;
        case TaskFilter.pending:
          return !t.isCompleted;
        case TaskFilter.completed:
          return t.isCompleted;
      }
    }).toList();
  }

  void _openAddTaskModal([Task? existing]) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddTaskSheet(
        existingTask: existing,
        onSave: widget.onSaveTask,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final list = _filteredTasks;

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _tr('greeting_user', {'name': widget.user.name}),
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          color:
                              isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                      ),
                      Text(
                        _tr('greeting_subtitle'),
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark
                              ? Colors.white60
                              : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ProductivityCard(tasks: widget.tasks),
            const SizedBox(height: 14),
            TextField(
              onChanged: (v) => setState(() => _searchQuery = v),
              decoration: InputDecoration(
                hintText: _tr('search_tasks_hint'),
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildFilterPill(TaskFilter.all, _tr('filter_all')),
                  const SizedBox(width: 8),
                  _buildFilterPill(TaskFilter.today, _tr('filter_today')),
                  const SizedBox(width: 8),
                  _buildFilterPill(TaskFilter.pending, _tr('filter_pending')),
                  const SizedBox(width: 8),
                  _buildFilterPill(TaskFilter.completed, _tr('filter_completed')),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (list.isEmpty)
              _buildEmptyState(isDark)
            else
              ...list.map(
                (t) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: TaskCard(
                    task: t,
                    onToggle: () => widget.onToggleTask(t.id),
                    onEdit: () => _openAddTaskModal(t),
                    onDelete: () => widget.onDeleteTask(t.id),
                  ),
                ),
              ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openAddTaskModal(),
        backgroundColor: const Color(0xFF2563EB),
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(
          _tr('btn_add_task'),
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
    );
  }

  Widget _buildFilterPill(TaskFilter f, String label) {
    final active = _filter == f;
    return ChoiceChip(
      label: Text(label),
      selected: active,
      onSelected: (_) => setState(() => _filter = f),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36),
      child: Column(
        children: [
          Icon(Icons.task_alt_rounded,
              size: 48,
              color: isDark ? Colors.white24 : const Color(0xFFCBD5E1)),
          const SizedBox(height: 8),
          Text(
            _tr('no_tasks_title'),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: isDark ? Colors.white70 : const Color(0xFF64748B),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _tr('no_tasks_subtitle'),
            style: TextStyle(
              fontSize: 12,
              color: isDark ? Colors.white38 : const Color(0xFF94A3B8),
            ),
          ),
        ],
      ),
    );
  }
}
