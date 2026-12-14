import 'package:flutter/material.dart';

import '../../features/places/domain/map_pin.dart';
import 'item_detail_row.dart';
import 'place_map_page.dart';

class ItemPlaceRow extends StatelessWidget {
  const ItemPlaceRow({super.key, required this.name, required this.mapPin});

  final String name;
  final String mapPin;

  @override
  Widget build(BuildContext context) {
    final pin = MapPin.tryParse(mapPin);
    if (pin == null) {
      return name.isEmpty
          ? const SizedBox.shrink()
          : ItemDetailRow(icona: Icons.place_outlined, testo: name);
    }
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.place_outlined),
      title: Text(name.isEmpty ? pin.label : name),
      trailing: const Icon(Icons.map_outlined),
      onTap: () => openPlaceMap(context, name: name, pin: pin, readOnly: true),
    );
  }
}
