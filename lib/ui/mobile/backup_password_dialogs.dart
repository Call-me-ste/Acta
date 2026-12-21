import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/design_tokens.dart';
import '../shared/motion.dart';

/// Copia un segreto negli appunti usando il flag Android `EXTRA_IS_SENSITIVE`
/// (API 33+) per non esporlo nell'anteprima/cronologia della tastiera.
Future<void> copiaSegretoNegliAppunti(String testo) async {
  if (Platform.isAndroid) {
    try {
      await const MethodChannel('planner/backup')
          .invokeMethod<void>('copiaSensibile', {'testo': testo});
      return;
    } on MissingPluginException {
      // Nei test senza host Android usa il fallback standard.
    } on PlatformException {
      // Fallback standard se il canale segnala un errore.
    }
  }
  await Clipboard.setData(ClipboardData(text: testo));
}

/// Dialog per creare una nuova password di backup (con conferma e supporto
/// Autofill / Google Password Manager).
Future<String?> showCreateBackupPasswordDialog(
  BuildContext context, {
  required String title,
  required String description,
  String action = 'Salva password',
}) async =>
    showActaDialog<String>(
      context: context,
      builder: (_) => _CreatePasswordDialog(
        title: title,
        description: description,
        action: action,
      ),
    );

/// Dialog per inserire la password di backup o il codice a 9 cifre per aprire
/// una copia `.planner` v2 o un archivio Drive protetto da password.
Future<bool> showUnlockPasswordDialog(
  BuildContext context, {
  required String title,
  required String description,
  required String action,
  required Future<void> Function(String secret) submit,
  String label = 'Password o codice di trasferimento',
  VoidCallback? onUseRecoveryKey,
}) async =>
    await showActaDialog<bool>(
      context: context,
      builder: (_) => _UnlockPasswordDialog(
        title: title,
        description: description,
        action: action,
        label: label,
        submit: submit,
        onUseRecoveryKey: onUseRecoveryKey,
      ),
    ) ??
    false;

class _CreatePasswordDialog extends StatefulWidget {
  const _CreatePasswordDialog({
    required this.title,
    required this.description,
    required this.action,
  });

  final String title;
  final String description;
  final String action;

  @override
  State<_CreatePasswordDialog> createState() => _CreatePasswordDialogState();
}

class _CreatePasswordDialogState extends State<_CreatePasswordDialog> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  bool _hidden = true;
  String? _error;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  void _confirm() {
    final p1 = _first.text.trim();
    final p2 = _second.text.trim();
    if (p1.length < 8) {
      setState(() => _error = 'Usa almeno 8 caratteri.');
      return;
    }
    if (p1 != p2) {
      setState(() => _error = 'Le due password non coincidono.');
      return;
    }
    TextInput.finishAutofillContext(shouldSave: true);
    Navigator.pop(context, p1);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: AutofillGroup(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.description),
            const SizedBox(height: AppSpacing.m),
            TextField(
              controller: _first,
              obscureText: _hidden,
              autocorrect: false,
              enableSuggestions: false,
              autofillHints: const [AutofillHints.newPassword],
              decoration: InputDecoration(
                labelText: 'Password di backup',
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _hidden = !_hidden),
                  icon: Icon(_hidden ? Icons.visibility : Icons.visibility_off),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s),
            TextField(
              controller: _second,
              obscureText: _hidden,
              autocorrect: false,
              enableSuggestions: false,
              autofillHints: const [AutofillHints.newPassword],
              onSubmitted: (_) => _confirm(),
              decoration: InputDecoration(
                labelText: 'Ripeti password',
                errorText: _error,
                errorMaxLines: 3,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annulla'),
        ),
        FilledButton(onPressed: _confirm, child: Text(widget.action)),
      ],
    );
  }
}

class _UnlockPasswordDialog extends StatefulWidget {
  const _UnlockPasswordDialog({
    required this.title,
    required this.description,
    required this.action,
    required this.label,
    required this.submit,
    this.onUseRecoveryKey,
  });

  final String title;
  final String description;
  final String action;
  final String label;
  final Future<void> Function(String secret) submit;
  final VoidCallback? onUseRecoveryKey;

  @override
  State<_UnlockPasswordDialog> createState() => _UnlockPasswordDialogState();
}

class _UnlockPasswordDialogState extends State<_UnlockPasswordDialog> {
  final _secret = TextEditingController();
  bool _busy = false;
  bool _hidden = true;
  String? _error;

  @override
  void dispose() {
    _secret.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.submit(_secret.text);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = switch (error) {
          FormatException(:final message) => message,
          StateError(:final message) => message,
          _ => 'Password o codice non valido. Riprova.',
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(widget.title),
        scrollable: true,
        content: AutofillGroup(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.description),
              const SizedBox(height: AppSpacing.m),
              TextField(
                controller: _secret,
                obscureText: _hidden,
                autocorrect: false,
                enableSuggestions: false,
                enabled: !_busy,
                autofillHints: const [AutofillHints.password],
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: widget.label,
                  errorText: _error,
                  errorMaxLines: 4,
                  suffixIcon: IconButton(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _hidden = !_hidden),
                    icon:
                        Icon(_hidden ? Icons.visibility : Icons.visibility_off),
                  ),
                ),
              ),
              if (widget.onUseRecoveryKey != null) ...[
                const SizedBox(height: AppSpacing.s),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () {
                          Navigator.pop(context, false);
                          widget.onUseRecoveryKey!();
                        },
                  child: const Text('Usa invece la chiave di recupero'),
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(_busy ? 'Verifica in corso…' : widget.action),
          ),
        ],
      ),
    );
  }
}
