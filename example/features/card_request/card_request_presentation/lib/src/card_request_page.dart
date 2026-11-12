import 'package:card_request_domain/card_request_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';
import 'package:multistep_flow_domain/remote.dart' show RemoteFlowException;
import 'package:multistep_flow_presentation/multistep_flow_presentation.dart';

import 'card_request_bloc.dart';
import 'step_blocs.dart';
import 'steps/decision_view.dart';
import 'steps/employment_view.dart';
import 'steps/personal_data_view.dart';
import 'steps/review_terms_view.dart';
import 'steps/select_card_view.dart';

/// The whole card request as one widget.
///
/// Expects its use cases and blocs in `GetIt.I` (a scope per running
/// request, set up by the app). [onFinished] is called once with
/// `FlowCompleted` (result: `CardDecision`) or `FlowCancelled`.
class CardRequestPage extends StatelessWidget {
  const CardRequestPage({super.key, required this.onFinished});

  final void Function(FlowOutcome outcome) onFinished;

  @override
  Widget build(BuildContext context) => BlocProvider<CardRequestBloc>(
    create: (_) => GetIt.I<CardRequestBloc>()..add(const FlowStartRequested()),
    child: _CardRequestView(onFinished: onFinished),
  );
}

class _CardRequestView extends StatelessWidget {
  const _CardRequestView({required this.onFinished});

  final void Function(FlowOutcome outcome) onFinished;

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        BlocListener<CardRequestBloc, FlowStatusState>(
          listenWhen: (previous, current) =>
              previous.outcome == null && current.outcome != null,
          listener: (context, state) => onFinished(state.outcome!),
        ),
        BlocListener<CardRequestBloc, FlowStatusState>(
          listenWhen: (previous, current) =>
              current.error != null &&
              !identical(previous.error, current.error),
          listener: (context, state) => _showError(context, state.error!),
        ),
      ],
      child: FlowNavigator<AnyCardRequestStep>.useCases(
        navigation: GetIt.I<ObserveCardRequestNavigation>(),
        // Going back is local; the backend learns about it on Continue.
        onBack: GetIt.I<GoBackInCardRequest>().call,
        // Asked on the first step, where there is nothing to go back to.
        onExit: () => _confirmLeave(context),
        notStartedBuilder: (context) =>
            _NotStarted(onClose: () => _confirmLeave(context)),
        stepBuilder: (context, type) => switch (type) {
          SelectCard() => BlocProvider<SelectCardBloc>(
            create: (_) => GetIt.I<SelectCardBloc>(),
            child: SelectCardView(onClose: () => _confirmLeave(context)),
          ),
          PersonalData() => BlocProvider<PersonalDataBloc>(
            create: (_) => GetIt.I<PersonalDataBloc>(),
            child: const PersonalDataView(),
          ),
          EmploymentDetails() => BlocProvider<EmploymentBloc>(
            create: (_) => GetIt.I<EmploymentBloc>(),
            child: const EmploymentView(),
          ),
          ReviewTerms() => BlocProvider<ReviewTermsBloc>(
            create: (_) => GetIt.I<ReviewTermsBloc>(),
            child: const ReviewTermsView(),
          ),
          Decision() => BlocProvider<DecisionBloc>(
            create: (_) => GetIt.I<DecisionBloc>(),
            child: const DecisionView(),
          ),
        },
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
    final bloc = context.read<CardRequestBloc>();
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
        child: BlocBuilder<CardRequestBloc, FlowStatusState>(
          buildWhen: (previous, current) =>
              previous.isStarting != current.isStarting ||
              !identical(previous.startError, current.startError),
          builder: (context, state) =>
              state.startError == null || state.isStarting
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
                        onPressed: () => bloc.add(const FlowRetryRequested()),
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
  final bloc = context.read<CardRequestBloc>();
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
  if (leave ?? false) bloc.add(const CardRequestLeft());
}

void _showError(BuildContext context, ActionError error) {
  final bloc = context.read<CardRequestBloc>();
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  final retry = error.retryAllowed;
  messenger
      .showSnackBar(
        SnackBar(
          content: Text(_describe(error)),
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
