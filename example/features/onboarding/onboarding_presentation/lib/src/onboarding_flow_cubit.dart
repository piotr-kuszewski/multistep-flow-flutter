import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';
import 'package:onboarding_domain/onboarding_domain.dart';

/// The host of an onboarding run: the status of the flow (busy, error,
/// outcome) from the base class plus starting and leaving it.
class OnboardingFlowCubit extends FlowStatusCubit {
  OnboardingFlowCubit(this._flow, this._start) : super(_flow);

  final OnboardingFlow _flow;
  final StartOnboarding _start;

  Future<void> startFlow() => start(_start.call);

  /// The user leaves: clears the flow, which ends with `FlowCancelled`.
  Future<void> cancel() => _flow.clear();
}
