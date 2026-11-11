import 'package:card_request_domain/card_request_domain.dart';
import 'package:test/test.dart';

void main() {
  test('local rules: a name is needed, zero income passes locally', () {
    expect(
      PersonalDataRules.check(const PersonalDataInput()).fullName,
      isNotNull,
    );
    final errors = PersonalDataRules.check(
      const PersonalDataInput(fullName: 'Ada', monthlyIncome: 0),
    );
    expect(errors.isEmpty, isTrue);
  });

  test(
    'the validator keeps server messages of fields that did not change',
    () async {
      final flow = CardRequestFlow();
      await flow.start(
        const PersonalData()(
          userInput: const PersonalDataInput(fullName: 'Ada', monthlyIncome: 0),
          validationResult: const PersonalDataErrors(
            monthlyIncome: 'Income must be positive',
          ),
          validator: PersonalDataValidator(),
        ),
      );

      flow.updateUserInput(
        const PersonalData(),
        (i) => i.copyWith(fullName: 'Ada L'),
      );
      expect(
        flow.requireStep(const PersonalData()).validationResult.monthlyIncome,
        'Income must be positive',
      );

      flow.updateUserInput(
        const PersonalData(),
        (i) => i.copyWith(monthlyIncome: 10),
      );
      expect(
        flow.requireStep(const PersonalData()).validationResult.isEmpty,
        isTrue,
      );
    },
  );
}
