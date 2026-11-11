import 'package:multistep_flow_domain/remote.dart';

import 'card_request_flow.dart';
import 'card_request_steps.dart';

/// Moves a [CardRequestFlow] with the answers of the backend:
/// `start()`, `submit()`, `back()` and `cancel()`.
class CardRequestDriver extends RemoteFlowDriver<AnyCardRequestStep> {
  CardRequestDriver({required CardRequestFlow flow, required super.gateway})
    : super(flow: flow);
}
