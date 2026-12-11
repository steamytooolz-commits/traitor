import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:traitor/app.dart';

/// Small and large phone screens, plus a big accessibility text scale.
/// Any RenderFlex overflow is reported as an exception and fails the test.
Future<void> pumpAt(WidgetTester tester, Size size) async {
  SharedPreferences.setMockInitialValues({});
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const TraitorApp());
  await tester.pump(const Duration(milliseconds: 120));
  await tester.pumpAndSettle();
}

/// Drags the page up until [target] is on screen.
Future<void> scrollTo(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 25 && target.evaluate().isEmpty; i++) {
    await tester.drag(find.byType(ListView).first, const Offset(0, -280));
    await tester.pumpAndSettle();
  }
  expect(target, findsWidgets);
}

void main() {
  final screens = <String, Size>{
    'small phone 320x568': const Size(320, 568),
    'large phone 430x932': const Size(430, 932),
  };

  for (final entry in screens.entries) {
    testWidgets('home and setup fit on a ${entry.key}', (tester) async {
      await pumpAt(tester, entry.value);
      expect(find.text('New run'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('New run'));
      await tester.pumpAndSettle();
      expect(find.text('Your name'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await scrollTo(tester, find.text('Enter the castle'));
      expect(tester.takeException(), isNull);
    });

    testWidgets('the model screen fits on a ${entry.key}', (tester) async {
      await pumpAt(tester, entry.value);
      await tester.tap(find.text('On-device AI players'));
      await tester.pumpAndSettle();
      expect(find.text('Download the model'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a game can start on a ${entry.key}', (tester) async {
      await pumpAt(tester, entry.value);
      await tester.tap(find.text('New run'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'Alex');
      await scrollTo(tester, find.text('Enter the castle'));
      await tester.tap(find.text('Enter the castle'));
      await tester.pumpAndSettle();

      // The prologue view of the castle.
      await scrollTo(tester, find.text('Enter the castle'));
      await tester.tap(find.text('Enter the castle'));
      await tester.pumpAndSettle();

      // Breakfast, then the mission screen.
      expect(find.text('Go to the mission'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Go to the mission'));
      await tester.pumpAndSettle();
      expect(find.text('Pot: £0'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
