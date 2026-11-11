import 'package:card_request_domain/card_request_domain.dart';
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';

/// The host of a card request run: the status of the flow (starting, busy,
/// error, outcome) from the base class plus starting and leaving it.
class CardRequestFlowCubit extends FlowStatusCubit {
  CardRequestFlowCubit(CardRequestFlow super.flow, this._driver);

  final CardRequestDriver _driver;

  /// Creates the flow on the backend. A failure ends up in
  /// `state.startError` and `retry()` starts again.
  Future<void> startFlow() => start(_driver.start);

  /// The user leaves: clears the flow, which ends with `FlowCancelled`.
  Future<void> cancel() => _driver.cancel();
}
