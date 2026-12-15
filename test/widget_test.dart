import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:studynow/main.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('StudyNow navigation and key-based tab switching', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => StudyNowStore(),
        child: const MaterialApp(home: MainShell()),
      ),
    );
    await tester.pump();

    // Verify initial dashboard using Key
    expect(find.text('Tổng quan'), findsOneWidget);
    expect(find.byKey(const Key('nav_dashboard')), findsOneWidget);

    // Tap Habits navigation item using Key
    await tester.tap(find.byKey(const Key('nav_habits')));
    await tester.pumpAndSettle();
    expect(find.text('Thói quen'), findsWidgets);

    // Tap Pomodoro navigation item using Key
    await tester.tap(find.byKey(const Key('nav_pomodoro')));
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // Go back to Dashboard using Key
    await tester.tap(find.byKey(const Key('nav_dashboard')));
    await tester.pumpAndSettle();
    expect(find.text('Tổng quan'), findsOneWidget);
  });

  testWidgets('ApiPostsScreen renders correctly with Vietnamese fallback data', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: ApiPostsScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bảng tin Đại học Đồng Tháp (REST API)'), findsOneWidget);
    expect(find.text('Trường Đại học Đồng Tháp chính thức triển khai Kỳ thi Chứng chỉ tiếng Trung quốc tế HSK 3.0'), findsOneWidget);
  });
}
