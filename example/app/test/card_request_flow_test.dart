import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'test_harness.dart';

void main() {
  testWidgets(
    'card request: back is local, Continue rewinds the backend and the '
    'other card produces the other branch',
    (tester) async {
      final backend = await pumpApp(tester);
      expect(backend.callCount, 0);

      await tapKey(tester, 'start-card-request');
      expect(find.text('Choose your card'), findsOneWidget);
      expect(backend.callLog, ['start']);
      expect(GetIt.I.hasScope('card-request'), isTrue);

      // Premium: personal data, then employment.
      await tapKey(tester, 'offer-premium');
      await tapText(tester, 'Continue');
      expect(find.text('About you'), findsOneWidget);
      expect(backend.callCount, 2);

      await enter(tester, 'Full name', 'Ada Lovelace');
      await enter(tester, 'Monthly income', '2500');
      await tapText(tester, 'Continue');
      expect(find.text('Employment'), findsOneWidget);
      expect(backend.callCount, 3);
      expect(backend.historyOf('flow-1'), hasLength(3));

      // Back twice with the app bar button: no backend call at all.
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('About you'), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.widgetWithText(TextField, 'Full name'))
            .controller!
            .text,
        'Ada Lovelace',
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Choose your card'), findsOneWidget);
      expect(backend.callCount, 3);
      expect(backend.historyOf('flow-1'), hasLength(3));

      // Change the card and continue: now the backend is called and rewinds.
      await tapKey(tester, 'offer-standard');
      expect(backend.callCount, 3);
      await tapText(tester, 'Continue');
      expect(backend.callCount, 4);
      expect(backend.historyOf('flow-1').map((r) => r['type']), [
        'SELECT_CARD',
        'PERSONAL_DATA',
      ]);
      expect(find.text('About you'), findsOneWidget);

      // Standard card: no employment step, straight to the terms.
      await enter(tester, 'Full name', 'Ada Lovelace');
      await enter(tester, 'Monthly income', '2500');
      await tapText(tester, 'Continue');
      expect(find.text('Review terms'), findsOneWidget);
      expect(find.text('Standard Card'), findsOneWidget);

      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await tapText(tester, 'Submit request');
      expect(find.text('Declined'), findsOneWidget);
      expect(find.textContaining('3000'), findsOneWidget);

      await tapText(tester, 'Done');
      expect(
        tester.widget<Text>(find.byKey(const Key('last-outcome'))).data,
        startsWith('Card request completed: declined'),
      );
      expect(
        tester.widget<Text>(find.byKey(const Key('backend-call-count'))).data,
        '${backend.callCount}',
      );
      expect(GetIt.I.hasScope('card-request'), isFalse);
    },
  );

  testWidgets('after another card is chosen the backend prefills the name', (
    tester,
  ) async {
    await pumpApp(tester);
    await tapKey(tester, 'start-card-request');
    await tapKey(tester, 'offer-standard');
    await tapText(tester, 'Continue');
    await enter(tester, 'Full name', 'Ada Lovelace');
    await enter(tester, 'Monthly income', '2500');
    await tapText(tester, 'Continue');
    expect(find.text('Review terms'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Choose your card'), findsOneWidget);

    await tapKey(tester, 'offer-premium');
    await tapText(tester, 'Continue');
    expect(find.text('About you'), findsOneWidget);
    String textOf(String label) => tester
        .widget<TextField>(find.widgetWithText(TextField, label))
        .controller!
        .text;
    expect(textOf('Full name'), 'Ada Lovelace');
    expect(textOf('Monthly income'), '2500');
    // Prefilled and valid: Continue works without typing anything.
    await tapText(tester, 'Continue');
    expect(find.text('Employment'), findsOneWidget);
  });

  testWidgets('the backend can reject the personal data', (tester) async {
    final backend = await pumpApp(tester);
    await tapKey(tester, 'start-card-request');
    await tapKey(tester, 'offer-standard');
    await tapText(tester, 'Continue');

    await enter(tester, 'Full name', 'Ada Lovelace');
    // Zero passes the local rules and is rejected by the backend.
    await enter(tester, 'Monthly income', '0');
    await tapText(tester, 'Continue');
    expect(find.text('Income must be greater than zero.'), findsOneWidget);
    expect(find.text('About you'), findsOneWidget);
    expect(backend.historyOf('flow-1'), hasLength(2));

    // Editing the field clears the message and Continue works again.
    await enter(tester, 'Monthly income', '5000');
    expect(find.text('Income must be greater than zero.'), findsNothing);
    await tapText(tester, 'Continue');
    expect(find.text('Review terms'), findsOneWidget);
  });

  testWidgets('a failing call shows Retry and the retry succeeds', (
    tester,
  ) async {
    final backend = await pumpApp(tester);
    await tapKey(tester, 'start-card-request');
    await tapKey(tester, 'offer-standard');

    backend.failNextCall = true;
    await tapText(tester, 'Continue');
    expect(find.text('Could not reach the server. Try again.'), findsOneWidget);
    expect(find.text('Choose your card'), findsOneWidget);

    await tapText(tester, 'Retry');
    expect(find.text('About you'), findsOneWidget);
    expect(backend.callLog, ['start', 'submit', 'submit']);
  });

  testWidgets('the Continue button shows a spinner while the call runs', (
    tester,
  ) async {
    final backend = await pumpApp(tester);
    await tapKey(tester, 'start-card-request');
    await tapKey(tester, 'offer-standard');

    backend.latency = const Duration(milliseconds: 300);
    await tester.tap(find.text('Continue'));
    await tester.pump(const Duration(milliseconds: 50));
    final button = find.byType(FilledButton);
    expect(
      find.descendant(
        of: button,
        matching: find.byType(CircularProgressIndicator),
      ),
      findsOneWidget,
    );
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    // The offers are disabled too; nothing else blocks the screen.
    final tile = find.descendant(
      of: find.byKey(const Key('offer-standard')),
      matching: find.byType(ListTile),
    );
    expect(tester.widget<ListTile>(tile).enabled, isFalse);

    await tester.pumpAndSettle();
    expect(find.text('About you'), findsOneWidget);
    // Closing the route cancels the flow on the backend; do not leave a timer.
    backend.latency = Duration.zero;
  });

  testWidgets('leaving on the first step cancels the flow on the backend', (
    tester,
  ) async {
    final backend = await pumpApp(tester);
    await tapKey(tester, 'start-card-request');

    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Leave card request?'), findsOneWidget);
    await tapText(tester, 'Leave');

    expect(
      tester.widget<Text>(find.byKey(const Key('last-outcome'))).data,
      'Card request cancelled',
    );
    expect(backend.callLog, ['start', 'cancel']);
  });

  testWidgets('a failed start offers a retry', (tester) async {
    final backend = await pumpApp(tester);
    backend.failNextCall = true;
    await tapKey(tester, 'start-card-request');
    expect(find.textContaining('Could not start the request'), findsOneWidget);

    await tapText(tester, 'Retry');
    expect(find.text('Choose your card'), findsOneWidget);
  });
}
