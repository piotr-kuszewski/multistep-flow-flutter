import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';
import 'package:onboarding_domain/onboarding_domain.dart';

import 'onboarding_bloc.dart';
import 'step_blocs.dart';
import 'steps/choose_passcode_view.dart';
import 'steps/confirm_passcode_view.dart';
import 'steps/enter_name_view.dart';
import 'steps/summary_view.dart';
import 'steps/welcome_view.dart';

/// The whole onboarding as one widget.
///
/// Expects its use cases and blocs in `GetIt.I` (a scope per running
/// onboarding, set up by the app). [onFinished] is called once with
/// `FlowCompleted` or `FlowCancelled`.
class OnboardingPage extends StatelessWidget {
  const OnboardingPage({super.key, required this.onFinished});

  final void Function(FlowOutcome outcome) onFinished;

  @override
  Widget build(BuildContext context) => BlocProvider<OnboardingBloc>(
    create: (_) => GetIt.I<OnboardingBloc>()..add(const FlowStartRequested()),
    child: _OnboardingView(onFinished: onFinished),
  );
}

class _OnboardingView extends StatelessWidget {
  const _OnboardingView({required this.onFinished});

  final void Function(FlowOutcome outcome) onFinished;

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<OnboardingBloc, FlowStatusState>(
          listenWhen: (previous, current) =>
              previous.outcome == null && current.outcome != null,
          listener: (context, state) => onFinished(state.outcome!),
        ),
        BlocListener<OnboardingBloc, FlowStatusState>(
          listenWhen: (previous, current) =>
              current.error != null &&
              !identical(previous.error, current.error),
          listener: (context, state) => _showError(context, state.error!),
        ),
      ],
      child: FlowNavigator<AnyOnboardingStep>.useCases(
        navigation: GetIt.I<ObserveOnboardingNavigation>(),
        onBack: GetIt.I<GoBackInOnboarding>().call,
        // Asked on the first step, where there is nothing to go back to.
        onExit: () => _confirmLeave(context),
        stepBuilder: (context, type) => switch (type) {
          Welcome() => BlocProvider<WelcomeBloc>(
            create: (_) => GetIt.I<WelcomeBloc>(),
            child: WelcomeView(onClose: () => _confirmLeave(context)),
          ),
          EnterName() => BlocProvider<EnterNameBloc>(
            create: (_) => GetIt.I<EnterNameBloc>(),
            child: const EnterNameView(),
          ),
          ChoosePasscode() => BlocProvider<ChoosePasscodeBloc>(
            create: (_) => GetIt.I<ChoosePasscodeBloc>(),
            child: const ChoosePasscodeView(),
          ),
          ConfirmPasscode() => BlocProvider<ConfirmPasscodeBloc>(
            create: (_) => GetIt.I<ConfirmPasscodeBloc>(),
            child: const ConfirmPasscodeView(),
          ),
          Summary() => BlocProvider<SummaryBloc>(
            create: (_) => GetIt.I<SummaryBloc>(),
            child: const SummaryView(),
          ),
        },
      ),
    );
  }
}

Future<void> _confirmLeave(BuildContext context) async {
  final bloc = context.read<OnboardingBloc>();
  final leave = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Leave onboarding?'),
      content: const Text('Your progress will be lost.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Stay'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Leave'),
        ),
      ],
    ),
  );
  if (leave ?? false) bloc.add(const OnboardingLeft());
}

void _showError(BuildContext context, ActionError error) {
  final bloc = context.read<OnboardingBloc>();
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  final retry = error.retryAllowed;
  messenger
      .showSnackBar(
        SnackBar(
          content: Text(_describe(error.error)),
          action: SnackBarAction(
            label: retry ? 'Retry' : 'OK',
            onPressed: () => bloc.add(
              retry ? const FlowRetryRequested() : FlowErrorDismissed(error),
            ),
          ),
        ),
      )
      .closed
      .then((_) {
        // Only forget this error, not a newer one shown by another snack bar.
        if (!bloc.isClosed) bloc.add(FlowErrorDismissed(error));
      });
}

String _describe(Object error) => switch (error) {
  ProfileSaveException(:final message) => message,
  _ => 'Something went wrong: $error',
};
