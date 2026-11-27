enum TaskPriority {
  low('ទាប (Low)'),
  medium('មធ្យម (Medium)'),
  high('ខ្ពស់ (High)'),
  urgent('បន្ទាន់ (Urgent)');

  final String labelKm;
  const TaskPriority(this.labelKm);
}

enum TaskCategory {
  work('ការងារ (Work)'),
  personal('ផ្ទាល់ខ្លួន (Personal)'),
  study('ការសិក្សា (Study)'),
  health('សុខភាព (Health)'),
  family('គ្រួសារ (Family)');

  final String labelKm;
  const TaskCategory(this.labelKm);
}

enum TaskFilter {
  all,
  today,
  pending,
  completed,
}

class Task {
  final String id;
  final String title;
  final String description;
  final DateTime dueDate;
  final String? dueTime;
  final TaskPriority priority;
  final TaskCategory category;
  final bool isCompleted;

  const Task({
    required this.id,
    required this.title,
    this.description = '',
    required this.dueDate,
    this.dueTime,
    this.priority = TaskPriority.medium,
    this.category = TaskCategory.work,
    this.isCompleted = false,
  });

  bool get isDueToday {
    final now = DateTime.now();
    return dueDate.year == now.year &&
        dueDate.month == now.month &&
        dueDate.day == now.day;
  }

  bool get isOverdue {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final taskDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    return !isCompleted && taskDay.isBefore(today);
  }

  Task copyWith({
    String? id,
    String? title,
    String? description,
    DateTime? dueDate,
    String? dueTime,
    TaskPriority? priority,
    TaskCategory? category,
    bool? isCompleted,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      dueDate: dueDate ?? this.dueDate,
      dueTime: dueTime ?? this.dueTime,
      priority: priority ?? this.priority,
      category: category ?? this.category,
      isCompleted: isCompleted ?? this.isCompleted,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'dueDate': dueDate.toIso8601String(),
        'dueTime': dueTime,
        'priority': priority.name,
        'category': category.name,
        'isCompleted': isCompleted,
      };

  factory Task.fromJson(Map<String, dynamic> json) {
    final pName = json['priority']?.toString() ?? 'medium';
    final cName = json['category']?.toString() ?? 'work';
    return Task(
      id: json['id']?.toString() ?? DateTime.now().millisecondsSinceEpoch.toString(),
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      dueDate: DateTime.tryParse(json['dueDate']?.toString() ?? '') ?? DateTime.now(),
      dueTime: json['dueTime']?.toString(),
      priority: TaskPriority.values.firstWhere(
        (e) => e.name == pName,
        orElse: () => TaskPriority.medium,
      ),
      category: TaskCategory.values.firstWhere(
        (e) => e.name == cName,
        orElse: () => TaskCategory.work,
      ),
      isCompleted: json['isCompleted'] as bool? ?? false,
    );
  }
}
