import 'package:flutter/material.dart';
import '../models/task_model.dart';
import '../services/localization_service.dart';
import '../widgets/task_card.dart';
import 'add_task_sheet.dart';

class CalendarScreen extends StatefulWidget {
  final List<Task> tasks;
  final AppLanguage language;
  final ValueChanged<Task> onSaveTask;
  final ValueChanged<String> onToggleTask;
  final ValueChanged<String> onDeleteTask;

  const CalendarScreen({
    super.key,
    required this.tasks,
    this.language = AppLanguage.khmer,
    required this.onSaveTask,
    required this.onToggleTask,
    required this.onDeleteTask,
  });

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _selectedDate = DateTime.now();

  String _tr(String key, [Map<String, String>? p]) =>
      LocalizationService.tr(widget.language, key, p);

  List<Task> get _tasksForSelectedDate {
    return widget.tasks
        .where((t) =>
            t.dueDate.year == _selectedDate.year &&
            t.dueDate.month == _selectedDate.month &&
            t.dueDate.day == _selectedDate.day)
        .toList();
  }

  void _openAddTaskModal([Task? existing]) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AddTaskSheet(
        existingTask: existing,
        initialDate: _selectedDate,
        onSave: widget.onSaveTask,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dayTasks = _tasksForSelectedDate;

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF0B1120) : const Color(0xFFF1F5F9),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 90),
          children: [
            Text(
              _tr('schedule_title'),
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(22),
              ),
              child: CalendarDatePicker(
                initialDate: _selectedDate,
                firstDate: DateTime(2020),
                lastDate: DateTime(2032),
                onDateChanged: (d) => setState(() => _selectedDate = d),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              _tr('tasks_for_date', {
                'date':
                    '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}',
                'count': dayTasks.length.toString(),
              }),
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 10),
            if (dayTasks.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: Text(
                    _tr('no_schedule_for_day'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: isDark ? Colors.white60 : const Color(0xFF64748B),
                    ),
                  ),
                ),
              )
            else
              ...dayTasks.map(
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
}
