import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:planner/features/places/domain/map_pin.dart';
import 'package:planner/features/places/domain/place_address.dart';
import 'package:planner/features/places/place_search.dart';

void main() {
  Map<String, Object> feature(String name, double lat, double lon,
          Map<String, String> properties) =>
      {
        'geometry': {
          'type': 'Point',
          'coordinates': [lon, lat]
        },
        'properties': {'name': name, ...properties}
      };
  http.Response response(List<Map<String, Object>> features) =>
      http.Response(jsonEncode({'features': features}), 200);

  test('il pin si rilegge senza accettare coordinate fuori mappa', () {
    final pin = MapPin.tryParse('41.9028, 12.4964')!;
    expect(pin.encode(), '41.902800,12.496400');
    for (final invalid in ['', 'Piazza', '86,0', 'NaN,0', '0,181', '1,2,3']) {
      expect(MapPin.tryParse(invalid), isNull, reason: invalid);
    }
  });

  test('la ricerca legge i punti e scarta le risposte inutilizzabili', () {
    final places = decodeMapPlaces('''
      {"features":[
        {"geometry":{"type":"LineString","coordinates":[0,0]},"properties":{"name":"Scarta"}},
        {"geometry":{"type":"Point","coordinates":[12.4964,41.9028]},"properties":{"name":"Roma","country":"Italia"}}
      ]}
    ''');
    expect(places.single.name, 'Roma, Italia');
    expect(places.single.pin.encode(), '41.902800,12.496400');
  });

  test('la ricerca vicina privilegia Via Kennedy a Bari e unisce i duplicati',
      () async {
    final service = PlaceSearch(client: MockClient((request) async {
      expect(request.url.queryParameters['lat'], '41.12');
      expect(request.url.queryParameters['lon'], '16.87');
      return response([
        feature('Via Kennedy', 41.04, 16.83, {'city': 'Bitritto'}),
        feature('Via Robert Kennedy', 41.10, 16.87, {'city': 'Bari'}),
        feature('Via Kennedy', 40.731, -73.99, {'city': 'New York'}),
        feature('Via Robert Kennedy', 41.101, 16.87, {'city': 'Bari'}),
      ]);
    }));
    addTearDown(service.close);
    final results =
        await service.search('Via Kennedy', near: const MapPin(41.117, 16.872));
    expect(results.places.first.name, 'Via Robert Kennedy, Bari');
    expect(results.places, hasLength(3));
  });

  test(
      'via, civico e città vengono inviati separatamente e mostrano il negozio',
      () async {
    final service = PlaceSearch(client: MockClient((request) async {
      expect(request.url.path, '/structured');
      expect(request.url.queryParameters,
          containsPair('street', 'Via Sparano da Bari'));
      expect(request.url.queryParameters, containsPair('housenumber', '1'));
      expect(request.url.queryParameters, containsPair('city', 'Bari'));
      return response([
        feature('Goldenpoint', 41.12, 16.87, {
          'street': 'Via Sparano da Bari',
          'housenumber': '1',
          'city': 'Bari',
          'osm_key': 'shop',
        }),
      ]);
    }));
    addTearDown(service.close);
    final result = await service.search('Via Sparano da Bari 1, Bari');
    expect(result.missingNumber, isFalse);
    expect(result.places.single.isBusiness, isTrue);
    expect(
        result.places.single.name, 'Goldenpoint, Via Sparano da Bari 1, Bari');
    expect(PlaceAddress.parse('Via 4 Novembre 9/B, Bari')?.number, '9/B');
  });

  test('una via senza il civico richiesto viene marcata come approssimativa',
      () async {
    final service = PlaceSearch(
        client: MockClient((request) async => response([
              feature('Via Kennedy', 41.11, 16.87, {'city': 'Bari'}),
            ])));
    addTearDown(service.close);
    final results = await service.search('Via Kennedy 990, Bari');
    expect(results.missingNumber, isTrue);
    expect(results.places.single.number, isEmpty);
  });
}
