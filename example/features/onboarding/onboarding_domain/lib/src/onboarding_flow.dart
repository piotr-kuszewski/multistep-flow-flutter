import 'package:multistep_flow_domain/multistep_flow_domain.dart';

import 'onboarding_steps.dart';

/// The onboarding flow. It keeps its history so that going back is local.
class OnboardingFlow extends MultiStepFlow<AnyOnboardingStep> {
  OnboardingFlow() : super(historyEnabled: true);
}
