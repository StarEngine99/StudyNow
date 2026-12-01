import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:studynow/main.dart';

void main() {
  testWidgets('StudyNow renders its main navigation', (tester) async {
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => StudyNowStore(),
        child: const MaterialApp(home: MainShell()),
      ),
    );
    await tester.pump();

    expect(find.text('StudyNow'), findsOneWidget);
    expect(find.text('Tổng quan'), findsOneWidget);
    expect(find.text('Lịch học'), findsOneWidget);
    expect(find.text('Thói quen'), findsWidgets);
    expect(find.text('Pomodoro'), findsWidgets);
  });
}
