import 'package:card_request_domain/card_request_domain.dart';
import 'package:multistep_flow_data/multistep_flow_data.dart';

import 'card_request_dtos.dart';

/// One codec per step type of the card request flow, under the wire names of
/// `BACKEND_CONTRACT.md`. The JSON goes through the DTOs; a part the backend
/// did not send (`null`) becomes the empty domain value.
StepCodecs cardRequestStepCodecs() => StepCodecs()
  ..register(
    'SELECT_CARD',
    const SelectCard(),
    payload: (json) => OffersPayloadDto.fromMap(_map(json)).toDomain(),
    input: (json) =>
        json == null ? null : SelectedOfferDto.fromMap(_map(json)).toDomain(),
    encodeInput: (offerId) => SelectedOfferDto.fromDomain(offerId).toMap(),
  )
  ..register(
    'PERSONAL_DATA',
    const PersonalData(),
    input: (json) => json == null
        ? PersonalDataInput.empty
        : PersonalDataInputDto.fromMap(_map(json)).toDomain(),
    encodeInput: (input) => PersonalDataInputDto.fromDomain(input).toMap(),
    validation: (json) => json == null
        ? PersonalDataErrors.none
        : PersonalDataErrorsDto.fromMap(_map(json)).toDomain(),
    validator: PersonalDataValidator(),
  )
  ..register(
    'EMPLOYMENT_DETAILS',
    const EmploymentDetails(),
    input: (json) => json == null
        ? EmploymentInput.empty
        : EmploymentInputDto.fromMap(_map(json)).toDomain(),
    encodeInput: (input) => EmploymentInputDto.fromDomain(input).toMap(),
    validation: (json) =>
        json == null ? null : EmploymentErrorDto.fromMap(_map(json)).toDomain(),
    validator: const EmploymentValidator(),
  )
  ..register(
    'REVIEW_TERMS',
    const ReviewTerms(),
    payload: (json) => TermsPayloadDto.fromMap(_map(json)).toDomain(),
    input: (json) =>
        json == null ? false : TermsAcceptedDto.fromMap(_map(json)).toDomain(),
    encodeInput: (accepted) => TermsAcceptedDto.fromDomain(accepted).toMap(),
  )
  ..register(
    'DECISION',
    const Decision(),
    payload: (json) => DecisionDto.fromMap(_map(json)).toDomain(),
  );

/// The gateway of the card request flow: the library's JSON gateway with the
/// codecs above, over whatever [transport] reaches the backend. The `result`
/// of a completed flow is the `DECISION` payload.
JsonRemoteFlowGateway cardRequestGateway(FlowTransport transport) =>
    JsonRemoteFlowGateway(
      transport: transport,
      codecs: cardRequestStepCodecs(),
      decodeResult: (json) => DecisionDto.fromMap(_map(json)).toDomain(),
    );

Map<String, dynamic> _map(Object? json) => json! as Map<String, dynamic>;
