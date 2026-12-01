/// Configuración multi-entorno de la aplicación (`dev` / `prod`).
///
/// Selección en tiempo de compilación:
/// `--dart-define=APP_ENV=dev` o `--dart-define=APP_ENV=prod` (predeterminado).
class AppEnv {
  AppEnv._();

  static const String environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'prod',
  );

  static bool get isDev => environment.toLowerCase() == 'dev';
  static bool get isProd => !isDev;

  static const String _defaultProjectId = 'alerta-desaparecidos-pnp';

  static String get firebaseProjectId {
    const override = String.fromEnvironment('FIREBASE_PROJECT_ID');
    if (override.isNotEmpty) return override;
    return _defaultProjectId;
  }

  static String get cloudFunctionsRegion => const String.fromEnvironment(
        'FUNCTIONS_REGION',
        defaultValue: 'us-central1',
      );

  static String get cloudFunctionsBaseUrl {
    const override = String.fromEnvironment('FUNCTIONS_BASE_URL');
    if (override.isNotEmpty) return override;
    return 'https://$cloudFunctionsRegion-$firebaseProjectId.cloudfunctions.net';
  }
}
