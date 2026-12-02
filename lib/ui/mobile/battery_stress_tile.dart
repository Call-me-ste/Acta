import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class BatteryStressTile extends StatefulWidget {
  const BatteryStressTile({super.key});

  @override
  State<BatteryStressTile> createState() => _BatteryStressTileState();
}

class _BatteryStressTileState extends State<BatteryStressTile>
    with WidgetsBindingObserver {
  static const _channel = MethodChannel('acta/qa-battery-stress');
  Map<String, Object?>? _status;
  bool _busy = false;
  bool _unavailable = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _call('status');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_busy) _call('status');
  }

  Future<void> _call(String method) async {
    final request = ++_request;
    if (method != 'status') setState(() => _busy = true);
    try {
      final result = await _channel.invokeMapMethod<String, Object?>(method);
      if (!mounted || request != _request) return;
      setState(() {
        _status = result;
        _unavailable = false;
      });
    } on PlatformException catch (error) {
      if (!mounted || request != _request) return;
      if (method == 'status') {
        setState(() => _unavailable = true);
      } else {
        final message = switch (error.code) {
          'unplug' => 'Scollega il cavo USB e riprova.',
          'low_battery' => 'Serve almeno il 20% di batteria.',
          'exact_permission' =>
            'Consenti Allarmi e promemoria in questa pagina.',
          'notifications_permission' => 'Consenti le notifiche di Acta Test.',
          'already_running' => 'C’è già una prova in corso.',
          'unsupported' => 'La prova richiede Android 8 o successivo.',
          _ => 'Impossibile aggiornare la prova batteria.',
        };
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    } on MissingPluginException {
      if (mounted && request == _request) {
        setState(() => _unavailable = true);
      }
    } finally {
      if (mounted && request == _request && _busy) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _showStart() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Stress test batteria'),
        content: const Text(
          'Scollega il cavo e avvia la prova. Blocca lo schermo e lascia '
          'il telefono a riposo per due ore. Gli avvisi di prova sono '
          'silenziosi. Al termine, ricollega il telefono al PC per '
          'recuperare le misure.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Avvia su batteria'),
          ),
        ],
      ),
    );
    if (mounted && confirmed == true) await _call('start');
  }

  @override
  Widget build(BuildContext context) {
    final state = _status?['state'];
    final running = state == 'running';
    final subtitle = switch (state) {
      _ when _unavailable => 'Misura non disponibile. Tocca per riprovare.',
      'running' =>
        'In corso · ${_status?['completed']} su ${_status?['total']} misure',
      'complete' => 'Prova completata. Ricollega il telefono via USB.',
      'stopped' => 'Prova interrotta. Misure parziali salvate.',
      'interrupted_power' => 'Ricarica rilevata. Misure parziali salvate.',
      'interrupted_low' => 'Batteria sotto il 15%. Misure parziali salvate.',
      'interrupted_reboot' ||
      'interrupted_clock' ||
      'schedule_failed' ||
      'incomplete' =>
        'Prova incompleta. Misure disponibili nel report.',
      _ => 'Due ore per confrontare Standard e Priorità massima',
    };
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.monitor_heart_outlined),
      title: const Text('Stress test batteria'),
      subtitle: Text(subtitle),
      trailing: running
          ? IconButton(
              tooltip: 'Interrompi test',
              onPressed: _busy ? null : () => _call('stop'),
              icon: const Icon(Icons.stop_circle_outlined),
            )
          : const Icon(Icons.chevron_right),
      onTap: _busy
          ? null
          : running || _unavailable
              ? () => _call('status')
              : _showStart,
    );
  }
}
