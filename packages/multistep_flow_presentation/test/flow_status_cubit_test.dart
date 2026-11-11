import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';

import 'support.dart';

void main() {
  late TestFlow flow;
  late FlowStatusCubit cubit;

  setUp(() {
    flow = TestFlow();
    cubit = FlowStatusCubit(flow);
  });

  tearDown(() => cubit.close());

  Future<ActionResult> failOnce({bool retryAllowed = true}) =>
      flow.run((scope) async => scope.fail('boom', retryAllowed: retryAllowed));

  test('initially the flow is not started', () {
    expect(cubit.state.isStarted, isFalse);
    expect(cubit.state.isBusy, isFalse);
    expect(cubit.state.error, isNull);
    expect(cubit.state.outcome, isNull);
  });

  test('isStarted follows the flow', () async {
    await flow.start(const StepA()(userInput: ''));
    await pumpEventQueue();
    expect(cubit.state.isStarted, isTrue);

    await flow.clear();
    await pumpEventQueue();
    expect(cubit.state.isStarted, isFalse);
  });

  test('a cubit created for a started flow starts started', () async {
    await flow.start(const StepA()(userInput: ''));

    final late = FlowStatusCubit(flow);
    addTearDown(late.close);

    expect(late.state.isStarted, isTrue);
  });

  test('isBusy is true during an action and false afterwards', () async {
    await flow.start(const StepA()(userInput: ''));
    final gate = Completer<void>();

    final running = flow.run((scope) => gate.future);
    await pumpEventQueue();
    expect(cubit.state.isBusy, isTrue);

    gate.complete();
    await running;
    await pumpEventQueue();
    expect(cubit.state.isBusy, isFalse);
  });

  test('error mirrors the flow error', () async {
    await flow.start(const StepA()(userInput: ''));

    final result = await failOnce();
    await pumpEventQueue();

    expect(result, isA<ActionFailed>());
    expect(cubit.state.error, isNotNull);
    expect(cubit.state.error, same(flow.state.error));
    expect(cubit.state.error!.error, 'boom');
    expect(cubit.state.isBusy, isFalse);
  });

  group('outcome', () {
    test('is FlowCompleted with the result when an action ends the flow',
        () async {
      await flow.start(const StepA()(userInput: ''));

      await flow.run((scope) async => scope.end('done'));
      await pumpEventQueue();

      expect(cubit.state.isStarted, isFalse);
      final outcome = cubit.state.outcome;
      expect(outcome, isA<FlowCompleted>());
      expect((outcome as FlowCompleted).result, 'done');
    });

    test('is FlowCancelled when the flow is cleared', () async {
      await flow.start(const StepA()(userInput: ''));

      await flow.clear();
      await pumpEventQueue();

      expect(cubit.state.isStarted, isFalse);
      expect(cubit.state.outcome, isA<FlowCancelled>());
    });

    test('stays until the flow starts again, then resets', () async {
      await flow.start(const StepA()(userInput: ''));
      await flow.run((scope) async => scope.end('done'));
      await pumpEventQueue();
      expect(cubit.state.outcome, isNotNull);

      await flow.start(const StepA()(userInput: ''));
      await pumpEventQueue();

      expect(cubit.state.isStarted, isTrue);
      expect(cubit.state.outcome, isNull);
    });

    test('belongs to the session that ended', () async {
      await flow.start(const StepA()(userInput: ''));
      final sessionId = flow.state.lifecycle.sessionId;

      await flow.run((scope) async => scope.end());
      await pumpEventQueue();

      expect(cubit.state.outcome!.sessionId, sessionId);
    });

    test('a second run produces its own outcome', () async {
      await flow.start(const StepA()(userInput: ''));
      await flow.run((scope) async => scope.end('first'));
      await pumpEventQueue();
      await flow.start(const StepA()(userInput: ''));
      await flow.clear();
      await pumpEventQueue();

      expect(cubit.state.outcome, isA<FlowCancelled>());
    });
  });

  group('retry', () {
    test('runs the failed action again with the same transaction id', () async {
      await flow.start(const StepA()(userInput: ''));
      final transactionIds = <String>[];
      var attempts = 0;
      await flow.run((scope) async {
        transactionIds.add(scope.transactionId);
        attempts++;
        if (attempts == 1) scope.fail('boom');
        scope.setStep(const StepB()(userInput: ''));
      });
      await pumpEventQueue();
      expect(cubit.state.error, isNotNull);

      final result = await cubit.retry();
      await pumpEventQueue();

      expect(result, isA<ActionCompleted>());
      expect(attempts, 2);
      expect(transactionIds[0], transactionIds[1]);
      expect(cubit.state.error, isNull);
      expect(flow.state.currentStep.type, const StepB());
    });

    test('returns the new failure when the retry fails again', () async {
      await flow.start(const StepA()(userInput: ''));
      await failOnce();
      await pumpEventQueue();

      // The same action fails again.
      final result = await cubit.retry();
      await pumpEventQueue();

      expect(result, isA<ActionFailed>());
      expect(cubit.state.error, isNotNull);
    });

    test('returns null when there is no error', () async {
      await flow.start(const StepA()(userInput: ''));

      expect(await cubit.retry(), isNull);
    });

    test('returns null when the flow is not started', () async {
      expect(await cubit.retry(), isNull);
    });

    test('returns null and keeps the error when retry is not allowed',
        () async {
      await flow.start(const StepA()(userInput: ''));
      var attempts = 0;
      await flow.run((scope) async {
        attempts++;
        scope.fail('fatal', retryAllowed: false);
      });
      await pumpEventQueue();

      final result = await cubit.retry();
      await pumpEventQueue();

      expect(result, isNull);
      expect(attempts, 1);
      expect(cubit.state.error, isNotNull);
    });
  });

  group('dismissError', () {
    test('clears the error of the flow', () async {
      await flow.start(const StepA()(userInput: ''));
      await failOnce();
      await pumpEventQueue();
      expect(cubit.state.error, isNotNull);

      cubit.dismissError();
      await pumpEventQueue();

      expect(flow.state.error, isNull);
      expect(cubit.state.error, isNull);
    });

    test('does nothing without an error or a started flow', () async {
      cubit.dismissError();
      await flow.start(const StepA()(userInput: ''));
      cubit.dismissError();
      await pumpEventQueue();

      expect(cubit.state.isStarted, isTrue);
      expect(cubit.state.error, isNull);
    });
  });

  group('close', () {
    test('does not emit after close', () async {
      await flow.start(const StepA()(userInput: ''));
      await pumpEventQueue();
      final emitted = <FlowStatus>[];
      final subscription = cubit.stream.listen(emitted.add);
      await cubit.close();

      await failOnce();
      await flow.run((scope) async => scope.end('x'));
      await pumpEventQueue();

      expect(emitted, isEmpty);
      expect(cubit.isClosed, isTrue);
      await subscription.cancel();
    });
  });
}
