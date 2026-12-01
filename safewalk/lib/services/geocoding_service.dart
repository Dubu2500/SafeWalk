import 'package:latlong2/latlong.dart';

import 'ors_client.dart';

class PlaceResult {
  const PlaceResult({required this.label, required this.point});

  final String label;
  final LatLng point;
}

class GeocodingService {
  static const _baseUrl = 'https://api.heigit.org/pelias/v1';
  static const _notFound = 'No encontramos ese lugar. Prueba con otra búsqueda.';

  static Future<List<PlaceResult>> search(
    String text, {
    LatLng? near,
    OrsClient? client,
  }) async {
    final ors = client ?? OrsClient();
    final uri = Uri.parse('$_baseUrl/search').replace(
      queryParameters: {
        'api_key': ors.apiKey,
        'text': text,
        'boundary.country': 'MX',
        'size': '8',
        if (near != null) 'focus.point.lat': '${near.latitude}',
        if (near != null) 'focus.point.lon': '${near.longitude}',
      },
    );
    return parse(await ors.get(uri, notFound: _notFound));
  }

  static Future<String?> nameOf(LatLng point, {OrsClient? client}) async {
    final ors = client ?? OrsClient();
    final uri = Uri.parse('$_baseUrl/reverse').replace(
      queryParameters: {
        'api_key': ors.apiKey,
        'point.lat': '${point.latitude}',
        'point.lon': '${point.longitude}',
        'size': '1',
      },
    );
    final places = parse(await ors.get(uri, notFound: _notFound));
    return places.isEmpty ? null : places.first.label;
  }

  /// Una lista vacía significa que no hubo resultados; una respuesta con otra
  /// forma se reporta como error.
  static List<PlaceResult> parse(Map<String, dynamic> data) {
    final features = data['features'];
    if (features is! List) throw OrsClient.badResponse;
    try {
      return [
        for (final feature in features)
          PlaceResult(
            label:
                feature['properties']['label'] as String? ??
                'Lugar sin nombre',
            point: LatLng(
              (feature['geometry']['coordinates'][1] as num).toDouble(),
              (feature['geometry']['coordinates'][0] as num).toDouble(),
            ),
          ),
      ];
    } catch (_) {
      throw OrsClient.badResponse;
    }
  }
}
