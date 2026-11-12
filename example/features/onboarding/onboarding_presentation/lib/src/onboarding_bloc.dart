import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';
import 'package:onboarding_domain/onboarding_domain.dart';

/// The user leaves the onboarding.
final class OnboardingLeft extends FlowStatusEvent {
  const OnboardingLeft();
}

/// The host of an onboarding run: the status (busy, error, outcome) from the
/// base bloc plus leaving, which cancels the run.
class OnboardingBloc extends FlowStatusBloc {
  OnboardingBloc({
    required ObserveOnboardingStatus observe,
    required StartOnboarding start,
    required RetryOnboardingAction retry,
    required DismissOnboardingError dismissError,
    required CancelOnboarding cancel,
  }) : super(
         observe: observe,
         start: start.call,
         retry: retry,
         dismissError: dismissError,
       ) {
    on<OnboardingLeft>((_, _) => cancel());
  }
}
