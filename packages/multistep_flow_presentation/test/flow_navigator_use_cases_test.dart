import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';

import 'support.dart';

void main() {
  late TestFlow flow;
  late int backCalls;
  late int exits;

  /// Built only from the navigation use case and callbacks, never the flow.
  Widget app({
    FutureOr<void> Function()? onBack,
    bool withExit = false,
    WidgetBuilder? notStartedBuilder,
  }) {
    final goBack = GoBackInFlow<AnyTestStep>(flow);
    return MaterialApp(
      home: FlowNavigator<AnyTestStep>.useCases(
        navigation: ObserveFlowNavigation<AnyTestStep>(flow),
        onBack: onBack ??
            () async {
              backCalls++;
              await goBack();
            },
        stepBuilder: screenFor,
        onExit: withExit ? () => exits++ : null,
        notStartedBuilder: notStartedBuilder,
      ),
    );
  }

  Finder screen(String name) => find.text('screen $name');

  Future<void> startAt(WidgetTester tester, AnyStep step) async {
    await flow.start(step);
    await tester.pumpAndSettle();
  }

  Future<void> push(WidgetTester tester, AnyStep step) async {
    await goTo(flow, step);
    await tester.pumpAndSettle();
  }

  setUp(() {
    flow = TestFlow();
    backCalls = 0;
    exits = 0;
  });

  testWidgets('shows notStartedBuilder, then the first screen', (tester) async {
    await tester.pumpWidget(app(notStartedBuilder: (_) => const Text('idle')));
    expect(find.text('idle'), findsOneWidget);
    expect(find.byType(Scaffold), findsNothing);

    await startAt(tester, const StepA()(userInput: ''));

    expect(find.text('idle'), findsNothing);
    expect(screen('StepA'), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('shows the first screen of a flow that is already started',
      (tester) async {
    await flow.start(const StepA()(userInput: ''));
    await tester.pumpWidget(app());

    expect(screen('StepA'), findsOneWidget);
  });

  testWidgets('pushes a page for a new step', (tester) async {
    await tester.pumpWidget(app());
    await startAt(tester, const StepA()(userInput: ''));
    expect(pageCount(), 1);

    await push(tester, const StepB()(userInput: ''));

    expect(pageCount(), 2);
    expect(screen('StepB'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
  });

  testWidgets('the back button calls onBack and the stack follows the flow',
      (tester) async {
    await tester.pumpWidget(app());
    await startAt(tester, const StepA()(userInput: ''));
    await push(tester, const StepB()(userInput: ''));
    await push(tester, const StepC()(userInput: ''));
    expect(pageCount(), 3);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(backCalls, 1);
    expect(flow.state.currentStep.type, const StepB());
    expect(pageCount(), 2);
    expect(screen('StepB'), findsOneWidget);
  });

  testWidgets('a flow that refuses to go back brings the screen back',
      (tester) async {
    var calls = 0;
    await tester.pumpWidget(app(onBack: () async => calls++));
    await startAt(tester, const StepA()(userInput: ''));
    await push(tester, const StepB()(userInput: ''));

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(calls, 1);
    expect(pageCount(), 2);
    expect(screen('StepB'), findsOneWidget);
  });

  testWidgets('the system back goes one step back on a later step',
      (tester) async {
    await tester.pumpWidget(app(withExit: true));
    await startAt(tester, const StepA()(userInput: ''));
    await push(tester, const StepB()(userInput: ''));

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(backCalls, 1);
    expect(exits, 0);
    expect(flow.state.currentStep.type, const StepA());
  });

  testWidgets('onExit runs on the first step and onBack does not',
      (tester) async {
    await tester.pumpWidget(app(withExit: true));
    await startAt(tester, const StepA()(userInput: ''));

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(exits, 1);
    expect(backCalls, 0);
    expect(screen('StepA'), findsOneWidget);
  });

  testWidgets('onExit runs before the flow started', (tester) async {
    await tester.pumpWidget(app(withExit: true));

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(exits, 1);
  });

  testWidgets('the stack follows a flow that goes back on its own',
      (tester) async {
    await tester.pumpWidget(app());
    await startAt(tester, const StepA()(userInput: ''));
    await push(tester, const StepB()(userInput: ''));

    await GoBackInFlow<AnyTestStep>(flow)();
    await tester.pumpAndSettle();

    expect(pageCount(), 1);
    expect(screen('StepA'), findsOneWidget);
  });

  testWidgets('returns to the not started widget when the flow ends',
      (tester) async {
    await tester.pumpWidget(app(notStartedBuilder: (_) => const Text('idle')));
    await startAt(tester, const StepA()(userInput: ''));

    await flow.clear();
    await tester.pumpAndSettle();

    expect(find.text('idle'), findsOneWidget);
    expect(find.byType(Scaffold), findsNothing);
  });
}
