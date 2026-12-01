import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../config/app_config.dart';

/// Tipos de falla de OpenRouteService que la app sabe explicar.
enum OrsFailure {
  missingKey,
  invalidKey,
  rateLimited,
  noInternet,
  timeout,
  notFound,
  serverError,
  badResponse,
}

/// Error con un mensaje listo para mostrarse al usuario.
class OrsException implements Exception {
  const OrsException(this.failure, this.message);

  final OrsFailure failure;
  final String message;

  @override
  String toString() => message;
}

/// Envía las peticiones a OpenRouteService y convierte cualquier falla
/// en un [OrsException] con un mensaje entendible.
class OrsClient {
  OrsClient({
    this.client,
    String? apiKey,
    this.timeout = const Duration(seconds: 20),
  }) : apiKey = (apiKey ?? AppConfig.orsApiKey).trim();

  /// Cliente HTTP opcional (las pruebas usan uno simulado).
  final http.Client? client;
  final String apiKey;
  final Duration timeout;

  static const missingKeyMessage =
      'Falta configurar la clave de OpenRouteService (ORS_API_KEY). '
      'Copia config.example.json como config.local.json, escribe tu clave '
      'y vuelve a ejecutar la app con '
      '--dart-define-from-file=config.local.json.';

  bool get hasKey => apiKey.isNotEmpty;

  void requireKey() {
    if (!hasKey) {
      throw const OrsException(OrsFailure.missingKey, missingKeyMessage);
    }
  }

  Future<Map<String, dynamic>> get(Uri uri, {required String notFound}) =>
      _send(
        (client) => client.get(uri, headers: {'Authorization': apiKey}),
        notFound: notFound,
      );

  Future<Map<String, dynamic>> postJson(
    Uri uri,
    Object body, {
    required String notFound,
  }) => _send(
    (client) => client.post(
      uri,
      headers: {
        'Authorization': apiKey,
        'Content-Type': 'application/json',
        'Accept': 'application/geo+json',
      },
      body: jsonEncode(body),
    ),
    notFound: notFound,
  );

  Future<Map<String, dynamic>> _send(
    Future<http.Response> Function(http.Client client) request, {
    required String notFound,
  }) async {
    requireKey();
    final httpClient = client ?? http.Client();
    final http.Response response;
    try {
      response = await request(httpClient).timeout(timeout);
    } on TimeoutException {
      throw const OrsException(
        OrsFailure.timeout,
        'El servicio de rutas tardó demasiado en responder. '
        'Revisa tu conexión e intenta de nuevo.',
      );
    } on http.ClientException {
      throw const OrsException(
        OrsFailure.noInternet,
        'No hay conexión a internet. Revisa tu conexión e intenta de nuevo.',
      );
    } finally {
      if (client == null) httpClient.close();
    }
    _checkStatus(response.statusCode, notFound);
    try {
      final data = jsonDecode(response.body);
      if (data is Map<String, dynamic>) return data;
    } on FormatException {
      // Se maneja abajo igual que cualquier otra respuesta inesperada.
    }
    throw badResponse;
  }

  static const badResponse = OrsException(
    OrsFailure.badResponse,
    'El servicio de rutas respondió algo inesperado. Intenta de nuevo más tarde.',
  );

  static void _checkStatus(int status, String notFound) {
    if (status == 200) return;
    if (status == 401 || status == 403) {
      throw const OrsException(
        OrsFailure.invalidKey,
        'La clave de OpenRouteService no es válida o no tiene permiso. '
        'Revisa ORS_API_KEY en config.local.json y vuelve a ejecutar la app.',
      );
    }
    if (status == 429) {
      throw const OrsException(
        OrsFailure.rateLimited,
        'Se alcanzó el límite de consultas de OpenRouteService. '
        'Espera unos minutos e intenta de nuevo.',
      );
    }
    if (status == 400 || status == 404) {
      throw OrsException(OrsFailure.notFound, notFound);
    }
    if (status >= 500) {
      throw const OrsException(
        OrsFailure.serverError,
        'El servicio de rutas no está disponible en este momento. '
        'Intenta de nuevo más tarde.',
      );
    }
    throw OrsException(
      OrsFailure.badResponse,
      'No se pudo completar la consulta al servicio de rutas (código $status).',
    );
  }
}
