import 'dart:ui' show FramePhase;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show appFlavor;

/// Registro dei fotogrammi, per le misure in **`--profile`**.
///
/// Si accende con `--dart-define=frameLog=true`; spento non costa niente, perché
/// la costante è `const` e il ramo viene tolto in compilazione. Le righe escono
/// nel log di `flutter run`, o in `adb logcat` per una build installata.
///
/// Perché esiste: i numeri di prestazione vanno presi **sul dispositivo**, e in
/// debug non valgono niente (sull'emulatore il primo fotogramma passa da 99 ms in
/// profile a 2691 ms in debug). Questo evita di inventare una misura o di
/// scrivere ogni volta codice temporaneo — e serve a chi verifica dopo di noi.
const bool qaDiagnosticsEnabled = appFlavor == 'qa';
const bool frameLogEnabled =
    qaDiagnosticsEnabled && bool.fromEnvironment('frameLog');

/// Il tempo per fotogramma, in microsecondi, diviso per thread: `build` è il
/// lavoro Dart (dove cadono letture e calcoli), `raster` è la GPU (dove cadono
/// opacità, clip e ombre).
///
/// Le righe escono con `debugPrint` e **non** con `dart:developer.log`: quello,
/// senza un client collegato al VM service, non arriva nel logcat — e una build
/// installata sul telefono non ha nessun client collegato.
void startFrameLog() {
  if (!qaDiagnosticsEnabled) return;

  final sonda = _RegistroImpuntamenti(SchedulerBinding.instance);
  GestureBinding.instance.pointerRouter.addGlobalRoute(sonda.input);
  SchedulerBinding.instance.addTimingsCallback(sonda.fotogrammi);

  if (frameLogEnabled) debugPrint('registro fotogrammi dettagliato attivo');
}

class _RegistroImpuntamenti {
  _RegistroImpuntamenti(this._scheduler);

  final SchedulerBinding _scheduler;
  final _azioni = <(int, String)>[];
  final _premuti = <int, Offset>{};
  bool _callbackInAttesa = false;
  var _azione = 'tocco';
  var _frame = 0;
  int? _ultimoFrameSegnalato;
  final _orologio = Stopwatch()..start();
  int _inputA = 0;

  void input(PointerEvent evento) {
    if (evento is PointerDownEvent) {
      _premuti[evento.pointer] = evento.position;
      _segna('tocco');
    } else if (evento is PointerMoveEvent) {
      final inizio = _premuti[evento.pointer];
      if (inizio != null && (evento.position - inizio).distanceSquared > 324) {
        _premuti.remove(evento.pointer);
        _segna('scroll/gesto');
      }
    } else if (evento is PointerScrollEvent) {
      _segna('scroll');
    } else if (evento is PointerUpEvent || evento is PointerCancelEvent) {
      _premuti.remove(evento.pointer);
    }
  }

  void _segna(String azione) {
    _azione = azione;
    _inputA = _orologio.elapsedMicroseconds;
    if (_callbackInAttesa) return;
    _callbackInAttesa = true;
    _scheduler.addPostFrameCallback((_) {
      _callbackInAttesa = false;
      if (_orologio.elapsedMicroseconds - _inputA > 1000000) return;
      _azioni.add(
          (_scheduler.currentSystemFrameTimeStamp.inMicroseconds, _azione));
      if (_azioni.length > 32) _azioni.removeAt(0);
    });
  }

  void fotogrammi(List<FrameTiming> timings) {
    final hz =
        _scheduler.platformDispatcher.implicitView?.display.refreshRate ?? 60;
    final soglia = 2000000 / (hz > 0 ? hz : 60);
    for (final timing in timings) {
      _frame++;
      final durata = timing.totalSpan.inMicroseconds;
      if (frameLogEnabled) {
        debugPrint(
          'FOTOGRAMMA build=${timing.buildDuration.inMicroseconds}us '
          'raster=${timing.rasterDuration.inMicroseconds}us totale=${durata}us',
        );
      }
      if (durata < soglia) continue;
      final vsync = timing.timestampInMicroseconds(FramePhase.vsyncStart);
      if (_ultimoFrameSegnalato != null &&
          vsync - _ultimoFrameSegnalato! < 100000) {
        continue;
      }
      _ultimoFrameSegnalato = vsync;
      final azione = _azioni.reversed
          .where((voce) => vsync - voce.$1 >= 0 && vsync - voce.$1 < 500000)
          .firstOrNull;
      final contesto = azione?.$2 ?? (_frame <= 8 ? 'avvio' : 'render');
      debugPrint('ACTA_JANK fase=$contesto frame=$_frame durata=${durata}us '
          'soglia=${soglia.round()}us build=${timing.buildDuration.inMicroseconds}us '
          'raster=${timing.rasterDuration.inMicroseconds}us');
    }
  }
}
