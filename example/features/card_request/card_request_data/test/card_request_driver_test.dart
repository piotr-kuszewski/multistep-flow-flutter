import 'package:card_request_data/card_request_data.dart';
import 'package:card_request_domain/card_request_domain.dart';
import 'package:dio/dio.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:multistep_flow_domain/remote.dart';
import 'package:test/test.dart';

/// End to end: driver -> JsonRemoteFlowGateway -> RetrofitFlowTransport ->
/// CardRequestApi -> dio -> FakeCardRequestHttpAdapter -> fake backend.
void main() {
  late FakeCardRequestBackend backend;
  late CardRequestFlow flow;
  late CardRequestDriver driver;
  late List<RequestOptions> requests;

  setUp(() {
    backend = FakeCardRequestBackend(latency: Duration.zero);
    flow = CardRequestFlow();
    requests = [];
    final dio = Dio()
      ..httpClientAdapter = FakeCardRequestHttpAdapter(backend)
      ..interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) {
            requests.add(options);
            handler.next(options);
          },
        ),
      );
    driver = CardRequestDriver(
      flow: flow,
      gateway: cardRequestGateway(RetrofitFlowTransport(CardRequestApi(dio))),
    );
  });

  List<AnyStepType> types() => [for (final s in flow.state.history) s.type];

  Future<void> pick(String id) async {
    flow.updateUserInput(const SelectCard(), (_) => id);
    await driver.submit();
  }

  Future<void> person({int income = 9000, String name = 'Ada Lovelace'}) async {
    flow.updateUserInput(
      const PersonalData(),
      (_) => PersonalDataInput(fullName: name, monthlyIncome: income),
    );
    await driver.submit();
  }

  test('start shows SelectCard from the backend over HTTP', () async {
    await driver.start();
    expect(types(), [const SelectCard()]);
    expect(backend.callLog, ['start']);
    expect(requests.single.method, 'POST');
    expect(requests.single.uri.path, '/card-requests');
    expect(flow.state.currentStep.id, isNotNull);
    expect(flow.requireStep(const SelectCard()).payload, hasLength(2));
  });

  test('the paths follow the contract', () async {
    await driver.start();
    await pick('standard');
    await driver.cancel();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(requests.map((r) => r.uri.path), [
      '/card-requests',
      '/card-requests/flow-1/submit',
      '/card-requests/flow-1/cancel',
    ]);
    expect(backend.callLog, ['start', 'submit', 'cancel']);
  });

  test('standard card end to end completes with an approval', () async {
    final outcomes = <FlowOutcome>[];
    flow.outcomes.listen(outcomes.add);
    await driver.start();
    await pick('standard');
    expect(flow.state.currentType, const PersonalData());
    await person(income: 3000);
    expect(flow.state.currentType, const ReviewTerms());
    flow.updateUserInput(const ReviewTerms(), (_) => true);
    await driver.submit();
    final decision = flow.requireStep(const Decision());
    expect(decision.payload.approved, isTrue);
    expect(decision.payload.creditLimit, 2000);
    await driver.submit();
    await Future<void>.delayed(Duration.zero);

    expect(flow.isStarted, isFalse);
    expect(
      (outcomes.single as FlowCompleted).result,
      const CardDecision(approved: true, creditLimit: 2000),
    );
  });

  test('validation is a 200 on the same step with the problems', () async {
    await driver.start();
    await pick('standard');
    final stepId = flow.state.currentStep.id;
    await person(income: 0);

    expect(types(), [const SelectCard(), const PersonalData()]);
    expect(flow.state.currentStep.id, stepId);
    expect(flow.state.error, isNull);
    final step = flow.requireStep(const PersonalData());
    expect(step.validationResult.monthlyIncome, isNotNull);
    expect(step.validationResult.fullName, isNull);
    expect(step.userInput.fullName, 'Ada Lovelace');
  });

  test('premium goes through employment and can be declined', () async {
    await driver.start();
    await pick('premium');
    await person(income: 5000);
    expect(flow.state.currentType, const EmploymentDetails());
    flow.updateUserInput(
      const EmploymentDetails(),
      (_) => const EmploymentInput(employer: 'ACME', yearsEmployed: 4),
    );
    await driver.submit();
    flow.updateUserInput(const ReviewTerms(), (_) => true);
    await driver.submit();
    final decision = flow.requireStep(const Decision());
    expect(decision.payload.approved, isFalse);
    expect(decision.payload.reason, isNotEmpty);
  });

  test('back twice locally sends no request; the submit rewinds the backend '
      'and prefills the other branch', () async {
    await driver.start();
    await pick('standard');
    await person(income: 6000);
    expect(flow.state.currentType, const ReviewTerms());
    final requestsBefore = requests.length;
    final flowId = driver.flowId!;

    await driver.back();
    await driver.back();
    expect(types(), [const SelectCard()]);
    expect(requests, hasLength(requestsBefore), reason: 'going back is local');
    expect(backend.historyOf(flowId), hasLength(3));

    await pick('premium');
    expect(requests, hasLength(requestsBefore + 1));
    expect(backend.historyOf(flowId).map((s) => s['type']), [
      'SELECT_CARD',
      'PERSONAL_DATA',
    ]);
    expect(
      flow.requireStep(const PersonalData()).userInput,
      const PersonalDataInput(fullName: 'Ada Lovelace', monthlyIncome: 6000),
    );

    await driver.submit();
    expect(flow.state.currentType, const EmploymentDetails());
  });

  test('a 503 becomes a retryable ActionFailed with a RemoteFlowException; '
      'the retry applies the same transaction once', () async {
    await driver.start();
    flow.updateUserInput(const SelectCard(), (_) => 'standard');
    backend.failNextCall = true;
    final result = await driver.submit();

    expect(result, isA<ActionFailed>());
    final error = (result as ActionFailed).error;
    expect(error.retryAllowed, isTrue);
    final cause = error.error as RemoteFlowException;
    expect(cause.code, 'TEMPORARY_FAILURE');
    expect(cause.retryable, isTrue);
    expect(flow.state.currentType, const SelectCard());

    final retried = await flow.retry();
    expect(retried, isA<ActionCompleted>());
    expect(flow.state.error, isNull);
    expect(flow.state.currentType, const PersonalData());

    final submits = requests.where((r) => r.uri.path.endsWith('/submit'));
    final ids = [for (final r in submits) (r.data as Map)['transactionId']];
    expect(ids, hasLength(2));
    expect(ids[0], ids[1], reason: 'the retry reuses the transaction id');
    // The failed call did not reach the state machine; the retry applied once.
    expect(backend.historyOf(driver.flowId!), hasLength(2));
  });

  test('a final error status is not retryable and carries its code', () async {
    await driver.start();
    flow.updateUserInput(const SelectCard(), (_) => 'standard');
    await backend.cancel(driver.flowId!); // the backend forgets the flow
    final result = await driver.submit();

    expect(result, isA<ActionFailed>());
    final error = (result as ActionFailed).error;
    expect(error.retryAllowed, isFalse);
    final cause = error.error as RemoteFlowException;
    expect(cause.code, 'FLOW_NOT_FOUND');
    expect(cause.retryable, isFalse);
    expect(flow.state.currentType, const SelectCard());
  });

  test('a rewind to an unknown step is STEP_NOT_FOUND over HTTP', () async {
    await driver.start();
    final flowId = driver.flowId!;
    final api = CardRequestApi(
      Dio()..httpClientAdapter = FakeCardRequestHttpAdapter(backend),
    );
    await expectLater(
      api.submit(flowId, {
        'stepId': 'nope',
        'stepType': 'SELECT_CARD',
        'command': 'next',
        'input': null,
        'transactionId': 't',
      }),
      throwsA(
        isA<DioException>()
            .having((e) => e.response?.statusCode, 'status', 409)
            .having(
              (e) => (e.response?.data as Map)['code'],
              'code',
              'STEP_NOT_FOUND',
            )
            .having(
              (e) => (e.response?.data as Map)['retryable'],
              'retryable',
              false,
            ),
      ),
    );
  });

  test('cancel clears the flow and tells the backend', () async {
    final outcomes = <FlowOutcome>[];
    flow.outcomes.listen(outcomes.add);
    await driver.start();
    await driver.cancel();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(outcomes.single, isA<FlowCancelled>());
    expect(backend.callLog, ['start', 'cancel']);
  });
}
