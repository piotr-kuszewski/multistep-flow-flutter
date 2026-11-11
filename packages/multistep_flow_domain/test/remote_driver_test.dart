import 'dart:async';

import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:multistep_flow_domain/remote.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

class SubmitCall {
  SubmitCall(this.flowId, this.step, this.command, this.transactionId);

  final String flowId;
  final AnyStep step;
  final String command;
  final String transactionId;
}

class BackCall {
  BackCall(this.flowId, this.transactionId);

  final String flowId;
  final String transactionId;
}

/// A gateway whose answers are set by the test; it records every call.
class FakeGateway implements RemoteFlowGateway {
  Future<RemoteFlowSnapshot> Function()? onStart;
  Future<RemoteFlowSnapshot> Function(SubmitCall call)? onSubmit;
  Future<RemoteFlowSnapshot> Function(BackCall call)? onBack;
  Future<void> Function(String flowId)? onCancel;

  final List<String> startTransactionIds = [];
  final List<SubmitCall> submits = [];
  final List<BackCall> backs = [];
  final List<String> cancels = [];

  @override
  Future<RemoteFlowSnapshot> start({required String transactionId}) {
    startTransactionIds.add(transactionId);
    return onStart!();
  }

  @override
  Future<RemoteFlowSnapshot> submit({
    required String flowId,
    required AnyStep step,
    required String command,
    required String transactionId,
  }) {
    final call = SubmitCall(flowId, step, command, transactionId);
    submits.add(call);
    return onSubmit!(call);
  }

  @override
  Future<RemoteFlowSnapshot> back({
    required String flowId,
    required String transactionId,
  }) {
    final call = BackCall(flowId, transactionId);
    backs.add(call);
    return onBack!(call);
  }

  @override
  Future<void> cancel({required String flowId}) {
    cancels.add(flowId);
    return onCancel?.call(flowId) ?? Future.value();
  }
}

RemoteFlowSnapshot snapshot(
  List<AnyStep> history, {
  String flowId = 'flow-1',
  bool canGoBack = false,
}) =>
    RemoteFlowSnapshot(flowId: flowId, history: history, canGoBack: canGoBack);

Step<String, int, void> third(String id, {int input = 0}) =>
    const Third()(payload: 'payload-$id', userInput: input, id: id);

void main() {
  late FakeGateway gateway;

  setUp(() {
    gateway = FakeGateway();
  });

  group('start', () {
    test('starts the flow with the history the backend returns', () async {
      final flow = TestFlow(historyEnabled: true);
      final driver = RemoteFlowDriver(flow: flow, gateway: gateway);
      final history = <AnyStep>[
        const First()(id: 's1'),
        const Second()(id: 's2'),
      ];
      gateway.onStart = () async => snapshot(history);
      expect(driver.flowId, isNull);
      expect(driver.canGoBack, isFalse);

      await driver.start();

      expect(flow.state.history, history);
      expect(flow.state.currentStep, history.last);
      expect(flow.state.currentStep.id, 's2');
      expect(driver.flowId, 'flow-1');
      expect(driver.canGoBack, isTrue);
      expect(gateway.startTransactionIds.single, isNotEmpty);
    });

    test('passes the given transaction id to the backend', () async {
      final flow = TestFlow();
      final driver = RemoteFlowDriver(flow: flow, gateway: gateway);
      gateway.onStart = () async => snapshot([const First()(id: 's1')]);

      await driver.start(transactionId: 'tx-start');

      expect(gateway.startTransactionIds, ['tx-start']);
    });

    test('without local history only the current step is kept', () async {
      final flow = TestFlow(historyEnabled: false);
      final driver = RemoteFlowDriver(flow: flow, gateway: gateway);
      gateway.onStart = () async => snapshot(
          [const First()(id: 's1'), const Second()(id: 's2')],
          canGoBack: true);

      await driver.start();

      expect(flow.state.currentStep, const Second()(id: 's2'));
      expect(flow.state.history, isEmpty);
      expect(driver.canGoBack, isTrue);
    });

    test(
        'a backend error is thrown to the caller and the flow stays not started',
        () async {
      final flow = TestFlow();
      final driver = RemoteFlowDriver(flow: flow, gateway: gateway);
      gateway.onStart = () async => throw StateError('offline');

      await expectLater(driver.start(), throwsA(isA<StateError>()));

      expect(flow.isStarted, isFalse);
      expect(driver.flowId, isNull);
    });
  });

  group('submit', () {
    late TestFlow flow;
    late RemoteFlowDriver<Family> driver;

    Future<void> startAt(List<AnyStep> history) async {
      gateway.onStart = () async => snapshot(history);
      await driver.start();
    }

    setUp(() {
      flow = TestFlow(historyEnabled: true);
      driver = RemoteFlowDriver(flow: flow, gateway: gateway);
    });

    test('applies the history the backend returns', () async {
      await startAt([third('s1')]);
      final next = <AnyStep>[third('s1'), const Second()(id: 's2')];
      gateway.onSubmit = (_) async => snapshot(next);

      final result = await driver.submit();

      expect(result, completedWith(const Second()(id: 's2')));
      expect(flow.state.history, next);
      expect(flow.state.currentStep, next.last);
      expect(flow.state.isAnyOperationInProgress, isFalse);
    });

    test(
        'sends the flow id, the current step with the user input, the default command and a transaction id',
        () async {
      await startAt([third('s1')]);
      flow.updateUserInput(const Third(), (_) => 42);
      gateway.onSubmit = (_) async => snapshot([third('s1')]);

      await driver.submit();

      final call = gateway.submits.single;
      expect(call.flowId, 'flow-1');
      expect(call.step, third('s1', input: 42));
      expect(call.step.id, 's1');
      expect(call.command, 'next');
      expect(call.command, RemoteFlowDriver.next);
      expect(call.transactionId, isNotEmpty);
    });

    test('sends a custom command', () async {
      await startAt([third('s1')]);
      gateway.onSubmit = (_) async => snapshot([third('s1')]);

      await driver.submit(command: 'skip');

      expect(gateway.submits.single.command, 'skip');
    });

    test('follows the flow id of the latest answer', () async {
      await startAt([third('s1')]);
      gateway.onSubmit = (_) async => snapshot([third('s2')], flowId: 'flow-2');

      await driver.submit();

      expect(driver.flowId, 'flow-2');
      await driver.submit();
      expect(gateway.submits.last.flowId, 'flow-2');
    });

    test(
        'a backend error becomes ActionFailed and a retry reuses the transaction id',
        () async {
      await startAt([third('s1')]);
      final failure = Exception('503');
      gateway.onSubmit = (_) async => throw failure;

      final result = await driver.submit();

      expect(result, isA<ActionFailed>());
      final error = (result as ActionFailed).error;
      expect(error.error, same(failure));
      expect(error.retryAllowed, isTrue);
      expect(error.stackTrace, isNotNull);
      expect(flow.state.error, same(error));
      expect(flow.state.history, [third('s1')]);
      expect(gateway.submits.single.transactionId, error.transactionId);

      gateway.onSubmit =
          (_) async => snapshot([third('s1'), const Second()(id: 's2')]);
      final retried = await flow.retry();

      expect(retried, completedWith(const Second()(id: 's2')));
      expect(gateway.submits, hasLength(2));
      expect(
          gateway.submits[1].transactionId, gateway.submits[0].transactionId);
      expect(gateway.submits[1].step, gateway.submits[0].step);
      expect(flow.state.error, isNull);
      expect(flow.state.currentStep.id, 's2');
    });

    test('ActionFailure(retryAllowed: false) from the gateway is respected',
        () async {
      await startAt([third('s1')]);
      gateway.onSubmit = (_) async =>
          throw const ActionFailure('rejected by bank', retryAllowed: false);

      final result = await driver.submit();

      final error = (result as ActionFailed).error;
      expect(error.error, 'rejected by bank');
      expect(error.retryAllowed, isFalse);
      await expectLater(
          Future.sync(flow.retry), throwsA(isA<IllegalFlowStateException>()));
      expect(gateway.submits, hasLength(1));
    });

    test('ActionFailure(retryAllowed: true) from the gateway keeps its cause',
        () async {
      await startAt([third('s1')]);
      gateway.onSubmit = (_) async => throw const ActionFailure('busy');

      final result = await driver.submit();

      expect((result as ActionFailed).error.error, 'busy');
      expect(result.error.retryAllowed, isTrue);
    });

    test('a completed snapshot ends the flow with FlowCompleted(result)',
        () async {
      await startAt([third('s1')]);
      final outcomes = <FlowOutcome>[];
      flow.outcomes.listen(outcomes.add);
      final session = flow.lifecycle.sessionId;
      gateway.onSubmit = (_) async =>
          const RemoteFlowSnapshot.completed(flowId: 'flow-1', result: 'ok-7');

      final result = await driver.submit();
      await pumpEventQueue();

      expect(result, completedWith(null));
      expect(flow.stateOrNull, isNull);
      expect(driver.flowId, isNull);
      final outcome = outcomes.single as FlowCompleted;
      expect(outcome.result, 'ok-7');
      expect(outcome.sessionId, session);
    });

    test('is rejected when the flow is not started', () async {
      final result = await driver.submit();

      expect(result, rejectedWith(RejectionReason.flowNotStarted));
      expect(gateway.submits, isEmpty);
    });

    test('is rejected while another submit is in flight', () async {
      await startAt([third('s1')]);
      final gate = Completer<RemoteFlowSnapshot>();
      gateway.onSubmit = (_) => gate.future;

      final first = driver.submit();
      final second = await driver.submit();
      gate.complete(snapshot([third('s1')]));
      await first;

      expect(second, rejectedWith(RejectionReason.anotherActionInProgress));
      expect(gateway.submits, hasLength(1));
    });

    test(
        'clearing the flow while a submit is in flight cancels it and the late answer is not applied',
        () async {
      await startAt([third('s1')]);
      final gate = Completer<RemoteFlowSnapshot>();
      gateway.onSubmit = (_) => gate.future;
      final result = driver.submit();
      await pumpEventQueue();
      expect(flow.state.isAnyOperationInProgress, isTrue);

      final cleared = flow.clear();
      gate.complete(snapshot([third('s1'), const Second()(id: 's2')]));

      expect(await result, isA<ActionCancelled>());
      await cleared;
      expect(flow.stateOrNull, isNull);
      expect(flow.lifecycle, isA<FlowNotInitialized>());
    });

    test(
        'a late completed answer after clearing does not publish FlowCompleted',
        () async {
      await startAt([third('s1')]);
      final outcomes = <FlowOutcome>[];
      flow.outcomes.listen(outcomes.add);
      final gate = Completer<RemoteFlowSnapshot>();
      gateway.onSubmit = (_) => gate.future;
      final result = driver.submit();
      await pumpEventQueue();

      final cleared = flow.clear();
      gate.complete(
          const RemoteFlowSnapshot.completed(flowId: 'flow-1', result: 'late'));
      await result;
      await cleared;
      await pumpEventQueue();

      expect(outcomes.single, isA<FlowCancelled>());
    });

    test('a late backend error after clearing is reported as cancellation',
        () async {
      await startAt([third('s1')]);
      final gate = Completer<RemoteFlowSnapshot>();
      gateway.onSubmit = (_) => gate.future;
      final result = driver.submit();
      await pumpEventQueue();

      final cleared = flow.clear();
      gate.completeError(Exception('timeout'));

      expect(await result, isA<ActionCancelled>());
      await cleared;
      expect(flow.stateOrNull, isNull);
    });

    test('without local history the current step is submitted', () async {
      final noHistory = TestFlow(historyEnabled: false);
      final remote = RemoteFlowDriver(flow: noHistory, gateway: gateway);
      gateway.onStart = () async => snapshot([third('s1')]);
      await remote.start();
      gateway.onSubmit = (_) async => snapshot([const Second()(id: 's2')]);

      await remote.submit();

      expect(gateway.submits.single.step, third('s1'));
      expect(noHistory.state.currentStep, const Second()(id: 's2'));
      expect(noHistory.state.history, isEmpty);
    });
  });

  group('back with local history', () {
    late TestFlow flow;
    late RemoteFlowDriver<Family> driver;

    setUp(() async {
      flow = TestFlow(historyEnabled: true);
      driver = RemoteFlowDriver(flow: flow, gateway: gateway);
      gateway.onStart = () async => snapshot([
            third('s1', input: 1),
            const Second()(id: 's2'),
            third('s3', input: 3),
          ]);
      await driver.start();
    });

    test('is local: the gateway is not called', () async {
      final result = await driver.back();

      expect(result, completedWith(const Second()(id: 's2')));
      expect(gateway.backs, isEmpty);
      expect(gateway.submits, isEmpty);
      expect(flow.state.history.map((s) => s.id), ['s1', 's2']);
    });

    test('the following submit sends the earlier step with its id', () async {
      await driver.back();
      await driver.back();
      expect(flow.state.currentStep.id, 's1');
      flow.updateUserInput(const Third(), (_) => 11);
      gateway.onSubmit = (_) async => snapshot([
            third('s1', input: 11),
            const Fourth()(id: 's4'),
          ]);

      await driver.submit();

      expect(gateway.backs, isEmpty);
      final call = gateway.submits.single;
      expect(call.step.id, 's1');
      expect(call.step, third('s1', input: 11));
      expect(flow.state.history.map((s) => s.id), ['s1', 's4']);
    });

    test('at the first step it does nothing', () async {
      await driver.back();
      await driver.back();
      expect(driver.canGoBack, isFalse);

      final result = await driver.back();

      expect(result, completedWith(third('s1', input: 1)));
      expect(gateway.backs, isEmpty);
      expect(flow.state.history.map((s) => s.id), ['s1']);
    });

    test('canGoBack follows the local history', () async {
      expect(driver.canGoBack, isTrue);
      await driver.back();
      expect(driver.canGoBack, isTrue);
      await driver.back();
      expect(driver.canGoBack, isFalse);
    });

    test('canGoBack is false once the flow is cleared', () async {
      await flow.clear();

      expect(driver.canGoBack, isFalse);
    });

    test('is rejected while a submit is in flight', () async {
      final gate = Completer<RemoteFlowSnapshot>();
      gateway.onSubmit = (_) => gate.future;
      final submit = driver.submit();

      final result = await driver.back();
      gate.complete(snapshot([third('s1')]));
      await submit;

      expect(result, rejectedWith(RejectionReason.anotherActionInProgress));
    });
  });

  group('back without local history', () {
    late TestFlow flow;
    late RemoteFlowDriver<Family> driver;

    setUp(() {
      flow = TestFlow(historyEnabled: false);
      driver = RemoteFlowDriver(flow: flow, gateway: gateway);
    });

    test('calls the gateway when the backend allows going back', () async {
      gateway.onStart =
          () async => snapshot([const Second()(id: 's2')], canGoBack: true);
      await driver.start();
      expect(driver.canGoBack, isTrue);
      gateway.onBack = (_) async => snapshot([third('s1')], canGoBack: false);

      final result = await driver.back();

      expect(result, completedWith(third('s1')));
      final call = gateway.backs.single;
      expect(call.flowId, 'flow-1');
      expect(call.transactionId, isNotEmpty);
      expect(flow.state.currentStep, third('s1'));
      expect(driver.canGoBack, isFalse);
    });

    test('does not call the gateway when the backend cannot go back', () async {
      gateway.onStart =
          () async => snapshot([const First()(id: 's1')], canGoBack: false);
      await driver.start();
      expect(driver.canGoBack, isFalse);

      final result = await driver.back();

      expect(result, completedWith(const First()(id: 's1')));
      expect(gateway.backs, isEmpty);
    });

    test('canGoBack is updated by each answer of the backend', () async {
      gateway.onStart =
          () async => snapshot([const First()(id: 's1')], canGoBack: false);
      await driver.start();
      gateway.onSubmit =
          (_) async => snapshot([const Second()(id: 's2')], canGoBack: true);

      await driver.submit();

      expect(driver.canGoBack, isTrue);
    });

    test(
        'a backend error becomes ActionFailed and a retry reuses the transaction id',
        () async {
      gateway.onStart =
          () async => snapshot([const Second()(id: 's2')], canGoBack: true);
      await driver.start();
      gateway.onBack = (_) async => throw Exception('down');

      final result = await driver.back();

      expect(result, isA<ActionFailed>());
      gateway.onBack = (_) async => snapshot([third('s1')]);
      await flow.retry();
      expect(gateway.backs, hasLength(2));
      expect(gateway.backs[1].transactionId, gateway.backs[0].transactionId);
      expect(flow.state.currentStep, third('s1'));
    });

    test('a completed answer to back ends the flow', () async {
      gateway.onStart =
          () async => snapshot([const Second()(id: 's2')], canGoBack: true);
      await driver.start();
      final outcomes = <FlowOutcome>[];
      flow.outcomes.listen(outcomes.add);
      gateway.onBack = (_) async =>
          const RemoteFlowSnapshot.completed(flowId: 'flow-1', result: 'r');

      await driver.back();
      await pumpEventQueue();

      expect((outcomes.single as FlowCompleted).result, 'r');
      expect(flow.stateOrNull, isNull);
    });
  });

  group('cancel', () {
    late TestFlow flow;
    late RemoteFlowDriver<Family> driver;

    setUp(() async {
      flow = TestFlow();
      driver = RemoteFlowDriver(flow: flow, gateway: gateway);
      gateway.onStart = () async => snapshot([third('s1')]);
      await driver.start();
    });

    test('clears the flow and tells the backend', () async {
      final outcomes = <FlowOutcome>[];
      flow.outcomes.listen(outcomes.add);

      await driver.cancel();
      await pumpEventQueue();

      expect(flow.stateOrNull, isNull);
      expect(flow.lifecycle, isA<FlowNotInitialized>());
      expect(gateway.cancels, ['flow-1']);
      expect(driver.flowId, isNull);
      expect(outcomes.single, isA<FlowCancelled>());
    });

    test('does not wait for the backend answer', () async {
      final gate = Completer<void>();
      gateway.onCancel = (_) => gate.future;

      await driver.cancel();

      expect(flow.stateOrNull, isNull);
      expect(gateway.cancels, ['flow-1']);
      gate.complete();
    });

    test('a failing backend cancel call does not break the cancellation',
        () async {
      gateway.onCancel = (_) async => throw Exception('cancel failed');

      await driver.cancel();
      await pumpEventQueue();

      expect(flow.stateOrNull, isNull);
    });

    test('cancels a submit that is in flight', () async {
      final gate = Completer<RemoteFlowSnapshot>();
      gateway.onSubmit = (_) => gate.future;
      final submit = driver.submit();
      await pumpEventQueue();

      final cancelled = driver.cancel();
      gate.complete(snapshot([third('s1'), const Second()(id: 's2')]));

      expect(await submit, isA<ActionCancelled>());
      await cancelled;
      expect(flow.stateOrNull, isNull);
      expect(gateway.cancels, ['flow-1']);
    });

    test('before the flow was started does not call the backend', () async {
      final other = RemoteFlowDriver(flow: TestFlow(), gateway: gateway);

      await other.cancel();

      expect(gateway.cancels, isEmpty);
    });

    test('the flow can be started again after a cancellation', () async {
      await driver.cancel();
      gateway.onStart =
          () async => snapshot([const First()(id: 'n1')], flowId: 'flow-2');

      await driver.start();

      expect(flow.state.currentStep.id, 'n1');
      expect(driver.flowId, 'flow-2');
    });
  });
}
