import 'package:card_request_data/card_request_data.dart';
import 'package:card_request_domain/card_request_domain.dart';
import 'package:card_request_presentation/card_request_presentation.dart';
import 'package:get_it/get_it.dart';
import 'package:multistep_flow_data/multistep_flow_data.dart';
import 'package:multistep_flow_domain/remote.dart';

/// The name of the get_it scope that lives while the card request route is
/// open.
const String cardRequestScopeName = 'card-request';

/// Registers one card request run: the flow, the transport, the gateway, the
/// driver and the cubit factories. The backend itself is an app-lifetime
/// registration. Dropping the scope cancels a running flow.
void registerCardRequestScope(GetIt getIt) {
  getIt
    ..registerLazySingleton<CardRequestFlow>(
      CardRequestFlow.new,
      dispose: (flow) => flow.clear(),
    )
    ..registerLazySingleton<FlowTransport>(
      () => FakeCardRequestTransport(getIt()),
    )
    ..registerLazySingleton<RemoteFlowGateway>(
      () => cardRequestGateway(getIt()),
    )
    ..registerLazySingleton<CardRequestDriver>(
      () => CardRequestDriver(flow: getIt(), gateway: getIt()),
      dispose: (driver) => driver.flow.isStarted ? driver.cancel() : null,
    )
    ..registerFactory<CardRequestFlowCubit>(
      () => CardRequestFlowCubit(getIt(), getIt()),
    )
    ..registerFactory<SelectCardCubit>(() => SelectCardCubit(getIt(), getIt()))
    ..registerFactory<PersonalDataCubit>(
      () => PersonalDataCubit(getIt(), getIt()),
    )
    ..registerFactory<EmploymentCubit>(() => EmploymentCubit(getIt(), getIt()))
    ..registerFactory<ReviewTermsCubit>(
      () => ReviewTermsCubit(getIt(), getIt()),
    )
    ..registerFactory<DecisionCubit>(() => DecisionCubit(getIt(), getIt()));
}
