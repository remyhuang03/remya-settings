import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/settings_ui.dart';
import 'package:remya_client/settings_contract.dart';

import '../../input/presentation/input_widgets.dart';
import '../../settings/application/feature_options_controller.dart';
import '../../settings/domain/settings_catalog.dart';
import '../../settings/presentation/settings_content.dart';
import '../../settings/presentation/settings_widgets.dart';

/// GNOME's whole accepted range in 5 % steps, shared with the conflict summary.
final _shape = sliderShapes[textScaleId]!;
String _percent(double factor) => _shape.text(factor);

const _zoomFactor = 'magnifier.zoom-factor';
const _zoomDetached = 'magnifier.zoom-detached-camera';
const _zoomRigid = 'magnifier.zoom-rigid';
const _orca = 'accessibility-more.orca';

class TextSizePage extends StatefulWidget {
  const TextSizePage({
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
  State<TextSizePage> createState() => _TextSizePageState();
}

class _TextSizePageState extends State<TextSizePage> {
  late final _controller = FeatureOptionsController(
    widget.client,
    feature: 'text-size',
  )..reload();
  late final _desktop = FeatureOptionsController(
    widget.client,
    feature: 'desktop',
  )..reload();
  double? _dragging;

  @override
  void dispose() {
    _controller.dispose();
    _desktop.dispose();
    super.dispose();
  }

  double? get _saved => (_controller.option(textScaleId) as num?)?.toDouble();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_controller, _desktop]),
    builder: (context, _) {
      final text = Theme.of(context).textTheme;
      final scale = _dragging ?? _saved;
      final zoom = (_desktop.option(_zoomFactor) as num?)?.toDouble();
      final controls = widget.catalog.pages.expand((page) => page.controls);
      return Column(
        crossAxisAlignment: .stretch,
        children: [
          Text(widget.page.description, style: text.bodyLarge),
          const SizedBox(height: 12),
          for (final controller in [_controller, _desktop]) ...[
            if (controller.errorMessage case final error?)
              SettingsErrorCard(message: error, onRetry: controller.reload),
            if (controller.writeBlocked case final reason?)
              SettingsErrorCard(message: reason, onRetry: controller.reload),
          ],
          if (_controller.hasConflict)
            InputConflictCard(
              controls: controls,
              controller: _controller,
              title: 'Text size differs from saved Settings',
            ),
          if (_desktop.hasConflict)
            InputConflictCard(
              controls: controls,
              controller: _desktop,
              title: 'Desktop settings differ from saved Settings',
            ),
          if ((!_controller.isLoaded && _controller.errorMessage == null) ||
              (!_desktop.isLoaded && _desktop.errorMessage == null))
            const RemyaLoadingBar(),
          if (scale != null) _Sample(scale: scale),
          for (final section in widget.page.sections)
            SettingsSectionCard(
              section,
              onPageRow: (_) {},
              pageRows: const {},
              isVisible: (setting) => switch (setting.id) {
                textScaleId => _controller.isLoaded,
                _zoomFactor => _desktop.isLoaded,
                _orca => true,
                _ => zoom != null && zoom > 1,
              },
              controlBuilder: (setting) => switch (setting.id) {
                textScaleId => _row(setting, scale),
                _orca => _ScreenReaderRow(
                  setting: setting,
                  client: widget.client,
                ),
                _ => _MagnifierRow(setting: setting, controller: _desktop),
              },
            ),
          SettingsRelatedPages(
            catalog: widget.catalog,
            page: widget.page,
            onPage: widget.onPage,
          ),
        ],
      );
    },
  );

  Widget _row(SettingSpec setting, double? scale) {
    final text = Theme.of(context).textTheme;
    final enabled = _controller.canChange && scale != null;
    // The saved value; the slider follows its own drag.
    final value = (_saved ?? 1).clamp(_shape.min, _shape.max);
    return SettingRow(
      id: setting.id,
      label: Column(
        crossAxisAlignment: .start,
        spacing: 4,
        children: [
          Text(setting.title, style: text.bodyLarge),
          Text(
            scale == null ? 'Unknown' : _percent(scale),
            style: text.bodySmall,
          ),
          Text(
            'Applies to GTK 3, GTK 4 and Flutter apps, including Settings. '
            'Open apps update right away. Qt, KDE and other toolkits keep '
            'their own text size.',
            style: text.bodySmall,
          ),
        ],
      ),
      control: Semantics(
        container: true,
        label: setting.title,
        child: SizedBox(
          width: 260,
          child: SettingsSlider(
            key: const ValueKey('$textScaleId-slider'),
            value: value,
            min: _shape.min,
            max: _shape.max,
            divisions: ((_shape.max - _shape.min) / _shape.step).round(),
            label: _percent,
            onPreview: (v) => setState(() => _dragging = v),
            onChanged: enabled
                ? (v) async {
                    // Store a factor at an exact 5 % step.
                    final factor = (v * 20).round() / 20;
                    // The sample keeps the released size until it reads back.
                    setState(() => _dragging = factor);
                    await _controller.set(textScaleId, factor);
                    if (mounted) setState(() => _dragging = null);
                  }
                : null,
          ),
        ),
      ),
    );
  }
}

class _MagnifierRow extends StatelessWidget {
  const _MagnifierRow({required this.setting, required this.controller});
  final SettingSpec setting;
  final FeatureOptionsController controller;

  @override
  Widget build(BuildContext context) {
    final value = controller.option(setting.id);
    final enabled = controller.canChange && value != null;
    final shape = sliderShapes[_zoomFactor]!;
    final zoom = value is num ? value.toDouble() : null;
    final description = switch (setting.id) {
      _zoomFactor =>
        '${zoom == null ? 'Unknown' : shape.text(zoom)}. '
            'Magnify the display under the pointer. Set 1× to turn off.',
      _zoomDetached =>
        'Pan only when the pointer reaches the edge of the zoomed view.',
      _zoomRigid when controller.option(_zoomDetached) == true =>
        'Keep the zoomed view in place as the pointer moves.',
      _zoomRigid => 'Keep the pointer centered where the display has room.',
      _ => 'Show crisp pixels instead of smoothing the zoomed view.',
    };
    final control = setting.id == _zoomFactor
        ? SizedBox(
            width: 260,
            child: SettingsSlider(
              key: ValueKey(controller.errorMessage),
              value: zoom ?? shape.min,
              min: shape.min,
              max: shape.max,
              divisions: ((shape.max - shape.min) / shape.step).round(),
              label: shape.text,
              onChanged: enabled
                  ? (next) => controller.set(setting.id, next)
                  : null,
            ),
          )
        : Switch(
            value: value == true,
            onChanged: enabled
                ? (next) => controller.set(setting.id, next)
                : null,
          );
    return SettingRow(
      id: setting.id,
      label: SettingLabel(setting.title, description: description),
      control: Semantics(container: true, label: setting.title, child: control),
    );
  }
}

class _ScreenReaderRow extends StatefulWidget {
  const _ScreenReaderRow({required this.setting, required this.client});
  final SettingSpec setting;
  final SettingsClient client;

  @override
  State<_ScreenReaderRow> createState() => _ScreenReaderRowState();
}

class _ScreenReaderRowState extends State<_ScreenReaderRow> {
  late var _reading = widget.client.readExternalTools('accessibility');
  String? _error;
  bool _opening = false;

  Future<void> _open() async {
    setState(() {
      _opening = true;
      _error = null;
    });
    try {
      await widget.client.openExternalTool(widget.setting.id);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _reading,
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return SettingsErrorCard(
          message: '${snapshot.error}',
          onRetry: () => setState(
            () => _reading = widget.client.readExternalTools('accessibility'),
          ),
        );
      }
      if (!snapshot.hasData) return const RemyaLoadingBar();
      final tools = (snapshot.data!['tools'] as List).cast<Map>();
      final orca = tools
          .where((tool) => tool['id'] == widget.setting.id)
          .firstOrNull;
      final reason = orca == null
          ? 'Orca is not installed.'
          : orca['launch_error'] as String?;
      return Column(
        crossAxisAlignment: .stretch,
        children: [
          if (_error case final error?)
            SettingsErrorCard(message: error, actionLabel: null),
          SettingRow(
            id: widget.setting.id,
            label: SettingLabel(
              widget.setting.title,
              description: reason ?? 'Spoken text and braille for supported apps. Opening preferences starts Orca if needed.',
            ),
            control: SettingsButton(
              onPressed: reason == null && !_opening ? _open : null,
              icon: Icon(
                reason == null
                    ? Icons.open_in_new_rounded
                    : Icons.info_outline_rounded,
              ),
              label: 'Open preferences',
            ),
          ),
        ],
      );
    },
  );
}

/// A paragraph at the chosen size, independent of the current scaling.
class _Sample extends StatelessWidget {
  const _Sample({required this.scale});
  final double scale;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final style = text.bodyLarge!;
    return Padding(
      padding: const .only(bottom: 8),
      child: SettingsSurface(
        child: Column(
          crossAxisAlignment: .start,
          spacing: 12,
          children: [
            Text(
              'Preview at ${_percent(scale)}',
              style: text.labelLarge?.copyWith(color: colors.onSurfaceVariant),
            ),
            MediaQuery.withNoTextScaling(
              child: Text(
                'Text in menus, windows and documents appears at this size. '
                'Choose a size that is comfortable to read.',
                key: const ValueKey('text-size-sample'),
                style: style.copyWith(fontSize: style.fontSize! * scale),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
