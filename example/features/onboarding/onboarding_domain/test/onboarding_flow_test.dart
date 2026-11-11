import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:onboarding_domain/onboarding_domain.dart';
import 'package:test/test.dart';

class _Repository implements ProfileRepository {
  int failures = 0;
  final List<({String name, String passcode})> saved = [];
  int attempts = 0;

  @override
  Future<void> saveProfile({
    required String name,
    required String passcode,
  }) async {
    attempts++;
    if (failures > 0) {
      failures--;
      throw const ProfileSaveException('disk full');
    }
    saved.add((name: name, passcode: passcode));
  }
}

void main() {
  late OnboardingFlow flow;
  late _Repository repository;
  late ContinueOnboarding next;

  setUp(() async {
    flow = OnboardingFlow();
    repository = _Repository();
    next = ContinueOnboarding(repository);
    await StartOnboarding(flow)();
  });

  Future<ActionResult> proceed() => flow.perform(next);

  List<AnyStepType> history() => [
    for (final step in flow.state.history) step.type,
  ];

  Future<void> reachConfirm({String name = 'Ada', String code = '1234'}) async {
    await proceed();
    flow.updateUserInput(const EnterName(), (_) => name);
    await proceed();
    flow.updateUserInput(const ChoosePasscode(), (_) => code);
    await proceed();
  }

  test('starts at Welcome', () {
    expect(flow.state.currentType, const Welcome());
    expect(flow.state.canGoBack, isFalse);
  });

  test('happy path ends the flow with the name', () async {
    final outcomes = <FlowOutcome>[];
    flow.outcomes.listen(outcomes.add);

    await reachConfirm();
    expect(flow.state.currentType, const ConfirmPasscode());
    flow.updateUserInput(const ConfirmPasscode(), (_) => '1234');
    await proceed();

    expect(flow.state.currentType, const Summary());
    expect(const Summary().of(flow.state.currentStep)!.payload, 'Ada');
    expect(repository.saved, [(name: 'Ada', passcode: '1234')]);

    final result = await proceed();
    expect(result, isA<ActionCompleted>());
    await Future<void>.delayed(Duration.zero);
    expect(outcomes.single, isA<FlowCompleted>());
    expect(
      (outcomes.single as FlowCompleted).result,
      const OnboardingResult('Ada'),
    );
    expect(flow.isStarted, isFalse);
  });

  test('invalid input does not advance', () async {
    await proceed();
    expect(flow.state.currentType, const EnterName());

    await proceed();
    expect(flow.state.currentType, const EnterName());

    flow.updateUserInput(const EnterName(), (_) => ' a ');
    expect(
      const EnterName().of(flow.state.currentStep)!.validationResult,
      NameError.tooShort,
    );
    await proceed();
    expect(flow.state.currentType, const EnterName());

    flow.updateUserInput(const EnterName(), (_) => 'Al');
    await proceed();
    expect(flow.state.currentType, const ChoosePasscode());

    flow.updateUserInput(const ChoosePasscode(), (_) => '12a4');
    await proceed();
    expect(flow.state.currentType, const ChoosePasscode());
    flow.updateUserInput(const ChoosePasscode(), (_) => '12345');
    await proceed();
    expect(flow.state.currentType, const ChoosePasscode());
    flow.updateUserInput(const ChoosePasscode(), (_) => '1234');
    await proceed();
    expect(flow.state.currentType, const ConfirmPasscode());
  });

  test('a confirmation that differs does not advance', () async {
    await reachConfirm();
    flow.updateUserInput(const ConfirmPasscode(), (_) => '1235');
    expect(
      const ConfirmPasscode().of(flow.state.currentStep)!.validationResult,
      isFalse,
    );
    await proceed();
    expect(flow.state.currentType, const ConfirmPasscode());
    expect(repository.attempts, 0);

    flow.updateUserInput(const ConfirmPasscode(), (_) => '1234');
    expect(
      const ConfirmPasscode().of(flow.state.currentStep)!.validationResult,
      isTrue,
    );
    await proceed();
    expect(flow.state.currentType, const Summary());
  });

  test('a save failure is retried with flow.retry()', () async {
    repository.failures = 1;
    await reachConfirm();
    flow.updateUserInput(const ConfirmPasscode(), (_) => '1234');

    final failed = await proceed();
    expect(failed, isA<ActionFailed>());
    expect(flow.state.error!.error, isA<ProfileSaveException>());
    expect(flow.state.error!.retryAllowed, isTrue);
    expect(flow.state.currentType, const ConfirmPasscode());

    final retried = await flow.retry();
    expect(retried, isA<ActionCompleted>());
    expect(flow.state.error, isNull);
    expect(flow.state.currentType, const Summary());
    expect(repository.saved, hasLength(1));
  });

  test('going back is local and keeps earlier input', () async {
    await reachConfirm(name: 'Grace');
    await flow.run((scope) async => scope.goBack());
    await flow.run((scope) async => scope.goBack());
    expect(flow.state.currentType, const EnterName());
    expect(const EnterName().of(flow.state.currentStep)!.userInput, 'Grace');
    expect(repository.attempts, 0);
  });

  test('history is [Summary] after saving', () async {
    await reachConfirm();
    flow.updateUserInput(const ConfirmPasscode(), (_) => '1234');
    await proceed();
    expect(history(), [const Summary()]);
    expect(flow.state.canGoBack, isFalse);
  });
}
