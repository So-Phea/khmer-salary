import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../models/task_model.dart';

class AddTaskSheet extends StatefulWidget {
  final Task? existingTask;
  final DateTime? initialDate;
  final ValueChanged<Task> onSave;

  const AddTaskSheet({
    super.key,
    this.existingTask,
    this.initialDate,
    required this.onSave,
  });

  @override
  State<AddTaskSheet> createState() => _AddTaskSheetState();
}

class _AddTaskSheetState extends State<AddTaskSheet> {
  late TextEditingController _titleController;
  late TextEditingController _descController;
  late DateTime _selectedDate;
  TimeOfDay? _selectedTime;
  late TaskPriority _selectedPriority;
  late TaskCategory _selectedCategory;

  @override
  void initState() {
    super.initState();
    final t = widget.existingTask;
    _titleController = TextEditingController(text: t?.title ?? '');
    _descController = TextEditingController(text: t?.description ?? '');
    _selectedDate = t?.dueDate ?? widget.initialDate ?? DateTime.now();
    _selectedPriority = t?.priority ?? TaskPriority.medium;
    _selectedCategory = t?.category ?? TaskCategory.work;
    if (t?.dueTime != null && t!.dueTime!.contains(':')) {
      final parts = t.dueTime!.split(':');
      final h = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      if (h != null && m != null) {
        _selectedTime = TimeOfDay(hour: h, minute: m);
      }
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2032),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime ?? const TimeOfDay(hour: 9, minute: 0),
    );
    if (picked != null) {
      setState(() => _selectedTime = picked);
    }
  }

  void _submit() {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('សូមបញ្ចូលចំណងជើងការងារ (Please enter a task title)'),
        ),
      );
      return;
    }

    final timeStr = _selectedTime != null
        ? '${_selectedTime!.hour.toString().padLeft(2, '0')}:${_selectedTime!.minute.toString().padLeft(2, '0')}'
        : null;

    final task = Task(
      id: widget.existingTask?.id ??
          'task_${DateTime.now().millisecondsSinceEpoch}',
      title: title,
      description: _descController.text.trim(),
      dueDate: _selectedDate,
      dueTime: timeStr,
      priority: _selectedPriority,
      category: _selectedCategory,
      isCompleted: widget.existingTask?.isCompleted ?? false,
    );

    Navigator.pop(context);
    widget.onSave(task);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dateStr =
        '${_selectedDate.year}-${_selectedDate.month.toString().padLeft(2, '0')}-${_selectedDate.day.toString().padLeft(2, '0')}';

    final mq = MediaQuery.of(context);
    final bottomInset = math.max(
      math.max(mq.padding.bottom, mq.viewPadding.bottom),
      mq.viewInsets.bottom,
    );

    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        bottomInset + 20,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existingTask == null
                  ? 'បន្ថែមការងារថ្មី (New Task)'
              : 'កែប្រែការងារ (Edit Task)',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _titleController,
              decoration: InputDecoration(
                labelText: 'ឈ្មោះការងារ (Task Title)*',
                hintText: 'ឧ. រៀបចំរបាយការណ៍ប្រចាំខែ',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _descController,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'ព័ត៌មានលម្អិត (Description)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today_rounded, size: 17),
                    label: Text(dateStr),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickTime,
                    icon: const Icon(Icons.access_time_rounded, size: 17),
                    label: Text(_selectedTime != null
                        ? '${_selectedTime!.hour.toString().padLeft(2, '0')}:${_selectedTime!.minute.toString().padLeft(2, '0')}'
                        : 'ម៉ោង (Optional)'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'កម្រិតអាទិភាព (Priority)',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: TaskPriority.values
                  .map((p) => _buildPriorityChip(p))
                  .toList(),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<TaskCategory>(
              initialValue: _selectedCategory,
              decoration: InputDecoration(
                labelText: 'ជ្រើសរើសផ្នែក (Category)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              items: TaskCategory.values
                  .map((c) => DropdownMenuItem(
                        value: c,
                        child: Text(c.labelKm),
                      ))
                  .toList(),
              onChanged: (v) {
                if (v != null) setState(() => _selectedCategory = v);
              },
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _submit,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.check_rounded),
              label: Text(
                widget.existingTask == null
                    ? 'រក្សាទុកការងារ (Create Task)'
                    : 'រក្សាទុកការកែប្រែ (Update Task)',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPriorityChip(TaskPriority p) {
    final selected = _selectedPriority == p;
    return ChoiceChip(
      label: Text(p.labelKm),
      selected: selected,
      onSelected: (_) => setState(() => _selectedPriority = p),
    );
  }
}
