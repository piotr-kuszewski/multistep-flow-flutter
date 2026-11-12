import 'package:card_request_data/card_request_data.dart';
import 'package:card_request_domain/card_request_domain.dart';
import 'package:dio/dio.dart';
import 'package:multistep_flow_data/multistep_flow_data.dart';
import 'package:test/test.dart';

void main() {
  final codecs = cardRequestStepCodecs();

  JsonMap step(
    String type, {
    Object? payload,
    Object? input,
    Object? validation,
  }) => {
    'id': 's-1',
    'type': type,
    'payload': ?payload,
    'input': ?input,
    'validation': ?validation,
  };

  test(
    'every step type round trips: the input encodes to what was decoded',
    () {
      final inputs = <String, Object?>{
        'SELECT_CARD': {'offerId': 'standard'},
        'PERSONAL_DATA': {'fullName': 'Ada', 'monthlyIncome': 4000},
        'EMPLOYMENT_DETAILS': {'employer': 'ACME', 'yearsEmployed': 2},
        'REVIEW_TERMS': {'accepted': true},
      };
      final payloads = <String, Object?>{
        'SELECT_CARD': {
          'offers': [
            {
              'id': 'standard',
              'name': 'Standard Card',
              'description': 'd',
              'creditLimit': 2000,
              'monthlyFee': 0,
            },
          ],
        },
        'REVIEW_TERMS': {'cardName': 'c', 'creditLimit': 1, 'monthlyFee': 0},
        'DECISION': {'approved': true, 'creditLimit': 2000},
      };
      for (final type in [...inputs.keys, 'DECISION']) {
        final decoded = codecs.decode(
          step(type, payload: payloads[type], input: inputs[type]),
        );
        expect(decoded.id, 's-1');
        expect(codecs.of(decoded).name, type);
        expect(codecs.of(decoded).encodeInputOf(decoded), inputs[type]);
      }
    },
  );

  test('payloads become domain models', () {
    final select = const SelectCard().of(
      codecs.decode(
        step(
          'SELECT_CARD',
          payload: {
            'offers': [
              {
                'id': 'premium',
                'name': 'Premium Card',
                'description': 'd',
                'creditLimit': 10000,
                'monthlyFee': 15,
              },
            ],
          },
        ),
      ),
    )!;
    expect(select.payload.single.name, 'Premium Card');
    expect(select.userInput, isNull);

    final terms = const ReviewTerms().of(
      codecs.decode(
        step(
          'REVIEW_TERMS',
          payload: {
            'cardName': 'Premium Card',
            'creditLimit': 10000,
            'monthlyFee': 15,
          },
        ),
      ),
    )!;
    expect(
      terms.payload,
      const TermsSummary(
        cardName: 'Premium Card',
        creditLimit: 10000,
        monthlyFee: 15,
      ),
    );
    expect(terms.userInput, isFalse);
  });

  test('personal data carries input, validation and the local validator', () {
    final typed = const PersonalData().of(
      codecs.decode(
        step(
          'PERSONAL_DATA',
          input: {'fullName': 'Ada', 'monthlyIncome': 4000},
          validation: {'monthlyIncome': 'bad'},
        ),
      ),
    )!;
    expect(
      typed.userInput,
      const PersonalDataInput(fullName: 'Ada', monthlyIncome: 4000),
    );
    expect(
      typed.validationResult,
      const PersonalDataErrors(monthlyIncome: 'bad'),
    );
    expect(typed.validator, isA<PersonalDataValidator>());
  });

  test('a missing input and validation become the empty values', () {
    final personal = codecs.decode(step('PERSONAL_DATA'));
    expect(personal.userInput, PersonalDataInput.empty);
    expect(personal.validationResult, PersonalDataErrors.none);
    final employment = codecs.decode(step('EMPLOYMENT_DETAILS'));
    expect(employment.userInput, EmploymentInput.empty);
    expect(employment.validationResult, isNull);
  });

  test('an unknown type throws UnknownStepTypeException', () {
    expect(
      () => codecs.decode(step('TELEPORT')),
      throwsA(isA<UnknownStepTypeException>()),
    );
  });

  test('the gateway decodes the envelope and the result of the flow', () {
    final dio = Dio()
      ..httpClientAdapter = FakeCardRequestHttpAdapter(
        FakeCardRequestBackend(latency: Duration.zero),
      );
    final gateway = cardRequestGateway(
      RetrofitFlowTransport(CardRequestApi(dio)),
    );
    final running = gateway.decodeSnapshot({
      'flowId': 'f',
      'status': 'ACTIVE',
      'steps': [
        step(
          'REVIEW_TERMS',
          payload: {'cardName': 'c', 'creditLimit': 1, 'monthlyFee': 0},
        ),
      ],
    });
    expect(running.isCompleted, isFalse);
    expect(running.currentStep.id, 's-1');

    final done = gateway.decodeSnapshot({
      'flowId': 'f',
      'status': 'COMPLETED',
      'result': {'approved': true, 'creditLimit': 2000},
    });
    expect(done.isCompleted, isTrue);
    expect(done.result, const CardDecision(approved: true, creditLimit: 2000));
  });
}
