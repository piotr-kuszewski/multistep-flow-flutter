import 'package:multistep_flow_data/multistep_flow_data.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

Matcher failure({required bool retryAllowed, Matcher? error}) =>
    isA<ActionFailure>()
        .having((f) => f.retryAllowed, 'retryAllowed', retryAllowed)
        .having((f) => f.error, 'error', error ?? anything);

void main() {
  late ScriptedTransport transport;
  late JsonRemoteFlowGateway gateway;

  setUp(() {
    transport = ScriptedTransport();
    gateway = JsonRemoteFlowGateway(transport: transport, codecs: cardCodecs());
  });

  group('requests', () {
    test('start sends only the transactionId without startParams', () async {
      transport.answer(activeEnvelope([selectCardJson()]));

      await gateway.start(transactionId: 't-1');

      final request = transport.requests.single;
      expect(request.operation, FlowOperation.start);
      expect(request.flowId, isNull);
      expect(request.path, '');
      expect(request.body, {'transactionId': 't-1'});
    });

    test('start sends startParams as params', () async {
      gateway = JsonRemoteFlowGateway(
        transport: transport,
        codecs: cardCodecs(),
        startParams: {'productId': 'gold', 'campaign': 7},
      );
      transport.answer(activeEnvelope([selectCardJson()]));

      await gateway.start(transactionId: 't-1');

      expect(transport.requests.single.body, {
        'transactionId': 't-1',
        'params': {'productId': 'gold', 'campaign': 7},
      });
    });

    test('submit sends stepId, stepType, command, encoded input, transactionId',
        () async {
      transport.answer(activeEnvelope([selectCardJson()]));
      final step = const PersonalData()(
        id: 's-2',
        userInput: const PersonalInput(fullName: 'Jane', monthlyIncome: 4000),
      );

      await gateway.submit(
        flowId: 'f-1',
        step: step,
        command: 'next',
        transactionId: 't-2',
      );

      final request = transport.requests.single;
      expect(request.operation, FlowOperation.submit);
      expect(request.flowId, 'f-1');
      expect(request.path, 'f-1/submit');
      expect(request.body, {
        'stepId': 's-2',
        'stepType': 'PERSONAL_DATA',
        'command': 'next',
        'input': {'fullName': 'Jane', 'monthlyIncome': 4000},
        'transactionId': 't-2',
      });
    });

    test('submit sends a custom command and null input for input-less steps',
        () async {
      transport.answer(activeEnvelope([selectCardJson()]));

      await gateway.submit(
        flowId: 'f-1',
        step: const Acknowledge()(id: 'a-1'),
        command: 'skip',
        transactionId: 't-3',
      );

      expect(transport.requests.single.body, {
        'stepId': 'a-1',
        'stepType': 'ACKNOWLEDGE',
        'command': 'skip',
        'input': null,
        'transactionId': 't-3',
      });
    });

    test('back sends the transactionId', () async {
      transport.answer(activeEnvelope([selectCardJson()], canGoBack: false));

      await gateway.back(flowId: 'f-1', transactionId: 't-4');

      final request = transport.requests.single;
      expect(request.operation, FlowOperation.back);
      expect(request.path, 'f-1/back');
      expect(request.body, {'transactionId': 't-4'});
    });

    test('cancel sends a cancel request without body', () async {
      transport.answer(<String, Object?>{});

      await gateway.cancel(flowId: 'f-1');

      final request = transport.requests.single;
      expect(request.operation, FlowOperation.cancel);
      expect(request.path, 'f-1/cancel');
      expect(request.body, isEmpty);
    });
  });

  group('decoding the envelope', () {
    test('an ACTIVE envelope becomes a snapshot with typed history', () async {
      transport.answer(activeEnvelope([
        selectCardJson(offerId: 'standard'),
        {
          'id': 's-2',
          'type': 'PERSONAL_DATA',
          'input': {'fullName': '', 'monthlyIncome': 0},
          'validation': {'fullName': 'Enter your full name'},
        },
      ], flowId: 'f-7'));

      final snapshot = await gateway.start(transactionId: 't-1');

      expect(snapshot.flowId, 'f-7');
      expect(snapshot.isCompleted, isFalse);
      expect(snapshot.canGoBack, isFalse);
      expect(snapshot.history.map((s) => s.id), ['s-1', 's-2']);
      expect(snapshot.history.map((s) => s.type),
          [const SelectCard(), const PersonalData()]);
      expect(snapshot.history.first.userInput, const Selection('standard'));
      expect(snapshot.currentStep.id, 's-2');
      expect(snapshot.currentStep.validationResult,
          const PersonalErrors(fullName: 'Enter your full name'));
    });

    test('canGoBack is read from the envelope', () async {
      transport.answer(activeEnvelope([selectCardJson()], canGoBack: true));

      final snapshot = await gateway.start(transactionId: 't-1');

      expect(snapshot.canGoBack, isTrue);
    });

    test('COMPLETED without decodeResult passes the raw result', () async {
      transport.answer({
        'flowId': 'f-1',
        'status': 'COMPLETED',
        'result': {'approved': true, 'creditLimit': 5000},
      });

      final snapshot = await gateway.start(transactionId: 't-1');

      expect(snapshot.isCompleted, isTrue);
      expect(snapshot.flowId, 'f-1');
      expect(snapshot.history, isEmpty);
      expect(snapshot.result, {'approved': true, 'creditLimit': 5000});
    });

    test('COMPLETED with decodeResult passes the decoded result', () async {
      gateway = JsonRemoteFlowGateway(
        transport: transport,
        codecs: cardCodecs(),
        decodeResult: CardDecision.fromJson,
      );
      transport.answer({
        'flowId': 'f-1',
        'status': 'COMPLETED',
        'result': {'approved': true, 'creditLimit': 5000},
      });

      final snapshot = await gateway.start(transactionId: 't-1');

      expect(snapshot.result,
          const CardDecision(approved: true, creditLimit: 5000));
    });

    test('COMPLETED without result has a null result', () async {
      transport.answer({'flowId': 'f-1', 'status': 'COMPLETED'});

      final snapshot = await gateway.start(transactionId: 't-1');

      expect(snapshot.isCompleted, isTrue);
      expect(snapshot.result, isNull);
    });

    test('decodeSnapshot is usable directly', () {
      final snapshot =
          gateway.decodeSnapshot(activeEnvelope([selectCardJson()]));

      expect(snapshot.currentStep.type, const SelectCard());
    });
  });

  group('error mapping', () {
    test('a non-retryable FlowTransportException is not retryable', () {
      const cause = FlowTransportException('Gone',
          code: 'FLOW_EXPIRED', retryable: false);
      transport.answer(cause);

      expect(gateway.start(transactionId: 't-1'),
          throwsA(failure(retryAllowed: false, error: same(cause))));
    });

    test('a retryable FlowTransportException is retryable', () {
      const cause = FlowTransportException('Busy', code: 'FLOW_BUSY');
      transport.answer(cause);

      expect(gateway.start(transactionId: 't-1'),
          throwsA(failure(retryAllowed: true, error: same(cause))));
    });

    test('the mapping applies to submit and back too', () async {
      const cause = FlowTransportException('Gone', retryable: false);
      transport
        ..answer(cause)
        ..answer(cause);

      await expectLater(
        gateway.submit(
          flowId: 'f-1',
          step: const Acknowledge()(id: 'a'),
          command: 'next',
          transactionId: 't',
        ),
        throwsA(failure(retryAllowed: false, error: same(cause))),
      );
      await expectLater(gateway.back(flowId: 'f-1', transactionId: 't'),
          throwsA(failure(retryAllowed: false, error: same(cause))));
    });

    test('any other error is retryable and kept as the cause', () {
      final cause = StateError('socket closed');
      transport.answer(cause);

      expect(gateway.start(transactionId: 't-1'),
          throwsA(failure(retryAllowed: true, error: same(cause))));
    });

    test('an ActionFailure from the transport is passed through', () {
      const original = ActionFailure('custom', retryAllowed: false);
      transport.answer(original);

      expect(gateway.start(transactionId: 't-1'), throwsA(same(original)));
    });

    test('an unknown step type in the answer is not retryable', () {
      transport.answer(activeEnvelope([
        {'id': 'z', 'type': 'FROM_THE_FUTURE'},
      ]));

      expect(
        gateway.start(transactionId: 't-1'),
        throwsA(failure(
            retryAllowed: false, error: isA<UnknownStepTypeException>())),
      );
    });

    test('submitting a step without codec is not retryable and sends nothing',
        () async {
      // Wrapped in an async closure: the gateway reports this synchronously.
      await expectLater(
        () async => await gateway.submit(
          flowId: 'f-1',
          step: const Orphan()(id: 'o-1'),
          command: 'next',
          transactionId: 't',
        ),
        throwsA(failure(
            retryAllowed: false, error: isA<UnknownStepTypeException>())),
      );
      expect(transport.requests, isEmpty);
    });

    group('malformed envelope is not retryable', () {
      final cases = <String, JsonMap>{
        'missing flowId': {
          'status': 'ACTIVE',
          'steps': [selectCardJson()],
        },
        'empty steps': {
          'flowId': 'f-1',
          'status': 'ACTIVE',
          'steps': <Object?>[]
        },
        'steps not a list': {
          'flowId': 'f-1',
          'status': 'ACTIVE',
          'steps': 'nope',
        },
        'missing steps': {'flowId': 'f-1', 'status': 'ACTIVE'},
        'a step that is not an object': {
          'flowId': 'f-1',
          'status': 'ACTIVE',
          'steps': ['nope'],
        },
        'a payload that cannot be decoded': {
          'flowId': 'f-1',
          'status': 'ACTIVE',
          'steps': [
            {'id': 's', 'type': 'REVIEW_TERMS', 'payload': 'not an object'},
          ],
        },
      };
      for (final entry in cases.entries) {
        test(entry.key, () {
          transport.answer(entry.value);

          expect(gateway.start(transactionId: 't-1'),
              throwsA(failure(retryAllowed: false)));
        });
      }
    });
  });
}
