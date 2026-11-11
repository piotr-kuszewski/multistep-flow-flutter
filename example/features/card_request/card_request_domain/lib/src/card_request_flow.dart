import 'package:multistep_flow_domain/multistep_flow_domain.dart';

import 'card_request_steps.dart';

/// The card request flow. History is enabled, so going back is local and the
/// backend learns about it only when the user continues.
class CardRequestFlow extends MultiStepFlow<AnyCardRequestStep> {
  CardRequestFlow() : super(historyEnabled: true);
}
