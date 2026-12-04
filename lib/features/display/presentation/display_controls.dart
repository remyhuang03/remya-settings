import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/settings_ui.dart';

import '../application/display_controller.dart';

class DisplayChoice extends StatelessWidget {
  const DisplayChoice({
    super.key,
    required this.id,
    required this.value,
    required this.entries,
    required this.onChanged,
    this.label,
  });
  final String? label;
  final String id;
  final String value;
  final Map<String, String> entries;
  final ValueChanged<String>? onChanged;

  static const _staticChoices = {
    displayBitDepthId,
    displaySupportsHdrId,
    displaySupportsWideId,
    displayEotfId,
  };

  @override
  Widget build(BuildContext context) {
    final control = _staticChoices.contains(id)
        ? SettingsChoice<String>(
            key: ValueKey('display-control-$id'),
            label: label,
            choices: entries,
            selected: value,
            width: 232,
            onSelected: onChanged,
          )
        : SettingsDropdown<String>(
            key: ValueKey('display-control-$id'),
            label: label,
            choices: entries,
            selected: value,
            width: 232,
            onSelected: onChanged,
          );
    if (label == null) return control;
    return Column(
      crossAxisAlignment: .start,
      spacing: 6,
      children: [
        Text(label!, style: Theme.of(context).textTheme.bodySmall),
        control,
      ],
    );
  }
}

/// Commits on Enter or when focus leaves; the service validates the value.
class DisplayTextField extends StatefulWidget {
  const DisplayTextField({
    super.key,
    required this.id,
    required this.value,
    required this.enabled,
    required this.onSubmitted,
  });
  final String id;
  final String value;
  final bool enabled;
  final ValueChanged<String> onSubmitted;
  @override
  State<DisplayTextField> createState() => _DisplayTextFieldState();
}

class _DisplayTextFieldState extends State<DisplayTextField> {
  late final _text = TextEditingController(text: widget.value);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _commit();
    });
  }

  @override
  void didUpdateWidget(covariant DisplayTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value && !_focus.hasFocus) {
      _text.text = widget.value;
    }
  }

  void _commit() {
    final value = _text.text.trim();
    if (value != widget.value) widget.onSubmitted(value);
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 232,
    child: TextField(
      key: ValueKey('display-control-${widget.id}'),
      controller: _text,
      focusNode: _focus,
      enabled: widget.enabled,
      decoration: const InputDecoration(
        isDense: true,
        border: OutlineInputBorder(borderRadius: .all(.circular(14))),
      ),
      onSubmitted: (_) => _commit(),
    ),
  );
}
