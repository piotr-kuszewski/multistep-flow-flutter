import 'package:multistep_flow_domain/multistep_flow_domain.dart';

import 'card_request_models.dart';

/// Base of the card request step types: payload [P], user input [I] and
/// validation result [V].
sealed class CardRequestStep<P, I, V> extends StepType<P, I, V> {
  const CardRequestStep();
}

typedef AnyCardRequestStep = CardRequestStep<Object?, Object?, Object?>;

/// Choose a card. The input is the id of the selected offer.
final class SelectCard extends CardRequestStep<List<CardOffer>, String?, void> {
  const SelectCard();
}

/// Name and income. The validation result carries per field messages from the
/// local validator or the backend.
final class PersonalData
    extends CardRequestStep<void, PersonalDataInput, PersonalDataErrors> {
  const PersonalData();
}

/// Employment details. The backend asks for them only for the premium card.
/// The validation result is the message for the employer field.
final class EmploymentDetails
    extends CardRequestStep<void, EmploymentInput, String?> {
  const EmploymentDetails();
}

/// Terms to accept. The input says whether the user accepted them.
final class ReviewTerms extends CardRequestStep<TermsSummary, bool, void> {
  const ReviewTerms();
}

/// The decision of the bank.
final class Decision extends CardRequestStep<CardDecision, void, void> {
  const Decision();
}
