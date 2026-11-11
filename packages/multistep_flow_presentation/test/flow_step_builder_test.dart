import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';

import 'support.dart';

Widget host(TestFlow flow, StepA type, List<String> log) => Directionality(
      textDirection: TextDirection.ltr,
      child: FlowStepBuilder<void, String, void>(
        flow: flow,
        type: type,
        builder: (context, step) {
          log.add(step.userInput);
          return Text('input: ${step.userInput}');
        },
      ),
    );

void main() {
  testWidgets('builds with the current step and rebuilds on input changes',
      (tester) async {
    final flow = TestFlow();
    await flow.start(const StepA()(userInput: 'one'));
    final log = <String>[];
    await tester.pumpWidget(host(flow, const StepA(), log));
    expect(find.text('input: one'), findsOneWidget);

    flow.updateUserInput(const StepA(), (_) => 'two');
    await tester.pumpAndSettle();
    expect(find.text('input: two'), findsOneWidget);
    expect(log, ['one', 'two']);
  });

  testWidgets('keeps the last seen version after the flow moved on',
      (tester) async {
    final flow = TestFlow();
    await flow.start(const StepA()(userInput: 'one'));
    await tester.pumpWidget(host(flow, const StepA(), []));
    flow.updateUserInput(const StepA(), (_) => 'two');
    await tester.pumpAndSettle();

    await goTo(flow, const StepB()(userInput: ''));
    await tester.pumpAndSettle();
    expect(flow.state.currentType, const StepB());
    expect(find.text('input: two'), findsOneWidget);

    // Input changes of the other step do not affect it.
    flow.updateUserInput(const StepB(), (_) => 'b');
    await tester.pumpAndSettle();
    expect(find.text('input: two'), findsOneWidget);
  });

  testWidgets('shows nothing if the step was never current', (tester) async {
    final flow = TestFlow();
    await tester.pumpWidget(host(flow, const StepA(), []));
    expect(find.byType(Text), findsNothing);

    await flow.start(const StepB()(userInput: ''));
    await tester.pumpAndSettle();
    expect(find.byType(Text), findsNothing);
  });

  testWidgets('shows the step once it becomes current later', (tester) async {
    final flow = TestFlow();
    await flow.start(const StepB()(userInput: ''));
    await tester.pumpWidget(host(flow, const StepA(), []));
    expect(find.byType(Text), findsNothing);

    await goTo(flow, const StepA()(userInput: 'late'));
    await tester.pumpAndSettle();
    expect(find.text('input: late'), findsOneWidget);
  });
}
