import 'dart:convert';

import 'package:http/http.dart' as http;

import 'domain/map_pin.dart';

typedef MapPlace = ({String name, MapPin pin});

const _endpoint = String.fromEnvironment(
  'ACTA_PLACE_SEARCH_URL',
  defaultValue: 'https://photon.komoot.io/api/',
);

Future<List<MapPlace>> searchMapPlaces(String query) async {
  final url =
      Uri.parse(_endpoint).replace(queryParameters: {'q': query, 'limit': '5'});
  final response = await http.get(url, headers: const {
    'User-Agent': 'Acta (com.callmeste.planner)',
    'Accept-Language': 'it',
  }).timeout(const Duration(seconds: 8));
  if (response.statusCode != 200) throw const FormatException('Ricerca luogo');
  return decodeMapPlaces(response.body);
}

List<MapPlace> decodeMapPlaces(String body) {
  final json = jsonDecode(body);
  if (json is! Map || json['features'] is! List) return const [];
  final results = <MapPlace>[];
  for (final feature in json['features'] as List) {
    if (feature is! Map ||
        feature['geometry'] is! Map ||
        feature['properties'] is! Map) {
      continue;
    }
    final geometry = feature['geometry'] as Map;
    final coordinates = geometry['coordinates'];
    if (geometry['type'] != 'Point' ||
        coordinates is! List ||
        coordinates.length < 2) {
      continue;
    }
    final pin = MapPin.tryParse('${coordinates[1]},${coordinates[0]}');
    final props = feature['properties'] as Map;
    String field(String key) =>
        (props[key] is String ? props[key] as String : '').trim();
    final street = [field('street'), field('housenumber')]
        .where((part) => part.isNotEmpty)
        .join(' ');
    final name = {
      field('name'),
      street,
      field('city'),
      field('state'),
      field('country')
    }.where((part) => part.isNotEmpty).join(', ');
    if (pin != null && name.isNotEmpty) results.add((name: name, pin: pin));
  }
  return results;
}
