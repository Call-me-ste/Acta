import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../features/places/domain/map_pin.dart';
import '../../features/places/place_search.dart';
import '../../theme/design_tokens.dart';

Future<MapPlace?> openPlaceMap(
  BuildContext context, {
  required String name,
  MapPin? pin,
  bool readOnly = false,
}) =>
    Navigator.of(context).push<MapPlace>(
      MaterialPageRoute(
        builder: (_) => _PlaceMapPage(name: name, pin: pin, readOnly: readOnly),
      ),
    );

class _PlaceMapPage extends StatefulWidget {
  const _PlaceMapPage(
      {required this.name, required this.pin, required this.readOnly});

  final String name;
  final MapPin? pin;
  final bool readOnly;

  @override
  State<_PlaceMapPage> createState() => _PlaceMapPageState();
}

class _PlaceMapPageState extends State<_PlaceMapPage> {
  static const _tiles = String.fromEnvironment(
    'ACTA_MAP_TILES_URL',
    defaultValue: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  );
  final _map = MapController();
  late final _query = TextEditingController(text: widget.name);
  late MapPin? _pin = widget.pin;
  String? _chosenName;
  bool _tileError = false;
  bool _searching = false;
  String? _feedback;
  List<MapPlace> _matches = const [];

  @override
  void dispose() {
    _map.dispose();
    _query.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final text = _query.text.trim();
    if (_searching || text.length < 3) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _searching = true;
      _feedback = null;
      _matches = const [];
    });
    try {
      final found = await searchMapPlaces(text);
      if (!mounted) return;
      setState(() {
        _matches = found;
        if (found.isEmpty) _feedback = 'Nessun luogo trovato';
      });
    } catch (_) {
      if (mounted) {
        setState(() => _feedback = 'Ricerca non disponibile. Riprova.');
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _select(MapPlace place) {
    _map.move(LatLng(place.pin.latitude, place.pin.longitude), 15);
    setState(() {
      _pin = place.pin;
      _chosenName = place.name;
      _matches = const [];
      _tileError = false;
    });
  }

  void _failedTile() {
    if (_tileError) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_tileError) setState(() => _tileError = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final pin = _pin;
    final color = Theme.of(context).colorScheme;
    final initial = widget.pin;
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.readOnly ? 'Posizione' : 'Scegli sulla mappa')),
      body: SafeArea(
        child: Column(
          children: [
            if (!widget.readOnly)
              Padding(
                padding: const EdgeInsets.all(AppSpacing.s),
                child: TextField(
                  controller: _query,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (_) => _search(),
                  decoration: InputDecoration(
                    labelText: 'Cerca un indirizzo o una città',
                    suffixIcon: IconButton(
                      tooltip: 'Cerca',
                      onPressed: _searching ? null : _search,
                      icon: const Icon(Icons.search),
                    ),
                  ),
                ),
              ),
            if (_searching) const LinearProgressIndicator(),
            if (_feedback case final message?)
              Padding(
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  child: Text(message)),
            Expanded(
              child: Stack(
                children: [
                  FlutterMap(
                    mapController: _map,
                    options: MapOptions(
                      initialCenter: initial == null
                          ? const LatLng(42.8, 12.6)
                          : LatLng(initial.latitude, initial.longitude),
                      initialZoom: initial == null ? 5 : 15,
                      maxZoom: 19,
                      minZoom: 2,
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
                      ),
                      onTap: widget.readOnly
                          ? null
                          : (_, point) {
                              final candidate = MapPin.tryParse(
                                  '${point.latitude},${point.longitude}');
                              if (candidate == null) return;
                              setState(() {
                                _pin = candidate;
                                _chosenName = null;
                                _matches = const [];
                              });
                            },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: _tiles,
                        userAgentPackageName: 'com.callmeste.planner',
                        panBuffer: 0,
                        errorTileCallback: (_, error, stack) => _failedTile(),
                      ),
                      if (pin != null)
                        MarkerLayer(markers: [
                          Marker(
                            point: LatLng(pin.latitude, pin.longitude),
                            child: Icon(Icons.location_on,
                                color: color.primary, size: 34),
                          ),
                        ]),
                    ],
                  ),
                  PositionedDirectional(
                    bottom: AppSpacing.xs,
                    end: AppSpacing.xs,
                    child: ColoredBox(
                      color: color.surface,
                      child: const Padding(
                        padding: EdgeInsets.all(AppSpacing.xs),
                        child: Text('© OpenStreetMap contributors'),
                      ),
                    ),
                  ),
                  if (_tileError && _matches.isEmpty)
                    Align(
                      alignment: Alignment.topCenter,
                      child: Material(
                        color: color.surface,
                        child: const Padding(
                          padding: EdgeInsets.all(AppSpacing.s),
                          child: Text(
                              'Mappa parzialmente o temporaneamente non disponibile'),
                        ),
                      ),
                    ),
                  if (_matches.isNotEmpty)
                    Align(
                      alignment: Alignment.topCenter,
                      child: Material(
                        color: color.surface,
                        child: FractionallySizedBox(
                          heightFactor: .65,
                          child: ListView.builder(
                            itemCount: _matches.length,
                            itemBuilder: (_, index) => ListTile(
                              title: Text(_matches[index].name),
                              onTap: () => _select(_matches[index]),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.s),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_chosenName ??
                      pin?.label ??
                      'Tocca la mappa per posizionare il segnaposto'),
                  if (!widget.readOnly)
                    FilledButton.icon(
                      onPressed: pin == null
                          ? null
                          : () => Navigator.pop(
                                context,
                                (pin: pin, name: _chosenName ?? ''),
                              ),
                      icon: const Icon(Icons.place_outlined),
                      label: const Text('Usa questa posizione'),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
