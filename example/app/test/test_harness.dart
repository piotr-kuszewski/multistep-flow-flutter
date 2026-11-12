import 'package:card_request_data/card_request_data.dart';
import 'package:example_app/app.dart';
import 'package:example_app/di/app_config.dart';
import 'package:example_app/di/app_dependencies.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

/// A widget test that unmounts the app before it ends. Dropping a card
/// request scope that is still running sends the cancel call through dio,
/// which schedules a timer; it has to run while the test is still active.
void testApp(
  String description,
  Future<void> Function(WidgetTester tester) body,
) {
  testWidgets(description, (tester) async {
    await body(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}

/// Registers the app-lifetime dependencies without any latency and shows the
/// app.
Future<FakeCardRequestBackend> pumpApp(WidgetTester tester) async {
  await GetIt.I.reset();
  registerAppDependencies(GetIt.I, const AppConfig.instant());
  addTearDown(() async {
    // Unmount first, so flow scopes are dropped before the reset.
    await tester.pumpWidget(const SizedBox.shrink());
    await GetIt.I.reset();
  });
  await tester.pumpWidget(const ExampleApp());
  await tester.pumpAndSettle();
  return GetIt.I<FakeCardRequestBackend>();
}

Future<void> enter(WidgetTester tester, String label, String text) async {
  await tester.enterText(find.widgetWithText(TextField, label), text);
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  await tester.tap(find.text(text));
  await tester.pumpAndSettle();
}

Future<void> tapKey(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  await tester.pumpAndSettle();
}
