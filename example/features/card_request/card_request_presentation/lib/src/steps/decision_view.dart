import 'package:card_request_domain/card_request_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';

import '../step_blocs.dart';
import '../widgets/busy_button.dart';
import '../widgets/money.dart';
import '../widgets/step_scaffold.dart';

/// The decision of the bank; "Done" ends the flow.
class DecisionView extends StatelessWidget {
  const DecisionView({super.key});

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<DecisionBloc, StepSnapshot<CardDecision, void, void>>(
        builder: (context, state) {
          final decision = state.payload;
          final scheme = Theme.of(context).colorScheme;
          return StepScaffold(
            title: 'Decision',
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 24),
                Icon(
                  decision.approved ? Icons.check_circle : Icons.cancel,
                  size: 56,
                  color: decision.approved ? scheme.primary : scheme.error,
                ),
                const SizedBox(height: 24),
                Text(
                  decision.approved ? 'Approved' : 'Declined',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  decision.approved
                      ? 'Your credit limit is '
                            '${formatMoney(decision.creditLimit ?? 0)}.'
                      : decision.reason ?? 'The request was declined.',
                ),
              ],
            ),
            action: BusyButton(
              label: 'Done',
              busy: state.isBusy,
              onPressed: () =>
                  context.read<DecisionBloc>().add(const DonePressed()),
            ),
          );
        },
      );
}
