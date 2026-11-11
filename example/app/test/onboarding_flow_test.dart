import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'test_harness.dart';

void main() {
  testWidgets('onboarding is completed through the UI', (tester) async {
    await pumpApp(tester);
    expect(find.byKey(const Key('last-outcome')), findsOneWidget);

    await tapKey(tester, 'start-onboarding');
    expect(find.text('Let us set up your profile'), findsOneWidget);
    expect(GetIt.I.hasScope('onboarding'), isTrue);

    await tapText(tester, 'Get started');
    expect(find.text('Your name'), findsOneWidget);

    // Continue stays disabled until the name is valid.
    final continueButton = find.widgetWithText(FilledButton, 'Continue');
    expect(tester.widget<FilledButton>(continueButton).onPressed, isNull);
    await enter(tester, 'Name', 'A');
    expect(find.text('Enter at least 2 characters'), findsOneWidget);
    await enter(tester, 'Name', 'Ada');
    expect(find.text('Enter at least 2 characters'), findsNothing);
    await tapText(tester, 'Continue');

    expect(find.text('Choose passcode'), findsOneWidget);
    await enter(tester, 'Passcode', '12');
    expect(tester.widget<FilledButton>(continueButton).onPressed, isNull);
    await enter(tester, 'Passcode', '1234');
    await tapText(tester, 'Continue');

    expect(find.text('Confirm passcode'), findsOneWidget);
    await enter(tester, 'Repeat passcode', '1235');
    expect(find.text('Passcodes do not match'), findsOneWidget);
    await enter(tester, 'Repeat passcode', '1234');
    await tapText(tester, 'Create profile');

    expect(find.text('Welcome, Ada!'), findsOneWidget);
    // Nothing to go back to after saving.
    expect(find.byType(BackButton), findsNothing);
    await tapText(tester, 'Finish');

    expect(find.byKey(const Key('start-onboarding')), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('last-outcome'))).data,
      'Onboarding completed: welcome, Ada',
    );
    await tester.pumpAndSettle();
    expect(GetIt.I.hasScope('onboarding'), isFalse);
  });

  testWidgets('a failed save is retried from the snack bar', (tester) async {
    await pumpApp(tester);
    await tapKey(tester, 'start-onboarding');
    await tapText(tester, 'Get started');
    await enter(tester, 'Name', 'error');
    await tapText(tester, 'Continue');
    await enter(tester, 'Passcode', '1234');
    await tapText(tester, 'Continue');
    await enter(tester, 'Repeat passcode', '1234');
    await tapText(tester, 'Create profile');

    expect(find.text('Could not save the profile.'), findsOneWidget);
    expect(find.text('Confirm passcode'), findsOneWidget);
    await tapText(tester, 'Retry');

    expect(find.text('Welcome, error!'), findsOneWidget);
    expect(find.text('Could not save the profile.'), findsNothing);
  });

  testWidgets('going back keeps what was typed', (tester) async {
    await pumpApp(tester);
    await tapKey(tester, 'start-onboarding');
    await tapText(tester, 'Get started');
    await enter(tester, 'Name', 'Grace');
    await tapText(tester, 'Continue');
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Your name'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Name'), findsOneWidget);
    expect(
      tester
          .widget<TextField>(find.widgetWithText(TextField, 'Name'))
          .controller!
          .text,
      'Grace',
    );
  });

  testWidgets('leaving on the first step asks and cancels the flow', (
    tester,
  ) async {
    await pumpApp(tester);
    await tapKey(tester, 'start-onboarding');

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Leave onboarding?'), findsOneWidget);

    await tapText(tester, 'Stay');
    expect(find.text('Let us set up your profile'), findsOneWidget);

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tapText(tester, 'Leave');
    expect(
      tester.widget<Text>(find.byKey(const Key('last-outcome'))).data,
      'Onboarding cancelled',
    );
    expect(GetIt.I.hasScope('onboarding'), isFalse);
  });

  testWidgets('system back on the first step asks for confirmation', (
    tester,
  ) async {
    await pumpApp(tester);
    await tapKey(tester, 'start-onboarding');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Leave onboarding?'), findsOneWidget);
    await tapText(tester, 'Leave');
    expect(find.text('Onboarding cancelled'), findsOneWidget);
  });
}
