import 'package:card_request_data/card_request_data.dart';
import 'package:get_it/get_it.dart';

import 'app_config.dart';

/// Registers what lives as long as the app: the configuration and the fake
/// backend, whose settings (latency, "fail next call") and call log survive
/// between flows.
///
/// Everything a running flow needs is registered in a scope of its own, see
/// `registerOnboardingScope` and `registerCardRequestScope`.
void registerAppDependencies(GetIt getIt, AppConfig config) {
  getIt
    ..registerSingleton<AppConfig>(config)
    ..registerSingleton<FakeCardRequestBackend>(
      FakeCardRequestBackend(latency: config.backendLatency),
    );
}
