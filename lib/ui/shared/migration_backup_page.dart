import 'package:flutter/material.dart';

class MigrationBackupPage extends StatefulWidget {
  const MigrationBackupPage({super.key, required this.retry, this.problem});

  final Future<void> Function() retry;
  final String? problem;

  @override
  State<MigrationBackupPage> createState() => _MigrationBackupPageState();
}

class _MigrationBackupPageState extends State<MigrationBackupPage> {
  bool _retrying = false;

  @override
  Widget build(BuildContext context) => MaterialApp(
        home: Scaffold(
          appBar: AppBar(title: const Text('Copia di sicurezza necessaria')),
          body: SafeArea(
            child: ListView.builder(
              padding: const EdgeInsets.all(24),
              itemCount: 1,
              itemBuilder: (context, index) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.problem ??
                      'Acta deve creare una copia di sicurezza prima '
                          'di completare l’aggiornamento. Riprova.'),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: _retrying
                        ? null
                        : () async {
                            setState(() => _retrying = true);
                            try {
                              await widget.retry();
                            } finally {
                              if (mounted) setState(() => _retrying = false);
                            }
                          },
                    child: const Text('Riprova'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
