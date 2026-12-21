class PlaceAddress {
  const PlaceAddress(this.street, this.number, this.city);

  final String street;
  final String number;
  final String city;

  static final _pattern = RegExp(
    r'^((?:via|viale|piazza|piazzale|corso|largo|vicolo|strada|lungomare|contrada|vico|passaggio)\s+.+?)\s*,?\s+(\d+(?:\s*[/\-]\s*[\p{L}\d]+|[\p{L}])?)(?:\s*[,;]\s*|\s+)?([\p{L}].*)?$',
    caseSensitive: false,
    unicode: true,
  );

  static PlaceAddress? parse(String text) {
    final match = _pattern.firstMatch(text.trim());
    if (match == null) return null;
    return PlaceAddress(
      match[1]!.trim(),
      match[2]!.replaceAll(RegExp(r'\s+'), ''),
      match[3]?.trim() ?? '',
    );
  }

  static String normalizedNumber(String input) =>
      input.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
}
