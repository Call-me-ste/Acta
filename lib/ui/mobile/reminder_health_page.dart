import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../features/notifications/notification_channels.dart';
import '../../features/notifications/notification_settings_controller.dart';
import '../../features/notifications/notification_sink.dart';
import '../../features/notifications/reminder_platform.dart';
import '../../features/notifications/reminder_preview_result.dart';
import '../../theme/design_tokens.dart';
import '../shared/settings_section.dart';
import 'battery_stress_tile.dart';
import 'notifications_prova.dart';

class ReminderHealthPage extends StatefulWidget {
  const ReminderHealthPage({super.key});

  @override
  State<ReminderHealthPage> createState() => _ReminderHealthPageState();
}

class _ReminderHealthPageState extends State<ReminderHealthPage>
    with WidgetsBindingObserver {
  static const _platform = ReminderPlatform();
  bool? _notifications;
  bool? _exact;
  Map<String, Object?>? _device;
  int _read = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _refresh() async {
    final request = ++_read;
    final sink = context.read<NotificationSink>();
    final settings = context.read<NotificationSettingsController>();
    final channels = canaliNecessari(settings);
    final notifications = await sink.permessoConcesso();
    final exact = await sink.puoPianificareEsatto();
    final device = await _platform.status([
      if (settings.eventoAttivo || settings.tuttoIlGiornoAttivo) channels[0].id,
      if (settings.todoAttivo) channels[1].id,
      if (settings.riepilogoAttivo) channels[2].id,
    ]);
    if (!mounted || request != _read) return;
    setState(() {
      _notifications = notifications;
      _exact = exact;
      _device = device;
    });
  }

  Future<void> _allowExact() async {
    final sink = context.read<NotificationSink>();
    if (!await sink.chiediAllarmiEsatti()) await _platform.open('details');
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final sink = context.read<NotificationSink>();
    final settings = context.watch<NotificationSettingsController>();
    final active = settings.attive;
    final blocked = _device?['blocked'] == true;
    final restricted = _device?['restricted'] == true;
    final exempt = _device?['unrestricted'] == true;
    final preview = ReminderPreviewResult.fromPlatform(_device);
    final (brand, steps) = _guide(_device?['brand'] as String?);
    final sections = [
      if (appFlavor == 'qa')
        const SettingsSection(
          title: 'Collaudo',
          children: [BatteryStressTile()],
        ),
      SettingsSection(
        title: 'Controllo del telefono',
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Notifiche di Android'),
            subtitle: Text(switch ((_notifications, blocked)) {
              (false, _) => 'Da consentire',
              (true, true) => 'Una categoria è bloccata',
              (true, false) => 'Consentite',
              _ => 'Controllo in corso',
            }),
            trailing: const Icon(Icons.chevron_right),
            onTap: sink.apriImpostazioniNotifiche,
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Allarmi e promemoria'),
            subtitle: Text(switch (_exact) {
              true => 'Allarmi puntuali consentiti',
              false => 'Consenti l’accesso per ridurre i ritardi',
              null => 'Controllo in corso',
            }),
            trailing: _exact == false ? const Icon(Icons.chevron_right) : null,
            onTap: _exact == false ? _allowExact : null,
          ),
          if (_device != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Batteria'),
              subtitle: Text(restricted
                  ? 'Android segnala restrizioni in background'
                  : exempt
                      ? 'Ottimizzazione disattivata per Acta'
                      : 'Ottimizzazione attiva. Prova prima un avviso.'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                if (!await _platform.open('battery')) {
                  await _platform.open('details');
                }
              },
            ),
          if (active && _notifications == true)
            RigaProvaAvviso(onScheduled: _refresh),
          if (preview != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Ultima prova'),
              subtitle: Text(_previewLabel(preview)),
              trailing: IconButton(
                tooltip: 'Controlla risultato della prova',
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
              ),
            ),
          if (!active)
            const ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Per fare una prova, attiva gli avvisi di Acta.'),
            ),
        ],
      ),
      if (_device != null)
        SettingsSection(
          title: brand == null ? 'Se gli avvisi tardano' : 'Guida per $brand',
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.m),
              child: Text(
                'Se l’avviso di prova tarda anche con i permessi attivi, '
                '$steps I nomi possono cambiare con la versione del telefono.',
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Apri informazioni app'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _platform.open('details'),
            ),
          ],
        ),
      if (_device != null && active && _exact == true)
        SettingsSection(
          title: 'Modalità di consegna',
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Priorità massima'),
              subtitle: const Text(
                'Usa la modalità sveglia di Android per eventi e To do. '
                'Disattivala per passare a Standard.',
              ),
              value: settings.prioritaMassima,
              onChanged: settings.setPrioritaMassima,
            ),
          ],
        ),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Batteria e Notifiche')),
      body: ListView.builder(
        padding: const EdgeInsets.all(AppSpacing.l),
        itemCount: sections.length,
        itemBuilder: (_, index) => sections[index],
      ),
    );
  }

  String _previewLabel(ReminderPreviewResult preview) {
    final format = DateFormat('HH:mm:ss');
    final expected = 'Previsto alle ${format.format(preview.expected)}';
    final delivered = preview.delivered;
    if (delivered != null) {
      final seconds = (preview.delay!.inMilliseconds / 1000).toStringAsFixed(2);
      return '$expected · Consegnato alle ${format.format(delivered)} '
          '(${seconds.replaceAll('.', ',')} s di ritardo)';
    }
    return DateTime.now().isBefore(preview.expected)
        ? '$expected · In attesa'
        : '$expected · Consegna non rilevata. Se hai chiuso l’avviso, riprova.';
  }

  (String?, String) _guide(String? brand) => switch (brand?.toLowerCase()) {
        'oppo' || 'oneplus' || 'realme' => (
            brand,
            'apri Batteria nelle informazioni di Acta e consenti l’attività '
                'in background. Se disponibile, controlla l’avvio automatico.',
          ),
        'samsung' => (
            'Samsung',
            'apri Batteria → Limiti per l’uso in background. Rimuovi Acta '
                'dalle app in sospensione e aggiungila a quelle senza '
                'sospensione automatica se il problema continua.',
          ),
        'xiaomi' || 'redmi' || 'poco' => (
            'Xiaomi',
            'apri Batteria per Acta e prova Nessuna restrizione. Se '
                'disponibile, controlla l’avvio automatico in background.',
          ),
        'vivo' || 'iqoo' => (
            'Vivo',
            'in Batteria cerca Gestione consumo in background e consenti '
                'ad Acta di continuare a funzionare.',
          ),
        _ => (
            null,
            'verifica nelle informazioni di Acta che la batteria '
                'consenta l’attività in background.',
          ),
      };
}
