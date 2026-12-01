import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart';
import 'package:safewalk/services/geocoding_service.dart';
import 'package:safewalk/services/ors_client.dart';
import 'package:safewalk/services/route_service.dart';

const _from = LatLng(20.6767, -103.3475);
const _to = LatLng(20.6800, -103.3500);

OrsClient _client(
  MockClientHandler handler, {
  String apiKey = 'clave-de-prueba',
  Duration timeout = const Duration(seconds: 5),
}) => OrsClient(client: MockClient(handler), apiKey: apiKey, timeout: timeout);

Future<http.Response> Function(http.Request) _status(int code) =>
    (_) async => http.Response('{"error":"x"}', code);

Matcher _failsWith(OrsFailure failure) => throwsA(
  isA<OrsException>()
      .having((e) => e.failure, 'failure', failure)
      .having((e) => e.message, 'message', isNotEmpty),
);

Map<String, dynamic> _routeJson(List<List<double>> coordinates) => {
  'features': [
    {
      'geometry': {'coordinates': coordinates},
      'properties': {
        'summary': {'distance': 1234.5, 'duration': 900},
      },
    },
  ],
};

void main() {
  group('Clave ausente', () {
    test('la ruta explica cómo configurar la clave sin hacer la petición', () async {
      var requests = 0;
      final client = _client((_) async {
        requests++;
        return http.Response('{}', 200);
      }, apiKey: '  ');
      expect(client.hasKey, isFalse);
      await expectLater(
        RouteService.walkingRoute(_from, _to, client: client),
        _failsWith(OrsFailure.missingKey),
      );
      expect(requests, 0);
    });

    test('la búsqueda muestra el mismo mensaje de configuración', () async {
      final client = _client((_) async => http.Response('{}', 200), apiKey: '');
      await expectLater(
        GeocodingService.search('ITESO', client: client),
        throwsA(
          isA<OrsException>().having(
            (e) => e.message,
            'message',
            allOf(contains('ORS_API_KEY'), contains('config.local.json')),
          ),
        ),
      );
    });
  });

  group('Errores HTTP', () {
    final cases = {
      401: OrsFailure.invalidKey,
      403: OrsFailure.invalidKey,
      429: OrsFailure.rateLimited,
      404: OrsFailure.notFound,
      400: OrsFailure.notFound,
      500: OrsFailure.serverError,
      503: OrsFailure.serverError,
      418: OrsFailure.badResponse,
    };
    cases.forEach((code, failure) {
      test('código $code en la ruta', () {
        expect(
          RouteService.walkingRoute(_from, _to, client: _client(_status(code))),
          _failsWith(failure),
        );
      });
    });

    test('la clave inválida en la búsqueda se explica', () {
      expect(
        GeocodingService.search('ITESO', client: _client(_status(401))),
        _failsWith(OrsFailure.invalidKey),
      );
    });

    test('sin internet', () {
      final client = _client(
        (_) async => throw http.ClientException('Failed host lookup'),
      );
      expect(
        RouteService.walkingRoute(_from, _to, client: client),
        _failsWith(OrsFailure.noInternet),
      );
    });

    test('tiempo de espera agotado', () {
      final client = _client(
        (_) => Future.delayed(
          const Duration(seconds: 1),
          () => http.Response('{}', 200),
        ),
        timeout: const Duration(milliseconds: 20),
      );
      expect(
        GeocodingService.search('ITESO', client: client),
        _failsWith(OrsFailure.timeout),
      );
    });

    test('respuesta que no es JSON', () {
      final client = _client((_) async => http.Response('<html>', 200));
      expect(
        RouteService.walkingRoute(_from, _to, client: client),
        _failsWith(OrsFailure.badResponse),
      );
    });
  });

  group('Respuestas vacías o incompletas', () {
    test('una ruta sin resultados no inventa distancia ni puntos', () {
      final client = _client(
        (_) async => http.Response(jsonEncode({'features': []}), 200),
      );
      expect(
        RouteService.walkingRoute(_from, _to, client: client),
        _failsWith(OrsFailure.notFound),
      );
    });

    test('una ruta con un solo punto es un error', () {
      expect(
        () => RouteService.parse(_routeJson([[-103.3475, 20.6767]])),
        _failsWith(OrsFailure.badResponse),
      );
    });

    test('una ruta sin geometría es un error', () {
      expect(
        () => RouteService.parse({
          'features': [
            {'properties': {}},
          ],
        }),
        _failsWith(OrsFailure.badResponse),
      );
    });

    test('una búsqueda sin resultados regresa una lista vacía', () async {
      final client = _client(
        (_) async => http.Response(jsonEncode({'features': []}), 200),
      );
      expect(await GeocodingService.search('zzzz', client: client), isEmpty);
      expect(await GeocodingService.nameOf(_from, client: client), isNull);
    });

    test('una búsqueda con otra forma es un error', () {
      expect(
        () => GeocodingService.parse({'type': 'FeatureCollection'}),
        _failsWith(OrsFailure.badResponse),
      );
    });
  });

  group('Respuestas correctas', () {
    test('la ruta usa la clave y el orden longitud, latitud', () async {
      late http.Request sent;
      final client = _client((request) async {
        sent = request;
        return http.Response(
          jsonEncode(
            _routeJson([
              [-103.3475, 20.6767],
              [-103.3500, 20.6800],
            ]),
          ),
          200,
        );
      });
      final route = await RouteService.walkingRoute(_from, _to, client: client);
      expect(sent.headers['Authorization'], 'clave-de-prueba');
      expect(jsonDecode(sent.body)['coordinates'][0], [-103.3475, 20.6767]);
      expect(route.points, [_from, _to]);
      expect(route.distanceLabel, '1.2 km');
      expect(route.durationLabel, '15 min');
    });

    test('la búsqueda convierte los lugares', () async {
      final client = _client(
        (_) async => http.Response(
          jsonEncode({
            'features': [
              {
                'properties': {'label': 'ITESO, Tlaquepaque'},
                'geometry': {
                  'coordinates': [-103.4189, 20.6077],
                },
              },
            ],
          }),
          200,
        ),
      );
      final places = await GeocodingService.search('ITESO', client: client);
      expect(places.single.label, 'ITESO, Tlaquepaque');
      expect(places.single.point, const LatLng(20.6077, -103.4189));
    });
  });
}
