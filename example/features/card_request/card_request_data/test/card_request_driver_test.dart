import 'package:card_request_data/card_request_data.dart';
import 'package:card_request_domain/card_request_domain.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:test/test.dart';

void main() {
  late FakeCardRequestBackend backend;
  late CardRequestFlow flow;
  late CardRequestDriver driver;

  setUp(() {
    backend = FakeCardRequestBackend(latency: Duration.zero);
    flow = CardRequestFlow();
    driver = CardRequestDriver(
      flow: flow,
      gateway: cardRequestGateway(FakeCardRequestTransport(backend)),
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

  test('start shows SelectCard from the backend', () async {
    await driver.start();
    expect(types(), [const SelectCard()]);
    expect(backend.callLog, ['start']);
    expect(flow.state.currentStep.id, isNotNull);
    expect(flow.requireStep(const SelectCard()).payload, hasLength(2));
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

  test('premium card goes through employment and can be declined', () async {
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

  test('server side validation shows on the same step', () async {
    await driver.start();
    await pick('standard');
    await person(income: 0);
    expect(types(), [const SelectCard(), const PersonalData()]);
    final step = flow.requireStep(const PersonalData());
    expect(step.validationResult.monthlyIncome, isNotNull);
    expect(step.validationResult.fullName, isNull);
    expect(step.userInput.fullName, 'Ada Lovelace');

    // Editing the field clears its message; the other one stays untouched.
    flow.updateUserInput(
      const PersonalData(),
      (input) => input.copyWith(monthlyIncome: 4000),
    );
    expect(
      flow.requireStep(const PersonalData()).validationResult.isEmpty,
      isTrue,
    );
  });

  test('back twice locally, then submit: the backend rewinds and the other '
      'branch follows', () async {
    await driver.start();
    await pick('standard');
    await person(income: 6000);
    expect(flow.state.currentType, const ReviewTerms());
    final callsBefore = backend.callCount;
    final flowId = driver.flowId!;

    await driver.back();
    await driver.back();
    expect(types(), [const SelectCard()]);
    expect(backend.callCount, callsBefore, reason: 'going back is local');
    expect(backend.historyOf(flowId), hasLength(3));
    expect(flow.requireStep(const SelectCard()).userInput, 'standard');

    await pick('premium');
    expect(backend.callCount, callsBefore + 1);
    expect(backend.historyOf(flowId).map((s) => s['type']), [
      'SELECT_CARD',
      'PERSONAL_DATA',
    ]);
    expect(types(), [const SelectCard(), const PersonalData()]);
    // What the user typed before comes back from the backend.
    expect(
      flow.requireStep(const PersonalData()).userInput,
      const PersonalDataInput(fullName: 'Ada Lovelace', monthlyIncome: 6000),
    );

    await driver.submit();
    expect(flow.state.currentType, const EmploymentDetails());
  });

  test('a temporary failure is retried with the same transaction', () async {
    await driver.start();
    flow.updateUserInput(const SelectCard(), (_) => 'standard');
    backend.failNextCall = true;
    final result = await driver.submit();
    expect(result, isA<ActionFailed>());
    expect(flow.state.error!.retryAllowed, isTrue);
    expect(flow.state.currentType, const SelectCard());

    await flow.retry();
    expect(flow.state.error, isNull);
    expect(flow.state.currentType, const PersonalData());
  });

  test('an error the backend marks as final is not retryable', () async {
    await driver.start();
    flow.updateUserInput(const SelectCard(), (_) => 'standard');
    await backend.cancel(driver.flowId!); // the backend forgets the flow
    final result = await driver.submit();
    expect(result, isA<ActionFailed>());
    expect(flow.state.error!.retryAllowed, isFalse);
    expect(flow.state.currentType, const SelectCard());
  });

  test('cancel clears the flow and tells the backend', () async {
    final outcomes = <FlowOutcome>[];
    flow.outcomes.listen(outcomes.add);
    await driver.start();
    await driver.cancel();
    await Future<void>.delayed(Duration.zero);
    expect(outcomes.single, isA<FlowCancelled>());
    expect(backend.callLog, ['start', 'cancel']);
  });
}
