import 'package:card_request_domain/card_request_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:multistep_flow_domain/remote.dart';
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';

import 'card_request_flow_cubit.dart';
import 'step_cubits.dart';
import 'steps/decision_view.dart';
import 'steps/employment_view.dart';
import 'steps/personal_data_view.dart';
import 'steps/review_terms_view.dart';
import 'steps/select_card_view.dart';

/// The whole card request flow as one widget.
///
/// Expects the flow, the driver and the cubit factories in `GetIt.I` (a scope
/// per running flow, set up by the app). [onFinished] is called once with
/// `FlowCompleted` (result: `CardDecision`) or `FlowCancelled`.
class CardRequestFlowPage extends StatelessWidget {
  const CardRequestFlowPage({super.key, required this.onFinished});

  final void Function(FlowOutcome outcome) onFinished;

  @override
  Widget build(BuildContext context) => BlocProvider<CardRequestFlowCubit>(
    create: (_) => GetIt.I<CardRequestFlowCubit>()..startFlow(),
    child: _CardRequestFlowView(onFinished: onFinished),
  );
}

class _CardRequestFlowView extends StatelessWidget {
  const _CardRequestFlowView({required this.onFinished});

  final void Function(FlowOutcome outcome) onFinished;

  @override
  Widget build(BuildContext context) {
    final flow = GetIt.I<CardRequestFlow>();
    final driver = GetIt.I<CardRequestDriver>();
    return MultiBlocListener(
      listeners: [
        BlocListener<CardRequestFlowCubit, FlowStatus>(
          listenWhen: (previous, current) =>
              previous.outcome == null && current.outcome != null,
          listener: (context, status) => onFinished(status.outcome!),
        ),
        BlocListener<CardRequestFlowCubit, FlowStatus>(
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
        child: FlowNavigator<AnyCardRequestStep>(
          flow: flow,
          // Going back is local; the backend learns about it on Continue.
          onBack: driver.back,
          notStartedBuilder: (context) =>
              _NotStarted(onClose: () => _confirmLeave(context)),
          stepBuilder: (context, type) => switch (type) {
            SelectCard() => BlocProvider<SelectCardCubit>(
              create: (_) => GetIt.I<SelectCardCubit>(),
              child: SelectCardView(onClose: () => _confirmLeave(context)),
            ),
            PersonalData() => BlocProvider<PersonalDataCubit>(
              create: (_) => GetIt.I<PersonalDataCubit>(),
              child: const PersonalDataView(),
            ),
            EmploymentDetails() => BlocProvider<EmploymentCubit>(
              create: (_) => GetIt.I<EmploymentCubit>(),
              child: const EmploymentView(),
            ),
            ReviewTerms() => BlocProvider<ReviewTermsCubit>(
              create: (_) => GetIt.I<ReviewTermsCubit>(),
              child: const ReviewTermsView(),
            ),
            Decision() => BlocProvider<DecisionCubit>(
              create: (_) => GetIt.I<DecisionCubit>(),
              child: const DecisionView(),
            ),
          },
        ),
      ),
    );
  }
}

/// Shown while the first call runs, or when it failed.
class _NotStarted extends StatelessWidget {
  const _NotStarted({required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<CardRequestFlowCubit>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Card request'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Close',
          onPressed: onClose,
        ),
      ),
      body: Center(
        child: BlocBuilder<CardRequestFlowCubit, FlowStatus>(
          buildWhen: (previous, current) =>
              !identical(previous.startError, current.startError),
          builder: (context, status) => status.startError == null
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'Could not start the request. Check your connection '
                        'and try again.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 16),
                      FilledButton(
                        onPressed: cubit.retry,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

Future<void> _confirmLeave(BuildContext context) async {
  final cubit = context.read<CardRequestFlowCubit>();
  final leave = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Leave card request?'),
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
  final cubit = context.read<CardRequestFlowCubit>();
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  final retry = error.retryAllowed;
  messenger
      .showSnackBar(
        SnackBar(
          content: Text(_describe(error)),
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

/// The message for a failed action. `RemoteFlowException` is the domain's
/// view of a failed backend call, so no data-layer type is needed here.
String _describe(ActionError error) {
  final cause = error.error;
  if (cause is RemoteFlowException) {
    return switch (cause.code) {
      'FLOW_NOT_FOUND' || 'FLOW_EXPIRED' =>
        'This request is no longer available. Please start again.',
      _ when error.retryAllowed => 'Could not reach the server. Try again.',
      _ => cause.message,
    };
  }
  return error.retryAllowed
      ? 'Something went wrong. Try again.'
      : 'This app version cannot continue the request. Please update.';
}
