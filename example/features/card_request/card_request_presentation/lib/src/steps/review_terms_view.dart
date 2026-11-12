import 'package:card_request_domain/card_request_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';

import '../step_blocs.dart';
import '../widgets/busy_button.dart';
import '../widgets/money.dart';
import '../widgets/step_scaffold.dart';

class ReviewTermsView extends StatelessWidget {
  const ReviewTermsView({super.key});

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<ReviewTermsBloc>();
    return BlocBuilder<ReviewTermsBloc, StepSnapshot<TermsSummary, bool, void>>(
      builder: (context, state) {
        final terms = state.payload;
        final accepted = state.userInput;
        return StepScaffold(
          title: 'Review terms',
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                terms.cardName,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Credit limit'),
                trailing: Text(formatMoney(terms.creditLimit)),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Monthly fee'),
                trailing: Text(formatMoney(terms.monthlyFee)),
              ),
              const Divider(),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: accepted,
                onChanged: state.isEnabled
                    ? (value) => bloc.add(TermsAcceptedChanged(value ?? false))
                    : null,
                title: const Text('I accept the terms and conditions'),
              ),
            ],
          ),
          action: BusyButton(
            label: 'Submit request',
            busy: state.isBusy,
            onPressed: accepted
                ? () => bloc.add(const ReviewTermsContinuePressed())
                : null,
          ),
        );
      },
    );
  }
}
