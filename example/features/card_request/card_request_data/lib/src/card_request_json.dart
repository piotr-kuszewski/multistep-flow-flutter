import 'package:card_request_domain/card_request_domain.dart';
import 'package:multistep_flow_data/multistep_flow_data.dart';

// JSON <-> domain models, in the shapes of BACKEND_CONTRACT.md. Decoders take
// `null` for "the backend sent nothing" and fall back to the empty value.

List<CardOffer> cardOffersFromJson(Object? json) => [
  for (final offer in (json! as JsonMap)['offers']! as List<Object?>)
    _cardOfferFromJson(offer! as JsonMap),
];

CardOffer _cardOfferFromJson(JsonMap json) => CardOffer(
  id: json['id']! as String,
  name: json['name']! as String,
  description: json['description']! as String,
  creditLimit: (json['creditLimit']! as num).toInt(),
  monthlyFee: (json['monthlyFee']! as num).toInt(),
);

String? selectedOfferFromJson(Object? json) =>
    (json as JsonMap?)?['offerId'] as String?;

JsonMap selectedOfferToJson(String? offerId) => {'offerId': offerId};

PersonalDataInput personalDataFromJson(Object? json) {
  final map = json as JsonMap?;
  return PersonalDataInput(
    fullName: map?['fullName'] as String? ?? '',
    monthlyIncome: (map?['monthlyIncome'] as num?)?.toInt() ?? 0,
  );
}

JsonMap personalDataToJson(PersonalDataInput input) => {
  'fullName': input.fullName,
  'monthlyIncome': input.monthlyIncome,
};

PersonalDataErrors personalDataErrorsFromJson(Object? json) {
  final map = json as JsonMap?;
  return PersonalDataErrors(
    fullName: map?['fullName'] as String?,
    monthlyIncome: map?['monthlyIncome'] as String?,
  );
}

EmploymentInput employmentFromJson(Object? json) {
  final map = json as JsonMap?;
  return EmploymentInput(
    employer: map?['employer'] as String? ?? '',
    yearsEmployed: (map?['yearsEmployed'] as num?)?.toInt() ?? 0,
  );
}

JsonMap employmentToJson(EmploymentInput input) => {
  'employer': input.employer,
  'yearsEmployed': input.yearsEmployed,
};

String? employerErrorFromJson(Object? json) =>
    (json as JsonMap?)?['employer'] as String?;

TermsSummary termsFromJson(Object? json) {
  final map = json! as JsonMap;
  return TermsSummary(
    cardName: map['cardName']! as String,
    creditLimit: (map['creditLimit']! as num).toInt(),
    monthlyFee: (map['monthlyFee']! as num).toInt(),
  );
}

bool termsAcceptedFromJson(Object? json) =>
    (json as JsonMap?)?['accepted'] == true;

JsonMap termsAcceptedToJson(bool accepted) => {'accepted': accepted};

/// The payload of the `DECISION` step and the `result` of the flow.
CardDecision cardDecisionFromJson(Object? json) {
  final map = json! as JsonMap;
  return CardDecision(
    approved: map['approved']! as bool,
    creditLimit: (map['creditLimit'] as num?)?.toInt(),
    reason: map['reason'] as String?,
  );
}
