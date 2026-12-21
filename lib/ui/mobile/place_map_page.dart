import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../features/places/domain/map_pin.dart';
import '../../features/places/domain/place_address.dart';
import '../../features/places/place_search.dart';
import '../../theme/design_tokens.dart';

part 'place_map_controls.dart';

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
  final _service = PlaceSearch();
  static const _platform = MethodChannel('planner/places');
  static MapPin? _lastChosenArea;
  late final _query = TextEditingController(text: widget.name);
  late MapPin? _pin = widget.pin;
  late MapPin? _searchArea = widget.pin ?? _lastChosenArea;
  String? _chosenName;
  bool _tileError = false;
  bool _searching = false;
  bool _locating = false;
  bool _reverse = false;
  bool _manualPin = false;
  bool _missingNumber = false;
  int _searchId = 0;
  int _pinId = 0;
  String? _feedback;
  List<PlaceResult> _matches = const [];

  bool get _hasAndroidActions =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  void _update(VoidCallback callback) => setState(callback);

  @override
  void dispose() {
    _map.dispose();
    _query.dispose();
    _service.close();
    super.dispose();
  }

  Future<void> _search({bool worldwide = false}) async {
    final text = _query.text.trim();
    if (_searching || text.length < 3) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final request = ++_searchId;
    setState(() {
      _searching = true;
      _feedback = null;
      _matches = const [];
      _missingNumber = false;
    });
    try {
      final result = await _service.search(
        text,
        near: _searchArea,
        worldwide: worldwide,
        country: WidgetsBinding.instance.platformDispatcher.locale.countryCode,
      );
      if (!mounted || request != _searchId) return;
      setState(() {
        _matches = result.places;
        _missingNumber = result.missingNumber;
        if (result.places.isEmpty) _feedback = 'Nessun luogo trovato';
      });
    } catch (_) {
      if (mounted && request == _searchId) {
        setState(() => _feedback = 'Ricerca non disponibile. Riprova.');
      }
    } finally {
      if (mounted && request == _searchId) setState(() => _searching = false);
    }
  }

  void _select(PlaceResult place) {
    ++_pinId;
    ++_searchId;
    _searchArea = _lastChosenArea = place.pin;
    _map.move(LatLng(place.pin.latitude, place.pin.longitude), 17);
    setState(() {
      _pin = place.pin;
      _chosenName = place.name;
      _matches = const [];
      _manualPin = _reverse = _searching = false;
      _feedback = null;
      _tileError = false;
    });
  }

  Future<void> _pickPin(LatLng point) async {
    final pin = MapPin.tryParse('${point.latitude},${point.longitude}');
    if (pin == null) return;
    final request = ++_pinId;
    ++_searchId;
    final typedAddress = PlaceAddress.parse(_query.text);
    setState(() {
      _pin = pin;
      _manualPin = true;
      _chosenName =
          _missingNumber && typedAddress != null ? _query.text.trim() : null;
      _matches = const [];
      _searching = false;
      _feedback = null;
      _reverse = _chosenName == null;
    });
    if (!_reverse) return;
    try {
      final place = await _service.reverse(pin);
      if (mounted && request == _pinId && place != null) {
        setState(() => _chosenName = place.name);
      }
    } on Exception {
      // The exact pin is still usable when reverse lookup is offline.
    } finally {
      if (mounted && request == _pinId) setState(() => _reverse = false);
    }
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
    final initial = widget.pin ?? _lastChosenArea;
    return Scaffold(
      appBar: AppBar(
          title: Text(widget.readOnly ? 'Posizione' : 'Scegli sulla mappa')),
      body: SafeArea(
        child: Column(
          children: [
            if (!widget.readOnly) _searchBar(),
            if (_searching) const LinearProgressIndicator(),
            if (_feedback case final message?)
              Padding(
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  child: Text(message)),
            if (_missingNumber && !_manualPin)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.s),
                child: Text('Civico non trovato. Puoi indicarlo sulla mappa.'),
              ),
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
                          : (_, point) => _pickPin(point),
                      onPositionChanged: (camera, gesture) {
                        if (gesture && camera.zoom >= 9) {
                          _searchArea = MapPin.tryParse(
                            '${camera.center.latitude},${camera.center.longitude}',
                          );
                        }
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
                  if (!widget.readOnly && _hasAndroidActions)
                    PositionedDirectional(
                      end: AppSpacing.s,
                      bottom: AppSpacing.l + AppSpacing.xl,
                      child: IconButton.filledTonal(
                        tooltip: 'Usa la mia posizione',
                        onPressed: _locating ? null : _useLocation,
                        icon: const Icon(Icons.my_location),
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
                  if (_matches.isNotEmpty) _resultList(color),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.s),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text((widget.readOnly && widget.name.isNotEmpty
                          ? widget.name
                          : null) ??
                      _chosenName ??
                      (_reverse ? 'Cerco l’indirizzo…' : null) ??
                      pin?.label ??
                      'Tocca la mappa per posizionare il segnaposto'),
                  if (!widget.readOnly)
                    FilledButton.icon(
                      onPressed: pin == null
                          ? null
                          : () {
                              _lastChosenArea = pin;
                              Navigator.pop(
                                  context, (pin: pin, name: _chosenName ?? ''));
                            },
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
