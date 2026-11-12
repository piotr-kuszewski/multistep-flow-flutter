import 'package:card_request_domain/card_request_domain.dart';
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';

// One bloc per step screen. Input events go to the update use case of the
// step; the button events send the step to the backend.

sealed class SelectCardEvent extends FlowStepEvent {
  const SelectCardEvent();
}

final class OfferSelected extends SelectCardEvent {
  const OfferSelected(this.offerId);

  final String offerId;
}

final class SelectCardContinuePressed extends SelectCardEvent {
  const SelectCardContinuePressed();
}

class SelectCardBloc extends FlowStepBloc<List<CardOffer>, String?, void> {
  SelectCardBloc({
    required ObserveSelectCard observe,
    required UpdateSelectCardInput update,
    required SubmitCardRequestStep submit,
  }) : super(observe) {
    on<OfferSelected>((event, _) => update((_) => event.offerId));
    on<SelectCardContinuePressed>((_, _) => submit(const SelectCard()));
  }
}

sealed class PersonalDataEvent extends FlowStepEvent {
  const PersonalDataEvent();
}

final class FullNameChanged extends PersonalDataEvent {
  const FullNameChanged(this.value);

  final String value;
}

final class MonthlyIncomeChanged extends PersonalDataEvent {
  const MonthlyIncomeChanged(this.value);

  final int value;
}

final class PersonalDataContinuePressed extends PersonalDataEvent {
  const PersonalDataContinuePressed();
}

class PersonalDataBloc
    extends FlowStepBloc<void, PersonalDataInput, PersonalDataErrors> {
  PersonalDataBloc({
    required ObservePersonalData observe,
    required UpdatePersonalDataInput update,
    required SubmitCardRequestStep submit,
  }) : super(observe) {
    on<FullNameChanged>(
      (event, _) => update((input) => input.copyWith(fullName: event.value)),
    );
    on<MonthlyIncomeChanged>(
      (event, _) =>
          update((input) => input.copyWith(monthlyIncome: event.value)),
    );
    on<PersonalDataContinuePressed>((_, _) => submit(const PersonalData()));
  }
}

sealed class EmploymentEvent extends FlowStepEvent {
  const EmploymentEvent();
}

final class EmployerChanged extends EmploymentEvent {
  const EmployerChanged(this.value);

  final String value;
}

final class YearsEmployedChanged extends EmploymentEvent {
  const YearsEmployedChanged(this.value);

  final int value;
}

final class EmploymentContinuePressed extends EmploymentEvent {
  const EmploymentContinuePressed();
}

class EmploymentBloc extends FlowStepBloc<void, EmploymentInput, String?> {
  EmploymentBloc({
    required ObserveEmploymentDetails observe,
    required UpdateEmploymentDetailsInput update,
    required SubmitCardRequestStep submit,
  }) : super(observe) {
    on<EmployerChanged>(
      (event, _) => update((input) => input.copyWith(employer: event.value)),
    );
    on<YearsEmployedChanged>(
      (event, _) =>
          update((input) => input.copyWith(yearsEmployed: event.value)),
    );
    on<EmploymentContinuePressed>((_, _) => submit(const EmploymentDetails()));
  }
}

sealed class ReviewTermsEvent extends FlowStepEvent {
  const ReviewTermsEvent();
}

final class TermsAcceptedChanged extends ReviewTermsEvent {
  const TermsAcceptedChanged(this.accepted);

  final bool accepted;
}

final class ReviewTermsContinuePressed extends ReviewTermsEvent {
  const ReviewTermsContinuePressed();
}

class ReviewTermsBloc extends FlowStepBloc<TermsSummary, bool, void> {
  ReviewTermsBloc({
    required ObserveReviewTerms observe,
    required UpdateReviewTermsInput update,
    required SubmitCardRequestStep submit,
  }) : super(observe) {
    on<TermsAcceptedChanged>((event, _) => update((_) => event.accepted));
    on<ReviewTermsContinuePressed>((_, _) => submit(const ReviewTerms()));
  }
}

sealed class DecisionEvent extends FlowStepEvent {
  const DecisionEvent();
}

final class DonePressed extends DecisionEvent {
  const DonePressed();
}

/// The last step has no input: "Done" confirms the decision.
class DecisionBloc extends FlowStepBloc<CardDecision, void, void> {
  DecisionBloc({
    required ObserveDecision observe,
    required SubmitCardRequestStep submit,
  }) : super(observe) {
    on<DonePressed>((_, _) => submit(const Decision()));
  }
}
