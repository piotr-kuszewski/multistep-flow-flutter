// Found on a real device: a system back on a later step must only go one step
// back; asking to leave the flow belongs to the first step alone.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';

import 'support.dart';

void main() {
  late TestFlow flow;
  late int exits;

  /// The flow hosted in a route pushed on top of a root route, like a
  /// go_router route hosting a flow.
  Future<void> pumpHosted(WidgetTester tester, {bool withOnExit = true}) async {
    flow = TestFlow();
    exits = 0;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => FlowNavigator<AnyTestStep>(
                flow: flow,
                stepBuilder: screenFor,
                onExit: withOnExit ? () => exits++ : null,
                notStartedBuilder: (_) => const Text('not started'),
              ),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> systemBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  testWidgets(
      'system back on a later step goes one step back and does not exit',
      (tester) async {
    await pumpHosted(tester);
    await flow.start(const StepA()(userInput: ''));
    await goTo(flow, const StepB()(userInput: ''));
    await goTo(flow, const StepC()(userInput: ''));
    await tester.pumpAndSettle();

    await systemBack(tester);
    expect(flow.state.history.length, 2);
    expect(find.text('screen StepB'), findsOneWidget);
    expect(exits, 0);

    await systemBack(tester);
    expect(flow.state.history.length, 1);
    expect(find.text('screen StepA'), findsOneWidget);
    expect(exits, 0);
  });

  testWidgets('system back on the first step calls onExit and stays',
      (tester) async {
    await pumpHosted(tester);
    await flow.start(const StepA()(userInput: ''));
    await tester.pumpAndSettle();

    await systemBack(tester);
    expect(exits, 1);
    expect(find.text('screen StepA'), findsOneWidget);
    expect(find.text('open'), findsNothing);
    expect(flow.state.history.length, 1);
  });

  testWidgets('system back before the flow started calls onExit',
      (tester) async {
    await pumpHosted(tester);
    expect(find.text('not started'), findsOneWidget);

    await systemBack(tester);
    expect(exits, 1);
    expect(find.text('not started'), findsOneWidget);
  });

  testWidgets('without onExit the first step lets the hosting route pop',
      (tester) async {
    await pumpHosted(tester, withOnExit: false);
    await flow.start(const StepA()(userInput: ''));
    await tester.pumpAndSettle();

    await systemBack(tester);
    expect(find.text('open'), findsOneWidget);
    expect(find.text('screen StepA'), findsNothing);
  });

  testWidgets('system back while an action runs neither goes back nor exits',
      (tester) async {
    await pumpHosted(tester);
    await flow.start(const StepA()(userInput: ''));
    await goTo(flow, const StepB()(userInput: ''));
    await tester.pumpAndSettle();

    final gate = Completer<void>();
    final running = flow.run((scope) => gate.future);
    await tester.pumpAndSettle();

    await systemBack(tester);
    expect(flow.state.history.length, 2);
    expect(find.text('screen StepB'), findsOneWidget);
    expect(exits, 0);

    gate.complete();
    await running;
    await tester.pumpAndSettle();
  });
}
