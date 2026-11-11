import 'dart:async';

import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  group('clear', () {
    test('given no action in progress, when clear is invoked, clear the flow',
        () async {
      final flow = TestFlow(historyEnabled: false);
      await flow.start(const First()());

      await flow.clear();

      expect(flow.stateOrNull, isNull);
      expect(flow.lifecycle, isA<FlowNotInitialized>());
      expect(flow.lifecycle.sessionId, isEmpty);
      expect(() => flow.state, throwsA(isA<IllegalFlowStateException>()));
    });

    test('clearing a flow that is not started does nothing', () async {
      final flow = TestFlow();
      final outcomes = <FlowOutcome>[];
      flow.outcomes.listen(outcomes.add);

      await flow.clear();
      await pumpEventQueue();

      expect(flow.lifecycle, isA<FlowNotInitialized>());
      expect(outcomes, isEmpty);
    });

    test(
        'given an action in progress, when clear is invoked outside of the action, cancel the action',
        () async {
      final flow = TestFlow(historyEnabled: false);
      final gate = Completer<void>();
      var lastActionTask = false;
      await flow.start(const First()());

      final result = flow.run((scope) async {
        await gate.future;
        scope.ensureActive(); // throws: the flow was cleared meanwhile
        lastActionTask = true;
      });
      final cleared = flow.clear();
      expect(flow.lifecycle, isA<FlowClearing>());
      expect(flow.state.isAnyOperationInProgress, isTrue);
      gate.complete();

      expect(await result, isA<ActionCancelled>());
      await cleared;
      expect(lastActionTask, isFalse);
      expect(flow.stateOrNull, isNull);
      expect(flow.lifecycle, isA<FlowNotInitialized>());
    });

    test('a cleared action cannot change the flow any more', () async {
      final flow = TestFlow();
      final gate = Completer<void>();
      Object? thrown;
      late Scope kept;
      await flow.start(const First()());

      final result = flow.run((scope) async {
        kept = scope;
        await gate.future;
        try {
          scope.setStep(const Second()());
        } catch (error) {
          thrown = error;
          rethrow;
        }
      });
      final cleared = flow.clear();
      gate.complete();

      expect(await result, isA<ActionCancelled>());
      await cleared;
      expect(thrown, isA<ActionCancelledException>());
      expect(kept.isActive, isFalse);
      expect(flow.stateOrNull, isNull);
    });

    test(
        'an action that does not touch its scope after the flow was cleared runs to its end but is reported cancelled',
        () async {
      final flow = TestFlow();
      final gate = Completer<void>();
      var lastActionTask = false;
      await flow.start(const First()());

      final result = flow.run((scope) async {
        await gate.future;
        lastActionTask = true;
      });
      final cleared = flow.clear();
      gate.complete();

      expect(await result, isA<ActionCancelled>());
      await cleared;
      expect(lastActionTask, isTrue);
      expect(flow.stateOrNull, isNull);
    });

    test(
        'given an action in progress, when clear is invoked inside the action being performed, the rest of the action is skipped',
        () async {
      final flow = TestFlow(historyEnabled: false);
      var lastActionTask = false;
      final outcomes = <FlowOutcome>[];
      flow.outcomes.listen(outcomes.add);
      await flow.start(const First()());
      final session = flow.lifecycle.sessionId;

      final result = await flow.run((scope) async {
        await flow.clear();
        lastActionTask = true;
      });
      await pumpEventQueue();

      expect(lastActionTask, isFalse);
      expect(result, completedWith(null));
      expect(flow.stateOrNull, isNull);
      expect(flow.lifecycle, isA<FlowNotInitialized>());
      expect(outcomes, hasLength(1));
      expect(outcomes.single, isA<FlowCancelled>());
      expect(outcomes.single.sessionId, session);
    });

    test(
        'clear invoked inside the action without await also skips the rest of the action',
        () async {
      final flow = TestFlow(historyEnabled: false);
      var lastActionTask = false;
      await flow.start(const First()());

      final result = await flow.run((scope) async {
        flow.clear(); // not awaited
        lastActionTask = true;
      });
      await pumpEventQueue();

      expect(lastActionTask, isFalse);
      expect(result, completedWith(null));
      expect(flow.stateOrNull, isNull);
    });

    test(
        'given a non-interruptible action is in progress, when clear is invoked, await action termination before clearing the flow',
        () async {
      final flow = TestFlow(historyEnabled: false);
      final gate = Completer<void>();
      await flow.start(const First()());

      final result = flow.run((scope) async => await gate.future);
      var clearCompleted = false;
      final cleared = flow.clear().then((_) => clearCompleted = true);
      await pumpEventQueue();

      expect(flow.lifecycle, isA<FlowClearing>());
      expect(clearCompleted, isFalse);
      expect(flow.stateOrNull, isNotNull);

      gate.complete();

      expect(await result, isA<ActionCancelled>());
      await cleared;
      expect(clearCompleted, isTrue);
      expect(flow.stateOrNull, isNull);
      expect(flow.lifecycle, isA<FlowNotInitialized>());
    });

    test('clear while the flow is already clearing completes after clearing',
        () async {
      final flow = TestFlow();
      final gate = Completer<void>();
      await flow.start(const First()());
      final result = flow.run((scope) async => await gate.future);

      final first = flow.clear();
      var secondCompleted = false;
      final second = flow.clear().then((_) => secondCompleted = true);
      await pumpEventQueue();
      expect(secondCompleted, isFalse);

      gate.complete();
      await Future.wait([first, second]);

      expect(await result, isA<ActionCancelled>());
      expect(secondCompleted, isTrue);
      expect(flow.stateOrNull, isNull);
    });

    test('the flow can be started again after it was cleared', () async {
      final flow = TestFlow();
      await flow.start(const First()());
      await flow.clear();

      await flow.start(const Second()());

      expect(flow.state.currentStep, const Second()());
    });

    test(
        'clearing publishes null on stateChanges and goes through FlowClearing',
        () async {
      final flow = TestFlow();
      final states = <FlowState<Family>?>[];
      final lifecycles = <FlowLifecycle>[];
      flow.stateChanges.listen(states.add);
      flow.lifecycleChanges.listen(lifecycles.add);
      await flow.start(const First()());
      await flow.clear();
      await pumpEventQueue();

      expect(states.first, isNull);
      expect(states.last, isNull);
      expect(states.whereType<FlowState<Family>>(), isNotEmpty);
      expect(lifecycles.first, isA<FlowNotInitialized>());
      expect(lifecycles.map((l) => l.runtimeType),
          [FlowNotInitialized, FlowStarted, FlowClearing, FlowNotInitialized]);
    });
  });
}
