import 'dart:math';

import 'package:latlong2/latlong.dart';

import 'ors_client.dart';

class WalkingRoute {
  const WalkingRoute({
    required this.points,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  final List<LatLng> points;
  final double distanceMeters;
  final double durationSeconds;

  // Distancia en metros desde un punto hasta la línea de la ruta.
  double distanceFrom(LatLng point) {
    if (points.isEmpty) return double.infinity;
    if (points.length == 1) {
      return const Distance().as(LengthUnit.Meter, point, points.first);
    }
    var shortest = double.infinity;
    for (var i = 0; i < points.length - 1; i++) {
      final distance = _distanceToSegment(point, points[i], points[i + 1]);
      if (distance < shortest) shortest = distance;
    }
    return shortest;
  }

  static double _distanceToSegment(LatLng p, LatLng a, LatLng b) {
    // Convierte a metros alrededor del punto p (suficiente para distancias cortas).
    const metersPerDegree = 111320.0;
    final cosLat = cos(p.latitude * pi / 180);
    double x(LatLng q) =>
        (q.longitude - p.longitude) * metersPerDegree * cosLat;
    double y(LatLng q) => (q.latitude - p.latitude) * metersPerDegree;

    final ax = x(a), ay = y(a), bx = x(b), by = y(b);
    final dx = bx - ax, dy = by - ay;
    final lengthSquared = dx * dx + dy * dy;
    final t = lengthSquared == 0
        ? 0.0
        : ((-ax * dx - ay * dy) / lengthSquared).clamp(0.0, 1.0);
    final cx = ax + t * dx, cy = ay + t * dy;
    return sqrt(cx * cx + cy * cy);
  }

  String get distanceLabel => distanceMeters >= 1000
      ? '${(distanceMeters / 1000).toStringAsFixed(1)} km'
      : '${distanceMeters.round()} m';

  String get durationLabel {
    final minutes = (durationSeconds / 60).ceil();
    if (minutes < 60) return '$minutes min';
    final hours = minutes ~/ 60;
    final rest = minutes % 60;
    return rest == 0 ? '$hours h' : '$hours h $rest min';
  }
}

class RouteService {
  static final _url = Uri.parse(
    'https://api.heigit.org/openrouteservice/v2/directions/foot-walking/geojson',
  );

  static const _notFound =
      'No encontramos una ruta a pie hacia ese destino. Prueba con otro destino.';

  static Future<WalkingRoute> walkingRoute(
    LatLng from,
    LatLng to, {
    OrsClient? client,
  }) async {
    final data = await (client ?? OrsClient()).postJson(
      _url,
      {
        // OpenRouteService usa el orden [longitud, latitud].
        'coordinates': [
          [from.longitude, from.latitude],
          [to.longitude, to.latitude],
        ],
      },
      notFound: _notFound,
    );
    return parse(data);
  }

  /// Convierte la respuesta GeoJSON. Si viene vacía o incompleta se lanza un
  /// error: nunca se inventa una ruta.
  static WalkingRoute parse(Map<String, dynamic> data) {
    final features = data['features'];
    if (features is! List) throw OrsClient.badResponse;
    if (features.isEmpty) {
      throw const OrsException(OrsFailure.notFound, _notFound);
    }
    try {
      final feature = features.first as Map<String, dynamic>;
      final coordinates = feature['geometry']['coordinates'] as List;
      final points = [
        for (final point in coordinates)
          LatLng(
            ((point as List)[1] as num).toDouble(),
            (point[0] as num).toDouble(),
          ),
      ];
      if (points.length < 2) throw OrsClient.badResponse;
      final summary =
          (feature['properties'] as Map<String, dynamic>)['summary']
              as Map<String, dynamic>;
      return WalkingRoute(
        points: points,
        // OpenRouteService omite los valores que son cero.
        distanceMeters: (summary['distance'] as num? ?? 0).toDouble(),
        durationSeconds: (summary['duration'] as num? ?? 0).toDouble(),
      );
    } on OrsException {
      rethrow;
    } catch (_) {
      throw OrsClient.badResponse;
    }
  }
}
