import 'package:flutter_test/flutter_test.dart';

import 'package:planner/features/places/domain/map_pin.dart';
import 'package:planner/features/places/place_search.dart';

void main() {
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
}
