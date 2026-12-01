/// Valores privados de desarrollo. Se pasan con
/// `flutter run --dart-define-from-file=config.local.json`.
/// Si falta ORS_API_KEY la app inicia igual; la búsqueda y las rutas
/// muestran cómo configurarla (ver OrsClient).
class AppConfig {
  static const orsApiKey = String.fromEnvironment('ORS_API_KEY');
  static const trackingBaseUrl = String.fromEnvironment(
    'TRACKING_BASE_URL',
    defaultValue: 'https://safewalk-fb1e9.web.app',
  );
}
