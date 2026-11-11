import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';
import 'package:onboarding_domain/onboarding_domain.dart';

import 'onboarding_flow_cubit.dart';
import 'step_cubits.dart';
import 'steps/choose_passcode_view.dart';
import 'steps/confirm_passcode_view.dart';
import 'steps/enter_name_view.dart';
import 'steps/summary_view.dart';
import 'steps/welcome_view.dart';

/// The whole onboarding flow as one widget.
///
/// Expects the flow and the cubit factories in `GetIt.I` (a scope per running
/// flow, set up by the app). [onFinished] is called once with
/// `FlowCompleted` or `FlowCancelled`.
class OnboardingFlowPage extends StatelessWidget {
  const OnboardingFlowPage({super.key, required this.onFinished});

  final void Function(FlowOutcome outcome) onFinished;

  @override
  Widget build(BuildContext context) => BlocProvider<OnboardingFlowCubit>(
    create: (_) => GetIt.I<OnboardingFlowCubit>()..startFlow(),
    child: _OnboardingFlowView(onFinished: onFinished),
  );
}

class _OnboardingFlowView extends StatelessWidget {
  const _OnboardingFlowView({required this.onFinished});

  final void Function(FlowOutcome outcome) onFinished;

  @override
  Widget build(BuildContext context) {
    final flow = GetIt.I<OnboardingFlow>();
    return MultiBlocListener(
      listeners: [
        BlocListener<OnboardingFlowCubit, FlowStatus>(
          listenWhen: (previous, current) =>
              previous.outcome == null && current.outcome != null,
          listener: (context, status) => onFinished(status.outcome!),
        ),
        BlocListener<OnboardingFlowCubit, FlowStatus>(
          listenWhen: (previous, current) =>
              current.error != null &&
              !identical(previous.error, current.error),
          listener: (context, status) => _showError(context, status.error!),
        ),
      ],
      // Reached only on the first step: later steps pop inside the navigator.
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _confirmLeave(context);
        },
        child: FlowNavigator<AnyOnboardingStep>(
          flow: flow,
          stepBuilder: (context, type) => switch (type) {
            Welcome() => BlocProvider<WelcomeCubit>(
              create: (_) => GetIt.I<WelcomeCubit>(),
              child: WelcomeView(onClose: () => _confirmLeave(context)),
            ),
            EnterName() => BlocProvider<EnterNameCubit>(
              create: (_) => GetIt.I<EnterNameCubit>(),
              child: const EnterNameView(),
            ),
            ChoosePasscode() => BlocProvider<ChoosePasscodeCubit>(
              create: (_) => GetIt.I<ChoosePasscodeCubit>(),
              child: const ChoosePasscodeView(),
            ),
            ConfirmPasscode() => BlocProvider<ConfirmPasscodeCubit>(
              create: (_) => GetIt.I<ConfirmPasscodeCubit>(),
              child: const ConfirmPasscodeView(),
            ),
            Summary() => BlocProvider<SummaryCubit>(
              create: (_) => GetIt.I<SummaryCubit>(),
              child: const SummaryView(),
            ),
          },
        ),
      ),
    );
  }
}

Future<void> _confirmLeave(BuildContext context) async {
  final cubit = context.read<OnboardingFlowCubit>();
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
  if (leave ?? false) await cubit.cancel();
}

void _showError(BuildContext context, ActionError error) {
  final cubit = context.read<OnboardingFlowCubit>();
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  final retry = error.retryAllowed;
  messenger
      .showSnackBar(
        SnackBar(
          content: Text(_describe(error.error)),
          action: SnackBarAction(
            label: retry ? 'Retry' : 'OK',
            onPressed: retry ? cubit.retry : cubit.dismissError,
          ),
        ),
      )
      .closed
      .then((_) {
        // Only forget this error, not a newer one shown by another snack bar.
        if (!cubit.isClosed) cubit.dismissError(error);
      });
}

String _describe(Object error) => switch (error) {
  ProfileSaveException(:final message) => message,
  _ => 'Something went wrong: $error',
};
