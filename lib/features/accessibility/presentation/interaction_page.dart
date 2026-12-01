import 'package:material_ui/material_ui.dart';
import 'package:remya_client/settings_contract.dart';
import 'package:remya_ui/settings_ui.dart';

import '../../input/presentation/input_widgets.dart';
import '../../settings/application/feature_options_controller.dart';
import '../../settings/domain/settings_catalog.dart';
import '../../settings/presentation/settings_widgets.dart';

const _numLock = 'accessibility-keyboard.compositor-numlock-by-default';
const _repeatDelay = 'accessibility-keyboard.compositor-repeat-delay';
const _repeatRate = 'accessibility-keyboard.compositor-repeat-rate';
const _shortcutLayout =
    'accessibility-keyboard.compositor-resolve-binds-by-sym';

class InteractionPage extends StatefulWidget {
  const InteractionPage({
    super.key,
    required this.catalog,
    required this.page,
    required this.client,
    required this.onPage,
  });
  final SettingsCatalog catalog;
  final SettingsPageSpec page;
  final SettingsClient client;
  final ValueChanged<SettingsPageSpec> onPage;

  @override
  State<InteractionPage> createState() => _InteractionPageState();
}

class _InteractionPageState extends State<InteractionPage> {
  late final _controller = FeatureOptionsController(widget.client)..reload();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) => InputPageFrame(
      catalog: widget.catalog,
      page: widget.page,
      controller: _controller,
      controlBuilder: _row,
      footer: [
        SettingsRelatedPages(
          catalog: widget.catalog,
          page: widget.page,
          onPage: widget.onPage,
        ),
      ],
    ),
  );

  Widget _row(SettingSpec setting) {
    final value = _controller.option(setting.id);
    final enabled = _controller.canChange && value != null;
    final description = switch (setting.id) {
      _numLock => 'Start with the numeric keypad set to enter numbers.',
      _repeatDelay => 'How long to hold a key before it repeats or a press-and-hold shortcut runs.',
      _repeatRate => 'Set the rate to 0 to turn off key repeat.',
      _shortcutLayout =>
        'Match shortcut keys by their symbol in the active layout. '
            'When off, shortcuts use the first configured layout.',
      _ => null,
    };
    final control = switch (setting.id) {
      _repeatDelay || _repeatRate => SettingsNumberField(
        key: ValueKey(_controller.errorMessage),
        value: (value as int?) ?? 0,
        min: 0,
        max: setting.id == _repeatDelay ? 2000 : 200,
        suffix: setting.id == _repeatDelay ? 'ms' : '/s',
        onChanged: enabled ? (next) => _controller.set(setting.id, next) : null,
      ),
      _ => Switch(
        value: value == true,
        onChanged: enabled ? (next) => _controller.set(setting.id, next) : null,
      ),
    };
    return SettingRow(
      id: setting.id,
      label: SettingLabel(setting.title, description: description),
      control: Semantics(container: true, label: setting.title, child: control),
    );
  }
}
