import 'package:card_request_domain/card_request_domain.dart';
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';

/// One cubit per step screen. Input goes to the flow; the button asks the
/// driver to send the step to the backend.

class SelectCardCubit extends FlowStepCubit<List<CardOffer>, String?, void> {
  SelectCardCubit(CardRequestFlow flow, this._driver)
    : super(flow: flow, type: const SelectCard());

  final CardRequestDriver _driver;

  void select(String offerId) => updateInput((_) => offerId);

  Future<void> continuePressed() => act(_driver.submit);
}

class PersonalDataCubit
    extends FlowStepCubit<void, PersonalDataInput, PersonalDataErrors> {
  PersonalDataCubit(CardRequestFlow flow, this._driver)
    : super(flow: flow, type: const PersonalData());

  final CardRequestDriver _driver;

  void fullNameChanged(String value) =>
      updateInput((input) => input.copyWith(fullName: value));

  void monthlyIncomeChanged(int value) =>
      updateInput((input) => input.copyWith(monthlyIncome: value));

  Future<void> continuePressed() => act(_driver.submit);
}

class EmploymentCubit extends FlowStepCubit<void, EmploymentInput, String?> {
  EmploymentCubit(CardRequestFlow flow, this._driver)
    : super(flow: flow, type: const EmploymentDetails());

  final CardRequestDriver _driver;

  void employerChanged(String value) =>
      updateInput((input) => input.copyWith(employer: value));

  void yearsEmployedChanged(int value) =>
      updateInput((input) => input.copyWith(yearsEmployed: value));

  Future<void> continuePressed() => act(_driver.submit);
}

class ReviewTermsCubit extends FlowStepCubit<TermsSummary, bool, void> {
  ReviewTermsCubit(CardRequestFlow flow, this._driver)
    : super(flow: flow, type: const ReviewTerms());

  final CardRequestDriver _driver;

  void acceptedChanged(bool accepted) => updateInput((_) => accepted);

  Future<void> continuePressed() => act(_driver.submit);
}

/// The last step has no input: "Done" confirms the decision.
class DecisionCubit extends FlowStepCubit<CardDecision, void, void> {
  DecisionCubit(CardRequestFlow flow, this._driver)
    : super(flow: flow, type: const Decision());

  final CardRequestDriver _driver;

  Future<void> done() => act(_driver.submit);
}
