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

Future<void> pumpEvents() =>
    Future<void>.delayed(const Duration(milliseconds: 1));

/// Drives the flow only through the use cases of the feature. The flow object
/// is created here, as the app's dependency injection does, and handed to
/// the use cases; the tests never call it directly.
void main() {
  late _Repository repository;
  late StartOnboarding start;
  late ContinueOnboarding next;
  late GoBackInOnboarding back;
  late CancelOnboarding cancel;
  late ObserveOnboardingStatus status;
  late ObserveOnboardingNavigation navigation;
  late RetryOnboardingAction retry;
  late DismissOnboardingError dismiss;
  late ObserveEnterName name;
  late UpdateEnterNameInput updateName;
  late ObserveChoosePasscode passcode;
  late UpdateChoosePasscodeInput updatePasscode;
  late ObserveConfirmPasscode confirm;
  late UpdateConfirmPasscodeInput updateConfirm;
  late ObserveSummary summary;

  setUp(() async {
    final flow = OnboardingFlow();
    repository = _Repository();
    start = StartOnboarding(flow);
    next = ContinueOnboarding(flow, repository);
    back = GoBackInOnboarding(flow);
    cancel = CancelOnboarding(flow);
    status = ObserveOnboardingStatus(flow);
    navigation = ObserveOnboardingNavigation(flow);
    retry = RetryOnboardingAction(flow);
    dismiss = DismissOnboardingError(flow);
    name = ObserveEnterName(flow);
    updateName = UpdateEnterNameInput(flow);
    passcode = ObserveChoosePasscode(flow);
    updatePasscode = UpdateChoosePasscodeInput(flow);
    confirm = ObserveConfirmPasscode(flow);
    updateConfirm = UpdateConfirmPasscodeInput(flow);
    summary = ObserveSummary(flow);
    await start();
  });

  List<AnyStepType> stack() => navigation.current.stack;

  Future<void> reachConfirm({String who = 'Ada', String code = '1234'}) async {
    await next();
    updateName((_) => who);
    await next();
    updatePasscode((_) => code);
    await next();
  }

  test('starts at Welcome and reports it as started', () {
    expect(stack(), [const Welcome()]);
    expect(status.current.isStarted, isTrue);
    expect(status.current.isBusy, isFalse);
  });

  test('happy path ends the flow with the name', () async {
    final statuses = <FlowStatus>[];
    final subscription = status().listen(statuses.add);

    await reachConfirm();
    expect(stack().last, const ConfirmPasscode());
    updateConfirm((_) => '1234');
    expect(confirm.current.validationResult, isTrue);
    await next();

    expect(stack(), [const Summary()]);
    expect(summary.current.payload, 'Ada');
    expect(repository.saved, [(name: 'Ada', passcode: '1234')]);

    final result = await next();
    expect(result, isA<ActionCompleted>());
    await pumpEvents();
    await subscription.cancel();

    final outcome = statuses.last.outcome;
    expect(outcome, isA<FlowCompleted>());
    expect((outcome! as FlowCompleted).result, const OnboardingResult('Ada'));
    expect(status.current.isStarted, isFalse);
    expect(stack(), isEmpty);
  });

  test('invalid input does not advance', () async {
    await next();
    expect(stack().last, const EnterName());
    await next();
    expect(stack().last, const EnterName());

    updateName((_) => ' a ');
    expect(name.current.validationResult, NameError.tooShort);
    await next();
    expect(stack().last, const EnterName());

    updateName((_) => 'Al');
    await next();
    expect(stack().last, const ChoosePasscode());

    updatePasscode((_) => '12a4');
    await next();
    expect(stack().last, const ChoosePasscode());
    updatePasscode((_) => '12345');
    await next();
    expect(stack().last, const ChoosePasscode());
    updatePasscode((_) => '1234');
    expect(passcode.current.validationResult, isNull);
    await next();
    expect(stack().last, const ConfirmPasscode());
  });

  test('a confirmation that differs does not advance', () async {
    await reachConfirm();
    updateConfirm((_) => '1235');
    expect(confirm.current.validationResult, isFalse);
    await next();
    expect(stack().last, const ConfirmPasscode());
    expect(repository.attempts, 0);

    updateConfirm((_) => '1234');
    expect(confirm.current.validationResult, isTrue);
    await next();
    expect(stack().last, const Summary());
  });

  test('a save failure is retried with the retry use case', () async {
    repository.failures = 1;
    await reachConfirm();
    updateConfirm((_) => '1234');

    final failed = await next();
    expect(failed, isA<ActionFailed>());
    final error = status.current.error!;
    expect(error.error, isA<ProfileSaveException>());
    expect(error.retryAllowed, isTrue);
    expect(stack().last, const ConfirmPasscode());

    final retried = await retry();
    expect(retried, isA<ActionCompleted>());
    expect(status.current.error, isNull);
    expect(stack().last, const Summary());
    expect(repository.saved, hasLength(1));
  });

  test(
    'retry does nothing without an error; dismiss removes an error',
    () async {
      expect(await retry(), isNull);

      repository.failures = 1;
      await reachConfirm();
      updateConfirm((_) => '1234');
      await next();
      final error = status.current.error!;

      dismiss(); // a matching error is removed
      expect(status.current.error, isNull);
      expect(await retry(), isNull);
      expect(error.retryAllowed, isTrue);
    },
  );

  test('dismiss leaves a newer error alone', () async {
    repository.failures = 2;
    await reachConfirm();
    updateConfirm((_) => '1234');
    await next();
    final first = status.current.error!;
    await retry();
    final second = status.current.error!;
    expect(identical(first, second), isFalse);

    dismiss(first);
    expect(status.current.error, same(second));
    dismiss(second);
    expect(status.current.error, isNull);
  });

  test('going back is local and keeps earlier input', () async {
    await reachConfirm(who: 'Grace');
    await back();
    await back();
    expect(stack(), [const Welcome(), const EnterName()]);
    expect(name.current.userInput, 'Grace');
    expect(name.current.isCurrent, isTrue);
    expect(repository.attempts, 0);
  });

  test('a step left behind is reported as not current', () async {
    await next();
    updateName((_) => 'Grace');
    await next();
    final snapshot = name.current;
    expect(snapshot.isCurrent, isFalse);
    expect(snapshot.userInput, 'Grace');
  });

  test('history is [Summary] after saving', () async {
    await reachConfirm();
    updateConfirm((_) => '1234');
    await next();
    expect(stack(), [const Summary()]);
  });

  test('cancel ends the run as cancelled', () async {
    final statuses = <FlowStatus>[];
    final subscription = status().listen(statuses.add);
    await cancel();
    await pumpEvents();
    await subscription.cancel();
    expect(statuses.last.outcome, isA<FlowCancelled>());
    expect(status.current.isStarted, isFalse);
  });
}
