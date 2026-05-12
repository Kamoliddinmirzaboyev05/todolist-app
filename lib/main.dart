import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const TodoApp());
}

// ==================== MODELS ====================

enum Priority { low, medium, high }

enum RepeatType { none, daily, weekly, monthly }

// Map icon names to Material Icons
IconData resolveIcon(String iconName) {
  switch (iconName) {
    case 'today': return Icons.today_rounded;
    case 'star': return Icons.star_rounded;
    case 'calendar_month': return Icons.calendar_month_rounded;
    case 'list': return Icons.format_list_bulleted_rounded;
    case 'home': return Icons.home_rounded;
    case 'work': return Icons.work_rounded;
    case 'shopping_cart': return Icons.shopping_cart_rounded;
    case 'favorite': return Icons.favorite_rounded;
    case 'target': return Icons.track_changes_rounded;
    case 'book': return Icons.book_rounded;
    case 'sports_esports': return Icons.sports_esports_rounded;
    case 'flight': return Icons.flight_rounded;
    case 'fitness_center': return Icons.fitness_center_rounded;
    case 'edit_note': return Icons.edit_note_rounded;
    case 'school': return Icons.school_rounded;
    case 'music_note': return Icons.music_note_rounded;
    case 'palette': return Icons.palette_rounded;
    case 'restaurant': return Icons.restaurant_rounded;
    case 'pets': return Icons.pets_rounded;
    case 'directions_car': return Icons.directions_car_rounded;
    default: return Icons.folder_rounded;
  }
}

class TodoList {
  String id;
  String name;
  String icon; // Material icon name
  Color color;
  List<String> todoIds;

  TodoList({
    required this.id,
    required this.name,
    required this.icon,
    required this.color,
    this.todoIds = const [],
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'icon': icon,
        'color': color.toARGB32(),
        'todoIds': todoIds,
      };

  factory TodoList.fromJson(Map<String, dynamic> json) => TodoList(
        id: json['id'],
        name: json['name'],
        icon: json['icon'] ?? 'folder',
        color: Color(json['color']),
        todoIds: List<String>.from(json['todoIds'] ?? []),
      );
}

class Todo {
  String id;
  String title;
  String note;
  bool isCompleted;
  DateTime? deadline;
  Priority priority;
  String listId;
  List<SubTask> subTasks;
  bool isStarred;
  RepeatType repeat;
  DateTime createdAt;

  Todo({
    required this.id,
    required this.title,
    this.note = '',
    this.isCompleted = false,
    this.deadline,
    this.priority = Priority.medium,
    required this.listId,
    this.subTasks = const [],
    this.isStarred = false,
    this.repeat = RepeatType.none,
    required this.createdAt,
  });

  bool get isOverdue =>
      deadline != null &&
      !isCompleted &&
      deadline!.isBefore(DateTime.now());

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'note': note,
        'isCompleted': isCompleted,
        'deadline': deadline?.toIso8601String(),
        'priority': priority.index,
        'listId': listId,
        'subTasks': subTasks.map((s) => s.toJson()).toList(),
        'isStarred': isStarred,
        'repeat': repeat.index,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Todo.fromJson(Map<String, dynamic> json) => Todo(
        id: json['id'],
        title: json['title'],
        note: json['note'] ?? '',
        isCompleted: json['isCompleted'] ?? false,
        deadline: json['deadline'] != null
            ? DateTime.parse(json['deadline'])
            : null,
        priority: Priority.values[json['priority'] ?? 1],
        listId: json['listId'],
        subTasks: (json['subTasks'] as List<dynamic>? ?? [])
            .map((s) => SubTask.fromJson(s))
            .toList(),
        isStarred: json['isStarred'] ?? false,
        repeat: RepeatType.values[json['repeat'] ?? 0],
        createdAt: DateTime.parse(json['createdAt']),
      );

  Todo copyWith({
    String? title,
    String? note,
    bool? isCompleted,
    DateTime? deadline,
    bool clearDeadline = false,
    Priority? priority,
    String? listId,
    List<SubTask>? subTasks,
    bool? isStarred,
    RepeatType? repeat,
  }) =>
      Todo(
        id: id,
        title: title ?? this.title,
        note: note ?? this.note,
        isCompleted: isCompleted ?? this.isCompleted,
        deadline: clearDeadline ? null : (deadline ?? this.deadline),
        priority: priority ?? this.priority,
        listId: listId ?? this.listId,
        subTasks: subTasks ?? this.subTasks,
        isStarred: isStarred ?? this.isStarred,
        repeat: repeat ?? this.repeat,
        createdAt: createdAt,
      );
}

class SubTask {
  String id;
  String title;
  bool isCompleted;

  SubTask({
    required this.id,
    required this.title,
    this.isCompleted = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'isCompleted': isCompleted,
      };

  factory SubTask.fromJson(Map<String, dynamic> json) => SubTask(
        id: json['id'],
        title: json['title'],
        isCompleted: json['isCompleted'] ?? false,
      );
}

// ==================== STATE MANAGEMENT ====================

class TodoStore extends ChangeNotifier {
  List<TodoList> _lists = [];
  List<Todo> _todos = [];
  String _selectedListId = 'myday';
  bool _isLoading = false;

  List<TodoList> get lists => _lists;
  List<Todo> get todos => _todos;
  String get selectedListId => _selectedListId;
  bool get isLoading => _isLoading;

  List<TodoList> get customLists =>
      _lists.where((l) => !['myday', 'important', 'planned', 'all'].contains(l.id)).toList();

  List<Todo> get todosForSelectedList {
    switch (_selectedListId) {
      case 'myday':
        final today = DateTime.now();
        return _todos.where((t) {
          if (t.isCompleted) return false;
          if (t.deadline == null) return false;
          return t.deadline!.year == today.year &&
              t.deadline!.month == today.month &&
              t.deadline!.day == today.day;
        }).toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      case 'important':
        return _todos
            .where((t) => t.isStarred && !t.isCompleted)
            .toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
      case 'planned':
        return _todos
            .where((t) => t.deadline != null && !t.isCompleted)
            .toList()
          ..sort((a, b) => a.deadline!.compareTo(b.deadline!));
      case 'all':
        return _todos.where((t) => !t.isCompleted).toList()
          ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      default:
        return _todos
            .where((t) => t.listId == _selectedListId)
            .toList()
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    }
  }

  List<Todo> get completedTodosForSelectedList {
    List<Todo> base;
    switch (_selectedListId) {
      case 'myday':
        final today = DateTime.now();
        base = _todos.where((t) {
          if (!t.isCompleted) return false;
          if (t.deadline == null) return false;
          return t.deadline!.year == today.year &&
              t.deadline!.month == today.month &&
              t.deadline!.day == today.day;
        }).toList();
        break;
      case 'important':
        base = _todos.where((t) => t.isStarred && t.isCompleted).toList();
        break;
      case 'planned':
        base = _todos
            .where((t) => t.deadline != null && t.isCompleted)
            .toList();
        break;
      case 'all':
        base = _todos.where((t) => t.isCompleted).toList();
        break;
      default:
        base = _todos
            .where((t) => t.listId == _selectedListId && t.isCompleted)
            .toList();
    }
    return base..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  int get todayCount {
    final today = DateTime.now();
    return _todos.where((t) {
      if (t.isCompleted || t.deadline == null) return false;
      return t.deadline!.year == today.year &&
          t.deadline!.month == today.month &&
          t.deadline!.day == today.day;
    }).length;
  }

  int get importantCount =>
      _todos.where((t) => t.isStarred && !t.isCompleted).length;

  int get plannedCount =>
      _todos.where((t) => t.deadline != null && !t.isCompleted).length;

  int get allCount => _todos.where((t) => !t.isCompleted).length;

  int countForList(String listId) =>
      _todos.where((t) => t.listId == listId && !t.isCompleted).length;

  Future<void> loadData() async {
    _isLoading = true;
    notifyListeners();

    try {
      final prefs = await SharedPreferences.getInstance();

      final listsJson = prefs.getString('lists');
      if (listsJson != null) {
        final List<dynamic> decoded = jsonDecode(listsJson);
        _lists = decoded.map((e) => TodoList.fromJson(e)).toList();
      } else {
        _lists = [
          TodoList(
              id: 'personal',
              name: 'Shaxsiy',
              icon: 'home',
              color: Colors.blue),
          TodoList(
              id: 'work',
              name: 'Ish',
              icon: 'work',
              color: Colors.orange),
          TodoList(
              id: 'shopping',
              name: 'Xarid',
              icon: 'shopping_cart',
              color: Colors.green),
        ];
      }

      final todosJson = prefs.getString('todos');
      if (todosJson != null) {
        final List<dynamic> decoded = jsonDecode(todosJson);
        _todos = decoded.map((e) => Todo.fromJson(e)).toList();
      }
    } catch (_) {}

    _isLoading = false;
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          'lists', jsonEncode(_lists.map((e) => e.toJson()).toList()));
      await prefs.setString(
          'todos', jsonEncode(_todos.map((e) => e.toJson()).toList()));
    } catch (_) {}
  }

  void selectList(String id) {
    _selectedListId = id;
    notifyListeners();
  }

  Future<void> addTodo(Todo todo) async {
    _todos.add(todo);
    await _save();
    notifyListeners();
  }

  Future<void> updateTodo(Todo todo) async {
    final idx = _todos.indexWhere((t) => t.id == todo.id);
    if (idx != -1) {
      _todos[idx] = todo;
      await _save();
      notifyListeners();
    }
  }

  Future<void> deleteTodo(String id) async {
    _todos.removeWhere((t) => t.id == id);
    await _save();
    notifyListeners();
  }

  Future<void> toggleTodo(String id) async {
    final idx = _todos.indexWhere((t) => t.id == id);
    if (idx != -1) {
      _todos[idx] = _todos[idx].copyWith(
        isCompleted: !_todos[idx].isCompleted,
      );
      await _save();
      notifyListeners();
    }
  }

  Future<void> toggleStar(String id) async {
    final idx = _todos.indexWhere((t) => t.id == id);
    if (idx != -1) {
      _todos[idx] = _todos[idx].copyWith(
        isStarred: !_todos[idx].isStarred,
      );
      await _save();
      notifyListeners();
    }
  }

  Future<void> addList(TodoList list) async {
    _lists.add(list);
    await _save();
    notifyListeners();
  }

  Future<void> deleteList(String id) async {
    _lists.removeWhere((l) => l.id == id);
    _todos.removeWhere((t) => t.listId == id);
    if (_selectedListId == id) _selectedListId = 'all';
    await _save();
    notifyListeners();
  }
}

// ==================== APP ====================

class TodoApp extends StatefulWidget {
  const TodoApp({super.key});

  @override
  State<TodoApp> createState() => _TodoAppState();
}

class _TodoAppState extends State<TodoApp> {
  final TodoStore _store = TodoStore();

  @override
  void initState() {
    super.initState();
    _store.loadData();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        return MaterialApp(
          title: 'MyTodo',
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF2563EB),
              brightness: Brightness.light,
            ),
            useMaterial3: true,
            fontFamily: 'Roboto',
          ),
          darkTheme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF2563EB),
              brightness: Brightness.dark,
            ),
            useMaterial3: true,
          ),
          themeMode: ThemeMode.system,
          home: MainScreen(store: _store),
        );
      },
    );
  }
}

// ==================== MAIN SCREEN ====================

class MainScreen extends StatefulWidget {
  final TodoStore store;
  const MainScreen({super.key, required this.store});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  bool _sidebarOpen = false;

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final screenWidth = MediaQuery.of(context).size.width;
    final isWide = screenWidth > 700;

    return Scaffold(
      body: isWide
          ? Row(
              children: [
                SizedBox(
                  width: 280,
                  child: SidebarWidget(store: store),
                ),
                const VerticalDivider(width: 1),
                Expanded(child: TodoListScreen(store: store)),
              ],
            )
          : Stack(
              children: [
                TodoListScreen(
                  store: store,
                  onMenuTap: () => setState(() => _sidebarOpen = true),
                ),
                if (_sidebarOpen)
                  GestureDetector(
                    onTap: () => setState(() => _sidebarOpen = false),
                    child: Container(color: Colors.black54),
                  ),
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeInOut,
                  left: _sidebarOpen ? 0 : -300,
                  top: 0,
                  bottom: 0,
                  width: 280,
                  child: Material(
                    elevation: 16,
                    child: SidebarWidget(
                      store: store,
                      onSelect: () => setState(() => _sidebarOpen = false),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

// ==================== SIDEBAR ====================

class SidebarWidget extends StatelessWidget {
  final TodoStore store;
  final VoidCallback? onSelect;

  const SidebarWidget({super.key, required this.store, this.onSelect});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      color: isDark ? const Color(0xFF1E1E2E) : const Color(0xFFF8FAFF),
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF2563EB), Color(0xFF7C3AED)],
                      ),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.check_rounded,
                        color: Colors.white, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'MyTodo',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : const Color(0xFF1E293B),
                    ),
                  ),
                ],
              ),
            ),
            _SidebarSection(label: 'SMART RO\'YXATLAR'),
            _SmartItem(
              iconData: Icons.today_rounded,
              label: 'Bugunim',
              count: store.todayCount,
              color: const Color(0xFF0EA5E9),
              selected: store.selectedListId == 'myday',
              onTap: () {
                store.selectList('myday');
                onSelect?.call();
              },
            ),
            _SmartItem(
              iconData: Icons.star_rounded,
              label: 'Muhimlar',
              count: store.importantCount,
              color: const Color(0xFFF59E0B),
              selected: store.selectedListId == 'important',
              onTap: () {
                store.selectList('important');
                onSelect?.call();
              },
            ),
            _SmartItem(
              iconData: Icons.calendar_month_rounded,
              label: 'Rejalashtirilgan',
              count: store.plannedCount,
              color: const Color(0xFF10B981),
              selected: store.selectedListId == 'planned',
              onTap: () {
                store.selectList('planned');
                onSelect?.call();
              },
            ),
            _SmartItem(
              iconData: Icons.format_list_bulleted_rounded,
              label: 'Barchasi',
              count: store.allCount,
              color: const Color(0xFF6366F1),
              selected: store.selectedListId == 'all',
              onTap: () {
                store.selectList('all');
                onSelect?.call();
              },
            ),
            const SizedBox(height: 8),
            _SidebarSection(label: 'MENING RO\'YXATLARIM'),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                itemCount: store.customLists.length,
                itemBuilder: (ctx, i) {
                  final list = store.customLists[i];
                  final selected = store.selectedListId == list.id;
                  return _CustomListItem(
                    list: list,
                    count: store.countForList(list.id),
                    selected: selected,
                    onTap: () {
                      store.selectList(list.id);
                      onSelect?.call();
                    },
                    onDelete: () => _confirmDeleteList(context, store, list),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextButton.icon(
                onPressed: () => _showAddListDialog(context, store),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Yangi ro\'yxat'),
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddListDialog(BuildContext context, TodoStore store) {
    final controller = TextEditingController();
    String selectedIcon = 'edit_note';
    Color selectedColor = Colors.blue;

    final iconNames = [
      'edit_note', 'home', 'work', 'shopping_cart', 'favorite',
      'target', 'book', 'sports_esports', 'flight', 'fitness_center',
      'school', 'music_note', 'palette', 'restaurant', 'pets',
      'directions_car',
    ];

    final colors = [
      Colors.blue,
      Colors.red,
      Colors.green,
      Colors.orange,
      Colors.purple,
      Colors.teal,
      Colors.pink,
    ];

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Yangi ro\'yxat'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Ro\'yxat nomi...',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: iconNames
                    .map((name) => GestureDetector(
                          onTap: () => setState(() => selectedIcon = name),
                          child: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: selectedIcon == name
                                  ? selectedColor.withValues(alpha: 0.2)
                                  : null,
                              borderRadius: BorderRadius.circular(8),
                              border: selectedIcon == name
                                  ? Border.all(color: selectedColor, width: 2)
                                  : null,
                            ),
                            child: Icon(
                              resolveIcon(name),
                              size: 24,
                              color: selectedIcon == name
                                  ? selectedColor
                                  : Colors.grey[600],
                            ),
                          ),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: colors
                    .map((c) => GestureDetector(
                          onTap: () => setState(() => selectedColor = c),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: c,
                              shape: BoxShape.circle,
                              border: selectedColor == c
                                  ? Border.all(
                                      color: Colors.black26, width: 3)
                                  : null,
                            ),
                            child: selectedColor == c
                                ? const Icon(Icons.check,
                                    color: Colors.white, size: 16)
                                : null,
                          ),
                        ))
                    .toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Bekor'),
            ),
            ElevatedButton(
              onPressed: () {
                if (controller.text.trim().isNotEmpty) {
                  store.addList(TodoList(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    name: controller.text.trim(),
                    icon: selectedIcon,
                    color: selectedColor,
                  ));
                  Navigator.pop(ctx);
                }
              },
              child: const Text('Qo\'shish'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteList(
      BuildContext context, TodoStore store, TodoList list) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(resolveIcon(list.icon), size: 24, color: list.color),
            const SizedBox(width: 8),
            Text('${list.name} o\'chirilsinmi?'),
          ],
        ),
        content: const Text(
            'Bu ro\'yxatdagi barcha topshiriqlar ham o\'chiriladi.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Bekor'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () {
              store.deleteList(list.id);
              Navigator.pop(ctx);
            },
            child:
                const Text('O\'chirish', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

class _SidebarSection extends StatelessWidget {
  final String label;
  const _SidebarSection({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: Colors.grey,
              letterSpacing: 1,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _SmartItem extends StatelessWidget {
  final IconData iconData;
  final String label;
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _SmartItem({
    required this.iconData,
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      child: ListTile(
        onTap: onTap,
        selected: selected,
        selectedTileColor: color.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(iconData, size: 20, color: color),
        ),
        title: Text(label,
            style: TextStyle(
                fontWeight:
                    selected ? FontWeight.w600 : FontWeight.normal)),
        trailing: count > 0
            ? Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  count.toString(),
                  style: TextStyle(
                      color: color, fontWeight: FontWeight.bold, fontSize: 12),
                ),
              )
            : null,
      ),
    );
  }
}

class _CustomListItem extends StatelessWidget {
  final TodoList list;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _CustomListItem({
    required this.list,
    required this.count,
    required this.selected,
    required this.onTap,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: ListTile(
        onTap: onTap,
        selected: selected,
        selectedTileColor: list.color.withValues(alpha: 0.12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: list.color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(resolveIcon(list.icon), size: 20, color: list.color),
        ),
        title: Text(list.name,
            style: TextStyle(
                fontWeight:
                    selected ? FontWeight.w600 : FontWeight.normal)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (count > 0)
              Text(
                count.toString(),
                style: TextStyle(color: list.color, fontWeight: FontWeight.bold),
              ),
            const SizedBox(width: 4),
            GestureDetector(
              onTap: onDelete,
              child: const Icon(Icons.more_vert_rounded,
                  size: 18, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== TODO LIST SCREEN ====================

class TodoListScreen extends StatefulWidget {
  final TodoStore store;
  final VoidCallback? onMenuTap;

  const TodoListScreen({super.key, required this.store, this.onMenuTap});

  @override
  State<TodoListScreen> createState() => _TodoListScreenState();
}

class _TodoListScreenState extends State<TodoListScreen> {
  bool _showCompleted = false;
  final TextEditingController _quickAddController = TextEditingController();

  String get _listTitle {
    switch (widget.store.selectedListId) {
      case 'myday': return 'Bugunim';
      case 'important': return 'Muhimlar';
      case 'planned': return 'Rejalashtirilgan';
      case 'all': return 'Barchasi';
      default:
        final l = widget.store.lists
            .firstWhere((l) => l.id == widget.store.selectedListId,
                orElse: () => TodoList(
                    id: '', name: '', icon: 'folder', color: Colors.grey));
        return l.name;
    }
  }

  IconData get _listIcon {
    switch (widget.store.selectedListId) {
      case 'myday': return Icons.today_rounded;
      case 'important': return Icons.star_rounded;
      case 'planned': return Icons.calendar_month_rounded;
      case 'all': return Icons.format_list_bulleted_rounded;
      default:
        final l = widget.store.lists
            .firstWhere((l) => l.id == widget.store.selectedListId,
                orElse: () => TodoList(
                    id: '', name: '', icon: 'folder', color: Colors.grey));
        return resolveIcon(l.icon);
    }
  }

  Color get _listIconColor {
    switch (widget.store.selectedListId) {
      case 'myday': return const Color(0xFF0EA5E9);
      case 'important': return const Color(0xFFF59E0B);
      case 'planned': return const Color(0xFF10B981);
      case 'all': return const Color(0xFF6366F1);
      default:
        final l = widget.store.lists
            .firstWhere((l) => l.id == widget.store.selectedListId,
                orElse: () => TodoList(
                    id: '', name: '', icon: 'folder', color: Colors.grey));
        return l.color;
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final active = store.todosForSelectedList;
    final completed = store.completedTodosForSelectedList;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: theme.colorScheme.surface,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: widget.onMenuTap != null
            ? IconButton(
                icon: const Icon(Icons.menu_rounded),
                onPressed: widget.onMenuTap,
              )
            : null,
        title: Row(
          children: [
            Icon(_listIcon, size: 26, color: _listIconColor),
            const SizedBox(width: 10),
            Text(
              _listTitle,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.sort_rounded),
            onPressed: () {},
            tooltip: 'Saralash',
          ),
        ],
      ),
      body: Column(
        children: [
          // Quick add
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: _QuickAddBar(
              controller: _quickAddController,
              store: store,
            ),
          ),
          // Todo list
          Expanded(
            child: active.isEmpty && completed.isEmpty
                ? _EmptyState(listId: store.selectedListId)
                : ListView(
                    padding: const EdgeInsets.only(bottom: 80),
                    children: [
                      ...active.map((todo) => _TodoTile(
                            key: ValueKey(todo.id),
                            todo: todo,
                            store: store,
                            onTap: () => _openDetail(context, todo),
                          )),
                      if (completed.isNotEmpty) ...[
                        InkWell(
                          onTap: () =>
                              setState(() => _showCompleted = !_showCompleted),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            child: Row(
                              children: [
                                Icon(
                                  _showCompleted
                                      ? Icons.expand_less
                                      : Icons.expand_more,
                                  color: Colors.grey,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Bajarilgan (${completed.length})',
                                  style: theme.textTheme.bodyMedium
                                      ?.copyWith(color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (_showCompleted)
                          ...completed.map((todo) => _TodoTile(
                                key: ValueKey('c_${todo.id}'),
                                todo: todo,
                                store: store,
                                onTap: () => _openDetail(context, todo),
                              )),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  void _openDetail(BuildContext context, Todo todo) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => TodoDetailSheet(todo: todo, store: widget.store),
    );
  }
}

// ==================== QUICK ADD BAR ====================

class _QuickAddBar extends StatefulWidget {
  final TextEditingController controller;
  final TodoStore store;

  const _QuickAddBar({required this.controller, required this.store});

  @override
  State<_QuickAddBar> createState() => _QuickAddBarState();
}

class _QuickAddBarState extends State<_QuickAddBar> {
  DateTime? _selectedDate;
  Priority _priority = Priority.medium;

  void _submit() {
    final text = widget.controller.text.trim();
    if (text.isEmpty) return;

    String listId = widget.store.selectedListId;
    if (['myday', 'important', 'planned', 'all'].contains(listId)) {
      if (widget.store.customLists.isNotEmpty) {
        listId = widget.store.customLists.first.id;
      } else {
        listId = 'personal';
      }
    }

    widget.store.addTodo(Todo(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: text,
      listId: listId,
      deadline: _selectedDate,
      priority: _priority,
      isStarred: widget.store.selectedListId == 'important',
      createdAt: DateTime.now(),
    ));

    widget.controller.clear();
    setState(() {
      _selectedDate = null;
      _priority = Priority.medium;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: theme.colorScheme.outline.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 12),
              Icon(Icons.add_circle_outline_rounded,
                  color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  onSubmitted: (_) => _submit(),
                  decoration: const InputDecoration(
                    hintText: 'Yangi topshiriq qo\'shish...',
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.send_rounded),
                color: theme.colorScheme.primary,
                onPressed: _submit,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Row(
              children: [
                _QuickChip(
                  icon: Icons.calendar_today_rounded,
                  label: _selectedDate != null
                      ? '${_selectedDate!.day}/${_selectedDate!.month}'
                      : 'Sana',
                  active: _selectedDate != null,
                  onTap: () async {
                    final d = await showDatePicker(
                      context: context,
                      initialDate: DateTime.now(),
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    setState(() => _selectedDate = d);
                  },
                ),
                const SizedBox(width: 8),
                _QuickChip(
                  icon: _priorityIcon(_priority),
                  label: _priorityLabel(_priority),
                  active: _priority != Priority.medium,
                  color: _priorityColor(_priority),
                  onTap: () {
                    setState(() {
                      _priority = Priority.values[
                          (_priority.index + 1) % Priority.values.length];
                    });
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  IconData _priorityIcon(Priority p) {
    switch (p) {
      case Priority.high: return Icons.flag_rounded;
      case Priority.medium: return Icons.flag_outlined;
      case Priority.low: return Icons.outlined_flag_rounded;
    }
  }

  String _priorityLabel(Priority p) {
    switch (p) {
      case Priority.high: return 'Yuqori';
      case Priority.medium: return 'O\'rta';
      case Priority.low: return 'Past';
    }
  }

  Color _priorityColor(Priority p) {
    switch (p) {
      case Priority.high: return Colors.red;
      case Priority.medium: return Colors.orange;
      case Priority.low: return Colors.grey;
    }
  }
}

class _QuickChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool active;
  final Color? color;
  final VoidCallback onTap;

  const _QuickChip({
    required this.icon,
    required this.label,
    required this.active,
    this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active ? c.withValues(alpha: 0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: active ? c : Colors.grey.withValues(alpha: 0.4)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: active ? c : Colors.grey),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                  fontSize: 12,
                  color: active ? c : Colors.grey,
                  fontWeight:
                      active ? FontWeight.w600 : FontWeight.normal),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== TODO TILE ====================

class _TodoTile extends StatelessWidget {
  final Todo todo;
  final TodoStore store;
  final VoidCallback onTap;

  const _TodoTile(
      {super.key,
      required this.todo,
      required this.store,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Dismissible(
      key: ValueKey(todo.id),
      background: Container(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.only(left: 24),
        color: Colors.green,
        child: const Icon(Icons.check, color: Colors.white),
      ),
      secondaryBackground: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        color: Colors.red,
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      onDismissed: (dir) {
        if (dir == DismissDirection.endToStart) {
          store.deleteTodo(todo.id);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Topshiriq o\'chirildi'),
              action: SnackBarAction(
                  label: 'Bekor',
                  onPressed: () => store.addTodo(todo)),
            ),
          );
        } else {
          store.toggleTodo(todo.id);
        }
      },
      confirmDismiss: (dir) async {
        if (dir == DismissDirection.startToEnd) {
          store.toggleTodo(todo.id);
          return false;
        }
        return true;
      },
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          decoration: BoxDecoration(
            color: isDark
                ? theme.colorScheme.surfaceContainerHighest
                : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: todo.isOverdue
                ? Border.all(color: Colors.red.withValues(alpha: 0.5))
                : null,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => store.toggleTodo(todo.id),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: todo.isCompleted
                          ? theme.colorScheme.primary
                          : Colors.transparent,
                      border: Border.all(
                        color: todo.isCompleted
                            ? theme.colorScheme.primary
                            : _priorityColor(todo.priority),
                        width: 2,
                      ),
                    ),
                    child: todo.isCompleted
                        ? const Icon(Icons.check_rounded,
                            color: Colors.white, size: 14)
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        todo.title,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          decoration: todo.isCompleted
                              ? TextDecoration.lineThrough
                              : null,
                          color: todo.isCompleted ? Colors.grey : null,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (todo.deadline != null || todo.note.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Row(
                          children: [
                            if (todo.deadline != null) ...[
                              Icon(
                                Icons.calendar_today_rounded,
                                size: 11,
                                color: todo.isOverdue
                                    ? Colors.red
                                    : Colors.grey,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                _formatDate(todo.deadline!),
                                style: TextStyle(
                                  fontSize: 11,
                                  color: todo.isOverdue
                                      ? Colors.red
                                      : Colors.grey,
                                  fontWeight: todo.isOverdue
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              ),
                            ],
                            if (todo.note.isNotEmpty) ...[
                              if (todo.deadline != null)
                                const SizedBox(width: 8),
                              Icon(Icons.notes_rounded,
                                  size: 11, color: Colors.grey),
                              const SizedBox(width: 3),
                              Flexible(
                                child: Text(
                                  todo.note,
                                  style: const TextStyle(
                                      fontSize: 11, color: Colors.grey),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                            if (todo.subTasks.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Text(
                                '${todo.subTasks.where((s) => s.isCompleted).length}/${todo.subTasks.length}',
                                style: const TextStyle(
                                    fontSize: 11, color: Colors.grey),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => store.toggleStar(todo.id),
                  child: Icon(
                    todo.isStarred ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: todo.isStarred ? Colors.amber : Colors.grey,
                    size: 22,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Color _priorityColor(Priority p) {
    switch (p) {
      case Priority.high: return Colors.red;
      case Priority.medium: return Colors.orange;
      case Priority.low: return Colors.grey;
    }
  }

  String _formatDate(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(d.year, d.month, d.day);
    final diff = date.difference(today).inDays;

    if (diff == 0) return 'Bugun';
    if (diff == 1) return 'Ertaga';
    if (diff == -1) return 'Kecha';
    if (diff < 0) return '${ -diff} kun oldin';
    return '${d.day}/${d.month}/${d.year}';
  }
}

// ==================== TODO DETAIL SHEET ====================

class TodoDetailSheet extends StatefulWidget {
  final Todo todo;
  final TodoStore store;

  const TodoDetailSheet({super.key, required this.todo, required this.store});

  @override
  State<TodoDetailSheet> createState() => _TodoDetailSheetState();
}

class _TodoDetailSheetState extends State<TodoDetailSheet> {
  late Todo _todo;
  late TextEditingController _titleController;
  late TextEditingController _noteController;
  late TextEditingController _subTaskController;
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    _todo = widget.todo;
    _titleController = TextEditingController(text: _todo.title);
    _noteController = TextEditingController(text: _todo.note);
    _subTaskController = TextEditingController();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    _subTaskController.dispose();
    super.dispose();
  }

  void _save() {
    final updated = _todo.copyWith(
      title: _titleController.text.trim().isEmpty
          ? _todo.title
          : _titleController.text.trim(),
      note: _noteController.text,
    );
    widget.store.updateTodo(updated);
    setState(() {
      _todo = updated;
      _isEditing = false;
    });
  }

  void _addSubTask() {
    final text = _subTaskController.text.trim();
    if (text.isEmpty) return;
    final sub = SubTask(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: text,
    );
    final updated = _todo.copyWith(
      subTasks: [..._todo.subTasks, sub],
    );
    widget.store.updateTodo(updated);
    setState(() {
      _todo = updated;
      _subTaskController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: isDark
            ? theme.colorScheme.surface
            : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom),
      child: DraggableScrollableSheet(
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (_, controller) => Column(
          children: [
            // Handle
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            // Header
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () {
                      final updated = _todo.copyWith(
                          isCompleted: !_todo.isCompleted);
                      widget.store.updateTodo(updated);
                      setState(() => _todo = updated);
                    },
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _todo.isCompleted
                            ? theme.colorScheme.primary
                            : Colors.transparent,
                        border: Border.all(
                          color: _todo.isCompleted
                              ? theme.colorScheme.primary
                              : Colors.grey,
                          width: 2,
                        ),
                      ),
                      child: _todo.isCompleted
                          ? const Icon(Icons.check_rounded,
                              color: Colors.white, size: 16)
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _isEditing
                        ? TextField(
                            controller: _titleController,
                            autofocus: true,
                            style: theme.textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                            decoration:
                                const InputDecoration(border: InputBorder.none),
                            onSubmitted: (_) => _save(),
                          )
                        : GestureDetector(
                            onTap: () =>
                                setState(() => _isEditing = true),
                            child: Text(
                              _todo.title,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                decoration: _todo.isCompleted
                                    ? TextDecoration.lineThrough
                                    : null,
                              ),
                            ),
                          ),
                  ),
                  IconButton(
                    icon: Icon(
                      _todo.isStarred
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: _todo.isStarred ? Colors.amber : Colors.grey,
                    ),
                    onPressed: () {
                      final updated =
                          _todo.copyWith(isStarred: !_todo.isStarred);
                      widget.store.updateTodo(updated);
                      setState(() => _todo = updated);
                    },
                  ),
                  if (_isEditing)
                    IconButton(
                      icon: const Icon(Icons.check_rounded),
                      color: theme.colorScheme.primary,
                      onPressed: _save,
                    ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: controller,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  // Deadline
                  _DetailRow(
                    icon: Icons.calendar_month_rounded,
                    iconColor: _todo.isOverdue ? Colors.red : const Color(0xFF0EA5E9),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _todo.deadline != null
                                ? _formatDeadline(_todo.deadline!)
                                : 'Muddat belgilash',
                            style: TextStyle(
                              color: _todo.deadline == null
                                  ? Colors.grey
                                  : _todo.isOverdue
                                      ? Colors.red
                                      : null,
                              fontWeight: _todo.isOverdue
                                  ? FontWeight.w600
                                  : FontWeight.normal,
                            ),
                          ),
                        ),
                        if (_todo.deadline != null)
                          GestureDetector(
                            onTap: () {
                              final updated = _todo.copyWith(clearDeadline: true);
                              widget.store.updateTodo(updated);
                              setState(() => _todo = updated);
                            },
                            child: const Icon(Icons.close_rounded,
                                size: 18, color: Colors.grey),
                          ),
                      ],
                    ),
                    onTap: () async {
                      final d = await showDatePicker(
                        context: context,
                        initialDate: _todo.deadline ?? DateTime.now(),
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2030),
                      );
                      if (!context.mounted) return;
                      if (d != null) {
                        final t = await showTimePicker(
                          context: context,
                          initialTime: TimeOfDay.fromDateTime(
                              _todo.deadline ?? DateTime.now()),
                        );
                        final deadline = t != null
                            ? DateTime(
                                d.year, d.month, d.day, t.hour, t.minute)
                            : d;
                        final updated = _todo.copyWith(deadline: deadline);
                        widget.store.updateTodo(updated);
                        setState(() => _todo = updated);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  // Priority
                  _DetailRow(
                    icon: Icons.flag_rounded,
                    iconColor: _priorityColor(_todo.priority),
                    child: Text(_priorityLabel(_todo.priority)),
                    onTap: () {
                      final next = Priority
                          .values[(_todo.priority.index + 1) % 3];
                      final updated = _todo.copyWith(priority: next);
                      widget.store.updateTodo(updated);
                      setState(() => _todo = updated);
                    },
                  ),
                  const SizedBox(height: 8),
                  // List
                  _DetailRow(
                    icon: Icons.list_alt_rounded,
                    iconColor: Colors.purple,
                    child: DropdownButton<String>(
                      value: widget.store.customLists
                              .any((l) => l.id == _todo.listId)
                          ? _todo.listId
                          : (widget.store.customLists.isNotEmpty
                              ? widget.store.customLists.first.id
                              : null),
                      underline: const SizedBox(),
                      isDense: true,
                      items: widget.store.customLists
                          .map((l) => DropdownMenuItem(
                                value: l.id,
                                child: Row(
                                  children: [
                                    Icon(resolveIcon(l.icon),
                                        size: 18, color: l.color),
                                    const SizedBox(width: 8),
                                    Text(l.name),
                                  ],
                                ),
                              ))
                          .toList(),
                      onChanged: (id) {
                        if (id != null) {
                          final updated = _todo.copyWith(listId: id);
                          widget.store.updateTodo(updated);
                          setState(() => _todo = updated);
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Subtasks
                  Text('Kichik topshiriqlar',
                      style: theme.textTheme.labelLarge
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  ..._todo.subTasks.map((sub) => _SubTaskTile(
                        sub: sub,
                        onToggle: () {
                          final updated = _todo.copyWith(
                            subTasks: _todo.subTasks
                                .map((s) => s.id == sub.id
                                    ? SubTask(
                                        id: s.id,
                                        title: s.title,
                                        isCompleted: !s.isCompleted)
                                    : s)
                                .toList(),
                          );
                          widget.store.updateTodo(updated);
                          setState(() => _todo = updated);
                        },
                        onDelete: () {
                          final updated = _todo.copyWith(
                            subTasks: _todo.subTasks
                                .where((s) => s.id != sub.id)
                                .toList(),
                          );
                          widget.store.updateTodo(updated);
                          setState(() => _todo = updated);
                        },
                      )),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _subTaskController,
                          decoration: const InputDecoration(
                            hintText: 'Kichik topshiriq qo\'shish...',
                            prefixIcon: Icon(Icons.add_rounded),
                            border: InputBorder.none,
                          ),
                          onSubmitted: (_) => _addSubTask(),
                        ),
                      ),
                    ],
                  ),
                  const Divider(),
                  const SizedBox(height: 8),
                  // Note
                  Text('Izoh',
                      style: theme.textTheme.labelLarge
                          ?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _noteController,
                    maxLines: null,
                    minLines: 3,
                    decoration: InputDecoration(
                      hintText: 'Izoh yozing...',
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainerHighest,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (v) {
                      final updated = _todo.copyWith(note: v);
                      widget.store.updateTodo(updated);
                      _todo = updated;
                    },
                  ),
                  const SizedBox(height: 20),
                  // Delete
                  TextButton.icon(
                    onPressed: () {
                      widget.store.deleteTodo(_todo.id);
                      Navigator.pop(context);
                    },
                    icon: const Icon(Icons.delete_outline_rounded,
                        color: Colors.red),
                    label: const Text('Topshiriqni o\'chirish',
                        style: TextStyle(color: Colors.red)),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _priorityColor(Priority p) {
    switch (p) {
      case Priority.high: return Colors.red;
      case Priority.medium: return Colors.orange;
      case Priority.low: return Colors.grey;
    }
  }

  String _priorityLabel(Priority p) {
    switch (p) {
      case Priority.high: return '🔴 Yuqori ustuvorlik';
      case Priority.medium: return '🟠 O\'rta ustuvorlik';
      case Priority.low: return '⚪ Past ustuvorlik';
    }
  }

  String _formatDeadline(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(d.year, d.month, d.day);
    final diff = date.difference(today).inDays;

    String dateStr;
    if (diff == 0) {
      dateStr = 'Bugun';
    } else if (diff == 1) {
      dateStr = 'Ertaga';
    } else if (diff == -1) {
      dateStr = 'Kecha';
    } else if (diff < 0) {
      dateStr = '${ -diff} kun oldin';
    } else {
      dateStr = '${d.day}/${d.month}/${d.year}';
    }

    final time =
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return '$dateStr, $time';
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Widget child;
  final VoidCallback? onTap;

  const _DetailRow({
    required this.icon,
    required this.iconColor,
    required this.child,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, color: iconColor, size: 20),
            const SizedBox(width: 12),
            Expanded(child: child),
            if (onTap != null)
              const Icon(Icons.chevron_right_rounded,
                  color: Colors.grey, size: 18),
          ],
        ),
      ),
    );
  }
}

class _SubTaskTile extends StatelessWidget {
  final SubTask sub;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  const _SubTaskTile({
    required this.sub,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: GestureDetector(
        onTap: onToggle,
        child: Icon(
          sub.isCompleted
              ? Icons.check_circle_rounded
              : Icons.radio_button_unchecked_rounded,
          color: sub.isCompleted
              ? Theme.of(context).colorScheme.primary
              : Colors.grey,
        ),
      ),
      title: Text(
        sub.title,
        style: TextStyle(
          decoration:
              sub.isCompleted ? TextDecoration.lineThrough : null,
          color: sub.isCompleted ? Colors.grey : null,
        ),
      ),
      trailing: GestureDetector(
        onTap: onDelete,
        child: const Icon(Icons.close_rounded, size: 18, color: Colors.grey),
      ),
    );
  }
}

// ==================== EMPTY STATE ====================

class _EmptyState extends StatelessWidget {
  final String listId;
  const _EmptyState({required this.listId});

  @override
  Widget build(BuildContext context) {
    IconData icon;
    String title;
    String subtitle;
    Color iconColor;

    switch (listId) {
      case 'myday':
        icon = Icons.today_rounded;
        title = 'Bugun uchun topshiriq yo\'q';
        subtitle = 'Bugungi vazifalarni qo\'shing';
        iconColor = const Color(0xFF0EA5E9);
        break;
      case 'important':
        icon = Icons.star_rounded;
        title = 'Muhim topshiriq yo\'q';
        subtitle = 'Topshiriqlarni yulduzcha bilan belgilang';
        iconColor = const Color(0xFFF59E0B);
        break;
      case 'planned':
        icon = Icons.calendar_month_rounded;
        title = 'Rejalashtirilgan topshiriq yo\'q';
        subtitle = 'Topshiriqlarga muddat belgilang';
        iconColor = const Color(0xFF10B981);
        break;
      default:
        icon = Icons.check_circle_outline_rounded;
        title = 'Hamma narsa tayyor!';
        subtitle = 'Yangi topshiriq qo\'shing';
        iconColor = const Color(0xFF6366F1);
    }

    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 40, color: iconColor),
          ),
          const SizedBox(height: 20),
          Text(title,
              style: const TextStyle(
                  fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text(subtitle,
              style:
                  const TextStyle(fontSize: 14, color: Colors.grey)),
        ],
      ),
    );
  }
}