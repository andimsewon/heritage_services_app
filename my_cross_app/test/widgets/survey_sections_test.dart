import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_cross_app/features/heritage_detail/presentation/widgets/detail_sections/section11_investigation.dart';
import 'package:my_cross_app/features/heritage_detail/presentation/widgets/detail_sections/section12_conservation.dart';
import 'package:my_cross_app/features/heritage_detail/presentation/widgets/detail_sections/section13_management.dart';
import 'package:my_cross_app/models/survey_models.dart';

void main() {
  group('Survey Sections Widget Tests', () {
    testWidgets('Section11Investigation renders core fields', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Section11Investigation(
                data: Section11Data.empty(),
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );

      expect(find.byType(TextFormField), findsWidgets);
    });

    testWidgets('Section11Investigation toggles read-only mode', (
      WidgetTester tester,
    ) async {
      bool onChangedCalled = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Section11Investigation(
                data: Section11Data.empty(),
                enabled: false,
                onChanged: (_) {
                  onChangedCalled = true;
                },
              ),
            ),
          ),
        ),
      );

      await tester.enterText(find.byType(TextFormField).first, 'test');
      await tester.pump();

      expect(onChangedCalled, false);
    });

    testWidgets('Section12Conservation renders rows area', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Section12Conservation(
                rows: [],
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );

      expect(find.byType(DataTable), findsOneWidget);
    });

    testWidgets('Section13Management renders controls', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Section13Management(
                data: Section13Data.empty(),
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );

      expect(find.byType(Switch), findsWidgets);
    });

    testWidgets('Section13Management toggles read-only mode', (
      WidgetTester tester,
    ) async {
      bool onChangedCalled = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Section13Management(
                data: Section13Data.empty(),
                enabled: false,
                onChanged: (_) {
                  onChangedCalled = true;
                },
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byType(Switch).first);
      await tester.pump();

      expect(onChangedCalled, false);
    });
  });
}
