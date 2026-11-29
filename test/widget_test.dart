import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:student_academic_planner/app/app.dart';

void main() {
  testWidgets('app shows its startup loading state', (tester) async {
    await tester.pumpWidget(const StudentAcademicPlannerApp());

    expect(find.byType(Scaffold), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
