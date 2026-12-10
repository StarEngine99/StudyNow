import 'dart:async';
import 'dart:math';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;

import 'notification_service.dart';
import 'database_helper.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await NotificationService.instance.initialize();
  runApp(const StudyNowApp());
}

class Course {
  const Course({
    required this.subject,
    required this.room,
    required this.day,
    required this.start,
    required this.end,
    this.lecturer = '',
    this.midtermScore = 0.0,
    this.finalScore = 0.0,
    this.reminderEnabled = true,
    this.reminderMinutesBefore = 15,
  });
  final String subject;
  final String room;
  final int day;
  final TimeOfDay start;
  final TimeOfDay end;
  final String lecturer;
  final double midtermScore;
  final double finalScore;
  final bool reminderEnabled;
  final int reminderMinutesBefore;

  Map<String, dynamic> toJson() => {
    'subject': subject,
    'room': room,
    'day': day,
    'start': '${start.hour}:${start.minute}',
    'end': '${end.hour}:${end.minute}',
    'lecturer': lecturer,
    'midtermScore': midtermScore,
    'finalScore': finalScore,
    'reminderEnabled': reminderEnabled,
    'reminderMinutesBefore': reminderMinutesBefore,
  };

  factory Course.fromJson(Map<String, dynamic> json) => Course(
    subject: json['subject'] as String,
    room: json['room'] as String,
    day: json['day'] as int,
    start: _parseTime(json['start'] as String),
    end: _parseTime(json['end'] as String),
    lecturer: json['lecturer'] as String? ?? '',
    midtermScore: (json['midtermScore'] as num?)?.toDouble() ?? 0.0,
    finalScore: (json['finalScore'] as num?)?.toDouble() ?? 0.0,
    reminderEnabled: json['reminderEnabled'] as bool? ?? true,
    reminderMinutesBefore: json['reminderMinutesBefore'] as int? ?? 15,
  );
}

class Exam {
  const Exam({
    required this.subject,
    required this.room,
    required this.time,
    this.examType = 'Cuối kỳ',
    this.seatNumber = '',
    this.durationMinutes = 90,
    this.notes = '',
    this.reminderEnabled = true,
    this.reminderMinutesBefore = 60,
  });
  final String subject;
  final String room;
  final DateTime time;
  final String examType;
  final String seatNumber;
  final int durationMinutes;
  final String notes;
  final bool reminderEnabled;
  final int reminderMinutesBefore;

  Map<String, dynamic> toJson() => {
    'subject': subject,
    'room': room,
    'time': time.toIso8601String(),
    'examType': examType,
    'seatNumber': seatNumber,
    'durationMinutes': durationMinutes,
    'notes': notes,
    'reminderEnabled': reminderEnabled,
    'reminderMinutesBefore': reminderMinutesBefore,
  };

  factory Exam.fromJson(Map<String, dynamic> json) => Exam(
    subject: json['subject'] as String,
    room: json['room'] as String,
    time: DateTime.parse(json['time'] as String),
    examType: json['examType'] as String? ?? 'Cuối kỳ',
    seatNumber: json['seatNumber'] as String? ?? '',
    durationMinutes: json['durationMinutes'] as int? ?? 90,
    notes: json['notes'] as String? ?? '',
    reminderEnabled: json['reminderEnabled'] as bool? ?? true,
    reminderMinutesBefore: json['reminderMinutesBefore'] as int? ?? 60,
  );
}

class Habit {
  const Habit({
    required this.title,
    this.completed = false,
    this.time = const TimeOfDay(hour: 20, minute: 0),
    this.streak = 0,
    this.lastCompletedDate,
  });
  final String title;
  final bool completed;
  final TimeOfDay time;
  final int streak;
  final String? lastCompletedDate;

  Map<String, dynamic> toJson() => {
    'title': title,
    'completed': completed,
    'hour': time.hour,
    'minute': time.minute,
    'streak': streak,
    'lastCompletedDate': lastCompletedDate,
  };

  factory Habit.fromJson(Map<String, dynamic> json) {
    final title = json['title'] as String? ?? '';
    var completed = json['completed'] as bool? ?? ((json['completed'] as int?) == 1);
    final time = TimeOfDay(
      hour: json['hour'] as int? ?? 20,
      minute: json['minute'] as int? ?? 0,
    );
    var streak = json['streak'] as int? ?? 0;
    final lastCompletedDate = json['lastCompletedDate'] as String?;

    // Auto reset streak if missed more than 1 day, and reset completed for new day
    final now = DateTime.now();
    final todayStr = "${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}";
    final yesterday = now.subtract(const Duration(days: 1));
    final yesterdayStr = "${yesterday.year}-${yesterday.month.toString().padLeft(2, '0')}-${yesterday.day.toString().padLeft(2, '0')}";

    if (lastCompletedDate != null) {
      if (lastCompletedDate != todayStr && lastCompletedDate != yesterdayStr) {
        streak = 0;
      }
      if (lastCompletedDate != todayStr) {
        completed = false;
      }
    } else {
      streak = 0;
      completed = false;
    }

    return Habit(
      title: title,
      completed: completed,
      time: time,
      streak: streak,
      lastCompletedDate: lastCompletedDate,
    );
  }
}

class InspirationQuote {
  final String quoteVi;
  final String quoteEn;
  final String author;

  const InspirationQuote({
    required this.quoteVi,
    this.quoteEn = '',
    this.author = '',
  });
}

const List<InspirationQuote> kQuotes = [
  InspirationQuote(
    quoteVi: 'Kiến thức là chìa khóa mở ra cánh cửa tương lai.',
    quoteEn: 'Knowledge is the key to open the door of the future.',
    author: 'Khuyết danh',
  ),
  InspirationQuote(
    quoteVi: 'Giáo dục là vũ khí mạnh nhất mà bạn có thể dùng để thay đổi thế giới.',
    quoteEn: 'Education is the most powerful weapon which you can use to change the world.',
    author: 'Nelson Mandela',
  ),
  InspirationQuote(
    quoteVi: 'Tương lai thuộc về những ai tin vào vẻ đẹp của những giấc mơ.',
    quoteEn: 'The future belongs to those who believe in the beauty of their dreams.',
    author: 'Eleanor Roosevelt',
  ),
  InspirationQuote(
    quoteVi: 'Hãy học như thể bạn sẽ sống mãi mãi, hãy sống như thể bạn sẽ chết vào ngày mai.',
    quoteEn: 'Learn as if you will live forever, live like you will die tomorrow.',
    author: 'Mahatma Gandhi',
  ),
  InspirationQuote(
    quoteVi: 'Thành công không phải là kết thúc, thất bại không phải là dấu chấm hết: chính lòng dũng cảm để tiếp tục mới là điều quan trọng.',
    quoteEn: 'Success is not final, failure is not fatal: it is the courage to continue that counts.',
    author: 'Winston Churchill',
  ),
  InspirationQuote(
    quoteVi: 'Đầu tư vào tri thức đem lại lợi nhuận cao nhất.',
    quoteEn: 'An investment in knowledge pays the best interest.',
    author: 'Benjamin Franklin',
  ),
  InspirationQuote(
    quoteVi: 'Không có đường tắt đến bất cứ nơi nào đáng để đi.',
    quoteEn: 'There are no shortcuts to any place worth going.',
    author: 'Beverly Sills',
  ),
  InspirationQuote(
    quoteVi: 'Học, học nữa, học mãi.',
    quoteEn: 'Study, study more, study forever.',
    author: 'V.I. Lenin',
  ),
];

TimeOfDay _parseTime(String value) {
  final parts = value.split(':');
  return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
}

class StudyNowStore extends ChangeNotifier {
  StudyNowStore() {
    quoteIndex = Random().nextInt(kQuotes.length);
    _load();
  }

  List<Course> courses = [];
  List<Exam> exams = [];
  List<Habit> habits = [];
  String displayName = 'Sinh viên';
  String school = 'Đại học Quốc gia';
  String className = 'CNTT K65';
  String avatarUrl = '';
  int quoteIndex = 0;

  void nextQuote() {
    int newIndex;
    do {
      newIndex = Random().nextInt(kQuotes.length);
    } while (newIndex == quoteIndex && kQuotes.length > 1);
    quoteIndex = newIndex;
    notifyListeners();
  }
  bool darkMode = false;
  int pomodoroMinutes = 25;
  int remainingSeconds = 25 * 60;
  bool pomodoroRunning = false;
  Timer? _timer;
  bool notificationsEnabled = true;

  Future<void> _load() async {
    courses = await DatabaseHelper.instance.getCourses();
    exams = await DatabaseHelper.instance.getExams();
    habits = await DatabaseHelper.instance.getHabits();

    final prefs = await SharedPreferences.getInstance();
    displayName = prefs.getString('displayName') ?? 'Sinh viên';
    school = prefs.getString('school') ?? 'Đại học Quốc gia';
    className = prefs.getString('className') ?? 'CNTT K65';
    avatarUrl = prefs.getString('avatarUrl') ?? (FirebaseAuth.instance.currentUser?.photoURL ?? '');
    darkMode = prefs.getBool('darkMode') ?? false;
    pomodoroMinutes = prefs.getInt('pomodoroMinutes') ?? 25;
    remainingSeconds = prefs.getInt('remainingSeconds') ?? pomodoroMinutes * 60;
    notificationsEnabled = prefs.getBool('notificationsEnabled') ?? true;
    notifyListeners();
  }

  Future<void> _syncToFirebase() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      final uid = user?.uid ?? 'guest';
      final ref = FirebaseDatabase.instance.ref('users/$uid/habits');
      final listJson = habits.map((h) => h.toJson()).toList();
      await ref.set(listJson);
    } catch (_) {}
  }

  Future<void> _save() async {
    await DatabaseHelper.instance.saveAllCourses(courses);
    await DatabaseHelper.instance.saveAllExams(exams);
    await DatabaseHelper.instance.saveAllHabits(habits);
    await _syncToFirebase();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('displayName', displayName);
    await prefs.setString('school', school);
    await prefs.setString('className', className);
    await prefs.setString('avatarUrl', avatarUrl);
    await prefs.setBool('darkMode', darkMode);
    await prefs.setInt('pomodoroMinutes', pomodoroMinutes);
    await prefs.setInt('remainingSeconds', remainingSeconds);
    await prefs.setBool('notificationsEnabled', notificationsEnabled);
  }

  void setProfileName(String value) {
    displayName = value.trim().isEmpty ? 'Sinh viên' : value.trim();
    _save();
    notifyListeners();
  }

  void updateProfile(String name, String schoolName, String classValue, String newAvatarUrl) {
    displayName = name.trim().isEmpty ? 'Sinh viên' : name.trim();
    school = schoolName.trim().isEmpty ? 'Đại học Quốc gia' : schoolName.trim();
    className = classValue.trim().isEmpty ? 'CNTT K65' : classValue.trim();
    avatarUrl = newAvatarUrl.trim();
    _save();
    notifyListeners();
  }

  void toggleTheme() {
    darkMode = !darkMode;
    _save();
    notifyListeners();
  }

  void addCourse(Course value) {
    courses = [...courses, value];
    _save();
    if (notificationsEnabled && value.reminderEnabled) {
      NotificationService.instance.scheduleCourse(
        id: 1000 + courses.length,
        subject: value.subject,
        room: value.room,
        day: value.day,
        startHour: value.start.hour,
        startMinute: value.start.minute,
        reminderMinutesBefore: value.reminderMinutesBefore,
      );
    }
    notifyListeners();
  }

  void removeCourse(int index) {
    courses = [...courses]..removeAt(index);
    _save();
    NotificationService.instance.cancel(1000 + index);
    notifyListeners();
  }

  void updateCourse(int index, Course value) {
    if (index < 0 || index >= courses.length) return;
    courses = [...courses];
    courses[index] = value;
    _save();
    if (notificationsEnabled && value.reminderEnabled) {
      NotificationService.instance.scheduleCourse(
        id: 1000 + index,
        subject: value.subject,
        room: value.room,
        day: value.day,
        startHour: value.start.hour,
        startMinute: value.start.minute,
        reminderMinutesBefore: value.reminderMinutesBefore,
      );
    } else {
      NotificationService.instance.cancel(1000 + index);
    }
    notifyListeners();
  }

  void updateCourseReminder(int index, bool enabled) {
    if (index < 0 || index >= courses.length) return;
    final course = courses[index];
    courses = [...courses];
    courses[index] = Course(
      subject: course.subject,
      room: course.room,
      day: course.day,
      start: course.start,
      end: course.end,
      lecturer: course.lecturer,
      midtermScore: course.midtermScore,
      finalScore: course.finalScore,
      reminderEnabled: enabled,
      reminderMinutesBefore: course.reminderMinutesBefore,
    );
    _save();
    if (enabled && notificationsEnabled) {
      NotificationService.instance.scheduleCourse(
        id: 1000 + index,
        subject: courses[index].subject,
        room: courses[index].room,
        day: courses[index].day,
        startHour: courses[index].start.hour,
        startMinute: courses[index].start.minute,
        reminderMinutesBefore: courses[index].reminderMinutesBefore,
      );
    } else {
      NotificationService.instance.cancel(1000 + index);
    }
    notifyListeners();
  }

  void updateCourseGrades(int index, double midterm, double finalScore) {
    if (index < 0 || index >= courses.length) return;
    final course = courses[index];
    courses = [...courses];
    courses[index] = Course(
      subject: course.subject,
      room: course.room,
      day: course.day,
      start: course.start,
      end: course.end,
      lecturer: course.lecturer,
      midtermScore: midterm,
      finalScore: finalScore,
      reminderEnabled: course.reminderEnabled,
      reminderMinutesBefore: course.reminderMinutesBefore,
    );
    _save();
    notifyListeners();
  }

  void addExam(Exam value) {
    exams = [...exams, value];
    _save();
    if (notificationsEnabled && value.reminderEnabled) {
      NotificationService.instance.scheduleExam(
        id: 2000 + exams.length,
        subject: value.subject,
        room: value.room,
        time: value.time,
        reminderMinutesBefore: value.reminderMinutesBefore,
      );
    }
    notifyListeners();
  }

  void updateExam(int index, Exam value) {
    if (index < 0 || index >= exams.length) return;
    exams = [...exams];
    exams[index] = value;
    _save();
    if (notificationsEnabled && value.reminderEnabled) {
      NotificationService.instance.scheduleExam(
        id: 2000 + index,
        subject: value.subject,
        room: value.room,
        time: value.time,
        reminderMinutesBefore: value.reminderMinutesBefore,
      );
    } else {
      NotificationService.instance.cancel(2000 + index);
    }
    notifyListeners();
  }

  void removeExam(int index) {
    exams = [...exams]..removeAt(index);
    _save();
    NotificationService.instance.cancel(2000 + index);
    notifyListeners();
  }

  void addHabit(String title, TimeOfDay time) {
    habits = [...habits, Habit(title: title, time: time)];
    _save();
    if (notificationsEnabled) {
      NotificationService.instance.scheduleHabit(
        id: 3000 + habits.length,
        title: title,
        hour: time.hour,
        minute: time.minute,
      );
    }
    notifyListeners();
  }

  void toggleHabit(int index) {
    if (index < 0 || index >= habits.length) return;
    final habit = habits[index];
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final yesterdayStr = DateFormat('yyyy-MM-dd').format(DateTime.now().subtract(const Duration(days: 1)));

    bool newCompleted = !habit.completed;
    int newStreak = habit.streak;
    String? newLastDate = habit.lastCompletedDate;

    if (newCompleted) {
      if (habit.lastCompletedDate == yesterdayStr) {
        newStreak += 1;
        newLastDate = todayStr;
      } else if (habit.lastCompletedDate == todayStr) {
        // already completed today, streak remains same
      } else {
        newStreak = 1;
        newLastDate = todayStr;
      }
    } else {
      if (habit.lastCompletedDate == todayStr) {
        newStreak = newStreak > 1 ? newStreak - 1 : 0;
        newLastDate = null;
      }
    }

    habits = [...habits];
    habits[index] = Habit(
      title: habit.title,
      completed: newCompleted,
      time: habit.time,
      streak: newStreak,
      lastCompletedDate: newLastDate,
    );
    _save();
    notifyListeners();
  }

  void removeHabit(int index) {
    habits = [...habits]..removeAt(index);
    _save();
    NotificationService.instance.cancel(3000 + index);
    notifyListeners();
  }

  void setPomodoroMinutes(int minutes) {
    pomodoroMinutes = minutes;
    remainingSeconds = minutes * 60;
    pomodoroRunning = false;
    _timer?.cancel();
    _save();
    notifyListeners();
  }

  void togglePomodoro() {
    if (pomodoroRunning) {
      pomodoroRunning = false;
      _timer?.cancel();
    } else {
      if (remainingSeconds == 0) remainingSeconds = pomodoroMinutes * 60;
      pomodoroRunning = true;
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (remainingSeconds > 0) {
          remainingSeconds--;
        } else {
          pomodoroRunning = false;
          _timer?.cancel();
          NotificationService.instance.showPomodoroFinished();
        }
        _save();
        notifyListeners();
      });
    }
    _save();
    notifyListeners();
  }

  void resetPomodoro() {
    _timer?.cancel();
    pomodoroRunning = false;
    remainingSeconds = pomodoroMinutes * 60;
    _save();
    notifyListeners();
  }

  Future<void> setNotificationsEnabled(bool value) async {
    notificationsEnabled = value;
    await _save();
    if (!value) {
      await NotificationService.instance.cancelAll();
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

class _AuthFeature extends StatelessWidget {
  const _AuthFeature({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: Theme.of(context).colorScheme.primary),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _loading = false;
  bool _isRegisterMode = false;
  String? _error;
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signInWithGoogle() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final googleUser = await GoogleSignIn().signIn();
      if (googleUser == null) {
        setState(() => _loading = false);
        return;
      }
      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );
      final result = await FirebaseAuth.instance.signInWithCredential(
        credential,
      );
      if (result.user?.displayName != null) {
        if (!mounted) return;
        context.read<StudyNowStore>().setProfileName(result.user!.displayName!);
      }
    } on FirebaseAuthException catch (error) {
      setState(() => _error = error.message ?? 'Đăng nhập Firebase thất bại');
    } catch (_) {
      setState(() => _error = 'Không thể đăng nhập bằng Google');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitEmailAuth() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();
    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'Vui lòng nhập đầy đủ email và mật khẩu');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      if (_isRegisterMode) {
        await FirebaseAuth.instance.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
      } else {
        await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: email,
          password: password,
        );
      }
    } on FirebaseAuthException catch (error) {
      setState(() => _error = error.message ?? 'Xác thực Firebase thất bại');
    } catch (_) {
      setState(() => _error = 'Có lỗi xảy ra');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE8EBFF), Color(0xFFFDFBFF), Color(0xFFDDF7EF)],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      child: Container(
                        width: 84,
                        height: 84,
                        margin: const EdgeInsets.only(bottom: 20),
                        decoration: BoxDecoration(
                          color: colors.primary,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: colors.primary.withValues(alpha: 0.22),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Icon(
                          Icons.school_outlined,
                          size: 44,
                          color: colors.onPrimary,
                        ),
                      ),
                    ),
                    Text(
                      'StudyNow',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Đồng hành cùng sinh viên quản lý thói quen, thời khóa biểu, lịch thi & tập trung Pomodoro.',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 28),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          children: const [
                            _AuthFeature(
                              icon: Icons.calendar_month_outlined,
                              title: 'Thời khóa biểu & Lịch thi',
                              subtitle:
                                  'Lưu môn học, phòng học và ngày thi trên máy',
                            ),
                            Divider(height: 20),
                            _AuthFeature(
                              icon: Icons.local_fire_department_outlined,
                              title: 'Chuỗi thói quen',
                              subtitle:
                                  'Điểm danh hằng ngày và giữ chuỗi học tập',
                            ),
                            Divider(height: 20),
                            _AuthFeature(
                              icon: Icons.timer_outlined,
                              title: 'Pomodoro 25 phút',
                              subtitle: 'Tập trung sâu với chuông và rung báo hết giờ',
                            ),
                            Divider(height: 20),
                            _AuthFeature(
                              icon: Icons.notifications_active_outlined,
                              title: 'Thông báo nhắc lịch',
                              subtitle:
                                  'Nhắc trước giờ học, ngày thi và thói quen',
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              _isRegisterMode ? 'Đăng ký tài khoản mới' : 'Đăng nhập Email / Mật khẩu',
                              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _emailController,
                              decoration: const InputDecoration(
                                labelText: 'Email sinh viên',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.email_outlined),
                              ),
                              keyboardType: TextInputType.emailAddress,
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              controller: _passwordController,
                              decoration: const InputDecoration(
                                labelText: 'Mật khẩu',
                                border: OutlineInputBorder(),
                                prefixIcon: Icon(Icons.lock_outline),
                              ),
                              obscureText: true,
                            ),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: _loading ? null : _submitEmailAuth,
                              child: Text(_isRegisterMode ? 'Đăng ký' : 'Đăng nhập'),
                            ),
                            TextButton(
                              onPressed: () => setState(() => _isRegisterMode = !_isRegisterMode),
                              child: Text(_isRegisterMode ? 'Đã có tài khoản? Đăng nhập' : 'Chưa có tài khoản? Đăng ký ngay'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (_error != null)
                      Card(
                        color: colors.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            _error!,
                            style: TextStyle(color: colors.onErrorContainer),
                          ),
                        ),
                      ),
                    if (_error != null) const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _loading ? null : _signInWithGoogle,
                      icon: _loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.login),
                      label: Text(
                        _loading
                            ? 'Đang đăng nhập...'
                            : 'Đăng nhập bằng Google',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ApiPostsScreen extends StatefulWidget {
  const ApiPostsScreen({super.key});

  @override
  State<ApiPostsScreen> createState() => _ApiPostsScreenState();
}

class _ApiPostsScreenState extends State<ApiPostsScreen> {
  late Future<List<dynamic>> _postsFuture;

  @override
  void initState() {
    super.initState();
    _postsFuture = _fetchPosts();
  }

  Future<List<dynamic>> _fetchPosts() async {
    final vnTitles = [
      'Thông báo lịch thi kết thúc học phần Kỳ 1',
      'Hướng dẫn đăng ký tín chỉ học kỳ mới cho sinh viên',
      'Chia sẻ phương pháp học tập tập trung Pomodoro hiệu quả',
      'Lịch sinh hoạt công dân sinh viên đầu năm học',
      'Thông báo xét học bổng khuyến khích học tập',
      'Mẹo duy trì chuỗi thói quen (Streak) mỗi ngày',
      'Hướng dẫn ôn tập môn Lập trình di động Flutter & Dart',
      'Thông báo nghỉ lễ và lịch học bù học kỳ',
      'Tổng hợp tài liệu lập trình Android & Firebase',
      'Hướng dẫn sử dụng cơ sở dữ liệu SQLite offline',
    ];
    final vnBodies = [
      'Nhà trường thông báo lịch thi kết thúc học phần các môn chung và chuyên ngành. Sinh viên xem kỹ số báo danh và phòng thi.',
      'Thời gian đăng ký tín chỉ trực tuyến bắt đầu từ thứ Hai tuần tới. Sinh viên kiểm tra tài khoản và học phần tiên quyết.',
      'Phương pháp Pomodoro với chu kỳ 25 phút tập trung và 5 phút nghỉ giúp não bộ duy trì sự tỉnh táo và ghi nhớ tốt hơn.',
      'Buổi sinh hoạt công dân sinh viên toàn trường diễn ra vào sáng thứ Bảy tại Hội trường lớn. Sự hiện diện của sinh viên là bắt buộc.',
      'Phòng Công tác sinh viên thông báo danh sách sinh viên đủ điều kiện nhận học bổng khuyến khích học tập học kỳ vừa qua.',
      'Duy trì thói quen học tập đều đặn mỗi ngày giúp xây dựng chuỗi streak ấn tượng và rèn luyện tính kỷ luật bản thân.',
      'Ôn tập kỹ các Widget cơ bản, Quản lý trạng thái với Provider, kết nối Sqflite và Firebase Realtime Database cho bài tập lớn.',
      'Lịch nghỉ lễ và các buổi học bù đã được cập nhật trên cổng thông tin sinh viên. Sinh viên chú ý theo dõi.',
      'Kho tài liệu lập trình di động đã được cập nhật đầy đủ mã nguồn mẫu, slide bài giảng và hướng dẫn tích hợp REST API.',
      'Cơ sở dữ liệu SQLite cục bộ giúp ứng dụng lưu trữ offline an toàn các môn học, lịch thi và thói quen ngay trên thiết bị.',
    ];

    try {
      final response = await http.get(Uri.parse('https://jsonplaceholder.typicode.com/posts?_limit=10'));
      if (response.statusCode == 200) {
        final list = jsonDecode(response.body) as List<dynamic>;
        for (int i = 0; i < list.length; i++) {
          if (i < vnTitles.length) {
            list[i]['title'] = vnTitles[i];
            list[i]['body'] = vnBodies[i];
          }
        }
        return list;
      }
    } catch (_) {}

    return List.generate(10, (index) => {
      'id': index + 1,
      'title': vnTitles[index % vnTitles.length],
      'body': vnBodies[index % vnBodies.length],
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bảng tin sinh viên (REST API)'),
      ),
      body: FutureBuilder<List<dynamic>>(
        future: _postsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(child: Text('Lỗi: ${snapshot.error}'));
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('Không có dữ liệu bài viết.'));
          }
          final posts = snapshot.data!;
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: posts.length,
            itemBuilder: (context, index) {
              final post = posts[index];
              return Card(
                elevation: 2,
                margin: const EdgeInsets.symmetric(vertical: 6),
                child: ListTile(
                  leading: CircleAvatar(child: Text('${post['id']}')),
                  title: Text(post['title'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(post['body'] ?? '', maxLines: 2, overflow: TextOverflow.ellipsis),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class StudyNowApp extends StatelessWidget {
  const StudyNowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => StudyNowStore(),
      child: Consumer<StudyNowStore>(
        builder: (_, store, _) => MaterialApp(
          title: 'StudyNow',
          debugShowCheckedModeBanner: false,
          themeMode: store.darkMode ? ThemeMode.dark : ThemeMode.light,
          theme: ThemeData(
            useMaterial3: true,
            colorScheme: const ColorScheme(
              brightness: Brightness.light,
              primary: Color(0xFF5866C7),
              onPrimary: Color(0xFFFFFFFF),
              primaryContainer: Color(0xFFE8EBFF),
              onPrimaryContainer: Color(0xFF1D2A78),
              secondary: Color(0xFF4F9D8A),
              onSecondary: Color(0xFFFFFFFF),
              secondaryContainer: Color(0xFFDDF7EF),
              onSecondaryContainer: Color(0xFF123F34),
              tertiary: Color(0xFFE39A45),
              onTertiary: Color(0xFFFFFFFF),
              tertiaryContainer: Color(0xFFFFEBD2),
              onTertiaryContainer: Color(0xFF5A3506),
              error: Color(0xFFB94A4A),
              onError: Color(0xFFFFFFFF),
              errorContainer: Color(0xFFFFDAD5),
              onErrorContainer: Color(0xFF751E1A),
              surface: Color(0xFFFDFBFF),
              onSurface: Color(0xFF1B1B24),
              surfaceContainerHighest: Color(0xFFE5E5EC),
              outline: Color(0xFF777780),
            ),
            scaffoldBackgroundColor: const Color(0xFFF7F7FB),
            cardTheme: CardThemeData(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              elevation: 1,
            ),
          ),
          darkTheme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF5B5BD6),
              brightness: Brightness.dark,
            ),
          ),
          home: const RootApp(),
        ),
      ),
    );
  }
}

class RootApp extends StatefulWidget {
  const RootApp({super.key});

  @override
  State<RootApp> createState() => _RootAppState();
}

class _RootAppState extends State<RootApp> {
  User? user = FirebaseAuth.instance.currentUser;
  StreamSubscription<User?>? _sub;

  @override
  void initState() {
    super.initState();
    _sub = FirebaseAuth.instance.authStateChanges().listen((u) {
      if (mounted && u?.uid != user?.uid) {
        setState(() => user = u);
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (user == null) return const AuthScreen();
    return const MainShell();
  }
}

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int index = 0;

  void openPomodoro() {
    setState(() => index = 3);
  }

  @override
  Widget build(BuildContext context) {
    final pages = const [
      DashboardPage(),
      AcademicPage(),
      HabitsPage(),
      PomodoroPage(),
    ];
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text(
          'StudyNow',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Thông báo',
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => const NotificationsSheet(),
            ),
            icon: const Icon(Icons.notifications_none_outlined),
          ),
          IconButton(
            tooltip: 'Chế độ sáng/tối',
            onPressed: () => context.read<StudyNowStore>().toggleTheme(),
            icon: const Icon(Icons.brightness_6_outlined),
          ),
          IconButton(
            tooltip: 'Hồ sơ',
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => const ProfileSheet(),
            ),
            icon: const Icon(Icons.person_outline),
          ),
        ],
      ),
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (value) => setState(() => index = value),
        destinations: const [
          NavigationDestination(
            key: Key('nav_dashboard'),
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Tổng quan',
          ),
          NavigationDestination(
            key: Key('nav_academic'),
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month),
            label: 'Lịch học',
          ),
          NavigationDestination(
            key: Key('nav_habits'),
            icon: Icon(Icons.local_fire_department_outlined),
            selectedIcon: Icon(Icons.local_fire_department),
            label: 'Thói quen',
          ),
          NavigationDestination(
            key: Key('nav_pomodoro'),
            icon: Icon(Icons.timer_outlined),
            selectedIcon: Icon(Icons.timer),
            label: 'Pomodoro',
          ),
        ],
      ),
    );
  }
}

class NotificationsSheet extends StatelessWidget {
  const NotificationsSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<StudyNowStore>(
      builder: (context, store, _) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Thông báo', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: store.notificationsEnabled,
              onChanged: (value) => store.setNotificationsEnabled(value),
              title: const Text('Bật chuông nhắc lịch'),
              subtitle: const Text('Môn học, lịch thi, thói quen và Pomodoro'),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: () async {
                final granted = await NotificationService.instance
                    .requestPermission();
                if (!granted) {
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Hãy cấp quyền thông báo cho StudyNow'),
                    ),
                  );
                  return;
                }
                await NotificationService.instance.showTestNotification();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Đã gửi thông báo thử')),
                );
              },
              icon: const Icon(Icons.notifications_active_outlined),
              label: const Text('Gửi thông báo thử'),
            ),
          ],
        ),
      ),
    );
  }
}

class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<StudyNowStore>(
      builder: (context, store, _) {
        final today = DateTime.now().weekday;
        final todayCourses = store.courses
            .where((item) => item.day == today)
            .toList();
        final upcoming = store.exams
            .where((item) => item.time.isAfter(DateTime.now()))
            .take(2)
            .toList();
        final completed = store.habits.where((item) => item.completed).length;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF5866C7), Color(0xFF4F9D8A)],
                ),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Xin chào, ${store.displayName}!',
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${store.school} • ${store.className}',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.9), fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Chúc bạn một ngày học hiệu quả',
                    style: TextStyle(color: Colors.white70),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _Stat('Môn hôm nay', '${todayCourses.length}'),
                      _Stat('Thói quen', '$completed/${store.habits.length}'),
                      _Stat('Kỳ thi', '${upcoming.length}'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('rest_api_button'),
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const ApiPostsScreen()),
                      );
                    },
                    icon: const Icon(Icons.api),
                    label: const Text('Bảng tin REST API'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.tonalIcon(
                    key: const Key('sqlite_test_button'),
                    onPressed: () async {
                      try {
                        final testCourse = Course(
                          subject: 'Môn Test SQLite',
                          room: 'P.101',
                          day: DateTime.now().weekday,
                          start: const TimeOfDay(hour: 8, minute: 0),
                          end: const TimeOfDay(hour: 9, minute: 30),
                          lecturer: 'GV Test',
                        );
                        await DatabaseHelper.instance.insertCourse(testCourse);
                        final list = await DatabaseHelper.instance.getCourses();
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Sqflite CRUD Test OK! Tổng số môn: ${list.length}')),
                        );
                      } catch (e) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Lỗi Sqflite: $e')),
                        );
                      }
                    },
                    icon: const Icon(Icons.storage),
                    label: const Text('Test SQLite'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            'Tiện ích sinh viên (Responsive GridView & LayoutBuilder)',
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 100,
                          child: GridView.builder(
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              childAspectRatio: 2.2,
                              crossAxisSpacing: 8,
                              mainAxisSpacing: 8,
                            ),
                            itemCount: 3,
                            itemBuilder: (context, index) {
                              final titles = ['Lịch học', 'Lịch thi', 'Thói quen'];
                              final icons = [Icons.book, Icons.event_note, Icons.local_fire_department];
                              return Container(
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Center(
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(icons[index], size: 16, color: Theme.of(context).colorScheme.primary),
                                      const SizedBox(width: 4),
                                      Text(titles[index], style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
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
                );
              },
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.format_quote, size: 20),
                            SizedBox(width: 8),
                            Text(
                              'Góc cảm hứng học tập',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                        TextButton.icon(
                          onPressed: () => store.nextQuote(),
                          icon: const Icon(Icons.refresh, size: 16),
                          label: const Text('Làm mới'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      kQuotes[store.quoteIndex].quoteVi,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (kQuotes[store.quoteIndex].quoteEn.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        'En: ${kQuotes[store.quoteIndex].quoteEn}',
                        style: TextStyle(
                          fontSize: 12,
                          fontStyle: FontStyle.italic,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (kQuotes[store.quoteIndex].author.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          '— ${kQuotes[store.quoteIndex].author}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Môn học hôm nay',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (todayCourses.isEmpty)
              const Card(
                child: ListTile(title: Text('Chưa có môn học hôm nay')),
              )
            else
              ...todayCourses.map(
                (course) => Card(
                  child: ListTile(
                    leading: const Icon(Icons.school_outlined),
                    title: Text(course.subject),
                    subtitle: Text(
                      '${course.room} • ${_formatTime(course.start)} - ${_formatTime(course.end)}',
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            label,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    ),
  );
}

class AcademicPage extends StatelessWidget {
  const AcademicPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: 'Thời khóa biểu'),
              Tab(text: 'Lịch thi'),
              Tab(text: 'Điểm & GPA'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [_CoursesTab(), _ExamsTab(), const _GradesTab()],
            ),
          ),
        ],
      ),
    );
  }
}

class _CoursesTab extends StatefulWidget {
  @override
  State<_CoursesTab> createState() => _CoursesTabState();
}

class _CoursesTabState extends State<_CoursesTab> {
  int selectedDay = 0;
  String searchQuery = '';

  @override
  Widget build(BuildContext context) {
    return Consumer<StudyNowStore>(
      builder: (context, store, _) {
        final query = searchQuery.toLowerCase();
        final filtered = store.courses.where((course) {
          final matchesDay = selectedDay == 0 || course.day == selectedDay;
          final matchesQuery = query.isEmpty ||
              course.subject.toLowerCase().contains(query) ||
              course.room.toLowerCase().contains(query) ||
              course.lecturer.toLowerCase().contains(query);
          return matchesDay && matchesQuery;
        }).toList();
        return OrientationBuilder(
          builder: (context, orientation) {
            final isLandscape = orientation == Orientation.landscape;
            return Scaffold(
              floatingActionButton: FloatingActionButton(
                onPressed: () => _showAddCourse(context),
                child: const Icon(Icons.add),
              ),
              body: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                    child: TextField(
                      decoration: const InputDecoration(
                        labelText: 'Tìm kiếm môn học, phòng, giảng viên...',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (val) => setState(() => searchQuery = val),
                    ),
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: Row(
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: FilterChip(
                            selected: selectedDay == 0,
                            onSelected: (_) => setState(() => selectedDay = 0),
                            label: const Text('Cả tuần'),
                          ),
                        ),
                        ...List.generate(7, (index) {
                          final day = index + 1;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              selected: selectedDay == day,
                              onSelected: (_) => setState(() => selectedDay = day),
                              label: Text(_shortDayName(day)),
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? const Center(child: Text('Chưa có môn học'))
                        : isLandscape
                            ? GridView.builder(
                                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  childAspectRatio: 2.2,
                                  crossAxisSpacing: 8,
                                  mainAxisSpacing: 8,
                                ),
                                padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
                                itemCount: filtered.length,
                                itemBuilder: (_, index) {
                                  final course = filtered[index];
                                  final actualIndex = store.courses.indexOf(course);
                                  return Card(
                                    child: ListTile(
                                      title: Text(
                                        course.subject,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      subtitle: Text(
                                        '${_dayName(course.day)} • ${course.room}${course.lecturer.isNotEmpty ? ' • GV: ${course.lecturer}' : ''}\n${_formatTime(course.start)} - ${_formatTime(course.end)}',
                                      ),
                                      isThreeLine: true,
                                      leading: const CircleAvatar(
                                        child: Icon(Icons.school_outlined),
                                      ),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            icon: const Icon(Icons.edit_outlined, size: 20),
                                            onPressed: () => _showEditCourse(context, actualIndex, course),
                                            tooltip: 'Sửa lịch học',
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.delete_outline, size: 20),
                                            onPressed: () => store.removeCourse(actualIndex),
                                            tooltip: 'Xóa lịch học',
                                          ),
                                          IconButton(
                                            icon: Icon(
                                              course.reminderEnabled
                                                  ? Icons.notifications_active_outlined
                                                  : Icons.notifications_off_outlined,
                                            ),
                                            onPressed: () {
                                              store.updateCourseReminder(
                                                actualIndex,
                                                !course.reminderEnabled,
                                              );
                                            },
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              )
                            : ListView.builder(
                                padding: const EdgeInsets.fromLTRB(12, 4, 12, 88),
                                itemCount: filtered.length,
                                itemBuilder: (_, index) {
                                  final course = filtered[index];
                                  final actualIndex = store.courses.indexOf(course);
                                  return Card(
                                    child: ListTile(
                                      title: Text(
                                        course.subject,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      subtitle: Text(
                                        '${_dayName(course.day)} • ${course.room}${course.lecturer.isNotEmpty ? ' • GV: ${course.lecturer}' : ''}\n${_formatTime(course.start)} - ${_formatTime(course.end)}',
                                      ),
                                      isThreeLine: true,
                                      leading: const CircleAvatar(
                                        child: Icon(Icons.school_outlined),
                                      ),
                                      trailing: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton(
                                            icon: const Icon(Icons.edit_outlined, size: 20),
                                            onPressed: () => _showEditCourse(context, actualIndex, course),
                                            tooltip: 'Sửa lịch học',
                                          ),
                                          IconButton(
                                            icon: const Icon(Icons.delete_outline, size: 20),
                                            onPressed: () => store.removeCourse(actualIndex),
                                            tooltip: 'Xóa lịch học',
                                          ),
                                          IconButton(
                                            icon: Icon(
                                              course.reminderEnabled
                                                  ? Icons.notifications_active_outlined
                                                  : Icons.notifications_off_outlined,
                                            ),
                                            onPressed: () {
                                              store.updateCourseReminder(
                                                actualIndex,
                                                !course.reminderEnabled,
                                              );
                                            },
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
        );
      },
    );
  }

  Future<void> _showAddCourse(BuildContext context) async {
    final subject = TextEditingController();
    final room = TextEditingController();
    final lecturer = TextEditingController();
    int day = 1;
    var start = const TimeOfDay(hour: 8, minute: 0);
    var end = const TimeOfDay(hour: 9, minute: 30);
    var reminderEnabled = true;
    var reminderMinutes = 15;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) => AlertDialog(
          title: const Text('Thêm môn học'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: subject,
                  decoration: const InputDecoration(labelText: 'Tên môn'),
                ),
                TextField(
                  controller: room,
                  decoration: const InputDecoration(labelText: 'Phòng'),
                ),
                TextField(
                  controller: lecturer,
                  decoration: const InputDecoration(labelText: 'Giảng viên'),
                ),
                DropdownButtonFormField<int>(
                  initialValue: day,
                  items: List.generate(
                    7,
                    (index) => DropdownMenuItem(
                      value: index + 1,
                      child: Text(_dayName(index + 1)),
                    ),
                  ),
                  onChanged: (value) => setDialogState(() => day = value ?? 1),
                ),
                TextButton(
                  onPressed: () async {
                    final value = await showTimePicker(
                      context: dialogContext,
                      initialTime: start,
                    );
                    if (value != null) setDialogState(() => start = value);
                  },
                  child: Text('Bắt đầu: ${_formatTime(start)}'),
                ),
                TextButton(
                  onPressed: () async {
                    final value = await showTimePicker(
                      context: dialogContext,
                      initialTime: end,
                    );
                    if (value != null) setDialogState(() => end = value);
                  },
                  child: Text('Kết thúc: ${_formatTime(end)}'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: reminderEnabled,
                  onChanged: (value) =>
                      setDialogState(() => reminderEnabled = value),
                  title: const Text('Thông báo trước giờ học'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () {
                if (subject.text.trim().isEmpty) return;
                context.read<StudyNowStore>().addCourse(
                  Course(
                    subject: subject.text.trim(),
                    room: room.text.trim(),
                    lecturer: lecturer.text.trim(),
                    day: day,
                    start: start,
                    end: end,
                    reminderEnabled: reminderEnabled,
                    reminderMinutesBefore: reminderMinutes,
                  ),
                );
                Navigator.pop(dialogContext);
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditCourse(
    BuildContext context,
    int index,
    Course course,
  ) async {
    final subject = TextEditingController(text: course.subject);
    final room = TextEditingController(text: course.room);
    final lecturer = TextEditingController(text: course.lecturer);
    int day = course.day;
    var start = course.start;
    var end = course.end;
    var reminderEnabled = course.reminderEnabled;
    var reminderMinutes = course.reminderMinutesBefore;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) => AlertDialog(
          title: const Text('Sửa môn học'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: subject,
                  decoration: const InputDecoration(labelText: 'Tên môn'),
                ),
                TextField(
                  controller: room,
                  decoration: const InputDecoration(labelText: 'Phòng'),
                ),
                TextField(
                  controller: lecturer,
                  decoration: const InputDecoration(labelText: 'Giảng viên'),
                ),
                DropdownButtonFormField<int>(
                  initialValue: day,
                  items: List.generate(
                    7,
                    (i) => DropdownMenuItem(
                      value: i + 1,
                      child: Text(_dayName(i + 1)),
                    ),
                  ),
                  onChanged: (value) => setDialogState(() => day = value ?? 1),
                ),
                TextButton(
                  onPressed: () async {
                    final value = await showTimePicker(
                      context: dialogContext,
                      initialTime: start,
                    );
                    if (value != null) setDialogState(() => start = value);
                  },
                  child: Text('Bắt đầu: ${_formatTime(start)}'),
                ),
                TextButton(
                  onPressed: () async {
                    final value = await showTimePicker(
                      context: dialogContext,
                      initialTime: end,
                    );
                    if (value != null) setDialogState(() => end = value);
                  },
                  child: Text('Kết thúc: ${_formatTime(end)}'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: reminderEnabled,
                  onChanged: (value) =>
                      setDialogState(() => reminderEnabled = value),
                  title: const Text('Thông báo trước giờ học'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () {
                if (subject.text.trim().isEmpty) return;
                context.read<StudyNowStore>().updateCourse(
                  index,
                  Course(
                    subject: subject.text.trim(),
                    room: room.text.trim(),
                    lecturer: lecturer.text.trim(),
                    day: day,
                    start: start,
                    end: end,
                    midtermScore: course.midtermScore,
                    finalScore: course.finalScore,
                    reminderEnabled: reminderEnabled,
                    reminderMinutesBefore: reminderMinutes,
                  ),
                );
                Navigator.pop(dialogContext);
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExamsTab extends StatefulWidget {
  @override
  State<_ExamsTab> createState() => _ExamsTabState();
}

class _ExamsTabState extends State<_ExamsTab> {
  String searchQuery = '';

  @override
  Widget build(BuildContext context) {
    return Consumer<StudyNowStore>(
      builder: (context, store, _) {
        final query = searchQuery.toLowerCase();
        final filtered = store.exams.where((exam) {
          return query.isEmpty ||
              exam.subject.toLowerCase().contains(query) ||
              exam.room.toLowerCase().contains(query) ||
              exam.examType.toLowerCase().contains(query);
        }).toList();

        return Scaffold(
          floatingActionButton: FloatingActionButton(
            onPressed: () => _showAddExam(context),
            child: const Icon(Icons.add),
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: TextField(
                  decoration: const InputDecoration(
                    labelText: 'Tìm kiếm lịch thi, phòng, loại thi...',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (val) => setState(() => searchQuery = val),
                ),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? const Center(child: Text('Không tìm thấy lịch thi'))
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: filtered.length,
                        itemBuilder: (_, index) {
                          final exam = filtered[index];
                          final actualIndex = store.exams.indexOf(exam);
                          return Card(
                            child: ListTile(
                              title: Text(exam.subject),
                              subtitle: Text(
                                '${exam.room} • ${DateFormat('dd/MM/yyyy HH:mm').format(exam.time)}',
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined, size: 20),
                                    onPressed: () => _showEditExam(context, actualIndex, exam),
                                    tooltip: 'Sửa lịch thi',
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline, size: 20),
                                    onPressed: () => store.removeExam(actualIndex),
                                    tooltip: 'Xóa lịch thi',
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
    );
  }

  Future<void> _showAddExam(BuildContext context) async {
    final subject = TextEditingController();
    final room = TextEditingController();
    final seatNumber = TextEditingController();
    final notes = TextEditingController();
    var date = DateTime.now().add(const Duration(days: 1));
    var time = const TimeOfDay(hour: 9, minute: 0);
    var examType = 'Cuối kỳ';
    var duration = 90;
    var reminderEnabled = true;
    var reminderMinutes = 60;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) => AlertDialog(
          title: const Text('Thêm lịch thi'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: subject,
                decoration: const InputDecoration(labelText: 'Tên môn'),
              ),
              TextField(
                controller: room,
                decoration: const InputDecoration(labelText: 'Phòng thi'),
              ),
              TextField(
                controller: seatNumber,
                decoration: const InputDecoration(labelText: 'SBD / Ghế'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: examType,
                items: const ['Giữa kỳ', 'Cuối kỳ', 'Thực hành']
                    .map(
                      (value) =>
                          DropdownMenuItem(value: value, child: Text(value)),
                    )
                    .toList(),
                onChanged: (value) =>
                    setDialogState(() => examType = value ?? 'Cuối kỳ'),
              ),
              TextButton(
                onPressed: () async {
                  final pickedDate = await showDatePicker(
                    context: dialogContext,
                    initialDate: date,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
                  );
                  if (pickedDate != null) {
                    setDialogState(() => date = pickedDate);
                  }
                },
                child: Text(DateFormat('dd/MM/yyyy').format(date)),
              ),
              TextButton(
                onPressed: () async {
                  final pickedTime = await showTimePicker(
                    context: dialogContext,
                    initialTime: time,
                  );
                  if (pickedTime != null) {
                    setDialogState(() => time = pickedTime);
                  }
                },
                child: Text('Giờ thi: ${_formatTime(time)}'),
              ),
              TextField(
                controller: notes,
                decoration: const InputDecoration(
                  labelText: 'Ghi chú chuẩn bị',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () {
                if (subject.text.trim().isEmpty) return;
                context.read<StudyNowStore>().addExam(
                  Exam(
                    subject: subject.text.trim(),
                    room: room.text.trim(),
                    time: DateTime(
                      date.year,
                      date.month,
                      date.day,
                      time.hour,
                      time.minute,
                    ),
                    examType: examType,
                    seatNumber: seatNumber.text.trim(),
                    durationMinutes: duration,
                    notes: notes.text.trim(),
                    reminderEnabled: reminderEnabled,
                    reminderMinutesBefore: reminderMinutes,
                  ),
                );
                Navigator.pop(dialogContext);
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showEditExam(
    BuildContext context,
    int index,
    Exam exam,
  ) async {
    final subject = TextEditingController(text: exam.subject);
    final room = TextEditingController(text: exam.room);
    final seatNumber = TextEditingController(text: exam.seatNumber);
    final notes = TextEditingController(text: exam.notes);
    var date = exam.time;
    var time = TimeOfDay.fromDateTime(exam.time);
    var examType = exam.examType;
    var duration = exam.durationMinutes;
    var reminderEnabled = exam.reminderEnabled;
    var reminderMinutes = exam.reminderMinutesBefore;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) => AlertDialog(
          title: const Text('Sửa lịch thi'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: subject,
                decoration: const InputDecoration(labelText: 'Tên môn'),
              ),
              TextField(
                controller: room,
                decoration: const InputDecoration(labelText: 'Phòng thi'),
              ),
              TextField(
                controller: seatNumber,
                decoration: const InputDecoration(labelText: 'SBD / Ghế'),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: examType,
                items: const ['Giữa kỳ', 'Cuối kỳ', 'Thực hành']
                    .map(
                      (v) => DropdownMenuItem(value: v, child: Text(v)),
                    )
                    .toList(),
                onChanged: (value) =>
                    setDialogState(() => examType = value ?? 'Cuối kỳ'),
              ),
              TextButton(
                onPressed: () async {
                  final pickedDate = await showDatePicker(
                    context: dialogContext,
                    initialDate: date,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
                  );
                  if (pickedDate != null) {
                    setDialogState(() => date = pickedDate);
                  }
                },
                child: Text(DateFormat('dd/MM/yyyy').format(date)),
              ),
              TextButton(
                onPressed: () async {
                  final pickedTime = await showTimePicker(
                    context: dialogContext,
                    initialTime: time,
                  );
                  if (pickedTime != null) {
                    setDialogState(() => time = pickedTime);
                  }
                },
                child: Text('Giờ thi: ${_formatTime(time)}'),
              ),
              TextField(
                controller: notes,
                decoration: const InputDecoration(
                  labelText: 'Ghi chú chuẩn bị',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () {
                if (subject.text.trim().isEmpty) return;
                context.read<StudyNowStore>().updateExam(
                  index,
                  Exam(
                    subject: subject.text.trim(),
                    room: room.text.trim(),
                    time: DateTime(
                      date.year,
                      date.month,
                      date.day,
                      time.hour,
                      time.minute,
                    ),
                    examType: examType,
                    seatNumber: seatNumber.text.trim(),
                    durationMinutes: duration,
                    notes: notes.text.trim(),
                    reminderEnabled: reminderEnabled,
                    reminderMinutesBefore: reminderMinutes,
                  ),
                );
                Navigator.pop(dialogContext);
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
  }
}

class HabitsPage extends StatelessWidget {
  const HabitsPage({super.key});

  Stream<List<Habit>> _habitsStream() async* {
    final user = FirebaseAuth.instance.currentUser;
    final uid = user?.uid ?? 'guest';
    final ref = FirebaseDatabase.instance.ref('users/$uid/habits');

    await for (final event in ref.onValue) {
      final value = event.snapshot.value;
      List<Habit> list = [];
      if (value != null) {
        if (value is List) {
          list = value.where((e) => e != null).map((e) {
            final m = Map<String, dynamic>.from(e as Map);
            return Habit.fromJson(m);
          }).toList();
        } else if (value is Map) {
          list = value.values.map((e) {
            final m = Map<String, dynamic>.from(e as Map);
            return Habit.fromJson(m);
          }).toList();
        }
      }
      yield list;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<StudyNowStore>(
      builder: (context, store, _) => Scaffold(
        appBar: AppBar(
          title: StreamBuilder<List<Habit>>(
            stream: _habitsStream(),
            builder: (context, snapshot) {
              final habits = snapshot.data ?? store.habits;
              final totalStreak = habits.fold<int>(0, (sum, h) => sum + h.streak);
              return Text('Thói quen (Tổng Streak: $totalStreak ngày)');
            },
          ),
          automaticallyImplyLeading: false,
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () => _showAddHabit(context),
          child: const Icon(Icons.add),
        ),
        body: StreamBuilder<List<Habit>>(
          stream: _habitsStream(),
          builder: (context, snapshot) {
            final habits = snapshot.data ?? store.habits;
            if (habits.isEmpty) {
              return const Center(child: Text('Chưa có thói quen. Nhấn nút + để thêm.'));
            }
            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: habits.length,
              itemBuilder: (_, index) {
                final habit = habits[index];
                return Card(
                  child: CheckboxListTile(
                    value: habit.completed,
                    onChanged: (val) async {
                      final storeIndex = store.habits.indexWhere((h) => h.title == habit.title);
                      if (storeIndex == -1) return;
                      if (habit.completed && (val == false)) {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('⚠️ Cảnh báo mất chuỗi Streak'),
                            content: Text('Bạn sắp bỏ hoàn thành thói quen "${habit.title}". Hành động này sẽ làm giảm chuỗi ngày hoàn thành liên tục (Streak) của bạn. Bạn có chắc chắn muốn tiếp tục?'),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: const Text('Hủy'),
                              ),
                              FilledButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: const Text('Đồng ý bỏ'),
                              ),
                            ],
                          ),
                        );
                        if (confirm == true) {
                          store.toggleHabit(storeIndex);
                        }
                      } else {
                        store.toggleHabit(storeIndex);
                      }
                    },
                    title: Text(habit.title, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('Nhắc nhở lúc ${_formatTime(habit.time)} • 🔥 Chuỗi streak: ${habit.streak} ngày'),
                    secondary: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () {
                        final storeIndex = store.habits.indexWhere((h) => h.title == habit.title);
                        if (storeIndex != -1) {
                          store.removeHabit(storeIndex);
                        }
                      },
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _showAddHabit(BuildContext context) async {
    final controller = TextEditingController();
    var reminderTime = const TimeOfDay(hour: 20, minute: 0);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (_, setDialogState) => AlertDialog(
          title: const Text('Thêm thói quen'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: controller,
                decoration: const InputDecoration(labelText: 'Tên thói quen'),
              ),
              const SizedBox(height: 12),
              TextButton.icon(
                onPressed: () async {
                  final picked = await showTimePicker(
                    context: dialogContext,
                    initialTime: reminderTime,
                  );
                  if (picked != null) {
                    setDialogState(() => reminderTime = picked);
                  }
                },
                icon: const Icon(Icons.access_time),
                label: Text('Giờ nhắc nhở: ${_formatTime(reminderTime)}'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () {
                if (controller.text.trim().isNotEmpty) {
                  context.read<StudyNowStore>().addHabit(
                    controller.text.trim(),
                    reminderTime,
                  );
                }
                Navigator.pop(dialogContext);
              },
              child: const Text('Thêm'),
            ),
          ],
        ),
      ),
    );
  }
}

class PomodoroPage extends StatelessWidget {
  const PomodoroPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<StudyNowStore>(
      builder: (context, store, _) {
        final progress = store.remainingSeconds / (store.pomodoroMinutes * 60);
        final minutes = store.remainingSeconds ~/ 60;
        final seconds = store.remainingSeconds % 60;
        final isStandard = [5, 25, 45].contains(store.pomodoroMinutes);
        return SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 12),
                SizedBox(
                  width: 200,
                  height: 200,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: progress,
                        strokeWidth: 10,
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .surfaceContainerHighest,
                      ),
                      Center(
                        child: Text(
                          '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}',
                          style: Theme.of(context).textTheme.headlineMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    SegmentedButton<int>(
                      emptySelectionAllowed: true,
                      segments: const [
                        ButtonSegment(value: 25, label: Text('25p')),
                        ButtonSegment(value: 45, label: Text('45p')),
                        ButtonSegment(value: 5, label: Text('5p')),
                      ],
                      selected: isStandard ? {store.pomodoroMinutes} : const {},
                      onSelectionChanged: (values) =>
                          store.setPomodoroMinutes(values.first),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _showCustomPomodoroDialog(context),
                      icon: const Icon(Icons.edit, size: 16),
                      label: Text(isStandard ? 'Tùy chỉnh' : '${store.pomodoroMinutes}p'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FilledButton.icon(
                      onPressed: store.togglePomodoro,
                      icon: Icon(
                        store.pomodoroRunning ? Icons.pause : Icons.play_arrow,
                      ),
                      label: Text(
                        store.pomodoroRunning ? 'Tạm dừng' : 'Bắt đầu',
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      onPressed: store.resetPomodoro,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Đặt lại'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _showCustomPomodoroDialog(BuildContext context) async {
    final controller = TextEditingController(
      text: context.read<StudyNowStore>().pomodoroMinutes.toString(),
    );
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Tự chỉnh thời gian (phút)'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Số phút tập trung'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              final mins = int.tryParse(controller.text.trim());
              if (mins != null && mins > 0) {
                context.read<StudyNowStore>().setPomodoroMinutes(mins);
              }
              Navigator.pop(dialogContext);
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }
}

class _GradesTab extends StatelessWidget {
  const _GradesTab();

  @override
  Widget build(BuildContext context) {
    return Consumer<StudyNowStore>(
      builder: (context, store, _) {
        if (store.courses.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'Chưa có môn học để tính điểm\nThêm môn học ở tab Thời khóa biểu.',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }
        double totalWeighted = 0;
        int gradedCount = 0;
        for (final c in store.courses) {
          if (c.midtermScore > 0 || c.finalScore > 0) {
            totalWeighted += (c.midtermScore * 0.4 + c.finalScore * 0.6);
            gradedCount++;
          }
        }
        final gpa = gradedCount > 0 ? totalWeighted / gradedCount : 0.0;

        return ListView(
          padding: const EdgeInsets.all(12),
          children: [
            Card(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Điểm trung bình (GPA tích lũy):',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    Text(
                      gpa.toStringAsFixed(2),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            ...store.courses.map((course) {
              final index = store.courses.indexOf(course);
              final finalGrade = course.midtermScore * 0.4 + course.finalScore * 0.6;
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.grade_outlined),
                  ),
                  title: Text(course.subject, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text(
                    'Giữa kỳ: ${course.midtermScore} • Cuối kỳ: ${course.finalScore}\nTổng kết: ${finalGrade.toStringAsFixed(1)}',
                  ),
                  isThreeLine: true,
                  trailing: TextButton.icon(
                    onPressed: () => _showEditGrades(context, index, course),
                    icon: const Icon(Icons.edit, size: 16),
                    label: const Text('Nhập điểm'),
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  Future<void> _showEditGrades(
    BuildContext context,
    int index,
    Course course,
  ) async {
    final midtermController = TextEditingController(
      text: course.midtermScore > 0 ? course.midtermScore.toString() : '',
    );
    final finalController = TextEditingController(
      text: course.finalScore > 0 ? course.finalScore.toString() : '',
    );
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Nhập điểm: ${course.subject}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: midtermController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Điểm giữa kỳ (40%)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: finalController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(labelText: 'Điểm cuối kỳ (60%)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () {
              final midterm = double.tryParse(midtermController.text.trim()) ?? 0.0;
              final finalS = double.tryParse(finalController.text.trim()) ?? 0.0;
              context.read<StudyNowStore>().updateCourseGrades(
                index,
                midterm,
                finalS,
              );
              Navigator.pop(dialogContext);
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }
}

class ProfileSheet extends StatelessWidget {
  const ProfileSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<StudyNowStore>(
      builder: (context, store, _) {
        final nameController = TextEditingController(text: store.displayName);
        final schoolController = TextEditingController(text: store.school);
        final classController = TextEditingController(text: store.className);
        final avatarController = TextEditingController(text: store.avatarUrl);
        final user = FirebaseAuth.instance.currentUser;
        final effectiveAvatar = store.avatarUrl.isNotEmpty ? store.avatarUrl : (user?.photoURL ?? '');

        return SingleChildScrollView(
          padding: EdgeInsets.only(
            left: 20,
            right: 20,
            top: 20,
            bottom: 20 + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    backgroundImage: effectiveAvatar.isNotEmpty ? NetworkImage(effectiveAvatar) : null,
                    child: effectiveAvatar.isEmpty
                        ? Text(
                            store.displayName.isNotEmpty ? store.displayName[0].toUpperCase() : 'S',
                            style: TextStyle(
                              fontSize: 22,
                              color: Theme.of(context).colorScheme.onPrimary,
                              fontWeight: FontWeight.bold,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          store.displayName,
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user?.email ?? 'sinhvien@studynow.app',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Divider(height: 32),
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Tên hiển thị',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: schoolController,
                decoration: const InputDecoration(
                  labelText: 'Trường / Khoa',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.school_outlined),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: classController,
                decoration: const InputDecoration(
                  labelText: 'Lớp / Khóa học',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.class_outlined),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: avatarController,
                decoration: const InputDecoration(
                  labelText: 'URL Ảnh đại diện (Avatar URL)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.image_outlined),
                ),
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: store.darkMode,
                onChanged: (_) => store.toggleTheme(),
                title: const Text('Chế độ tối (Dark Theme)'),
                secondary: const Icon(Icons.brightness_6_outlined),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: () {
                    store.updateProfile(
                      nameController.text,
                      schoolController.text,
                      classController.text,
                      avatarController.text,
                    );
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Đã cập nhật hồ sơ thành công')),
                    );
                  },
                  icon: const Icon(Icons.save_outlined),
                  label: const Text('Lưu thay đổi'),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await GoogleSignIn().signOut();
                    await FirebaseAuth.instance.signOut();
                    if (!context.mounted) return;
                    Navigator.pop(context);
                  },
                  icon: const Icon(Icons.logout),
                  label: const Text('Đăng xuất tài khoản'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

String _formatTime(TimeOfDay time) =>
    '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

String _dayName(int day) {
  const names = [
    '',
    'Thứ Hai',
    'Thứ Ba',
    'Thứ Tư',
    'Thứ Năm',
    'Thứ Sáu',
    'Thứ Bảy',
    'Chủ Nhật',
  ];
  return names[day];
}

String _shortDayName(int day) {
  const names = ['', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];
  return names[day];
}
