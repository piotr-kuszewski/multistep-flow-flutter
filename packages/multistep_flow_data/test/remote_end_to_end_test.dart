import 'dart:async';

import 'package:multistep_flow_data/multistep_flow_data.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:multistep_flow_domain/remote.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  late FakeBackend backend;
  late MultiStepFlow<Family> flow;
  late RemoteFlowDriver<Family> driver;

  setUp(() {
    backend = FakeBackend();
    flow = MultiStepFlow<Family>();
    driver = RemoteFlowDriver<Family>(
      flow: flow,
      gateway: JsonRemoteFlowGateway(
        transport: backend,
        codecs: cardCodecs(),
        decodeResult: CardDecision.fromJson,
      ),
    );
  });

  void enterName(String name) => flow.updateUserInput(
      const PersonalData(), (input) => input.copyWith(fullName: name));

  Future<void> reachPersonalData({String offer = 'standard'}) async {
    await driver.start();
    flow.updateUserInput(const SelectCard(), (_) => Selection(offer));
    await driver.submit();
  }

  List<String?> historyIds() => flow.state.history.map((s) => s.id).toList();

  List<String?> serverIds() =>
      backend.steps.map((s) => s['id'] as String?).toList();

  test('start shows the first step the backend sent', () async {
    final snapshot = await driver.start();

    expect(snapshot.isCompleted, isFalse);
    expect(driver.flowId, 'f-1');
    expect(flow.state.currentStep.type, const SelectCard());
    expect(flow.state.currentStep.id, 's-1');
    expect(flow.state.history, hasLength(1));
    expect(backend.requests.single.operation, FlowOperation.start);
    expect(backend.requests.single.body['transactionId'], isA<String>());
  });

  test('submit advances to the step the backend chose', () async {
    await reachPersonalData();

    expect(flow.state.currentStep.type, const PersonalData());
    expect(historyIds(), ['s-1', 's-2']);
    expect(flow.state.canGoBack, isTrue);
    final submit = backend.requests.last;
    expect(submit.path, 'f-1/submit');
    expect(submit.body['stepId'], 's-1');
    expect(submit.body['stepType'], 'SELECT_CARD');
    expect(submit.body['command'], 'next');
    expect(submit.body['input'], {'offerId': 'standard'});
    // The answer carries the stored input back into the history.
    expect(flow.state.history.first.userInput, const Selection('standard'));
  });

  test('server validation returns the same step with the validation result',
      () async {
    await reachPersonalData();
    final stepBefore = flow.state.currentStep;

    final result = await driver.submit();

    expect(result, isA<ActionCompleted>());
    expect(flow.state.currentStep.type, const PersonalData());
    expect(flow.state.currentStep.id, stepBefore.id);
    expect(historyIds(), ['s-1', 's-2']);
    expect(flow.state.currentStep.validationResult,
        const PersonalErrors(fullName: 'Enter your full name'));
    expect(flow.state.error, isNull);
  });

  test('a valid submit after a validation problem moves on', () async {
    await reachPersonalData();
    await driver.submit();
    enterName('Jane');

    await driver.submit();

    expect(flow.state.currentStep.type, const ReviewTerms());
    expect(flow.state.currentStep.payload, const Terms('Terms and conditions'));
    expect(historyIds(), ['s-1', 's-2', 's-3']);
    expect(flow.state.history[1].userInput.toString(), contains('Jane'));
  });

  test('the local validator gives instant feedback before any submit',
      () async {
    await reachPersonalData();

    enterName('Jane');
    expect(flow.state.currentStep.validationResult, isNull);
    enterName('');
    expect(flow.state.currentStep.validationResult,
        const PersonalErrors(fullName: 'Enter your full name'));
  });

  test('going back twice is local; continuing rewinds the backend', () async {
    await reachPersonalData();
    enterName('Jane');
    await driver.submit();
    expect(historyIds(), ['s-1', 's-2', 's-3']);
    final callsBefore = backend.requests.length;

    await driver.back();
    await driver.back();

    expect(backend.requests.length, callsBefore);
    expect(historyIds(), ['s-1']);
    expect(flow.state.currentStep.type, const SelectCard());
    // The server still has all three steps.
    expect(serverIds(), ['s-1', 's-2', 's-3']);

    flow.updateUserInput(const SelectCard(), (_) => const Selection('premium'));
    await driver.submit();

    final rewind = backend.requests.last;
    expect(backend.requests.length, callsBefore + 1);
    expect(rewind.body['stepId'], 's-1');
    expect(rewind.body['stepType'], 'SELECT_CARD');
    expect(rewind.body['input'], {'offerId': 'premium'});
    expect(serverIds(), ['s-1', 's-4']);
    expect(historyIds(), serverIds());
    expect(flow.state.currentStep.type, const PersonalData());
    expect(flow.state.history.first.userInput, const Selection('premium'));
    // New step instances get new ids, so nothing of the dropped branch is kept.
    expect(flow.state.currentStep.id, 's-4');
  });

  test('a rewind from a middle step carries that step id', () async {
    await reachPersonalData();
    enterName('Jane');
    await driver.submit();

    await driver.back();
    enterName('Janet');
    await driver.submit();

    expect(backend.requests.last.body['stepId'], 's-2');
    expect(serverIds(), ['s-1', 's-2', 's-4']);
    expect(historyIds(), serverIds());
  });

  test('a transport failure is ActionFailed and retry reuses the transactionId',
      () async {
    await reachPersonalData();
    backend.failNext = const FlowTransportException('offline');

    final result = await driver.submit();

    expect(result, isA<ActionFailed>());
    final failed = (result as ActionFailed).error;
    expect(failed.retryAllowed, isTrue);
    expect(failed.error, isA<FlowTransportException>());
    expect(flow.state.error, same(failed));
    expect(flow.state.isAnyOperationInProgress, isFalse);
    final firstId = backend.requests.last.body['transactionId'];
    expect(failed.transactionId, firstId);
    final callsBefore = backend.requests.length;

    final retried = await flow.retry();

    expect(retried, isA<ActionCompleted>());
    expect(backend.requests.length, callsBefore + 1);
    expect(backend.requests.last.body['transactionId'], firstId);
    expect(flow.state.error, isNull);
  });

  test('retry after a lost response does not apply the command twice',
      () async {
    await reachPersonalData();
    enterName('Jane');
    backend.loseResponseNext = const FlowTransportException('timeout');

    final result = await driver.submit();
    expect(result, isA<ActionFailed>());
    // The backend did advance, the app does not know yet.
    expect(serverIds(), ['s-1', 's-2', 's-3']);
    expect(historyIds(), ['s-1', 's-2']);

    await flow.retry();

    expect(serverIds(), ['s-1', 's-2', 's-3']);
    expect(historyIds(), ['s-1', 's-2', 's-3']);
    final ids = backend.requests
        .where((r) => r.operation == FlowOperation.submit)
        .map((r) => r.body['transactionId'])
        .toList();
    expect(ids[1], ids[2]);
    expect(backend.applied.where((id) => id == ids[1]), hasLength(1));
  });

  test('a non-retryable backend error cannot be retried', () async {
    await reachPersonalData();
    backend.failNext = const FlowTransportException('Gone',
        code: 'FLOW_EXPIRED', retryable: false);

    final result = await driver.submit();

    final error = (result as ActionFailed).error;
    expect(error.retryAllowed, isFalse);
    expect((error.error as FlowTransportException).code, 'FLOW_EXPIRED');
    expect(flow.retry(), throwsA(isA<IllegalFlowStateException>()));
  });

  test('completion ends the flow with the decoded result', () async {
    final outcomes = <FlowOutcome>[];
    final subscription = flow.outcomes.listen(outcomes.add);
    await reachPersonalData(offer: 'premium');
    enterName('Jane');
    await driver.submit();
    expect(flow.state.currentStep.type, const ReviewTerms());

    final result = await driver.submit();
    await pumpEventQueue();

    expect(result, isA<ActionCompleted>());
    expect((result as ActionCompleted).step, isNull);
    expect(flow.stateOrNull, isNull);
    expect(driver.flowId, isNull);
    final outcome = outcomes.single;
    expect(outcome, isA<FlowCompleted>());
    expect((outcome as FlowCompleted).result,
        const CardDecision(approved: true, creditLimit: 20000));
    await subscription.cancel();
  });

  test('cancel clears the flow and tells the backend', () async {
    await reachPersonalData();

    await driver.cancel();
    await pumpEventQueue();

    expect(flow.stateOrNull, isNull);
    expect(backend.requests.last.operation, FlowOperation.cancel);
    expect(backend.requests.last.path, 'f-1/cancel');
  });
}
