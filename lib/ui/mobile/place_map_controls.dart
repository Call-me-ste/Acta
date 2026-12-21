part of 'place_map_page.dart';

enum _SearchAction { visibleArea, worldwide, google }

extension _PlaceMapControls on _PlaceMapPageState {
  Widget _searchBar() => Padding(
        padding: const EdgeInsets.all(AppSpacing.s),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _query,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _search(),
                onChanged: (_) {
                  ++_searchId;
                  _update(() {
                    _matches = const [];
                    _missingNumber = _searching = false;
                    _feedback = null;
                  });
                },
                decoration: InputDecoration(
                  labelText: 'Indirizzo, civico o attività',
                  suffixIcon: IconButton(
                    tooltip: 'Cerca',
                    onPressed: _searching ? null : _search,
                    icon: const Icon(Icons.search),
                  ),
                ),
              ),
            ),
            PopupMenuButton<_SearchAction>(
              tooltip: 'Opzioni di ricerca',
              icon: const Icon(Icons.tune),
              onSelected: _perform,
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: _SearchAction.visibleArea,
                  child: Text('Cerca nell’area visibile'),
                ),
                const PopupMenuItem(
                  value: _SearchAction.worldwide,
                  child: Text('Cerca ovunque'),
                ),
                if (_hasAndroidActions)
                  const PopupMenuItem(
                    value: _SearchAction.google,
                    child: Text('Cerca su Google Maps'),
                  ),
              ],
            ),
          ],
        ),
      );

  Widget _resultList(ColorScheme color) => Align(
        alignment: Alignment.topCenter,
        child: Material(
          color: color.surface,
          child: FractionallySizedBox(
            heightFactor: .65,
            child: ListView.builder(
              itemCount: _matches.length,
              itemBuilder: (_, index) {
                final place = _matches[index];
                return ListTile(
                  leading: Icon(place.isBusiness
                      ? Icons.storefront_outlined
                      : Icons.place_outlined),
                  title: Text(place.title,
                      maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: place.subtitle.isEmpty
                      ? null
                      : Text(place.subtitle,
                          maxLines: 2, overflow: TextOverflow.ellipsis),
                  onTap: () => _select(place),
                );
              },
            ),
          ),
        ),
      );

  Future<void> _perform(_SearchAction action) async {
    switch (action) {
      case _SearchAction.visibleArea:
        final camera = _map.camera;
        if (camera.zoom < 8) {
          _update(() => _feedback = 'Ingrandisci la zona che vuoi cercare.');
          return;
        }
        _searchArea = MapPin.tryParse(
          '${camera.center.latitude},${camera.center.longitude}',
        );
        await _search();
      case _SearchAction.worldwide:
        await _search(worldwide: true);
      case _SearchAction.google:
        final query = _query.text.trim();
        if (query.isEmpty) {
          _update(() =>
              _feedback = 'Scrivi un indirizzo o il nome di un’attività.');
          return;
        }
        bool opened = false;
        try {
          opened = await _PlaceMapPageState._platform
                  .invokeMethod<bool>('googleMaps', {'query': query}) ??
              false;
        } on PlatformException {
          // Leave map search available if Android cannot open the link.
        }
        if (mounted && !opened) {
          _update(() => _feedback = 'Google Maps non si è aperto.');
        }
    }
  }

  Future<void> _useLocation() async {
    if (_locating) return;
    _locating = true;
    ++_searchId;
    _update(() {
      _searching = false;
      _matches = const [];
      _feedback = 'Cerco la tua zona…';
    });
    MapPin? pin;
    try {
      final coordinates =
          await _PlaceMapPageState._platform.invokeListMethod<num>('nearby');
      if (coordinates?.length == 2) {
        pin = MapPin.tryParse('${coordinates![0]},${coordinates[1]}');
      }
    } on PlatformException {
      // Location is optional. The viewport and explicit place search still work.
    } finally {
      _locating = false;
    }
    if (!mounted) return;
    if (pin == null) {
      _update(() =>
          _feedback = 'Posizione non disponibile. Cerca indicando la città.');
      return;
    }
    _searchArea = pin;
    _map.move(LatLng(pin.latitude, pin.longitude), 13);
    _update(() => _feedback = null);
    await _search();
  }
}
