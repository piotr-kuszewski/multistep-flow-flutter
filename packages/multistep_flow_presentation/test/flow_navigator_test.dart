import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';

import 'support.dart';

Widget app(
  TestFlow flow, {
  CountingObserver? observer,
  FutureOr<void> Function()? onBack,
  FlowPageBuilder<AnyTestStep>? pageBuilder,
  WidgetBuilder? notStartedBuilder,
}) =>
    MaterialApp(
      home: FlowNavigator<AnyTestStep>(
        flow: flow,
        stepBuilder: screenFor,
        onBack: onBack,
        pageBuilder: pageBuilder,
        notStartedBuilder: notStartedBuilder,
        observers: [if (observer != null) observer],
      ),
    );

Finder screen(String name) => find.text('screen $name');

Future<void> startAt(WidgetTester tester, TestFlow flow, AnyStep step) async {
  await flow.start(step);
  await tester.pumpAndSettle();
}

Future<void> push(WidgetTester tester, TestFlow flow, AnyStep step) async {
  await goTo(flow, step);
  await tester.pumpAndSettle();
}

Future<void> abc(WidgetTester tester, TestFlow flow) async {
  await startAt(tester, flow, const StepA()(userInput: ''));
  await push(tester, flow, const StepB()(userInput: ''));
  await push(tester, flow, const StepC()(userInput: ''));
}

void main() {
  testWidgets('not started flow shows notStartedBuilder, then first step',
      (tester) async {
    final flow = TestFlow();
    await tester.pumpWidget(app(
      flow,
      notStartedBuilder: (_) => const Text('not started'),
    ));
    expect(find.text('not started'), findsOneWidget);
    expect(find.byType(Scaffold), findsNothing);

    await startAt(tester, flow, const StepA()(userInput: ''));
    expect(find.text('not started'), findsNothing);
    expect(screen('StepA'), findsOneWidget);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('default not started widget is an empty box', (tester) async {
    final flow = TestFlow();
    await tester.pumpWidget(app(flow));
    expect(find.byType(SizedBox), findsOneWidget);
    expect(find.byType(Scaffold), findsNothing);
    expect(find.byType(Navigator).evaluate().length, 1); // only the root one
  });

  testWidgets('setStep to a new type pushes a page; history of 3 = 3 pages',
      (tester) async {
    final flow = TestFlow();
    final observer = CountingObserver();
    await tester.pumpWidget(app(flow, observer: observer));
    await startAt(tester, flow, const StepA()(userInput: ''));
    expect(pageCount(), 1);
    final pushesAfterStart = observer.pushes;

    await push(tester, flow, const StepB()(userInput: ''));
    expect(screen('StepB'), findsOneWidget);
    expect(find.byType(BackButton), findsOneWidget);
    expect(observer.pushes, pushesAfterStart + 1);
    expect(pageCount(), 2);

    await push(tester, flow, const StepC()(userInput: ''));
    expect(screen('StepC'), findsOneWidget);
    expect(pageCount(), 3);
    expect(observer.pushes, pushesAfterStart + 2);
    expect(observer.pops, 0);
    expect(observer.removes, 0);
    // Lower screens stay mounted but are not visible.
    expect(screen('StepA'), findsNothing);
    expect(screen('StepA').hitTestable(), findsNothing);
    expect(find.text('screen StepA', skipOffstage: false), findsOneWidget);
  });

  testWidgets('user input updates and same-type setStep do not touch routes',
      (tester) async {
    final flow = TestFlow();
    final observer = CountingObserver();
    await tester.pumpWidget(app(flow, observer: observer));
    await abc(tester, flow);
    final total = observer.total;

    flow.updateUserInput(const StepC(), (_) => 'typed');
    await tester.pumpAndSettle();
    expect(observer.total, total);
    expect(pageCount(), 3);
    expect(screen('StepC'), findsOneWidget);

    await push(tester, flow, const StepC()(userInput: 'other'));
    expect(observer.total, total);
    expect(pageCount(), 3);
    expect(flow.state.history.length, 3);
    expect(screen('StepC'), findsOneWidget);
  });

  testWidgets('back button with default onBack goes back in the flow',
      (tester) async {
    final flow = TestFlow();
    await tester.pumpWidget(app(flow));
    await abc(tester, flow);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(flow.state.history.length, 2);
    expect(flow.state.currentType, const StepB());
    expect(screen('StepB'), findsOneWidget);
    expect(pageCount(), 2);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(flow.state.history.length, 1);
    expect(screen('StepA'), findsOneWidget);
    expect(pageCount(), 1);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('system back goes back one step on step 2+', (tester) async {
    final flow = TestFlow();
    await tester.pumpWidget(app(flow));
    await abc(tester, flow);

    final handled = await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(handled, isTrue);
    expect(flow.state.history.length, 2);
    expect(screen('StepB'), findsOneWidget);
    expect(pageCount(), 2);
  });

  testWidgets('system back on the first step reaches the enclosing navigator',
      (tester) async {
    final flow = TestFlow();
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => FlowNavigator<AnyTestStep>(
                flow: flow,
                stepBuilder: screenFor,
              ),
            )),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await flow.start(const StepA()(userInput: ''));
    await tester.pumpAndSettle();
    expect(screen('StepA'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(screen('StepA'), findsNothing);
    expect(find.text('open'), findsOneWidget);
    expect(flow.state.history.length, 1);
  });

  testWidgets(
      'system back on step 2 stays inside the flow, not the outer route',
      (tester) async {
    final flow = TestFlow();
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => FlowNavigator<AnyTestStep>(
                flow: flow,
                stepBuilder: screenFor,
              ),
            )),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await startAt(tester, flow, const StepA()(userInput: ''));
    await push(tester, flow, const StepB()(userInput: ''));

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(screen('StepA'), findsOneWidget);
    expect(find.text('open'), findsNothing);
    expect(flow.state.history.length, 1);
  });

  testWidgets('custom onBack replaces the default', (tester) async {
    final flow = TestFlow();
    var calls = 0;
    await tester.pumpWidget(app(flow, onBack: () async {
      calls++;
      await flow.run((scope) async => scope.goBackTo(const StepA()));
    }));
    await abc(tester, flow);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(calls, 1);
    // Default would have gone back one step only; ours went back to A.
    expect(flow.state.history.length, 1);
    expect(screen('StepA'), findsOneWidget);
    expect(pageCount(), 1);
  });

  testWidgets('onBack that does nothing: popped screen comes back',
      (tester) async {
    final flow = TestFlow();
    var calls = 0;
    final observer = CountingObserver();
    await tester.pumpWidget(app(flow, observer: observer, onBack: () {
      calls++;
    }));
    await abc(tester, flow);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(flow.state.history.length, 3);
    expect(flow.state.currentType, const StepC());
    expect(screen('StepC'), findsOneWidget);
    expect(pageCount(), 3);
    expect(observer.pops, 1);
    expect(observer.pushes, 3 + 1); // A, B, C and the restored C
  });

  testWidgets('no pop and no onBack while an action is in progress',
      (tester) async {
    final flow = TestFlow();
    var calls = 0;
    final observer = CountingObserver();
    await tester.pumpWidget(app(flow, observer: observer, onBack: () async {
      calls++;
      await flow.run((scope) async {
        if (scope.state.canGoBack) scope.goBack();
      });
    }));
    await abc(tester, flow);

    final gate = Completer<void>();
    final running = flow.run((scope) async => gate.future);
    await tester.pumpAndSettle();
    expect(flow.state.isAnyOperationInProgress, isTrue);
    final total = observer.total;

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(observer.total, total);
    expect(screen('StepC'), findsOneWidget);
    expect(flow.state.history.length, 3);

    gate.complete();
    await running;
    await tester.pumpAndSettle();

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(flow.state.history.length, 2);
    expect(screen('StepB'), findsOneWidget);

    // System back works again as well.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(screen('StepA'), findsOneWidget);
  });

  testWidgets('flow going back by itself pops pages without calling onBack',
      (tester) async {
    final flow = TestFlow();
    var calls = 0;
    await tester.pumpWidget(app(flow, onBack: () => calls++));
    await abc(tester, flow);
    await push(tester, flow, const StepD()(userInput: ''));
    expect(pageCount(), 4);

    await flow.run((scope) async => scope.goBack());
    await tester.pumpAndSettle();
    expect(screen('StepC'), findsOneWidget);
    expect(pageCount(), 3);

    await flow.run((scope) async => scope.goBackTo(const StepA()));
    await tester.pumpAndSettle();
    expect(screen('StepA'), findsOneWidget);
    expect(pageCount(), 1);
    expect(calls, 0);
    expect(flow.state.history.length, 1);
  });

  testWidgets('setHistory rebuilds the stack to match', (tester) async {
    final flow = TestFlow();
    await tester.pumpWidget(app(flow));
    await abc(tester, flow);

    await flow.run((scope) async => scope.setHistory([
          const StepA()(userInput: ''),
          const StepD()(userInput: ''),
        ]));
    await tester.pumpAndSettle();
    expect(screen('StepD'), findsOneWidget);
    expect(
        screen(
          'StepC',
        ),
        findsNothing);
    expect(pageCount(), 2);
    expect(find.text('screen StepB', skipOffstage: false), findsNothing);
    expect(find.text('screen StepA', skipOffstage: false), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(screen('StepA'), findsOneWidget);
    expect(flow.state.history.length, 1);

    await flow.run((scope) async => scope.setHistory([
          const StepB()(userInput: ''),
          const StepC()(userInput: ''),
          const StepD()(userInput: ''),
        ]));
    await tester.pumpAndSettle();
    expect(screen('StepD'), findsOneWidget);
    expect(pageCount(), 3);
    expect(find.text('screen StepA', skipOffstage: false), findsNothing);
  });

  testWidgets('clear shows notStartedBuilder; restart works', (tester) async {
    final flow = TestFlow();
    await tester.pumpWidget(app(
      flow,
      notStartedBuilder: (_) => const Text('not started'),
    ));
    await abc(tester, flow);

    await flow.clear();
    await tester.pumpAndSettle();
    expect(find.text('not started'), findsOneWidget);
    expect(find.byType(Scaffold, skipOffstage: false), findsNothing);

    await startAt(tester, flow, const StepB()(userInput: ''));
    expect(find.text('not started'), findsNothing);
    expect(screen('StepB'), findsOneWidget);
    expect(pageCount(), 1);
    expect(find.byType(BackButton), findsNothing);
  });

  testWidgets('historyEnabled: false shows one page that follows the step',
      (tester) async {
    final flow = TestFlow(historyEnabled: false);
    await tester.pumpWidget(app(flow));
    await startAt(tester, flow, const StepA()(userInput: ''));
    expect(screen('StepA'), findsOneWidget);
    expect(pageCount(), 1);

    await push(tester, flow, const StepB()(userInput: ''));
    expect(screen('StepB'), findsOneWidget);
    expect(
        screen(
          'StepA',
        ),
        findsNothing);
    expect(pageCount(), 1);
    expect(find.byType(BackButton), findsNothing);

    await push(tester, flow, const StepC()(userInput: ''));
    expect(screen('StepC'), findsOneWidget);
    expect(pageCount(), 1);
  });

  testWidgets('custom pageBuilder is used and gets canPop=false while busy',
      (tester) async {
    final flow = TestFlow();
    final observer = CountingObserver();
    final canPops = <bool>[];
    await tester.pumpWidget(app(
      flow,
      observer: observer,
      pageBuilder: (context, type, key, canPop, child) {
        canPops.add(canPop);
        return MaterialPage<Object?>(
          key: key,
          name: 'custom-${type.name}',
          canPop: canPop,
          child: child,
        );
      },
    ));
    await startAt(tester, flow, const StepA()(userInput: ''));
    await push(tester, flow, const StepB()(userInput: ''));
    expect(observer.events, contains('push custom-StepA'));
    expect(observer.events, contains('push custom-StepB'));
    expect(canPops, isNotEmpty);
    expect(canPops.every((v) => v), isTrue);

    canPops.clear();
    final gate = Completer<void>();
    final running = flow.run((scope) async => gate.future);
    await tester.pumpAndSettle();
    expect(canPops, isNotEmpty);
    expect(canPops.last, isFalse);

    canPops.clear();
    gate.complete();
    await running;
    await tester.pumpAndSettle();
    expect(canPops.last, isTrue);
  });
}
