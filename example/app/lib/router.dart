import 'package:card_request_presentation/card_request_presentation.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:onboarding_presentation/onboarding_presentation.dart';

import 'di/card_request_scope.dart';
import 'di/onboarding_scope.dart';
import 'ui/flow_scope.dart';
import 'ui/home_page.dart';

const String homePath = '/';
const String onboardingPath = '/onboarding';
const String cardRequestPath = '/card-request';

GoRouter createRouter() => GoRouter(
  routes: [
    GoRoute(path: homePath, builder: (context, state) => const HomePage()),
    GoRoute(
      path: onboardingPath,
      builder: (context, state) => FlowScope(
        name: onboardingScopeName,
        register: registerOnboardingScope,
        child: Builder(
          builder: (context) => OnboardingFlowPage(
            onFinished: (outcome) => _finish(context, outcome),
          ),
        ),
      ),
    ),
    GoRoute(
      path: cardRequestPath,
      builder: (context, state) => FlowScope(
        name: cardRequestScopeName,
        register: registerCardRequestScope,
        child: Builder(
          builder: (context) => CardRequestFlowPage(
            onFinished: (outcome) => _finish(context, outcome),
          ),
        ),
      ),
    ),
  ],
);

/// Returns to the home page, handing it the outcome of the flow.
void _finish(BuildContext context, FlowOutcome outcome) {
  if (context.canPop()) {
    context.pop(outcome);
  } else {
    context.go(homePath);
  }
}
