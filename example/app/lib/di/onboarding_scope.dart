import 'package:get_it/get_it.dart';
import 'package:onboarding_data/onboarding_data.dart';
import 'package:onboarding_domain/onboarding_domain.dart';
import 'package:onboarding_presentation/onboarding_presentation.dart';

import 'app_config.dart';

/// The name of the get_it scope that lives while the onboarding route is open.
const String onboardingScopeName = 'onboarding';

/// Registers one onboarding run: the flow, the repository, the use cases and
/// the bloc factories. Dropping the scope clears the flow.
void registerOnboardingScope(GetIt getIt) {
  getIt
    ..registerLazySingleton<OnboardingFlow>(
      OnboardingFlow.new,
      dispose: (flow) => flow.clear(),
    )
    ..registerLazySingleton<ProfileRepository>(
      () => InMemoryProfileRepository(delay: getIt<AppConfig>().profileDelay),
    )
    // Flow-wide use cases.
    ..registerLazySingleton<StartOnboarding>(() => StartOnboarding(getIt()))
    ..registerLazySingleton<ContinueOnboarding>(
      () => ContinueOnboarding(getIt(), getIt()),
    )
    ..registerLazySingleton<GoBackInOnboarding>(
      () => GoBackInOnboarding(getIt()),
    )
    ..registerLazySingleton<CancelOnboarding>(() => CancelOnboarding(getIt()))
    ..registerLazySingleton<ObserveOnboardingStatus>(
      () => ObserveOnboardingStatus(getIt()),
    )
    ..registerLazySingleton<ObserveOnboardingNavigation>(
      () => ObserveOnboardingNavigation(getIt()),
    )
    ..registerLazySingleton<RetryOnboardingAction>(
      () => RetryOnboardingAction(getIt()),
    )
    ..registerLazySingleton<DismissOnboardingError>(
      () => DismissOnboardingError(getIt()),
    )
    // Step use cases.
    ..registerLazySingleton<ObserveWelcome>(() => ObserveWelcome(getIt()))
    ..registerLazySingleton<ObserveEnterName>(() => ObserveEnterName(getIt()))
    ..registerLazySingleton<UpdateEnterNameInput>(
      () => UpdateEnterNameInput(getIt()),
    )
    ..registerLazySingleton<ObserveChoosePasscode>(
      () => ObserveChoosePasscode(getIt()),
    )
    ..registerLazySingleton<UpdateChoosePasscodeInput>(
      () => UpdateChoosePasscodeInput(getIt()),
    )
    ..registerLazySingleton<ObserveConfirmPasscode>(
      () => ObserveConfirmPasscode(getIt()),
    )
    ..registerLazySingleton<UpdateConfirmPasscodeInput>(
      () => UpdateConfirmPasscodeInput(getIt()),
    )
    ..registerLazySingleton<ObserveSummary>(() => ObserveSummary(getIt()))
    // Blocs.
    ..registerFactory<OnboardingBloc>(
      () => OnboardingBloc(
        observe: getIt(),
        start: getIt(),
        retry: getIt(),
        dismissError: getIt(),
        cancel: getIt(),
      ),
    )
    ..registerFactory<WelcomeBloc>(
      () => WelcomeBloc(observe: getIt(), next: getIt()),
    )
    ..registerFactory<EnterNameBloc>(
      () => EnterNameBloc(observe: getIt(), update: getIt(), next: getIt()),
    )
    ..registerFactory<ChoosePasscodeBloc>(
      () =>
          ChoosePasscodeBloc(observe: getIt(), update: getIt(), next: getIt()),
    )
    ..registerFactory<ConfirmPasscodeBloc>(
      () =>
          ConfirmPasscodeBloc(observe: getIt(), update: getIt(), next: getIt()),
    )
    ..registerFactory<SummaryBloc>(
      () => SummaryBloc(observe: getIt(), next: getIt()),
    );
}
