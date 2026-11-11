import 'package:get_it/get_it.dart';
import 'package:onboarding_data/onboarding_data.dart';
import 'package:onboarding_domain/onboarding_domain.dart';
import 'package:onboarding_presentation/onboarding_presentation.dart';

import 'app_config.dart';

/// The name of the get_it scope that lives while the onboarding route is open.
const String onboardingScopeName = 'onboarding';

/// Registers one onboarding run: the flow, the repository, the use cases and
/// the cubit factories. Dropping the scope clears the flow.
void registerOnboardingScope(GetIt getIt) {
  getIt
    ..registerLazySingleton<OnboardingFlow>(
      OnboardingFlow.new,
      dispose: (flow) => flow.clear(),
    )
    ..registerLazySingleton<ProfileRepository>(
      () => InMemoryProfileRepository(delay: getIt<AppConfig>().profileDelay),
    )
    ..registerLazySingleton<StartOnboarding>(() => StartOnboarding(getIt()))
    ..registerLazySingleton<ContinueOnboarding>(
      () => ContinueOnboarding(getIt()),
    )
    ..registerFactory<OnboardingFlowCubit>(
      () => OnboardingFlowCubit(getIt(), getIt()),
    )
    ..registerFactory<WelcomeCubit>(() => WelcomeCubit(getIt(), getIt()))
    ..registerFactory<EnterNameCubit>(() => EnterNameCubit(getIt(), getIt()))
    ..registerFactory<ChoosePasscodeCubit>(
      () => ChoosePasscodeCubit(getIt(), getIt()),
    )
    ..registerFactory<ConfirmPasscodeCubit>(
      () => ConfirmPasscodeCubit(getIt(), getIt()),
    )
    ..registerFactory<SummaryCubit>(() => SummaryCubit(getIt(), getIt()));
}
