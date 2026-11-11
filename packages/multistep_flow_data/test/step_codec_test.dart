import 'package:multistep_flow_data/multistep_flow_data.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:test/test.dart';

import 'support/fixtures.dart';

void main() {
  group('StepCodec.decode', () {
    test('decodes id, payload, input and validation into a typed step', () {
      final step = personalDataCodec.decode({
        'id': 's-2',
        'type': 'PERSONAL_DATA',
        'input': {'fullName': 'Jane', 'monthlyIncome': 4000},
        'validation': {'fullName': 'Too short'},
      });

      expect(step.type, const PersonalData());
      expect(step.id, 's-2');
      expect(step.userInput,
          const PersonalInput(fullName: 'Jane', monthlyIncome: 4000));
      expect(
          step.validationResult, const PersonalErrors(fullName: 'Too short'));
    });

    test('decodes the payload', () {
      final step = selectCardCodec.decode(selectCardJson(offerId: 'premium'));

      expect(step.payload, const Offers(['Standard', 'Premium']));
      expect(step.userInput, const Selection('premium'));
    });

    test('calls the decoders with null for missing input and validation', () {
      final seen = <String, Object?>{};
      final codec = StepCodec<void, Selection, Selection?>(
        'X',
        // Any type works; only the decoders are observed.
        _XType(),
        input: (json) {
          seen['input'] = json;
          return const Selection('default');
        },
        validation: (json) {
          seen['validation'] = json;
          return null;
        },
        payload: (json) {
          seen['payload'] = json;
        },
      );

      final step = codec.decode({'id': 'x-1', 'type': 'X'});

      expect(seen.keys, containsAll(['input', 'validation', 'payload']));
      expect(seen['input'], isNull);
      expect(seen['validation'], isNull);
      expect(seen['payload'], isNull);
      expect(step.userInput, const Selection('default'));
      expect(step.validationResult, isNull);
    });

    test('passes explicit null values to the decoders as null', () {
      Object? seen = 'untouched';
      final codec = StepCodec<void, void, void>(
        'X',
        _VoidType(),
        input: (json) => seen = json,
      );

      codec.decode({'id': 'x-1', 'type': 'X', 'input': null});

      expect(seen, isNull);
    });

    test('without decoders the parts are null', () {
      const codec = StepCodec<void, String?, int?>('Y', _NullableType());

      final step = codec.decode({
        'id': 'y-1',
        'type': 'Y',
        'payload': {'ignored': true},
        'input': 'ignored',
        'validation': 'ignored',
      });

      expect(step.userInput, isNull);
      expect(step.validationResult, isNull);
      expect(step.id, 'y-1');
    });

    test('a missing id yields a step without id', () {
      final step = acknowledgeCodec.decode({'type': 'ACKNOWLEDGE'});

      expect(step.id, isNull);
    });

    test('a step type with all-void parts needs no decoders', () {
      final step =
          acknowledgeCodec.decode({'id': 'a-1', 'type': 'ACKNOWLEDGE'});

      expect(step.type, const Acknowledge());
      expect(step.id, 'a-1');
    });

    test('attaches the validator, which flow.updateUserInput runs', () async {
      final step = personalDataCodec.decode({
        'id': 's-2',
        'type': 'PERSONAL_DATA',
        'input': {'fullName': 'Jane', 'monthlyIncome': 1},
      });
      expect(step.validator, isA<PersonalValidator>());
      expect(step.validationResult, isNull);

      final flow = MultiStepFlow<Family>();
      await flow.start(step);
      flow.updateUserInput(
          const PersonalData(), (input) => input.copyWith(fullName: ''));

      expect(flow.state.currentStep.validationResult,
          const PersonalErrors(fullName: 'Enter your full name'));

      flow.updateUserInput(
          const PersonalData(), (input) => input.copyWith(fullName: 'Jo'));

      expect(flow.state.currentStep.validationResult, isNull);
    });

    test('a codec without validator yields steps without validator', () {
      final step = selectCardCodec.decode(selectCardJson());

      expect(step.validator, isNull);
    });
  });

  group('StepCodec.encodeInputOf', () {
    test('encodes the user input of a step', () {
      final step = personalDataCodec.decode({
        'id': 's-2',
        'type': 'PERSONAL_DATA',
        'input': {'fullName': 'Jane', 'monthlyIncome': 4000},
      });

      expect(personalDataCodec.encodeInputOf(step),
          {'fullName': 'Jane', 'monthlyIncome': 4000});
    });

    test('is null without encodeInput', () {
      final step =
          acknowledgeCodec.decode({'id': 'a-1', 'type': 'ACKNOWLEDGE'});

      expect(acknowledgeCodec.encodeInputOf(step), isNull);
    });
  });

  group('StepCodecs', () {
    final codecs = cardCodecs();

    test('decodes a step by its type name', () {
      final step = codecs.decode(selectCardJson(offerId: 'standard'));

      expect(step.type, const SelectCard());
      expect(step.id, 's-1');
      expect(step.userInput, const Selection('standard'));
    });

    test('decodes each registered type', () {
      expect(
          codecs.decode({
            'id': 'a',
            'type': 'REVIEW_TERMS',
            'payload': {'text': 't'}
          }).type,
          const ReviewTerms());
      expect(codecs.decode({'id': 'b', 'type': 'ACKNOWLEDGE'}).type,
          const Acknowledge());
    });

    test('an unknown type name throws UnknownStepTypeException', () {
      expect(
        () => codecs.decode({'id': 'z', 'type': 'FROM_THE_FUTURE'}),
        throwsA(isA<UnknownStepTypeException>()
            .having((e) => e.type, 'type', 'FROM_THE_FUTURE')),
      );
    });

    test('a missing type throws UnknownStepTypeException', () {
      expect(() => codecs.decode({'id': 'z'}),
          throwsA(isA<UnknownStepTypeException>()));
    });

    test('of(step) returns the codec of the step type', () {
      final step = const PersonalData()(userInput: const PersonalInput());

      expect(codecs.of(step), same(personalDataCodec));
    });

    test('of(step) throws for a type without codec', () {
      final step = const Orphan()();

      expect(
        () => codecs.of(step),
        throwsA(isA<UnknownStepTypeException>()
            .having((e) => e.type, 'type', 'Orphan')),
      );
    });

    test('encodeInputOf encodes through the codec of the step', () {
      final step = const SelectCard()(
          payload: const Offers([]), userInput: const Selection('premium'));

      expect(codecs.of(step).encodeInputOf(step), {'offerId': 'premium'});
    });

    test('UnknownStepTypeException.toString names the type', () {
      expect(const UnknownStepTypeException('FOO').toString(), contains('FOO'));
    });
  });

  group('FlowRequest.path', () {
    test('start is the empty path', () {
      expect(const FlowRequest(FlowOperation.start).path, '');
    });

    test('submit', () {
      expect(const FlowRequest(FlowOperation.submit, flowId: 'f-9').path,
          'f-9/submit');
    });

    test('back', () {
      expect(const FlowRequest(FlowOperation.back, flowId: 'f-9').path,
          'f-9/back');
    });

    test('cancel', () {
      expect(const FlowRequest(FlowOperation.cancel, flowId: 'f-9').path,
          'f-9/cancel');
    });

    test('the body defaults to empty', () {
      expect(const FlowRequest(FlowOperation.start).body, isEmpty);
    });
  });

  group('FlowTransportException.fromErrorBody', () {
    test('reads a full body', () {
      final error = FlowTransportException.fromErrorBody({
        'code': 'FLOW_EXPIRED',
        'message': 'The application has expired.',
        'retryable': false,
      });

      expect(error.code, 'FLOW_EXPIRED');
      expect(error.message, 'The application has expired.');
      expect(error.retryable, isFalse);
    });

    test('reads retryable true', () {
      final error = FlowTransportException.fromErrorBody(
          {'code': 'FLOW_BUSY', 'message': 'Busy', 'retryable': true});

      expect(error.retryable, isTrue);
    });

    test('a partial body falls back to defaults', () {
      final error = FlowTransportException.fromErrorBody({'code': 'X'});

      expect(error.code, 'X');
      expect(error.message, 'Request failed');
      expect(error.retryable, isTrue);
    });

    test('a partial body uses the fallback message', () {
      final error = FlowTransportException.fromErrorBody(
        {'retryable': false},
        fallbackMessage: 'HTTP 409',
      );

      expect(error.message, 'HTTP 409');
      expect(error.code, isNull);
      expect(error.retryable, isFalse);
    });

    test('the body message wins over the fallback message', () {
      final error = FlowTransportException.fromErrorBody(
        {'message': 'From body'},
        fallbackMessage: 'fallback',
      );

      expect(error.message, 'From body');
    });

    test('a non-map body is retryable with the fallback message', () {
      final error = FlowTransportException.fromErrorBody(
        '<html>502</html>',
        fallbackMessage: 'Bad gateway',
      );

      expect(error.message, 'Bad gateway');
      expect(error.code, isNull);
      expect(error.retryable, isTrue);
    });

    test('a null body without fallback uses the defaults', () {
      final error = FlowTransportException.fromErrorBody(null);

      expect(error.message, 'Request failed');
      expect(error.code, isNull);
      expect(error.retryable, isTrue);
    });

    test('the constructor defaults to retryable', () {
      expect(const FlowTransportException('x').retryable, isTrue);
    });
  });
}

final class _XType extends StepType<void, Selection, Selection?> {
  const _XType();
}

final class _VoidType extends StepType<void, void, void> {
  const _VoidType();
}

final class _NullableType extends StepType<void, String?, int?> {
  const _NullableType();
}
