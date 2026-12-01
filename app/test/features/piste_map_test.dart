import 'package:flutter_test/flutter_test.dart';
import 'package:skitracker/features/group/piste_competitions_view.dart';
import 'package:skitracker/features/map/piste_map.dart';

import '../analysis/day_analysis_test.dart' show loadGeo;

void main() {
  final geo = loadGeo();

  test('the piste of a competition is found in the package by its OSM id', () {
    final piste = geo.pistes.firstWhere((p) => !p.isArea && p.osmId.isNotEmpty);
    final fc = pisteGeoJson(geo, piste.osmId)!;
    final feature = (fc['features']! as List).single as Map<String, dynamic>;
    final coords = (feature['geometry'] as Map<String, dynamic>)['coordinates'] as List;
    expect(coords.length, piste.line.coords.length);
    expect(coords.first, [piste.line.coords.first.lon, piste.line.coords.first.lat]);
  });

  test('a piste that is not in the package gives nothing', () {
    expect(pisteGeoJson(geo, 'way/0'), isNull);
  });

  test('gold, silver and bronze for the first three', () {
    expect([for (var i = 0; i < 4; i++) medalColor(i)], [gold, silver, bronze, null]);
  });
}
