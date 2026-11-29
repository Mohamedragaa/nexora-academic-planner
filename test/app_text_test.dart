import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:student_academic_planner/app/app_text.dart';

void main() {
  testWidgets('AppText translates interface labels and preserves supplied text',
      (tester) async {
    final previousLocale = currentAppLocale;
    currentAppLocale = const Locale('ar');
    addTearDown(() => currentAppLocale = previousLocale);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              AppText('Dark mode'),
              AppText('A student supplied note'),
            ],
          ),
        ),
      ),
    );

    expect(find.text('الوضع الداكن'), findsOneWidget);
    expect(find.text('A student supplied note'), findsOneWidget);
  });
}
