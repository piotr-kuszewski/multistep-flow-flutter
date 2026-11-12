import 'package:card_request_domain/card_request_domain.dart';
import 'package:dart_mappable/dart_mappable.dart';

part 'card_request_dtos.mapper.dart';

// One DTO per JSON shape of BACKEND_CONTRACT.md. Field names are the wire
// names. Domain models stay plain; the DTOs convert at the data boundary.
// A part the backend did not send (null) is turned into the empty domain
// value by the codecs.

/// `{"id", "name", "description", "creditLimit", "monthlyFee"}`
@MappableClass()
class CardOfferDto with CardOfferDtoMappable {
  const CardOfferDto({
    required this.id,
    required this.name,
    required this.description,
    required this.creditLimit,
    required this.monthlyFee,
  });

  final String id;
  final String name;
  final String description;
  final int creditLimit;
  final int monthlyFee;

  CardOffer toDomain() => CardOffer(
    id: id,
    name: name,
    description: description,
    creditLimit: creditLimit,
    monthlyFee: monthlyFee,
  );

  static const fromMap = CardOfferDtoMapper.fromMap;
}

/// `SELECT_CARD` payload: `{"offers": [...]}`
@MappableClass()
class OffersPayloadDto with OffersPayloadDtoMappable {
  const OffersPayloadDto({required this.offers});

  final List<CardOfferDto> offers;

  List<CardOffer> toDomain() => [for (final o in offers) o.toDomain()];

  static const fromMap = OffersPayloadDtoMapper.fromMap;
}

/// `SELECT_CARD` input: `{"offerId": "standard"}`
@MappableClass()
class SelectedOfferDto with SelectedOfferDtoMappable {
  const SelectedOfferDto({this.offerId});

  const SelectedOfferDto.fromDomain(String? offerId) : this(offerId: offerId);

  final String? offerId;

  String? toDomain() => offerId;

  static const fromMap = SelectedOfferDtoMapper.fromMap;
}

/// `PERSONAL_DATA` input: `{"fullName", "monthlyIncome"}`
@MappableClass()
class PersonalDataInputDto with PersonalDataInputDtoMappable {
  const PersonalDataInputDto({this.fullName = '', this.monthlyIncome = 0});

  PersonalDataInputDto.fromDomain(PersonalDataInput input)
    : this(fullName: input.fullName, monthlyIncome: input.monthlyIncome);

  final String fullName;
  final int monthlyIncome;

  PersonalDataInput toDomain() =>
      PersonalDataInput(fullName: fullName, monthlyIncome: monthlyIncome);

  static const fromMap = PersonalDataInputDtoMapper.fromMap;
}

/// `PERSONAL_DATA` validation: a key only for a field with a problem.
@MappableClass()
class PersonalDataErrorsDto with PersonalDataErrorsDtoMappable {
  const PersonalDataErrorsDto({this.fullName, this.monthlyIncome});

  final String? fullName;
  final String? monthlyIncome;

  PersonalDataErrors toDomain() =>
      PersonalDataErrors(fullName: fullName, monthlyIncome: monthlyIncome);

  static const fromMap = PersonalDataErrorsDtoMapper.fromMap;
}

/// `EMPLOYMENT_DETAILS` input: `{"employer", "yearsEmployed"}`
@MappableClass()
class EmploymentInputDto with EmploymentInputDtoMappable {
  const EmploymentInputDto({this.employer = '', this.yearsEmployed = 0});

  EmploymentInputDto.fromDomain(EmploymentInput input)
    : this(employer: input.employer, yearsEmployed: input.yearsEmployed);

  final String employer;
  final int yearsEmployed;

  EmploymentInput toDomain() =>
      EmploymentInput(employer: employer, yearsEmployed: yearsEmployed);

  static const fromMap = EmploymentInputDtoMapper.fromMap;
}

/// `EMPLOYMENT_DETAILS` validation: `{"employer": "..."}`
@MappableClass()
class EmploymentErrorDto with EmploymentErrorDtoMappable {
  const EmploymentErrorDto({this.employer});

  final String? employer;

  String? toDomain() => employer;

  static const fromMap = EmploymentErrorDtoMapper.fromMap;
}

/// `REVIEW_TERMS` payload: `{"cardName", "creditLimit", "monthlyFee"}`
@MappableClass()
class TermsPayloadDto with TermsPayloadDtoMappable {
  const TermsPayloadDto({
    required this.cardName,
    required this.creditLimit,
    required this.monthlyFee,
  });

  final String cardName;
  final int creditLimit;
  final int monthlyFee;

  TermsSummary toDomain() => TermsSummary(
    cardName: cardName,
    creditLimit: creditLimit,
    monthlyFee: monthlyFee,
  );

  static const fromMap = TermsPayloadDtoMapper.fromMap;
}

/// `REVIEW_TERMS` input: `{"accepted": true}`
@MappableClass()
class TermsAcceptedDto with TermsAcceptedDtoMappable {
  const TermsAcceptedDto({this.accepted = false});

  const TermsAcceptedDto.fromDomain(bool accepted) : this(accepted: accepted);

  final bool accepted;

  bool toDomain() => accepted;

  static const fromMap = TermsAcceptedDtoMapper.fromMap;
}

/// `DECISION` payload and the `result` of the flow.
@MappableClass()
class DecisionDto with DecisionDtoMappable {
  const DecisionDto({required this.approved, this.creditLimit, this.reason});

  final bool approved;
  final int? creditLimit;
  final String? reason;

  CardDecision toDomain() => CardDecision(
    approved: approved,
    creditLimit: creditLimit,
    reason: reason,
  );

  static const fromMap = DecisionDtoMapper.fromMap;
}
