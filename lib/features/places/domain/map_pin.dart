class MapPin {
  const MapPin(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  static MapPin? tryParse(String value) {
    final parts = value.split(',');
    if (parts.length != 2) return null;
    final lat = double.tryParse(parts.first);
    final lon = double.tryParse(parts.last);
    if (lat == null ||
        lon == null ||
        !lat.isFinite ||
        !lon.isFinite ||
        lat.abs() > 85.051128 ||
        lon.abs() > 180) {
      return null;
    }
    return MapPin(lat, lon);
  }

  String encode() =>
      '${latitude.toStringAsFixed(6)},${longitude.toStringAsFixed(6)}';

  String get label =>
      '${latitude.toStringAsFixed(5)}, ${longitude.toStringAsFixed(5)}';
}
