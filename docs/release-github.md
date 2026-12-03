# Release Android

1. Incrementare il numero di build in `pubspec.yaml` e `lib/core/app_version.dart`. Aggiornare le voci di **Cosa c’è di nuovo** in `lib/ui/mobile/updates_page.dart`.
2. Eseguire `flutter analyze` e `flutter test`. Compilare l’APK ufficiale dallo stesso commit collaudato con il flavor `qa`, usando il profilo locale di firma e OAuth.

   ```sh
   flutter build apk --release --flavor production --target-platform android-arm64 --dart-define=PLANNER_DRIVE_OAUTH=true
   ```

3. Verificare con `aapt dump badging` il pacchetto `com.callmeste.planner`, il numero di build e la sola ABI `arm64-v8a`. Confrontare la firma con la release precedente usando `apksigner verify --print-certs`. Verificare anche il codice Flutter effettivamente impacchettato:

   ```sh
   python tools/verify_flutter_apk.py build/app/outputs/flutter-apk/app-production-release.apk build/app/intermediates/flutter/productionRelease/arm64-v8a/app.so /percorso/ndk/llvm-strip
   ```

   Usare `llvm-strip` dello stesso NDK di Gradle. Se il confronto fallisce, ripartire con `flutter clean`, ricompilare e ripetere il controllo. Installare il file verificato e aprire almeno una delle funzionalità cambiate prima di pubblicare.
4. Calcolare lo SHA-256 del file da distribuire. Pubblicare una release ordinaria con note di rilascio, APK firmato e checksum. Per `1.3.0+58`, usare il tag `v1.3.0-build.58` e chiamare l’asset `acta-v1.3.0-build.58-android-arm64.apk`. Il controllo in-app richiede una release pubblica del canale stabile e il nome esatto dell’asset. Inserire le novità nella prima lista puntata delle note, che viene mostrata anche nell’app.
5. Allegare lo stesso APK anche come `acta-android-arm64.apk`, il nome usato dal link diretto. Verificare entrambi i download anonimi e ripetere l’aggiornamento in-app dalla stabile precedente con un dato di prova già salvato.

## Passaggio dalla build 55

La build pubblica 55 apre la pagina della release nel browser. Per passare al
nuovo sistema basta installare una volta [l’APK ufficiale della build 61](https://github.com/Call-me-ste/Acta/releases/download/v1.3.0-build.61/acta-v1.3.0-build.61-android-arm64.apk)
sopra la copia esistente. Android propone **Aggiorna** e mantiene i dati
locali quando il pacchetto e la firma coincidono. Il link scarica direttamente
il file e funziona senza un account GitHub.

Dalla build 61 Acta controlla le release pubbliche e scarica gli aggiornamenti
dalla scheda di avviso o da **Impostazioni → Aggiornamenti → Aggiorna**.
Al primo aggiornamento Android può chiedere di consentire l’installazione a
partire da Acta. Poi mostra la conferma di installazione.

Una build di sviluppo o firmata con un altro certificato richiede un’installazione separata. Per questo si può usare il flavor `qa`, con il proprio pacchetto e un archivio separato.

Per Google Play usare il flavor `play` con `--dart-define=ACTA_GITHUB_UPDATES=false` così il pacchetto esclude l’installatore diretto.
