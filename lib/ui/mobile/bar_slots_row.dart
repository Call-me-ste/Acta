import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/settings/app_settings_controller.dart';
import '../../theme/design_tokens.dart';
import '../shared/motion.dart';
import '../shared/settings_icon.dart';

/// Riga nelle impostazioni per personalizzare i 3 slot della barra inferiore.
class BarSlotsRow extends StatelessWidget {
  const BarSlotsRow({super.key});

  @override
  Widget build(BuildContext context) {
    final slots = context.select<AppSettingsController, List<SchedaBarra>>(
      (s) => s.barSlots,
    );
    final riepilogo = [
      _nome(slots[0]),
      _nome(slots[1]),
      'Calendario',
      _nome(slots[2]),
      'Altro',
    ].join(' · ');

    return ListTile(
      key: const ValueKey('impostazioni-barra'),
      contentPadding: EdgeInsets.zero,
      leading: const SettingsIcon(
        Icons.view_carousel_outlined,
        SettingsIconTone.aspetto,
      ),
      title: const Text('Barra di navigazione'),
      subtitle: Text(riepilogo, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => _apriFoglio(context),
    );
  }

  static Future<void> _apriFoglio(BuildContext context) {
    return showActaSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _BarSlotsSheet(),
    );
  }

  static String _nome(SchedaBarra scheda) => switch (scheda) {
        SchedaBarra.todo => 'To do',
        SchedaBarra.agenda => 'Agenda',
        SchedaBarra.note => 'Note',
        SchedaBarra.impostazioni => 'Opzioni',
      };
}

class _BarSlotsSheet extends StatelessWidget {
  const _BarSlotsSheet();

  static const _etichetteSlot = [
    'Posizione 1 (sinistra)',
    'Posizione 2 (centro-sinistra)',
    'Posizione 4 (centro-destra)',
  ];

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppSettingsController>();
    final slots = settings.barSlots;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.l,
          0,
          AppSpacing.l,
          AppSpacing.l,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Barra di navigazione',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: settings.resetBarSlots,
                  child: const Text('Ripristina'),
                ),
              ],
            ),
            Text(
              'Calendario resta al centro e Altro a destra. Scegli cosa tenere a portata di tocco negli altri tre spazi.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.m),
            for (var i = 0; i < 3; i++) ...[
              Text(_etichetteSlot[i], style: theme.textTheme.labelLarge),
              const SizedBox(height: AppSpacing.xs),
              Wrap(
                spacing: AppSpacing.s,
                runSpacing: AppSpacing.xs,
                children: [
                  for (final scelta in SchedaBarra.values)
                    ChoiceChip(
                      key: ValueKey('slot-$i-${scelta.name}'),
                      label: Text(BarSlotsRow._nome(scelta)),
                      selected: slots[i] == scelta,
                      onSelected: (_) => settings.setBarSlot(i, scelta),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.m),
            ],
          ],
        ),
      ),
    );
  }
}
