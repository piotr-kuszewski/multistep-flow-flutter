import 'package:multistep_flow_domain/multistep_flow_domain.dart';

import 'card_request_driver.dart';
import 'card_request_flow.dart';
import 'card_request_models.dart';
import 'card_request_steps.dart';

// Flow-wide use cases. Presentation receives these and never sees the flow
// or the driver.

/// Creates the flow on the backend and starts the local flow with its answer.
/// A failure is thrown: there is no started flow yet that could hold it.
class StartCardRequest {
  StartCardRequest(this._driver);

  final CardRequestDriver _driver;

  Future<void> call() => _driver.start();
}

/// Sends the step the user is on, with its input, to the backend and shows
/// the answer. Pass the step type of the screen that submits as [from]: if
/// the flow has moved on meanwhile (a late tap), nothing is sent.
class SubmitCardRequestStep {
  SubmitCardRequestStep(this._driver);

  final CardRequestDriver _driver;

  Future<ActionResult> call(AnyCardRequestStep from) =>
      _driver.submit(onlyFrom: from);
}

/// Goes one step back. Local: the backend learns about it on the next submit.
class GoBackInCardRequest {
  GoBackInCardRequest(this._driver);

  final CardRequestDriver _driver;

  Future<ActionResult> call() => _driver.back();
}

/// The user leaves: clears the flow, which ends with `FlowCancelled`, and
/// tells the backend.
class CancelCardRequest {
  CancelCardRequest(this._driver);

  final CardRequestDriver _driver;

  Future<void> call() => _driver.cancel();
}

/// The flow-wide status: started, busy, last error, outcome.
class ObserveCardRequestStatus extends ObserveFlowStatus {
  ObserveCardRequestStatus(CardRequestFlow super.flow);
}

/// What a navigator needs to mirror the flow.
class ObserveCardRequestNavigation
    extends ObserveFlowNavigation<AnyCardRequestStep> {
  ObserveCardRequestNavigation(CardRequestFlow super.flow);
}

/// Sends the failed request again with the same transaction id.
class RetryCardRequestAction extends RetryFlowAction {
  RetryCardRequestAction(CardRequestFlow super.flow);
}

/// Removes the recorded error from the flow.
class DismissCardRequestError extends DismissFlowError {
  DismissCardRequestError(CardRequestFlow super.flow);
}

// Per step use cases.

class ObserveSelectCard extends ObserveStep<List<CardOffer>, String?, void> {
  ObserveSelectCard(CardRequestFlow flow) : super(flow, const SelectCard());
}

class UpdateSelectCardInput
    extends UpdateStepInput<List<CardOffer>, String?, void> {
  UpdateSelectCardInput(CardRequestFlow flow) : super(flow, const SelectCard());
}

class ObservePersonalData
    extends ObserveStep<void, PersonalDataInput, PersonalDataErrors> {
  ObservePersonalData(CardRequestFlow flow) : super(flow, const PersonalData());
}

class UpdatePersonalDataInput
    extends UpdateStepInput<void, PersonalDataInput, PersonalDataErrors> {
  UpdatePersonalDataInput(CardRequestFlow flow)
    : super(flow, const PersonalData());
}

class ObserveEmploymentDetails
    extends ObserveStep<void, EmploymentInput, String?> {
  ObserveEmploymentDetails(CardRequestFlow flow)
    : super(flow, const EmploymentDetails());
}

class UpdateEmploymentDetailsInput
    extends UpdateStepInput<void, EmploymentInput, String?> {
  UpdateEmploymentDetailsInput(CardRequestFlow flow)
    : super(flow, const EmploymentDetails());
}

class ObserveReviewTerms extends ObserveStep<TermsSummary, bool, void> {
  ObserveReviewTerms(CardRequestFlow flow) : super(flow, const ReviewTerms());
}

class UpdateReviewTermsInput extends UpdateStepInput<TermsSummary, bool, void> {
  UpdateReviewTermsInput(CardRequestFlow flow)
    : super(flow, const ReviewTerms());
}

class ObserveDecision extends ObserveStep<CardDecision, void, void> {
  ObserveDecision(CardRequestFlow flow) : super(flow, const Decision());
}
