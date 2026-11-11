/// Support for flows whose state machine lives on a backend.
///
/// The backend decides which step comes next; the app shows the step it is
/// given. `RemoteFlowDriver` connects a `MultiStepFlow` to a
/// `RemoteFlowGateway`.
///
/// `package:multistep_flow_data` has a ready-made gateway for backends that
/// follow the reference contract. For any other API implement
/// `RemoteFlowGateway` yourself.
library;

export 'src/remote_core.dart';
