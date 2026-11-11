import 'package:card_request_domain/card_request_domain.dart';
import 'package:multistep_flow_data/multistep_flow_data.dart';

import 'card_request_json.dart';

/// One codec per step type of the card request flow, under the wire names of
/// `BACKEND_CONTRACT.md`.
StepCodecs cardRequestStepCodecs() => StepCodecs()
  ..register(
    'SELECT_CARD',
    const SelectCard(),
    payload: cardOffersFromJson,
    input: selectedOfferFromJson,
    encodeInput: selectedOfferToJson,
  )
  ..register(
    'PERSONAL_DATA',
    const PersonalData(),
    input: personalDataFromJson,
    encodeInput: personalDataToJson,
    validation: personalDataErrorsFromJson,
    validator: PersonalDataValidator(),
  )
  ..register(
    'EMPLOYMENT_DETAILS',
    const EmploymentDetails(),
    input: employmentFromJson,
    encodeInput: employmentToJson,
    validation: employerErrorFromJson,
    validator: const EmploymentValidator(),
  )
  ..register(
    'REVIEW_TERMS',
    const ReviewTerms(),
    payload: termsFromJson,
    input: termsAcceptedFromJson,
    encodeInput: termsAcceptedToJson,
  )
  ..register('DECISION', const Decision(), payload: cardDecisionFromJson);

/// The gateway of the card request flow: the library's JSON gateway with the
/// codecs above, over whatever [transport] reaches the backend.
JsonRemoteFlowGateway cardRequestGateway(FlowTransport transport) =>
    JsonRemoteFlowGateway(
      transport: transport,
      codecs: cardRequestStepCodecs(),
      decodeResult: cardDecisionFromJson,
    );
