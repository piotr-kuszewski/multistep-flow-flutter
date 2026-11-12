import 'package:card_request_domain/card_request_domain.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:multistep_flow_domain/multistep_flow_domain.dart';

import '../step_blocs.dart';
import '../widgets/busy_button.dart';
import '../widgets/money.dart';
import '../widgets/step_scaffold.dart';

/// First step: shows the offers of the payload and the selected one.
class SelectCardView extends StatelessWidget {
  const SelectCardView({super.key, required this.onClose});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final bloc = context.read<SelectCardBloc>();
    return BlocBuilder<
      SelectCardBloc,
      StepSnapshot<List<CardOffer>, String?, void>
    >(
      builder: (context, state) {
        final selected = state.userInput;
        final scheme = Theme.of(context).colorScheme;
        return StepScaffold(
          title: 'Choose your card',
          onClose: onClose,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final offer in state.payload)
                Card(
                  key: Key('offer-${offer.id}'),
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(
                      color: offer.id == selected
                          ? scheme.primary
                          : scheme.outlineVariant,
                      width: offer.id == selected ? 2 : 1,
                    ),
                  ),
                  child: ListTile(
                    enabled: state.isEnabled,
                    onTap: () => bloc.add(OfferSelected(offer.id)),
                    contentPadding: const EdgeInsets.all(16),
                    title: Text(offer.name),
                    subtitle: Text(
                      '${offer.description}\n'
                      'Limit ${formatMoney(offer.creditLimit)} · '
                      '${offer.monthlyFee == 0 ? 'no monthly fee' : '${formatMoney(offer.monthlyFee)} / month'}',
                    ),
                    isThreeLine: true,
                    trailing: Icon(
                      offer.id == selected
                          ? Icons.check_circle
                          : Icons.radio_button_unchecked,
                    ),
                  ),
                ),
            ],
          ),
          action: BusyButton(
            label: 'Continue',
            busy: state.isBusy,
            onPressed: selected == null
                ? null
                : () => bloc.add(const SelectCardContinuePressed()),
          ),
        );
      },
    );
  }
}
