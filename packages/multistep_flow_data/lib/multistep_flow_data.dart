/// Data layer for flows whose state machine lives on a backend that follows
/// the reference contract (see `docs/BACKEND_GUIDE.md`).
///
/// Provide a `FlowTransport` (your HTTP client) and one `StepCodec` per step
/// type; `JsonRemoteFlowGateway` does the rest.
library;

export 'src/remote_json.dart';
