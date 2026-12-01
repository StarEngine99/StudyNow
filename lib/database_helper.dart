import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import 'main.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('studynow_local.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 2,
      onCreate: _createDB,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE habits ADD COLUMN streak INTEGER DEFAULT 0');
          await db.execute('ALTER TABLE habits ADD COLUMN lastCompletedDate TEXT');
        }
      },
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE courses(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject TEXT NOT NULL,
        room TEXT NOT NULL,
        day INTEGER NOT NULL,
        startHour INTEGER NOT NULL,
        startMinute INTEGER NOT NULL,
        endHour INTEGER NOT NULL,
        endMinute INTEGER NOT NULL,
        lecturer TEXT,
        midtermScore REAL,
        finalScore REAL,
        reminderEnabled INTEGER,
        reminderMinutesBefore INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE exams(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        subject TEXT NOT NULL,
        room TEXT NOT NULL,
        time TEXT NOT NULL,
        examType TEXT,
        seatNumber TEXT,
        durationMinutes INTEGER,
        notes TEXT,
        reminderEnabled INTEGER,
        reminderMinutesBefore INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE habits(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        completed INTEGER NOT NULL,
        hour INTEGER NOT NULL,
        minute INTEGER NOT NULL,
        streak INTEGER,
        lastCompletedDate TEXT
      )
    ''');
  }

  // --- COURSES CRUD ---
  Future<int> insertCourse(Course course) async {
    final db = await database;
    return await db.insert('courses', {
      'subject': course.subject,
      'room': course.room,
      'day': course.day,
      'startHour': course.start.hour,
      'startMinute': course.start.minute,
      'endHour': course.end.hour,
      'endMinute': course.end.minute,
      'lecturer': course.lecturer,
      'midtermScore': course.midtermScore,
      'finalScore': course.finalScore,
      'reminderEnabled': course.reminderEnabled ? 1 : 0,
      'reminderMinutesBefore': course.reminderMinutesBefore,
    });
  }

  Future<List<Course>> getCourses() async {
    final db = await database;
    final result = await db.query('courses');
    return result.map((json) => Course(
      subject: json['subject'] as String,
      room: json['room'] as String,
      day: json['day'] as int,
      start: TimeOfDay(hour: json['startHour'] as int, minute: json['startMinute'] as int),
      end: TimeOfDay(hour: json['endHour'] as int, minute: json['endMinute'] as int),
      lecturer: json['lecturer'] as String? ?? '',
      midtermScore: (json['midtermScore'] as num?)?.toDouble() ?? 0.0,
      finalScore: (json['finalScore'] as num?)?.toDouble() ?? 0.0,
      reminderEnabled: (json['reminderEnabled'] as int?) == 1,
      reminderMinutesBefore: json['reminderMinutesBefore'] as int? ?? 15,
    )).toList();
  }

  Future<int> updateCourse(int id, Course course) async {
    final db = await database;
    return await db.update(
      'courses',
      {
        'subject': course.subject,
        'room': course.room,
        'day': course.day,
        'startHour': course.start.hour,
        'startMinute': course.start.minute,
        'endHour': course.end.hour,
        'endMinute': course.end.minute,
        'lecturer': course.lecturer,
        'midtermScore': course.midtermScore,
        'finalScore': course.finalScore,
        'reminderEnabled': course.reminderEnabled ? 1 : 0,
        'reminderMinutesBefore': course.reminderMinutesBefore,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteCourse(int id) async {
    final db = await database;
    return await db.delete('courses', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> saveAllCourses(List<Course> courses) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('courses');
      for (var course in courses) {
        await txn.insert('courses', {
          'subject': course.subject,
          'room': course.room,
          'day': course.day,
          'startHour': course.start.hour,
          'startMinute': course.start.minute,
          'endHour': course.end.hour,
          'endMinute': course.end.minute,
          'lecturer': course.lecturer,
          'midtermScore': course.midtermScore,
          'finalScore': course.finalScore,
          'reminderEnabled': course.reminderEnabled ? 1 : 0,
          'reminderMinutesBefore': course.reminderMinutesBefore,
        });
      }
    });
  }

  // --- EXAMS CRUD ---
  Future<int> insertExam(Exam exam) async {
    final db = await database;
    return await db.insert('exams', {
      'subject': exam.subject,
      'room': exam.room,
      'time': exam.time.toIso8601String(),
      'examType': exam.examType,
      'seatNumber': exam.seatNumber,
      'durationMinutes': exam.durationMinutes,
      'notes': exam.notes,
      'reminderEnabled': exam.reminderEnabled ? 1 : 0,
      'reminderMinutesBefore': exam.reminderMinutesBefore,
    });
  }

  Future<List<Exam>> getExams() async {
    final db = await database;
    final result = await db.query('exams');
    return result.map((json) => Exam(
      subject: json['subject'] as String,
      room: json['room'] as String,
      time: DateTime.parse(json['time'] as String),
      examType: json['examType'] as String? ?? 'Cuối kỳ',
      seatNumber: json['seatNumber'] as String? ?? '',
      durationMinutes: json['durationMinutes'] as int? ?? 90,
      notes: json['notes'] as String? ?? '',
      reminderEnabled: (json['reminderEnabled'] as int?) == 1,
      reminderMinutesBefore: json['reminderMinutesBefore'] as int? ?? 60,
    )).toList();
  }

  Future<int> updateExam(int id, Exam exam) async {
    final db = await database;
    return await db.update(
      'exams',
      {
        'subject': exam.subject,
        'room': exam.room,
        'time': exam.time.toIso8601String(),
        'examType': exam.examType,
        'seatNumber': exam.seatNumber,
        'durationMinutes': exam.durationMinutes,
        'notes': exam.notes,
        'reminderEnabled': exam.reminderEnabled ? 1 : 0,
        'reminderMinutesBefore': exam.reminderMinutesBefore,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteExam(int id) async {
    final db = await database;
    return await db.delete('exams', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> saveAllExams(List<Exam> exams) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('exams');
      for (var exam in exams) {
        await txn.insert('exams', {
          'subject': exam.subject,
          'room': exam.room,
          'time': exam.time.toIso8601String(),
          'examType': exam.examType,
          'seatNumber': exam.seatNumber,
          'durationMinutes': exam.durationMinutes,
          'notes': exam.notes,
          'reminderEnabled': exam.reminderEnabled ? 1 : 0,
          'reminderMinutesBefore': exam.reminderMinutesBefore,
        });
      }
    });
  }

  // --- HABITS CRUD ---
  Future<int> insertHabit(Habit habit) async {
    final db = await database;
    return await db.insert('habits', {
      'title': habit.title,
      'completed': habit.completed ? 1 : 0,
      'hour': habit.time.hour,
      'minute': habit.time.minute,
      'streak': habit.streak,
      'lastCompletedDate': habit.lastCompletedDate,
    });
  }

  Future<List<Habit>> getHabits() async {
    final db = await database;
    final result = await db.query('habits');
    return result.map((json) => Habit(
      title: json['title'] as String,
      completed: (json['completed'] as int?) == 1,
      time: TimeOfDay(hour: json['hour'] as int, minute: json['minute'] as int),
      streak: json['streak'] as int? ?? 0,
      lastCompletedDate: json['lastCompletedDate'] as String?,
    )).toList();
  }

  Future<int> updateHabit(int id, Habit habit) async {
    final db = await database;
    return await db.update(
      'habits',
      {
        'title': habit.title,
        'completed': habit.completed ? 1 : 0,
        'hour': habit.time.hour,
        'minute': habit.time.minute,
        'streak': habit.streak,
        'lastCompletedDate': habit.lastCompletedDate,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> deleteHabit(int id) async {
    final db = await database;
    return await db.delete('habits', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> saveAllHabits(List<Habit> habits) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('habits');
      for (var habit in habits) {
        await txn.insert('habits', {
          'title': habit.title,
          'completed': habit.completed ? 1 : 0,
          'hour': habit.time.hour,
          'minute': habit.time.minute,
          'streak': habit.streak,
          'lastCompletedDate': habit.lastCompletedDate,
        });
      }
    });
  }

  Future<void> close() async {
    final db = await database;
    db.close();
  }
}
