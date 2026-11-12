import 'package:card_request_data/card_request_data.dart';
import 'package:card_request_domain/card_request_domain.dart';
import 'package:card_request_presentation/card_request_presentation.dart';
import 'package:dio/dio.dart';
import 'package:get_it/get_it.dart';
import 'package:multistep_flow_data/multistep_flow_data.dart';
import 'package:multistep_flow_domain/remote.dart';

/// The name of the get_it scope that lives while the card request route is
/// open.
const String cardRequestScopeName = 'card-request';

/// Registers one card request run: the flow and the driver on top of
/// `Dio -> CardRequestApi -> RetrofitFlowTransport -> JsonRemoteFlowGateway`,
/// the use cases and the bloc factories. The fake backend is an app-lifetime
/// registration. Dropping the scope cancels a running flow.
void registerCardRequestScope(GetIt getIt) {
  getIt
    ..registerLazySingleton<CardRequestFlow>(
      CardRequestFlow.new,
      dispose: (flow) => flow.clear(),
    )
    ..registerLazySingleton<Dio>(() {
      // Against a real server this is
      //   Dio(BaseOptions(baseUrl: 'https://api.example.com'))
      // with the default adapter. The example talks to the in-memory
      // backend instead, so the app runs without a server.
      final dio = Dio();
      dio.httpClientAdapter = FakeCardRequestHttpAdapter(getIt());
      return dio;
    }, dispose: (dio) => dio.close())
    ..registerLazySingleton<CardRequestApi>(() => CardRequestApi(getIt()))
    ..registerLazySingleton<FlowTransport>(() => RetrofitFlowTransport(getIt()))
    ..registerLazySingleton<RemoteFlowGateway>(
      () => cardRequestGateway(getIt()),
    )
    ..registerLazySingleton<CardRequestDriver>(
      () => CardRequestDriver(flow: getIt(), gateway: getIt()),
      dispose: (driver) => driver.flow.isStarted ? driver.cancel() : null,
    )
    // Flow-wide use cases.
    ..registerLazySingleton<StartCardRequest>(() => StartCardRequest(getIt()))
    ..registerLazySingleton<SubmitCardRequestStep>(
      () => SubmitCardRequestStep(getIt()),
    )
    ..registerLazySingleton<GoBackInCardRequest>(
      () => GoBackInCardRequest(getIt()),
    )
    ..registerLazySingleton<CancelCardRequest>(() => CancelCardRequest(getIt()))
    ..registerLazySingleton<ObserveCardRequestStatus>(
      () => ObserveCardRequestStatus(getIt()),
    )
    ..registerLazySingleton<ObserveCardRequestNavigation>(
      () => ObserveCardRequestNavigation(getIt()),
    )
    ..registerLazySingleton<RetryCardRequestAction>(
      () => RetryCardRequestAction(getIt()),
    )
    ..registerLazySingleton<DismissCardRequestError>(
      () => DismissCardRequestError(getIt()),
    )
    // Step use cases.
    ..registerLazySingleton<ObserveSelectCard>(() => ObserveSelectCard(getIt()))
    ..registerLazySingleton<UpdateSelectCardInput>(
      () => UpdateSelectCardInput(getIt()),
    )
    ..registerLazySingleton<ObservePersonalData>(
      () => ObservePersonalData(getIt()),
    )
    ..registerLazySingleton<UpdatePersonalDataInput>(
      () => UpdatePersonalDataInput(getIt()),
    )
    ..registerLazySingleton<ObserveEmploymentDetails>(
      () => ObserveEmploymentDetails(getIt()),
    )
    ..registerLazySingleton<UpdateEmploymentDetailsInput>(
      () => UpdateEmploymentDetailsInput(getIt()),
    )
    ..registerLazySingleton<ObserveReviewTerms>(
      () => ObserveReviewTerms(getIt()),
    )
    ..registerLazySingleton<UpdateReviewTermsInput>(
      () => UpdateReviewTermsInput(getIt()),
    )
    ..registerLazySingleton<ObserveDecision>(() => ObserveDecision(getIt()))
    // Blocs.
    ..registerFactory<CardRequestBloc>(
      () => CardRequestBloc(
        observe: getIt(),
        start: getIt(),
        retry: getIt(),
        dismissError: getIt(),
        cancel: getIt(),
      ),
    )
    ..registerFactory<SelectCardBloc>(
      () => SelectCardBloc(observe: getIt(), update: getIt(), submit: getIt()),
    )
    ..registerFactory<PersonalDataBloc>(
      () =>
          PersonalDataBloc(observe: getIt(), update: getIt(), submit: getIt()),
    )
    ..registerFactory<EmploymentBloc>(
      () => EmploymentBloc(observe: getIt(), update: getIt(), submit: getIt()),
    )
    ..registerFactory<ReviewTermsBloc>(
      () => ReviewTermsBloc(observe: getIt(), update: getIt(), submit: getIt()),
    )
    ..registerFactory<DecisionBloc>(
      () => DecisionBloc(observe: getIt(), submit: getIt()),
    );
}
