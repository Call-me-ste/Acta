import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../features/sync/sync_controller.dart';

class SyncForegroundGuard extends StatefulWidget {
  const SyncForegroundGuard({super.key, required this.child});

  final Widget child;

  @override
  State<SyncForegroundGuard> createState() => _SyncForegroundGuardState();
}

class _SyncForegroundGuardState extends State<SyncForegroundGuard>
    with WidgetsBindingObserver {
  late final SyncController _sync;

  @override
  void initState() {
    super.initState();
    _sync = context.read<SyncController>();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _sync.setForeground(
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
        );
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _sync.setForeground(state == AppLifecycleState.resumed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _sync.setForeground(false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
