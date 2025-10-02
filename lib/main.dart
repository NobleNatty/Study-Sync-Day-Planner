import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  MobileAds.instance.initialize();
  runApp(const DayPlannerApp());
}

class DayPlannerApp extends StatelessWidget {
  const DayPlannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Day Planner with Ads',
      theme: ThemeData(
        primaryColor: const Color(0xFF2A3D3A),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2A3D3A),
          primary: const Color(0xFF2A3D3A),
          secondary: const Color(0xFF8B5A2B),
          surface: const Color(0xFF4A4036),
          surfaceTint: const Color(0xFF3A2F26),
        ),
        scaffoldBackgroundColor: const Color(0xFF2A3D3A),
        textTheme: const TextTheme(
          bodyLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: Color(0xFFF5F5F4)),
          bodyMedium: TextStyle(fontSize: 14, color: Color(0xFFD1D1D1)),
        ),
        iconTheme: const IconThemeData(color: Color(0xFFD4A017)),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF2A3D3A),
          foregroundColor: Color(0xFFD4A017),
          elevation: 2,
        ),
        cardTheme: const CardThemeData(
          color: Color(0xFF4A4036),
          elevation: 4,
        ),
        dialogTheme: const DialogThemeData(
          backgroundColor: Color(0xFF2A3D3A),
          elevation: 6,
          titleTextStyle: TextStyle(color: Color(0xFFD4A017), fontWeight: FontWeight.w500, fontSize: 20),
          contentTextStyle: TextStyle(color: Color(0xFFD1D1D1), fontWeight: FontWeight.w500),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          labelStyle: TextStyle(color: Color(0xFF8B5A2B), fontWeight: FontWeight.w500),
          hintStyle: TextStyle(color: Color(0xFF8B5A2B)),
          border: OutlineInputBorder(
            borderSide: BorderSide(color: Color(0xFFD4A017)),
          ),
          focusedBorder: OutlineInputBorder(
            borderSide: BorderSide(color: Color(0xFF8B5A2B)),
          ),
        ),
      ),
      home: const HomePage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class Task {
  String title;
  DateTime date;
  DateTime endDate;
  String category;
  String? taskId;
  String priority;
  String? notes;
  bool isCompleted;

  Task({
    required this.title,
    required this.date,
    required this.endDate,
    required this.category,
    this.taskId,
    this.priority = 'Medium',
    this.notes,
    this.isCompleted = false,
  });

  factory Task.fromJson(String json) {
    final parts = json.split('|');
    return Task(
      title: parts[0],
      date: DateTime.parse(parts[1]),
      endDate: DateTime.parse(parts[2]),
      category: parts[3],
      taskId: parts.length > 4 ? parts[4] : null,
      priority: parts.length > 5 ? parts[5] : 'Medium',
      notes: parts.length > 6 ? parts[6] : null,
      isCompleted: parts.length > 7 ? parts[7] == 'true' : false,
    );
  }

  String toJson() {
    return '$title|${date.toIso8601String()}|${endDate.toIso8601String()}|$category|$taskId|$priority|$notes|$isCompleted';
  }
}

class _HomePageState extends State<HomePage> {
  List<Task> tasks = [];
  bool showToday = true;
  int userPoints = 0;
  final Uuid _uuid = const Uuid();
  int? expandedHour;
  DateTime? lastOpenedDate;
  String searchQuery = '';
  String timeZoneOffset = 'UTC';
  BannerAd? _bannerAd;

  @override
  void initState() {
    super.initState();
    _loadTasks();
    _loadPoints();
    _loadLastOpenedDate();
    _loadTimeZoneOffset();
    _loadBannerAd();
  }

  void _loadBannerAd() {
    _bannerAd = BannerAd(
      adUnitId: 'ca-app-pub-4733106668243127/5748681316', // Test Ad Unit ID
      size: AdSize.banner,
      request: const AdRequest(),
      listener: BannerAdListener(
        onAdLoaded: (Ad ad) {
          setState(() {});
        },
        onAdFailedToLoad: (Ad ad, LoadAdError error) {
          ad.dispose();
          _bannerAd = null;
        },
      ),
    )..load();
  }

  Future<void> _loadTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final List<String>? savedTasks = prefs.getStringList('tasks');
    if (savedTasks != null) {
      setState(() {
        tasks = savedTasks.map((json) => Task.fromJson(json)).toList();
      });
    }
    _updateTasksForNewDay();
  }

  Future<void> _saveTasks() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('tasks', tasks.map((task) => task.toJson()).toList());
  }

  Future<void> _loadPoints() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      userPoints = prefs.getInt('userPoints') ?? 0;
    });
  }

  Future<void> _savePoints() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('userPoints', userPoints);
  }

  Future<void> _loadLastOpenedDate() async {
    final prefs = await SharedPreferences.getInstance();
    final savedDate = prefs.getString('lastOpenedDate');
    if (savedDate != null) {
      lastOpenedDate = DateTime.parse(savedDate);
    }
    _updateTasksForNewDay();
  }

  Future<void> _saveLastOpenedDate() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lastOpenedDate', DateTime.now().toIso8601String());
  }

  Future<void> _loadTimeZoneOffset() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      timeZoneOffset = prefs.getString('timeZoneOffset') ?? 'UTC';
    });
  }

  Future<void> _saveTimeZoneOffset(String offset) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('timeZoneOffset', offset);
    setState(() {
      timeZoneOffset = offset;
    });
  }

  void _updateTasksForNewDay() {
    final now = DateTime.now().toUtc().add(Duration(hours: _getTimeZoneOffsetInHours()));
    final today = DateTime(now.year, now.month, now.day);
    if (lastOpenedDate == null || lastOpenedDate!.day != today.day) {
      setState(() {
        tasks.removeWhere((task) => task.date.isBefore(today));
        lastOpenedDate = today;
        _saveLastOpenedDate();
        _saveTasks();
      });
    }
  }

  int _getTimeZoneOffsetInHours() {
    switch (timeZoneOffset) {
      case 'UTC+1': return 1;
      case 'UTC+2': return 2;
      case 'UTC-1': return -1;
      case 'UTC-2': return -2;
      default: return 0;
    }
  }

  void _addTask(Task task) {
    final taskId = _uuid.v4();
    task.taskId = taskId;
    if (_checkTaskOverlap(task)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Warning: This task overlaps with another!')),
      );
    }
    setState(() {
      tasks.add(task);
      _saveTasks();
      userPoints += 10;
      _savePoints();
      _checkReminders(task);
    });
  }

  void _editTask(Task task, Task newTask) {
    if (_checkTaskOverlap(newTask, excludeTask: task)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Warning: This task overlaps with another!')),
      );
    }
    setState(() {
      final index = tasks.indexOf(task);
      tasks[index] = newTask..taskId = task.taskId;
      _saveTasks();
      _checkReminders(newTask);
    });
  }

  void _deleteTask(Task task) {
    setState(() {
      tasks.remove(task);
      _saveTasks();
    });
  }

  void _toggleTaskCompletion(Task task) {
    setState(() {
      if (task.isCompleted) {
        task.isCompleted = false;
        userPoints -= 5;
        _savePoints();
      } else {
        task.isCompleted = true;
        userPoints += 5;
        _savePoints();
      }
    });
  }

  void _checkReminders(Task task) {
    final now = DateTime.now().toUtc().add(Duration(hours: _getTimeZoneOffsetInHours()));
    final reminderTime = task.date.subtract(const Duration(minutes: 15));
    if (now.isAfter(reminderTime) && now.isBefore(task.date)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reminder: ${task.title} starts soon!')),
      );
    }
  }

  bool _checkTaskOverlap(Task newTask, {Task? excludeTask}) {
    for (var task in tasks) {
      if (task != excludeTask && !task.isCompleted) {
        if (!(newTask.date.isAfter(task.endDate) || newTask.endDate.isBefore(task.date))) {
          return true;
        }
      }
    }
    return false;
  }

  List<Task> _getTasksForDay(DateTime day) {
    final dayStart = DateTime(day.year, day.month, day.day).toUtc().add(Duration(hours: _getTimeZoneOffsetInHours()));
    final dayEnd = dayStart.add(const Duration(days: 1));
    return tasks.where((task) => task.date.isAfter(dayStart) && task.date.isBefore(dayEnd)).toList()
      .where((task) => task.title.toLowerCase().contains(searchQuery.toLowerCase()) || 
                     (task.notes?.toLowerCase().contains(searchQuery.toLowerCase()) ?? false)).toList();
  }

  void _showAddOrEditTaskDialog({Task? task}) {
    DateTime selectedDate = task?.date ?? (showToday ? DateTime.now().toUtc().add(Duration(hours: _getTimeZoneOffsetInHours())) : 
                                          DateTime.now().toUtc().add(Duration(hours: _getTimeZoneOffsetInHours())).add(const Duration(days: 1)));
    TimeOfDay selectedTime = task != null ? TimeOfDay.fromDateTime(task.date) : TimeOfDay.now();
    TimeOfDay selectedEndTime = task != null ? TimeOfDay.fromDateTime(task.endDate) : TimeOfDay.now();
    String title = task?.title ?? '';
    String category = task?.category ?? '';
    String notes = task?.notes ?? '';
    String priority = task?.priority ?? 'Medium';

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text(task == null ? 'Add New Task' : 'Edit Task', style: const TextStyle(color: Color(0xFFD4A017))),
              contentPadding: const EdgeInsets.all(16),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      decoration: const InputDecoration(labelText: 'Title'),
                      style: const TextStyle(color: Color(0xFFD1D1D1)),
                      controller: TextEditingController(text: title),
                      onChanged: (value) => title = value,
                    ),
                    const SizedBox(height: 16),
                    InputDecorator(
                      decoration: const InputDecoration(labelText: 'Day'),
                      child: DropdownButton<String>(
                        value: selectedDate.day == DateTime.now().toUtc().add(Duration(hours: _getTimeZoneOffsetInHours())).day ? 'Today' : 'Tomorrow',
                        dropdownColor: const Color(0xFF4A4036),
                        style: const TextStyle(color: Color(0xFFD1D1D1)),
                        items: ['Today', 'Tomorrow'].map((String value) {
                          return DropdownMenuItem<String>(
                            value: value,
                            child: Text(value),
                          );
                        }).toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() {
                              selectedDate = value == 'Today'
                                  ? DateTime.now().toUtc().add(Duration(hours: _getTimeZoneOffsetInHours()))
                                  : DateTime.now().toUtc().add(Duration(hours: _getTimeZoneOffsetInHours())).add(const Duration(days: 1));
                              selectedDate = DateTime(
                                selectedDate.year,
                                selectedDate.month,
                                selectedDate.day,
                                selectedTime.hour,
                                selectedTime.minute,
                              );
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    InputDecorator(
                      decoration: const InputDecoration(labelText: 'Start Time'),
                      child: InkWell(
                        onTap: () async {
                          final pickedTime = await showTimePicker(
                            context: context,
                            initialTime: selectedTime,
                          );
                          if (pickedTime != null) {
                            setState(() {
                              selectedTime = pickedTime;
                              selectedDate = DateTime(
                                selectedDate.year,
                                selectedDate.month,
                                selectedDate.day,
                                pickedTime.hour,
                                pickedTime.minute,
                              );
                            });
                          }
                        },
                        child: Text(
                          selectedTime.format(context),
                          style: const TextStyle(color: Color(0xFFD1D1D1)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    InputDecorator(
                      decoration: const InputDecoration(labelText: 'End Time'),
                      child: InkWell(
                        onTap: () async {
                          final pickedTime = await showTimePicker(
                            context: context,
                            initialTime: selectedEndTime,
                          );
                          if (pickedTime != null) {
                            setState(() {
                              selectedEndTime = pickedTime;
                            });
                          }
                        },
                        child: Text(
                          selectedEndTime.format(context),
                          style: const TextStyle(color: Color(0xFFD1D1D1)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    InputDecorator(
                      decoration: const InputDecoration(labelText: 'Priority'),
                      child: DropdownButton<String>(
                        value: priority,
                        dropdownColor: const Color(0xFF4A4036),
                        style: const TextStyle(color: Color(0xFFD1D1D1)),
                        items: ['Low', 'Medium', 'High'].map((String value) {
                          return DropdownMenuItem<String>(
                            value: value,
                            child: Text(value),
                          );
                        }).toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => priority = value);
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      decoration: const InputDecoration(labelText: 'Notes'),
                      style: const TextStyle(color: Color(0xFFD1D1D1)),
                      controller: TextEditingController(text: notes),
                      onChanged: (value) => notes = value,
                    ),
                    const SizedBox(height: 16),
                    InputDecorator(
                      decoration: const InputDecoration(labelText: 'Category'),
                      child: SingleChildScrollView(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 150),
                          child: DropdownButtonFormField<String>(
                            value: category.isEmpty ? null : category,
                            dropdownColor: const Color(0xFF4A4036),
                            style: const TextStyle(color: Color(0xFFD1D1D1)),
                            hint: const Text('Select Category', style: TextStyle(color: Color(0xFF8B5A2B))),
                            items: ['Study', 'Work', 'Social', 'Exercise', 'Personal', 'Shopping', 'Travel', 'Hobbies', 'Other'].map((String value) {
                              return DropdownMenuItem<String>(
                                value: value,
                                child: Text(value),
                              );
                            }).toList(),
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => category = value);
                              }
                            },
                            decoration: const InputDecoration(
                              contentPadding: EdgeInsets.symmetric(vertical: 8, horizontal: 12),
                              enabledBorder: OutlineInputBorder(borderSide: BorderSide(color: Color(0xFFD4A017))),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  style: TextButton.styleFrom(foregroundColor: const Color(0xFFD1D1D1)),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () {
                    if (title.isEmpty || category.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Please enter a title and select a category')),
                      );
                      return;
                    }
                    final endDate = DateTime(
                      selectedDate.year,
                      selectedDate.month,
                      selectedDate.day,
                      selectedEndTime.hour,
                      selectedEndTime.minute,
                    );
                    if (endDate.isBefore(selectedDate) || endDate.isAtSameMomentAs(selectedDate)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('End time must be after start time')),
                      );
                      return;
                    }
                    final newTask = Task(
                      title: title,
                      date: selectedDate,
                      endDate: endDate,
                      category: category,
                      priority: priority,
                      notes: notes,
                    );
                    if (task == null) {
                      _addTask(newTask);
                    } else {
                      _editTask(task, newTask);
                    }
                    Navigator.pop(context);
                  },
                  style: TextButton.styleFrom(foregroundColor: const Color(0xFF8B5A2B)),
                  child: Text(task == null ? 'Add' : 'Save'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showDeleteDialog(Task task) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF2A3D3A),
          title: const Text('Delete Task?', style: TextStyle(color: Color(0xFFD4A017))),
          content: Text('Are you sure you want to delete "${task.title}"?', style: const TextStyle(color: Color(0xFFD1D1D1))),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(foregroundColor: const Color(0xFFD1D1D1)),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                _deleteTask(task);
                Navigator.pop(context);
              },
              style: TextButton.styleFrom(foregroundColor: const Color(0xFFB91C1C)),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
  }

  void _showMenuDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF2A3D3A),
          title: const Text('Menu', style: TextStyle(color: Color(0xFFD4A017))),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.settings, color: Color(0xFFD4A017)),
                title: const Text('Settings', style: TextStyle(color: Color(0xFFD1D1D1))),
                onTap: () {
                  Navigator.pop(context);
                  _showSettingsDialog();
                },
              ),
              ListTile(
                leading: const Icon(Icons.bar_chart, color: Color(0xFFD4A017)),
                title: const Text('Statistics', style: TextStyle(color: Color(0xFFD1D1D1))),
                onTap: () {
                  Navigator.pop(context);
                  _showStatisticsDialog();
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_forever, color: Color(0xFFB91C1C)),
                title: const Text('Clear All Tasks', style: TextStyle(color: Color(0xFFD1D1D1))),
                onTap: () {
                  Navigator.pop(context);
                  _showClearAllDialog();
                },
              ),
              ListTile(
                leading: const Icon(Icons.help, color: Color(0xFFD4A017)),
                title: const Text('Help', style: TextStyle(color: Color(0xFFD1D1D1))),
                onTap: () {
                  Navigator.pop(context);
                  _showHelpDialog();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _showSettingsDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF2A3D3A),
          title: const Text('Settings', style: TextStyle(color: Color(0xFFD4A017))),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              InputDecorator(
                decoration: const InputDecoration(labelText: 'Time Zone'),
                child: DropdownButton<String>(
                  value: timeZoneOffset,
                  dropdownColor: const Color(0xFF4A4036),
                  style: const TextStyle(color: Color(0xFFD1D1D1)),
                  items: ['UTC', 'UTC+1', 'UTC+2', 'UTC-1', 'UTC-2'].map((String value) {
                    return DropdownMenuItem<String>(
                      value: value,
                      child: Text(value),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      _saveTimeZoneOffset(value);
                      Navigator.pop(context);
                    }
                  },
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(foregroundColor: const Color(0xFFD1D1D1)),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  void _showStatisticsDialog() {
    final totalTasks = tasks.length;
    final totalPoints = userPoints;

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF2A3D3A),
          title: const Text('Statistics', style: TextStyle(color: Color(0xFFD4A017))),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Total Tasks: $totalTasks', style: const TextStyle(color: Color(0xFFD1D1D1))),
              const SizedBox(height: 8),
              Text('Total Points: $totalPoints', style: const TextStyle(color: Color(0xFFD1D1D1))),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(foregroundColor: const Color(0xFFD1D1D1)),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  void _showClearAllDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF2A3D3A),
          title: const Text('Clear All?', style: TextStyle(color: Color(0xFFD4A017))),
          content: const Text('Are you sure you want to clear all tasks and reset points?', style: TextStyle(color: Color(0xFFD1D1D1))),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(foregroundColor: const Color(0xFFD1D1D1)),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () {
                setState(() {
                  tasks.clear();
                  userPoints = 0;
                  _saveTasks();
                  _savePoints();
                });
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('All tasks and points cleared!')),
                );
              },
              style: TextButton.styleFrom(foregroundColor: const Color(0xFFB91C1C)),
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    );
  }

  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF2A3D3A),
          title: const Text('Help', style: TextStyle(color: Color(0xFFD4A017))),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text(
                  'Welcome to Day Planner!',
                  style: TextStyle(color: Color(0xFFD1D1D1), fontWeight: FontWeight.bold),
                ),
                SizedBox(height: 10),
                Text(
                  'Day Planner helps you organize your daily tasks efficiently. Plan your day or tomorrow, track progress, and stay productive.',
                  style: TextStyle(color: Color(0xFFD1D1D1)),
                ),
                SizedBox(height: 10),
                Text(
                  'How to Use:',
                  style: TextStyle(color: Color(0xFFD1D1D1), fontWeight: FontWeight.w500),
                ),
                SizedBox(height: 5),
                Text(
                  '- Tap the "+" button to add a task with a title, start/end time, category, priority, and optional notes.',
                  style: TextStyle(color: Color(0xFFD1D1D1)),
                ),
                Text(
                  '- Earn 10 points for adding a task and 5 points for completing it (lose 5 points if unmarked).',
                  style: TextStyle(color: Color(0xFFD1D1D1)),
                ),
                Text(
                  '- Get reminders 15 minutes before a task starts.',
                  style: TextStyle(color: Color(0xFFD1D1D1)),
                ),
                Text(
                  '- Use the search bar in the app bar to find tasks by title or notes.',
                  style: TextStyle(color: Color(0xFFD1D1D1)),
                ),
                Text(
                  '- Switch between "Today" and "Tomorrow" tabs to manage tasks.',
                  style: TextStyle(color: Color(0xFFD1D1D1)),
                ),
                Text(
                  '- Tap an hour to expand it and view tasks in 5-minute intervals.',
                  style: TextStyle(color: Color(0xFFD1D1D1)),
                ),
                Text(
                  '- Edit or delete tasks using the pencil or trash icons.',
                  style: TextStyle(color: Color(0xFFD1D1D1)),
                ),
                SizedBox(height: 10),
                Text(
                  'Additional Features:',
                  style: TextStyle(color: Color(0xFFD1D1D1), fontWeight: FontWeight.w500),
                ),
                SizedBox(height: 5),
                Text(
                  '- Set your time zone in Settings to align tasks with your location.',
                  style: TextStyle(color: Color(0xFFD1D1D1)),
                ),
                Text(
                  '- View productivity stats in Statistics, showing total tasks and points.',
                  style: TextStyle(color: Color(0xFFD1D1D1)),
                ),
                Text(
                  '- Clear all tasks and reset points via the "Clear All Tasks" option.',
                  style: TextStyle(color: Color(0xFFD1D1D1)),
                ),
                SizedBox(height: 10),
                Text(
                  'Enjoy planning with Day Planner!',
                  style: TextStyle(color: Color(0xFFD1D1D1), fontWeight: FontWeight.w500),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(foregroundColor: const Color(0xFFD1D1D1)),
              child: const Text('Close'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now().toUtc().add(Duration(hours: _getTimeZoneOffsetInHours()));
    final displayDate = showToday ? now : now.add(const Duration(days: 1));
    _checkRemindersForAllTasks();
    final displayTasks = _getTasksForDay(displayDate);

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          decoration: const InputDecoration(
            hintText: 'Search tasks...',
            hintStyle: TextStyle(color: Color(0xFF8B5A2B)),
            border: InputBorder.none,
          ),
          style: const TextStyle(color: Color(0xFFD1D1D1)),
          onChanged: (value) {
            setState(() {
              searchQuery = value;
            });
          },
        ),
        actions: [
          Text('Points: $userPoints', style: const TextStyle(color: Color(0xFFD4A017))),
          IconButton(
            icon: const Icon(Icons.menu, color: Color(0xFFD4A017)),
            onPressed: _showMenuDialog,
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: Column(
        children: [
          if (_bannerAd != null)
            Container(
              color: const Color(0xFF2A3D3A),
              width: _bannerAd!.size.width.toDouble(),
              height: _bannerAd!.size.height.toDouble(),
              child: AdWidget(ad: _bannerAd!),
            )
          else
            const SizedBox(height: 50, child: Center(child: Text('Ad loading...', style: TextStyle(color: Color(0xFFD1D1D1))))),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextButton(
                onPressed: () {
                  setState(() {
                    showToday = true;
                    expandedHour = null;
                  });
                },
                style: TextButton.styleFrom(foregroundColor: showToday ? const Color(0xFFD4A017) : const Color(0xFFD1D1D1)),
                child: const Text('Today', style: TextStyle(fontWeight: FontWeight.w500)),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    showToday = false;
                    expandedHour = null;
                  });
                },
                style: TextButton.styleFrom(foregroundColor: !showToday ? const Color(0xFFD4A017) : const Color(0xFFD1D1D1)),
                child: const Text('Tomorrow', style: TextStyle(fontWeight: FontWeight.w500)),
              ),
            ],
          ),
          Expanded(
            child: ListView.builder(
              itemCount: 24,
              itemBuilder: (context, index) {
                final hour = index;
                final hourTasks = displayTasks.where((task) => task.date.hour <= hour && task.endDate.hour >= hour).toList();
                final isExpanded = expandedHour == hour;

                return Column(
                  children: [
                    GestureDetector(
                      onTap: () {
                        setState(() {
                          expandedHour = isExpanded ? null : hour;
                        });
                      },
                      child: Container(
                        height: 60,
                        decoration: BoxDecoration(
                          border: Border(bottom: BorderSide(color: Colors.grey.shade700)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 60,
                              child: Text(
                                '${hour.toString().padLeft(2, '0')}:00',
                                style: const TextStyle(color: Color(0xFFD1D1D1)),
                              ),
                            ),
                            Expanded(
                              child: hourTasks.isEmpty
                                  ? const SizedBox()
                                  : ListView.builder(
                                      scrollDirection: Axis.horizontal,
                                      itemCount: hourTasks.length,
                                      itemBuilder: (context, taskIndex) {
                                        final task = hourTasks[taskIndex];
                                        Color priorityColor = _getPriorityColor(task.priority);
                                        return GestureDetector(
                                          onTap: () => _toggleTaskCompletion(task),
                                          child: Container(
                                            margin: const EdgeInsets.all(4),
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFF4A4036),
                                              borderRadius: BorderRadius.circular(8),
                                              border: Border.all(color: priorityColor, width: 2),
                                            ),
                                            child: Row(
                                              children: [
                                                Text(
                                                  '${task.title} (${TimeOfDay.fromDateTime(task.date).format(context)} - ${TimeOfDay.fromDateTime(task.endDate).format(context)})',
                                                  style: const TextStyle(color: Color(0xFFD1D1D1)),
                                                ),
                                                GestureDetector(
                                                  onTap: () => _toggleTaskCompletion(task),
                                                  child: Container(
                                                    width: 20,
                                                    height: 20,
                                                    margin: const EdgeInsets.only(left: 8),
                                                    decoration: BoxDecoration(
                                                      color: Colors.green,
                                                      borderRadius: BorderRadius.circular(4),
                                                    ),
                                                    child: task.isCompleted
                                                        ? const Icon(Icons.check, size: 16, color: Colors.white)
                                                        : null,
                                                  ),
                                                ),
                                                IconButton(
                                                  icon: const Icon(Icons.edit, color: Colors.blue),
                                                  iconSize: 20,
                                                  onPressed: () => _showAddOrEditTaskDialog(task: task),
                                                ),
                                                IconButton(
                                                  icon: const Icon(Icons.delete, color: Color(0xFFB91C1C)),
                                                  iconSize: 20,
                                                  onPressed: () => _showDeleteDialog(task),
                                                ),
                                              ],
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (isExpanded)
                      Container(
                        height: 360,
                        decoration: BoxDecoration(
                          color: const Color(0xFF3A2F26),
                          border: Border(bottom: BorderSide(color: Colors.grey.shade700)),
                        ),
                        child: ListView.builder(
                          itemCount: 12,
                          itemBuilder: (context, minuteIndex) {
                            final minute = minuteIndex * 5;
                            final minuteTime = DateTime(displayDate.year, displayDate.month, displayDate.day, hour, minute);
                            final minuteTasks = displayTasks.where((task) {
                              return task.date.isBefore(minuteTime.add(const Duration(minutes: 5))) && task.endDate.isAfter(minuteTime);
                            }).toList();
                            return Container(
                              height: 30,
                              decoration: BoxDecoration(
                                border: Border(bottom: BorderSide(color: Colors.grey.shade800)),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 60,
                                    child: Text(
                                      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}',
                                      style: const TextStyle(color: Color(0xFFD1D1D1), fontSize: 12),
                                    ),
                                  ),
                                  Expanded(
                                    child: minuteTasks.isEmpty
                                        ? const SizedBox()
                                        : ListView.builder(
                                            scrollDirection: Axis.horizontal,
                                            itemCount: minuteTasks.length,
                                            itemBuilder: (context, taskIndex) {
                                              final task = minuteTasks[taskIndex];
                                              Color priorityColor = _getPriorityColor(task.priority);
                                              return GestureDetector(
                                                onTap: () => _toggleTaskCompletion(task),
                                                child: Container(
                                                  margin: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                                                  padding: const EdgeInsets.all(4),
                                                  decoration: BoxDecoration(
                                                    color: const Color(0xFF4A4036),
                                                    borderRadius: BorderRadius.circular(4),
                                                    border: Border.all(color: priorityColor, width: 2),
                                                  ),
                                                  child: Row(
                                                    children: [
                                                      Text(
                                                        '${task.title} (${TimeOfDay.fromDateTime(task.date).format(context)} - ${TimeOfDay.fromDateTime(task.endDate).format(context)})',
                                                        style: const TextStyle(color: Color(0xFFD1D1D1), fontSize: 12),
                                                      ),
                                                      GestureDetector(
                                                        onTap: () => _toggleTaskCompletion(task),
                                                        child: Container(
                                                          width: 16,
                                                          height: 16,
                                                          margin: const EdgeInsets.only(left: 4),
                                                          decoration: BoxDecoration(
                                                            color: Colors.green,
                                                            borderRadius: BorderRadius.circular(3),
                                                          ),
                                                          child: task.isCompleted
                                                              ? const Icon(Icons.check, size: 12, color: Colors.white)
                                                              : null,
                                                        ),
                                                      ),
                                                      IconButton(
                                                        icon: const Icon(Icons.edit, color: Colors.blue),
                                                        iconSize: 16,
                                                        onPressed: () => _showAddOrEditTaskDialog(task: task),
                                                      ),
                                                      IconButton(
                                                        icon: const Icon(Icons.delete, color: Color(0xFFB91C1C)),
                                                        iconSize: 16,
                                                        onPressed: () => _showDeleteDialog(task),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              );
                                            },
                                          ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddOrEditTaskDialog(),
        backgroundColor: const Color(0xFF8B5A2B),
        foregroundColor: Colors.white,
        child: const Icon(Icons.add),
      ),
    );
  }

  void _checkRemindersForAllTasks() {
    final now = DateTime.now().toUtc().add(Duration(hours: _getTimeZoneOffsetInHours()));
    for (var task in tasks) {
      final reminderTime = task.date.subtract(const Duration(minutes: 15));
      if (now.isAfter(reminderTime) && now.isBefore(task.date) && !task.isCompleted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Reminder: ${task.title} starts soon!')),
        );
        break;
      }
    }
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    _saveTasks();
    _savePoints();
    super.dispose();
  }

  Color _getPriorityColor(String priority) {
    switch (priority) {
      case 'Low':
        return Colors.green;
      case 'Medium':
        return Colors.yellow;
      case 'High':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}