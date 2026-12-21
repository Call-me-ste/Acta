import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

import 'domain/map_pin.dart';
import 'domain/place_address.dart';

typedef MapPlace = ({String name, MapPin pin});
typedef PlaceMatches = ({List<PlaceResult> places, bool missingNumber});

class PlaceResult {
  const PlaceResult({
    required this.title,
    required this.subtitle,
    required this.pin,
    required this.street,
    required this.number,
    required this.kind,
    required this.country,
    required this.city,
  });

  final String title;
  final String subtitle;
  final MapPin pin;
  final String street;
  final String number;
  final String kind;
  final String country;
  final String city;

  String get name =>
      [title, subtitle].where((part) => part.isNotEmpty).join(', ');
  bool get isBusiness => const {
        'amenity',
        'shop',
        'tourism',
        'office',
        'craft',
        'leisure',
        'healthcare',
        'historic',
      }.contains(kind);
}

class PlaceSearch {
  PlaceSearch({http.Client? client, Uri? endpoint})
      : _client = client ?? http.Client(),
        _endpoint = endpoint ?? Uri.parse(_defaultEndpoint);

  static const _defaultEndpoint = String.fromEnvironment(
    'ACTA_PLACE_SEARCH_URL',
    defaultValue: 'https://photon.komoot.io/api/',
  );
  final http.Client _client;
  final Uri _endpoint;

  void close() => _client.close();

  Future<PlaceMatches> search(
    String query, {
    MapPin? near,
    String? country,
    bool worldwide = false,
  }) async {
    final address = PlaceAddress.parse(query);
    final base = {
      'limit': '14',
      if (!worldwide && near == null && country != null) 'countrycode': country,
      if (!worldwide && near != null) ...{
        'lat': near.latitude.toStringAsFixed(2),
        'lon': near.longitude.toStringAsFixed(2),
        'zoom': '12',
        'location_bias_scale': '0.1',
      },
    };
    var found = <PlaceResult>[];
    var missingNumber = address != null;
    if (address != null) {
      try {
        final structured = await _request(_sibling('structured'), {
          ...base,
          'street': address.street,
          'housenumber': address.number,
          if (address.city.isNotEmpty) 'city': address.city,
        });
        found = structured;
        missingNumber = !_hasNumber(found, address);
      } on FormatException {
        // A deployment may expose only the free-text endpoint.
      }
    }
    if (address == null || missingNumber) {
      found = [
        ...found,
        ...await _request(_endpoint, {...base, 'q': query})
      ];
      if (found.isEmpty && base.containsKey('countrycode')) {
        found = await _request(_endpoint, {'q': query, 'limit': '14'});
      }
      if (address != null) missingNumber = !_hasNumber(found, address);
    }

    return (
      places: _rank(found, query, address, worldwide ? null : near)
          .take(7)
          .toList(),
      missingNumber: missingNumber,
    );
  }

  Future<PlaceResult?> reverse(MapPin pin) async {
    final result = await _request(_sibling('reverse'), {
      'lat': pin.latitude.toStringAsFixed(6),
      'lon': pin.longitude.toStringAsFixed(6),
      'radius': '0.08',
      'limit': '1',
    });
    return result.firstOrNull;
  }

  Uri _sibling(String name) => _endpoint.resolve(
        _endpoint.path.endsWith('/') ? '../$name' : name,
      );

  Future<List<PlaceResult>> _request(
      Uri endpoint, Map<String, String> query) async {
    final url = endpoint.replace(queryParameters: {
      ...endpoint.queryParameters,
      ...query,
    });
    final response = await _client.get(url, headers: const {
      'User-Agent': 'Acta (com.callmeste.planner)',
      'Accept-Language': 'it',
    }).timeout(const Duration(seconds: 6));
    if (response.statusCode != 200) {
      throw const FormatException('Ricerca luogo');
    }
    return decodeMapPlaces(response.body);
  }
}

bool _hasNumber(Iterable<PlaceResult> found, PlaceAddress address) =>
    found.any((place) => _matchesNumber(place, address));

bool _matchesNumber(PlaceResult place, PlaceAddress address) =>
    PlaceAddress.normalizedNumber(place.number) ==
        PlaceAddress.normalizedNumber(address.number) &&
    _streetWords(address.street).every(_streetWords(place.street).contains) &&
    (address.city.isEmpty ||
        _words(place.city.toLowerCase())
            .containsAll(_words(address.city.toLowerCase())));

Set<String> _words(String text) => text
    .split(RegExp(r'[^\p{L}\d]+', unicode: true))
    .where((part) => part.isNotEmpty)
    .toSet();

Set<String> _streetWords(String text) => _words(text.toLowerCase()).difference(
    const {'via', 'viale', 'piazza', 'corso', 'strada', 'di', 'da', 'del'});

List<PlaceResult> _rank(List<PlaceResult> found, String query,
    PlaceAddress? address, MapPin? near) {
  if (address == null && near == null) return _unique(found);
  final relevant = _streetWords(address?.street ?? query);
  final lower = query.toLowerCase().trim();
  final ordered = [
    for (final (index, place) in found.indexed)
      (
        place: place,
        score:
            (address != null && _matchesNumber(place, address) ? 100.0 : 0.0) +
                3 *
                    relevant
                        .intersection(
                            _streetWords('${place.title} ${place.street}'))
                        .length +
                (place.title.toLowerCase() == lower ? 2 : 0) -
                (near == null ? 0 : _distancePenalty(near, place.pin)) -
                index * .12,
      ),
  ]..sort((a, b) => b.score.compareTo(a.score));
  return _unique(ordered.map((entry) => entry.place));
}

double _distancePenalty(MapPin a, MapPin b) {
  final dLat = (a.latitude - b.latitude) * math.pi / 180;
  final dLon = (a.longitude - b.longitude) * math.pi / 180;
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(a.latitude * math.pi / 180) *
          math.cos(b.latitude * math.pi / 180) *
          math.pow(math.sin(dLon / 2), 2);
  final km = 12742 * math.asin(math.sqrt(h.clamp(0, 1)));
  return 7 * math.log(1 + km / 3);
}

List<PlaceResult> _unique(Iterable<PlaceResult> places) {
  final seen = <String>{};
  return [
    for (final place in places)
      if (seen.add(place.name.toLowerCase())) place
  ];
}

List<PlaceResult> decodeMapPlaces(String body) {
  final json = jsonDecode(body);
  if (json is! Map || json['features'] is! List) return const [];
  final results = <PlaceResult>[];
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
    if (pin == null) continue;
    final props = feature['properties'] as Map;
    String field(String key) =>
        (props[key] is String ? props[key] as String : '').trim();
    final city = [
      field('city'),
      field('locality'),
      field('district'),
      field('county')
    ].firstWhere((value) => value.isNotEmpty, orElse: () => '');
    final street = field('street');
    final number = field('housenumber');
    final streetAddress =
        [street, number].where((part) => part.isNotEmpty).join(' ');
    final landmark = field('name');
    final title = landmark.isEmpty || landmark == number || landmark == street
        ? (streetAddress.isEmpty ? city : streetAddress)
        : landmark;
    if (title.isEmpty) continue;
    final postalCity = [field('postcode'), if (city != title) city]
        .where((part) => part.isNotEmpty)
        .join(' ');
    final subtitle = {
      streetAddress,
      postalCity,
      field('state'),
      field('country')
    }.where((part) => part.isNotEmpty && part != title).join(', ');
    results.add(PlaceResult(
      title: title,
      subtitle: subtitle,
      pin: pin,
      street: street,
      number: number,
      kind: field('osm_key'),
      country: field('countrycode'),
      city: city,
    ));
  }
  return results;
}
