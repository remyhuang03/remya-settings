import 'package:material_ui/material_ui.dart';

/// A single search navigation can be consumed after live settings finish loading.
class SettingReveal {
  SettingReveal(this.id);
  final String id;
  bool pending = true;
}

class SettingRevealScope extends InheritedWidget {
  const SettingRevealScope({
    super.key,
    required this.reveal,
    required super.child,
  });
  final SettingReveal? reveal;
  static SettingReveal? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingRevealScope>()?.reveal;

  @override
  bool updateShouldNotify(SettingRevealScope oldWidget) =>
      oldWidget.reveal != reveal;
}

class RevealedSetting extends StatefulWidget {
  const RevealedSetting({super.key, required this.reveal, required this.child});
  final SettingReveal reveal;
  final Widget child;

  @override
  State<RevealedSetting> createState() => _RevealedSettingState();
}

class _RevealedSettingState extends State<RevealedSetting> {
  final _row = FocusNode(skipTraversal: true);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.reveal.pending) return;
      widget.reveal.pending = false;
      (_row.traversalDescendants.firstOrNull ?? _row).requestFocus();
      Scrollable.ensureVisible(context, alignment: 0.35);
    });
  }

  @override
  void dispose() {
    _row.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Focus(focusNode: _row, skipTraversal: true, child: widget.child);
}
