import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../features/backup/backup_controller.dart';
import '../../features/notes/note_attachment_store.dart';
import '../../features/updates/github_update.dart';
import '../../features/updates/update_controller.dart';

class UpdateBanner extends StatefulWidget {
  const UpdateBanner({super.key, required this.controller});

  final UpdateController controller;

  @override
  State<UpdateBanner> createState() => _UpdateBannerState();
}

class _UpdateBannerState extends State<UpdateBanner>
    with WidgetsBindingObserver {
  bool _dialogOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(widget.controller.check());
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(widget.controller.check());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _showUpdate() async {
    if (!mounted || _dialogOpen || ModalRoute.of(context)?.isCurrent == false) {
      return;
    }
    final release = widget.controller.visible;
    if (release == null) return;
    _dialogOpen = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => _UpdateDialog(
          controller: widget.controller,
          release: release,
        ),
      );
    } finally {
      _dialogOpen = false;
      if (mounted) widget.controller.dismiss(release.build);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: widget.controller,
        builder: (context, _) {
          if (!_dialogOpen &&
              (ModalRoute.isCurrentOf(context) ?? true) &&
              widget.controller.visible != null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              unawaited(_showUpdate());
            });
          }
          return const SizedBox.shrink();
        },
      );
}

class _UpdateDialog extends StatelessWidget {
  const _UpdateDialog({required this.controller, required this.release});

  final UpdateController controller;
  final GitHubUpdate release;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) => PopScope(
          canPop: controller.installProgress == null,
          child: AlertDialog(
            scrollable: true,
            title: const Text('Aggiornamento disponibile'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Acta ${release.version} · Build ${release.build}'),
                for (final note in release.notes.take(3))
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('• $note'),
                  ),
                UpdateInstallFeedback(controller: controller),
              ],
            ),
            actions: [
              TextButton(
                onPressed: controller.installProgress == null
                    ? () => Navigator.pop(context)
                    : null,
                child: const Text('Più tardi'),
              ),
              UpdateInstallButton(controller: controller, release: release),
            ],
          ),
        ),
      );
}

class UpdateInstallButton extends StatelessWidget {
  const UpdateInstallButton({
    super.key,
    required this.controller,
    required this.release,
  });

  final UpdateController controller;
  final GitHubUpdate release;

  @override
  Widget build(BuildContext context) => FilledButton(
        onPressed: controller.canInstall(release)
            ? () => controller.install(
                  release,
                  context.read<BackupController>(),
                  context.read<NoteAttachmentStore>(),
                )
            : null,
        child: const Text('Aggiorna'),
      );
}

class UpdateInstallFeedback extends StatelessWidget {
  const UpdateInstallFeedback({super.key, required this.controller});

  final UpdateController controller;

  @override
  Widget build(BuildContext context) {
    final progress = controller.installProgress;
    final error = controller.installError;
    if (progress == null && error == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Semantics(
        liveRegion: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (progress != null) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 8),
              Text(progress),
            ] else if (error != null)
              Text(error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ],
        ),
      ),
    );
  }
}
