import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../application/display_controller.dart';

/// Shows the keep-or-revert countdown wherever the user is in the app.
class DisplayConfirmation extends StatefulWidget {
  const DisplayConfirmation({
    super.key,
    required this.controller,
    this.navigatorKey,
  });
  final DisplayController controller;
  final GlobalKey<NavigatorState>? navigatorKey;
  @override
  State<DisplayConfirmation> createState() => _DisplayConfirmationState();
}

class _DisplayConfirmationState extends State<DisplayConfirmation> {
  bool _open = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_sync);
    WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
  }

  @override
  void dispose() {
    widget.controller.removeListener(_sync);
    super.dispose();
  }

  void _sync() {
    if (!mounted || _open || widget.controller.pending == null) return;
    final overlay = widget.navigatorKey?.currentState?.overlay?.context;
    _open = true;
    showDialog<void>(
      context: overlay ?? context,
      barrierDismissible: false,
      builder: (_) => _ConfirmDialog(controller: widget.controller),
    ).whenComplete(() => _open = false);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog({required this.controller});
  final DisplayController controller;
  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_closeWhenSettled);
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    widget.controller.removeListener(_closeWhenSettled);
    super.dispose();
  }

  void _closeWhenSettled() {
    if (mounted && widget.controller.pending == null) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final seconds = widget.controller.pendingSeconds;
    return AlertDialog(
      icon: const Icon(Icons.desktop_windows_outlined),
      title: const Text('Keep these display settings?'),
      content: Semantics(
        liveRegion: true,
        child: Text(
          'Your previous settings return in $seconds ${seconds == 1 ? 'second' : 'seconds'}.',
          key: const ValueKey('display-confirm-countdown'),
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('display-confirm-revert'),
          onPressed: widget.controller.isBusy ? null : widget.controller.revert,
          child: const Text('Revert'),
        ),
        FilledButton(
          key: const ValueKey('display-confirm-keep'),
          onPressed: widget.controller.isBusy ? null : widget.controller.keep,
          child: const Text('Keep changes'),
        ),
      ],
    );
  }
}
