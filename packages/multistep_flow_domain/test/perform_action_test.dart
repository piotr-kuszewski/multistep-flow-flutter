import 'dart:async';

import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

class _RecordingAction extends FlowAction<Family> {
  _RecordingAction(this.log, this.name, {this.body, this.steps});

  final List<String> log;
  final String name;
  final FutureOr<void> Function(Scope scope)? body;
  final Set<AnyStepType>? steps;

  @override
  Set<AnyStepType>? get supportedSteps => steps;

  @override
  Future<void> perform(Scope scope) async {
    log.add('$name:start');
    await body?.call(scope);
    log.add('$name:end');
  }

  @override
  String toString() => name;
}

void main() {
  late TestFlow flow;

  setUp(() {
    flow = TestFlow(historyEnabled: false);
  });

  group('perform', () {
    test(
        'when an action is in progress, FlowState.isAnyOperationInProgress is true and currentAction is the action',
        () async {
      final gate = Completer<void>();
      final action =
          FlowAction<Family>.inline((scope) => gate.future, name: 'Waiting');
      await flow.start(const First()());
      expect(flow.state.isAnyOperationInProgress, isFalse);
      expect(flow.state.currentAction, isNull);

      final result = flow.perform(action);
      expect(flow.state.isAnyOperationInProgress, isTrue);
      expect(flow.state.currentAction, same(action));

      gate.complete();
      expect(await result, isA<ActionCompleted>());

      expect(flow.state.isAnyOperationInProgress, isFalse);
      expect(flow.state.currentAction, isNull);
    });

    test(
        'given action throws error other than ActionFailure, perform throws NotActionErrorException and the flow is not left in progress',
        () async {
      await flow.start(const First()());
      final error = StateError('Action Error');

      await expectLater(
        flow.run((scope) async => throw error, name: 'Broken'),
        throwsA(isA<NotActionErrorException>()
            .having((e) => e.error, 'error', same(error))
            .having((e) => e.action.toString(), 'action', 'Broken')),
      );

      expect(flow.state.isAnyOperationInProgress, isFalse);
      expect(flow.state.error, isNull);
      // The flow accepts the next action.
      expect(await flow.run((scope) async {}), isA<ActionCompleted>());
    });

    test('an action that throws synchronously is handled the same way',
        () async {
      await flow.start(const First()());

      await expectLater(
        flow.perform(
            FlowAction<Family>.inline((scope) => throw ArgumentError('x'))),
        throwsA(isA<NotActionErrorException>()),
      );

      expect(flow.state.isAnyOperationInProgress, isFalse);
    });

    test(
        'NotActionErrorException is thrown even when the action had changed the flow',
        () async {
      await flow.start(const First()());

      await expectLater(
        flow.run((scope) async {
          scope.setStep(const Second()());
          throw StateError('after change');
        }),
        throwsA(isA<NotActionErrorException>()),
      );

      expect(flow.state.currentStep, const Second()());
      expect(flow.state.isAnyOperationInProgress, isFalse);
    });

    test(
        'given action sets new step, when perform is invoked, the result is ActionCompleted(new step)',
        () async {
      final step2 = const Second()();
      await flow.start(const First()());

      final result = await flow.run((scope) async => scope.setStep(step2));

      expect(result, completedWith(step2));
      expect(result.isCompleted, isTrue);
      expect(flow.state.currentStep, step2);
    });

    test('an action that changes nothing completes with the current step',
        () async {
      final step = const First()();
      await flow.start(step);

      expect(await flow.run((scope) async {}), completedWith(step));
    });

    test(
        'given flow is clearing, when perform is invoked, the result is ActionRejected(flowNotStarted)',
        () async {
      final gate = Completer<void>();
      await flow.start(const First()());
      final first = flow.run((scope) async => await gate.future);
      final cleared = flow.clear();
      expect(flow.lifecycle, isA<FlowClearing>());
      var ran = false;

      final result = await flow.run((scope) async => ran = true);
      gate.complete();

      expect(result, rejectedWith(RejectionReason.flowNotStarted));
      expect(ran, isFalse);
      expect(await first, isA<ActionCancelled>());
      await cleared;
    });

    test(
        'given flow is not started, when perform is invoked, the result is ActionRejected(flowNotStarted)',
        () async {
      var ran = false;

      final result = await flow.run((scope) async => ran = true);

      expect(result, rejectedWith(RejectionReason.flowNotStarted));
      expect(ran, isFalse);
      expect(flow.stateOrNull, isNull);
    });

    test(
        'given action fails with ActionFailure, error is written into flow state and result is ActionFailed',
        () async {
      await flow.start(const First()());
      final cause = Exception('some error');
      final action = FlowAction<Family>.inline(
          (scope) async => scope.fail(cause),
          name: 'Failing');

      final result = await flow.perform(action, transactionId: 'tx-1');

      expect(result, isA<ActionFailed>());
      final error = (result as ActionFailed).error;
      expect(error.error, same(cause));
      expect(error.action, same(action));
      expect(error.transactionId, 'tx-1');
      expect(error.retryAllowed, isTrue);
      expect(error.stackTrace, isNotNull);
      expect(flow.state.error, same(error));
      expect(flow.state.isAnyOperationInProgress, isFalse);
    });

    test('scope.fail can forbid a retry and carries the given stack trace',
        () async {
      await flow.start(const First()());
      final trace = StackTrace.current;

      final result = await flow.run((scope) async =>
          scope.fail('nope', stackTrace: trace, retryAllowed: false));

      final error = (result as ActionFailed).error;
      expect(error.retryAllowed, isFalse);
      expect(error.stackTrace, same(trace));
      expect(flow.state.error, error);
    });

    test('throwing an ActionFailure directly is the same as scope.fail',
        () async {
      await flow.start(const First()());

      final result = await flow.run((scope) async {
        throw const ActionFailure('direct', retryAllowed: false);
      });

      expect((result as ActionFailed).error.error, 'direct');
      expect(result.error.retryAllowed, isFalse);
    });

    test('changes made before the action failed are kept', () async {
      await flow.start(const First()());

      await flow.run((scope) async {
        scope.setStep(const Second()());
        scope.fail('late');
      });

      expect(flow.state.currentStep, const Second()());
      expect(flow.state.error, isNotNull);
    });

    test(
        'given another action has not ended, when perform is invoked, the result is ActionRejected(anotherActionInProgress)',
        () async {
      final gate = Completer<void>();
      var secondRan = false;
      await flow.start(const First()());

      final first = flow.run((scope) async => await gate.future);
      final second = await flow.run((scope) async => secondRan = true);
      gate.complete();

      expect(second, rejectedWith(RejectionReason.anotherActionInProgress));
      expect(secondRan, isFalse);
      expect(flow.state.error, isNull);
      expect(await first, isA<ActionCompleted>());
      expect(flow.state.isAnyOperationInProgress, isFalse);
    });

    test(
        'given inside an action, when perform is invoked on the same flow, the nested action is rejected',
        () async {
      await flow.start(const First()());
      ActionResult? nested;

      final result = await flow.run((scope) async {
        nested = await flow.run((scope) async {});
      });

      expect(result, isA<ActionCompleted>());
      expect(nested, rejectedWith(RejectionReason.anotherActionInProgress));
    });

    test(
        'given inside an action, when an action is performed on an unrelated flow, the current action waits until it completes',
        () async {
      final unrelated = ForeignFlow();
      await flow.start(const First()());
      await unrelated.start(const Foreign()());
      final gate = Completer<void>();
      final log = <String>[];

      final result = flow.run((scope) async {
        log.add('outer:start');
        final inner = await unrelated.run((_) async {
          log.add('inner:start');
          await gate.future;
          log.add('inner:end');
        });
        expect(inner, isA<ActionCompleted>());
        log.add('outer:end');
      });
      await pumpEventQueue();

      expect(log, ['outer:start', 'inner:start']);
      expect(unrelated.state.isAnyOperationInProgress, isTrue);
      expect(flow.state.isAnyOperationInProgress, isTrue);

      gate.complete();
      expect(await result, isA<ActionCompleted>());

      expect(log, ['outer:start', 'inner:start', 'inner:end', 'outer:end']);
    });

    test(
        'the transaction id is available in the action and generated when omitted',
        () async {
      await flow.start(const First()());
      final ids = <String>[];

      await flow.run((scope) async => ids.add(scope.transactionId),
          transactionId: 'my-tx');
      await flow.run((scope) async => ids.add(scope.transactionId));
      await flow.run((scope) async => ids.add(scope.transactionId));

      expect(ids.first, 'my-tx');
      expect(ids[1], isNotEmpty);
      expect(ids[2], isNotEmpty);
      expect(ids[1], isNot(ids[2]));
    });

    test('scope exposes the flow and its current state', () async {
      await flow.start(const First()());

      await flow.run((scope) async {
        expect(scope.flow, same(flow));
        expect(scope.state, same(flow.state));
        expect(scope.isActive, isTrue);
        scope.setStep(const Second()());
        expect(scope.state.currentStep, const Second()());
      });
    });

    test('FlowAction.inline uses its name as description', () {
      expect(FlowAction<Family>.inline((_) async {}, name: 'Pay').toString(),
          'Pay');
      expect(
          FlowAction<Family>.inline((_) async {}).toString(), 'InlineAction');
    });
  });

  group('supportedSteps', () {
    test(
        'an action is rejected with stepNotSupported when the current step is of another type',
        () async {
      final log = <String>[];
      await flow.start(const First()());
      final action = _RecordingAction(log, 'confirm', steps: {const Second()});

      final result = await flow.perform(action);

      expect(result, rejectedWith(RejectionReason.stepNotSupported));
      expect(log, isEmpty);
      expect(flow.state.isAnyOperationInProgress, isFalse);
      expect(flow.state.error, isNull);
    });

    test('an action runs when the current step is one of the supported types',
        () async {
      final log = <String>[];
      await flow.start(const Second()());
      final action = _RecordingAction(log, 'confirm',
          steps: {const First(), const Second()});

      final result = await flow.perform(action);

      expect(result, isA<ActionCompleted>());
      expect(log, ['confirm:start', 'confirm:end']);
    });

    test('an action without supportedSteps runs on any step', () async {
      final log = <String>[];
      await flow.start(const Fourth()());

      expect(await flow.perform(_RecordingAction(log, 'any')),
          isA<ActionCompleted>());
    });

    test('inline actions can declare supported steps', () async {
      await flow.start(const First()());
      final action = FlowAction<Family>.inline((scope) async {},
          supportedSteps: {const Second()});

      expect(await flow.perform(action),
          rejectedWith(RejectionReason.stepNotSupported));
    });

    test('a late action is rejected after the step changed', () async {
      await flow.start(const First()());
      final action = _RecordingAction([], 'onFirst', steps: {const First()});
      expect(await flow.perform(action), isA<ActionCompleted>());
      await inAction(flow, (scope) => scope.setStep(const Second()()));

      expect(await flow.perform(action),
          rejectedWith(RejectionReason.stepNotSupported));
    });
  });

  group('performChild', () {
    test(
        'given inside the action scope, when performChild is invoked, the child is performed immediately',
        () async {
      await flow.start(const First()());
      final log = <String>[];
      final child = _RecordingAction(log, 'child');
      final parent = _RecordingAction(log, 'parent', body: (scope) async {
        await scope.performChild(child);
        log.add('parent:afterChild');
      });

      final result = await flow.perform(parent);

      expect(result, isA<ActionCompleted>());
      expect(log, [
        'parent:start',
        'child:start',
        'child:end',
        'parent:afterChild',
        'parent:end',
      ]);
    });

    test('the child shares the scope and the transaction id of the parent',
        () async {
      await flow.start(const First()());
      Scope? childScope;
      final child = FlowAction<Family>.inline((scope) async {
        childScope = scope;
      });

      late Scope parentScope;
      await flow.run((scope) async {
        parentScope = scope;
        await scope.performChild(child);
      }, transactionId: 'tx-parent');

      expect(childScope, same(parentScope));
      expect(childScope!.transactionId, 'tx-parent');
    });

    test('a child can change the flow', () async {
      await flow.start(const First()());
      final child = FlowAction<Family>.inline(
          (scope) async => scope.setStep(const Second()()));

      final result = await flow.run((scope) => scope.performChild(child));

      expect(result, completedWith(const Second()()));
    });

    test('a child failure fails the parent action', () async {
      await flow.start(const First()());
      final child = FlowAction<Family>.inline(
          (scope) async => scope.fail('child failed'));
      var afterChild = false;

      final result = await flow.run((scope) async {
        await scope.performChild(child);
        afterChild = true;
      });

      expect(result, isA<ActionFailed>());
      expect((result as ActionFailed).error.error, 'child failed');
      expect(afterChild, isFalse);
    });

    test(
        'a child that does not support the current step throws IllegalFlowException',
        () async {
      await flow.start(const First()());
      final ran = <String>[];
      final child = _RecordingAction(ran, 'child', steps: {const Second()});

      final thrown =
          await thrownInAction(flow, (scope) => scope.performChild(child));

      expect(thrown, isA<IllegalFlowException>());
      expect(ran, isEmpty);
    });

    test('a child that supports the current step runs', () async {
      await flow.start(const Second()());
      final ran = <String>[];
      final child = _RecordingAction(ran, 'child', steps: {const Second()});

      await inAction(flow, (scope) => scope.performChild(child));

      expect(ran, ['child:start', 'child:end']);
    });
  });

  group('step family', () {
    test('setStep with a step of another family throws IllegalFlowException',
        () async {
      await flow.start(const First()());

      final thrown = await thrownInAction(
          flow, (scope) => scope.setStep(const Foreign()()));

      expect(thrown, isA<IllegalFlowException>());
      expect(flow.state.currentStep, const First()());
    });

    test('restart with a step of another family throws IllegalFlowException',
        () async {
      await flow.start(const First()());

      final thrown = await thrownInAction(
          flow, (scope) => scope.restart(const Foreign()()));

      expect(thrown, isA<IllegalFlowException>());
      expect(flow.state.currentStep, const First()());
    });

    test('setHistory with a step of another family throws IllegalFlowException',
        () async {
      await flow.start(const First()());

      final thrown = await thrownInAction(
          flow, (scope) => scope.setHistory(<AnyStep>[const Foreign()()]));

      expect(thrown, isA<IllegalFlowException>());
    });

    test(
        'an uncaught IllegalFlowException in an action surfaces as NotActionErrorException',
        () async {
      await flow.start(const First()());

      await expectLater(
        flow.run((scope) async => scope.setStep(const Foreign()())),
        throwsA(isA<NotActionErrorException>()
            .having((e) => e.error, 'error', isA<IllegalFlowException>())),
      );
      expect(flow.state.isAnyOperationInProgress, isFalse);
    });
  });

  group('scope validity', () {
    test(
        'a scope used after its action finished throws ActionCancelledException',
        () async {
      await flow.start(const First()());
      late Scope kept;
      await flow.run((scope) async => kept = scope);

      expect(kept.isActive, isFalse);
      expect(
          () => kept.ensureActive(), throwsA(isA<ActionCancelledException>()));
      expect(() => kept.setStep(const Second()()),
          throwsA(isA<ActionCancelledException>()));
      expect(() => kept.state, throwsA(isA<ActionCancelledException>()));
      expect(() => kept.goBack(), throwsA(isA<ActionCancelledException>()));
      expect(() => kept.goBackTo(const First()),
          throwsA(isA<ActionCancelledException>()));
      expect(() => kept.goBackToStep(const First()()),
          throwsA(isA<ActionCancelledException>()));
      expect(() => kept.restart(const First()()),
          throwsA(isA<ActionCancelledException>()));
      expect(() => kept.setHistory(<AnyStep>[const First()()]),
          throwsA(isA<ActionCancelledException>()));
      expect(() => kept.end(), throwsA(isA<ActionCancelledException>()));
      expect(flow.state.currentStep, const First()());
    });

    test(
        'a scope used after the flow was cleared throws ActionCancelledException',
        () async {
      await flow.start(const First()());
      final gate = Completer<void>();
      late Scope kept;
      final result = flow.run((scope) async {
        kept = scope;
        await gate.future;
      });
      final cleared = flow.clear();

      expect(kept.isActive, isFalse);
      expect(() => kept.setStep(const Second()()),
          throwsA(isA<ActionCancelledException>()));

      gate.complete();
      expect(await result, isA<ActionCancelled>());
      await cleared;
    });

    test(
        'an action that lets ActionCancelledException propagate is reported as cancelled',
        () async {
      await flow.start(const First()());
      final gate = Completer<void>();

      final result = flow.run((scope) async {
        await gate.future;
        scope.ensureActive();
      });
      final cleared = flow.clear();
      gate.complete();

      expect(await result, isA<ActionCancelled>());
      await cleared;
      expect(flow.stateOrNull, isNull);
    });

    test(
        'a failure reported after the flow was cleared is discarded as cancellation',
        () async {
      await flow.start(const First()());
      final gate = Completer<void>();

      final result = flow.run((scope) async {
        await gate.future;
        scope.fail('too late');
      });
      final cleared = flow.clear();
      gate.complete();

      expect(await result, isA<ActionCancelled>());
      await cleared;
      expect(flow.stateOrNull, isNull);
    });
  });
}
