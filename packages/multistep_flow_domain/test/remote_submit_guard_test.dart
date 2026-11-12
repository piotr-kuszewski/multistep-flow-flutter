import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:multistep_flow_domain/remote.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

class _Gateway implements RemoteFlowGateway {
  RemoteFlowSnapshot Function()? onStart;
  RemoteFlowSnapshot Function(AnyStep step)? onSubmit;
  final List<AnyStep> submittedSteps = [];

  @override
  Future<RemoteFlowSnapshot> start({required String transactionId}) async =>
      onStart!();

  @override
  Future<RemoteFlowSnapshot> submit({
    required String flowId,
    required AnyStep step,
    required String command,
    required String transactionId,
  }) async {
    submittedSteps.add(step);
    return onSubmit!(step);
  }

  @override
  Future<RemoteFlowSnapshot> back({
    required String flowId,
    required String transactionId,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> cancel({required String flowId}) async {}
}

void main() {
  late _Gateway gateway;
  late TestFlow flow;
  late RemoteFlowDriver<Family> driver;

  setUp(() async {
    gateway = _Gateway();
    flow = TestFlow();
    driver = RemoteFlowDriver(flow: flow, gateway: gateway);
    gateway.onStart = () => RemoteFlowSnapshot(
          flowId: 'flow-1',
          history: [const First()(id: 's1'), const Second()(id: 's2')],
        );
    gateway.onSubmit = (step) => RemoteFlowSnapshot(
          flowId: 'flow-1',
          history: [
            const First()(id: 's1'),
            const Second()(id: 's2'),
            const Fourth()(id: 's3'),
          ],
        );
    await driver.start();
  });

  group('RemoteFlowDriver.submit(onlyFrom:)', () {
    test('submits when the current step has the given type', () async {
      final result = await driver.submit(onlyFrom: const Second());

      expect(result, isA<ActionCompleted>());
      expect(gateway.submittedSteps.single, const Second()(id: 's2'));
      expect(flow.state.currentStep.type, const Fourth());
    });

    test('is rejected without a gateway call when the step does not match',
        () async {
      final before = flow.state;

      final result = await driver.submit(onlyFrom: const First());

      expect(result, rejectedWith(RejectionReason.stepNotSupported));
      expect(gateway.submittedSteps, isEmpty);
      expect(flow.state, same(before));
      expect(flow.state.error, isNull);
    });

    test('a late tap after the flow moved on is rejected', () async {
      await driver.submit(onlyFrom: const Second());
      gateway.submittedSteps.clear();

      final late = await driver.submit(onlyFrom: const Second());

      expect(late, rejectedWith(RejectionReason.stepNotSupported));
      expect(gateway.submittedSteps, isEmpty);
    });

    test('without onlyFrom any current step is submitted', () async {
      final result = await driver.submit();

      expect(result, isA<ActionCompleted>());
      expect(gateway.submittedSteps, hasLength(1));
    });
  });
}
