import 'package:card_request_domain/card_request_domain.dart';
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';

/// The user leaves the card request.
final class CardRequestLeft extends FlowStatusEvent {
  const CardRequestLeft();
}

/// The host of a card request run: the status (starting, busy, error,
/// outcome) from the base bloc plus leaving, which cancels the run and
/// informs the backend.
///
/// A failed start ends up in `state.startError`; `FlowRetryRequested` starts
/// again.
class CardRequestBloc extends FlowStatusBloc {
  CardRequestBloc({
    required ObserveCardRequestStatus observe,
    required StartCardRequest start,
    required RetryCardRequestAction retry,
    required DismissCardRequestError dismissError,
    required CancelCardRequest cancel,
  }) : super(
         observe: observe,
         start: start.call,
         retry: retry,
         dismissError: dismissError,
       ) {
    on<CardRequestLeft>((_, _) => cancel());
  }
}
