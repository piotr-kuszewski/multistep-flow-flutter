import 'package:card_request_data/card_request_data.dart';
import 'package:card_request_domain/card_request_domain.dart';
import 'package:test/test.dart';

void main() {
  test('offers payload round trips and becomes domain offers', () {
    final map = {
      'offers': [
        {
          'id': 'premium',
          'name': 'Premium Card',
          'description': 'd',
          'creditLimit': 10000,
          'monthlyFee': 15,
        },
      ],
    };
    final dto = OffersPayloadDto.fromMap(map);
    expect(dto.toMap(), map);
    expect(dto.toDomain(), const [
      CardOffer(
        id: 'premium',
        name: 'Premium Card',
        description: 'd',
        creditLimit: 10000,
        monthlyFee: 15,
      ),
    ]);
  });

  test('selected offer', () {
    expect(SelectedOfferDto.fromDomain('standard').toMap(), {
      'offerId': 'standard',
    });
    expect(
      SelectedOfferDto.fromMap({'offerId': 'premium'}).toDomain(),
      'premium',
    );
    expect(SelectedOfferDto.fromMap({}).toDomain(), isNull);
  });

  test('personal data input round trips; missing fields are empty', () {
    const input = PersonalDataInput(fullName: 'Ada', monthlyIncome: 4000);
    final map = PersonalDataInputDto.fromDomain(input).toMap();
    expect(map, {'fullName': 'Ada', 'monthlyIncome': 4000});
    expect(PersonalDataInputDto.fromMap(map).toDomain(), input);
    expect(
      PersonalDataInputDto.fromMap({}).toDomain(),
      PersonalDataInput.empty,
    );
  });

  test('personal data errors carry only the keys that were sent', () {
    expect(
      PersonalDataErrorsDto.fromMap({'monthlyIncome': 'bad'}).toDomain(),
      const PersonalDataErrors(monthlyIncome: 'bad'),
    );
    expect(
      PersonalDataErrorsDto.fromMap({}).toDomain(),
      PersonalDataErrors.none,
    );
  });

  test('employment input and error', () {
    const input = EmploymentInput(employer: 'ACME', yearsEmployed: 4);
    final map = EmploymentInputDto.fromDomain(input).toMap();
    expect(map, {'employer': 'ACME', 'yearsEmployed': 4});
    expect(EmploymentInputDto.fromMap(map).toDomain(), input);
    expect(EmploymentInputDto.fromMap({}).toDomain(), EmploymentInput.empty);
    expect(
      EmploymentErrorDto.fromMap({
        'employer': 'Enter your employer',
      }).toDomain(),
      'Enter your employer',
    );
  });

  test('terms payload and accepted input', () {
    final terms = TermsPayloadDto.fromMap({
      'cardName': 'Premium Card',
      'creditLimit': 10000,
      'monthlyFee': 15,
    });
    expect(
      terms.toDomain(),
      const TermsSummary(
        cardName: 'Premium Card',
        creditLimit: 10000,
        monthlyFee: 15,
      ),
    );
    expect(TermsAcceptedDto.fromDomain(true).toMap(), {'accepted': true});
    expect(TermsAcceptedDto.fromMap({'accepted': true}).toDomain(), isTrue);
    expect(TermsAcceptedDto.fromMap({}).toDomain(), isFalse);
  });

  test('decision, approved and declined', () {
    expect(
      DecisionDto.fromMap({'approved': true, 'creditLimit': 2000}).toDomain(),
      const CardDecision(approved: true, creditLimit: 2000),
    );
    final declined = DecisionDto.fromMap({
      'approved': false,
      'reason': 'Too low',
    });
    expect(
      declined.toDomain(),
      const CardDecision(approved: false, reason: 'Too low'),
    );
    expect(DecisionDto.fromMap(declined.toMap()), declined);
  });
}
