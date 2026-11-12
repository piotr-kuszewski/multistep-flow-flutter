import 'package:card_request_domain/card_request_domain.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:multistep_flow_domain/remote.dart';
import 'package:test/test.dart';

/// A tiny scripted backend: SELECT_CARD -> PERSONAL_DATA -> DECISION -> done.
class _Gateway implements RemoteFlowGateway {
  final List<String> calls = [];
  final List<String> transactions = [];
  Object? failWith;
  int _ids = 0;

  AnyStep _select({String? input}) => const SelectCard()(
    id: 's-select',
    payload: const [
      CardOffer(
        id: 'standard',
        name: 'Standard',
        description: '',
        creditLimit: 1,
        monthlyFee: 0,
      ),
    ],
    userInput: input,
  );

  AnyStep _personal() => const PersonalData()(
    id: 's-${'p'}${++_ids}',
    userInput: PersonalDataInput.empty,
    validationResult: PersonalDataErrors.none,
  );

  @override
  Future<RemoteFlowSnapshot> start({required String transactionId}) async {
    calls.add('start');
    return RemoteFlowSnapshot(flowId: 'f', history: [_select()]);
  }

  @override
  Future<RemoteFlowSnapshot> submit({
    required String flowId,
    required AnyStep step,
    required String command,
    required String transactionId,
  }) async {
    calls.add('submit:${step.id}');
    transactions.add(transactionId);
    final error = failWith;
    if (error != null) {
      failWith = null;
      throw ActionFailure(error);
    }
    if (step.type == const SelectCard()) {
      return RemoteFlowSnapshot(
        flowId: flowId,
        history: [
          _select(input: step.userInput as String?),
          _personal(),
        ],
      );
    }
    return RemoteFlowSnapshot.completed(
      flowId: flowId,
      result: const CardDecision(approved: true, creditLimit: 1),
    );
  }

  @override
  Future<RemoteFlowSnapshot> back({
    required String flowId,
    required String transactionId,
  }) => throw UnimplementedError();

  @override
  Future<void> cancel({required String flowId}) async => calls.add('cancel');
}

/// Drives the flow only through the use cases of the feature.
void main() {
  late _Gateway gateway;
  late StartCardRequest start;
  late SubmitCardRequestStep submit;
  late GoBackInCardRequest back;
  late CancelCardRequest cancel;
  late ObserveCardRequestStatus status;
  late ObserveCardRequestNavigation navigation;
  late RetryCardRequestAction retry;
  late DismissCardRequestError dismiss;
  late ObserveSelectCard observeSelect;
  late UpdateSelectCardInput updateSelect;
  late ObservePersonalData observePersonal;
  late UpdatePersonalDataInput updatePersonal;

  setUp(() {
    final flow = CardRequestFlow();
    gateway = _Gateway();
    final driver = CardRequestDriver(flow: flow, gateway: gateway);
    start = StartCardRequest(driver);
    submit = SubmitCardRequestStep(driver);
    back = GoBackInCardRequest(driver);
    cancel = CancelCardRequest(driver);
    status = ObserveCardRequestStatus(flow);
    navigation = ObserveCardRequestNavigation(flow);
    retry = RetryCardRequestAction(flow);
    dismiss = DismissCardRequestError(flow);
    observeSelect = ObserveSelectCard(flow);
    updateSelect = UpdateSelectCardInput(flow);
    observePersonal = ObservePersonalData(flow);
    updatePersonal = UpdatePersonalDataInput(flow);
  });

  test('before start nothing is started and the stack is empty', () {
    expect(status.current.isStarted, isFalse);
    expect(navigation.current.stack, isEmpty);
  });

  test('start shows the first step through its observer', () async {
    await start();
    expect(status.current.isStarted, isTrue);
    expect(navigation.current.stack, [const SelectCard()]);
    expect(observeSelect.current.payload.single.id, 'standard');
    expect(observeSelect.current.isEnabled, isTrue);
  });

  test('input updates reach the snapshot and submit sends them', () async {
    await start();
    updateSelect((_) => 'standard');
    expect(observeSelect.current.userInput, 'standard');

    final result = await submit(const SelectCard());
    expect(result, isA<ActionCompleted>());
    expect(navigation.current.stack, [
      const SelectCard(),
      const PersonalData(),
    ]);
    expect(observeSelect.current.isCurrent, isFalse);
    expect(observePersonal.current.isCurrent, isTrue);
    expect(gateway.calls, ['start', 'submit:s-select']);
  });

  test(
    'a late submit from a screen that is no longer current is rejected',
    () async {
      await start();
      updateSelect((_) => 'standard');
      await submit(const SelectCard());
      final late = await submit(const SelectCard());
      expect(late, isA<ActionRejected>());
      expect(gateway.calls, ['start', 'submit:s-select']);
    },
  );

  test('going back is local; a late input event is ignored', () async {
    await start();
    updateSelect((_) => 'standard');
    await submit(const SelectCard());
    final calls = gateway.calls.length;

    await back();
    expect(navigation.current.stack, [const SelectCard()]);
    expect(gateway.calls, hasLength(calls));

    // The step is gone from the history; a late input event is harmless.
    updatePersonal((i) => i.copyWith(fullName: 'x'));
    expect(() => observePersonal.current, throwsStateError);
    expect(observeSelect.current.userInput, 'standard');
  });

  test('a failed submit is retried with the same transaction id', () async {
    await start();
    updateSelect((_) => 'standard');
    gateway.failWith = const RemoteFlowException('down', code: 'X');

    final failed = await submit(const SelectCard());
    expect(failed, isA<ActionFailed>());
    final error = status.current.error!;
    expect(error.error, isA<RemoteFlowException>());
    expect(navigation.current.stack, [const SelectCard()]);

    final retried = await retry();
    expect(retried, isA<ActionCompleted>());
    expect(status.current.error, isNull);
    expect(gateway.transactions, hasLength(2));
    expect(gateway.transactions[0], gateway.transactions[1]);
    expect(navigation.current.stack.last, const PersonalData());
  });

  test('dismiss removes the error and a retry has nothing to do', () async {
    await start();
    updateSelect((_) => 'standard');
    gateway.failWith = const RemoteFlowException('down');
    await submit(const SelectCard());
    dismiss(status.current.error);
    expect(status.current.error, isNull);
    expect(await retry(), isNull);
  });

  test('the last submit completes the flow with the result', () async {
    await start();
    updateSelect((_) => 'standard');
    await submit(const SelectCard());
    final statuses = <FlowStatus>[];
    final subscription = status().listen(statuses.add);
    await submit(const PersonalData());
    await Future<void>.delayed(const Duration(milliseconds: 1));
    await subscription.cancel();

    final outcome = statuses.last.outcome;
    expect(outcome, isA<FlowCompleted>());
    expect(
      (outcome! as FlowCompleted).result,
      const CardDecision(approved: true, creditLimit: 1),
    );
  });

  test('cancel ends the run as cancelled and tells the backend', () async {
    await start();
    final statuses = <FlowStatus>[];
    final subscription = status().listen(statuses.add);
    await cancel();
    await Future<void>.delayed(const Duration(milliseconds: 1));
    await subscription.cancel();
    expect(statuses.last.outcome, isA<FlowCancelled>());
    expect(gateway.calls, ['start', 'cancel']);
  });
}
