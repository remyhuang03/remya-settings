import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/settings_ui.dart';

import '../../settings/domain/settings_catalog.dart';
import '../application/display_controller.dart';
import 'display_controls.dart';

const _colorPresets = {
  'auto': 'Automatic',
  'srgb': 'sRGB',
  'dcip3': 'DCI-P3',
  'dp3': 'Display P3',
  'adobe': 'Adobe RGB',
  'wide': 'Wide gamut (BT.2020)',
  'edid': 'Display primaries (EDID)',
  'hdr': 'HDR',
  'hdredid': 'HDR with display primaries',
};
const _wideOnlyPresets = {'dcip3', 'dp3', 'adobe', 'wide', 'edid'};
const _hdrPresets = {'hdr', 'hdredid'};
const _rotations = {'0': '0°', '1': '90°', '2': '180°', '3': '270°'};
const _capability = {'0': 'Automatic', '1': 'Force on', '-1': 'Force off'};
const _eotf = {'default': 'Default', 'gamma22': 'Gamma 2.2', 'srgb': 'sRGB'};

String _rate(double hz) {
  final text = hz.toStringAsFixed(2);
  return '${text.replaceFirst(RegExp(r'\.?0+$'), '')} Hz';
}

String _percent(String scale) =>
    '${((double.tryParse(scale) ?? 1) * 100).round()}%';

/// One catalog row of the Display page, bound to the selected output.
class DisplaySettingRow extends StatelessWidget {
  const DisplaySettingRow({
    super.key,
    required this.setting,
    required this.controller,
  });
  final SettingSpec setting;
  final DisplayController controller;

  @override
  Widget build(BuildContext context) {
    final output = controller.selected;
    final text = Theme.of(context).textTheme;
    final detail = output == null ? null : _readout(output);
    final hint = output == null ? 'No display detected' : _hint(output);
    final label = Column(
      crossAxisAlignment: .start,
      children: [
        Text(setting.title, style: text.bodyLarge),
        const SizedBox(height: 6),
        Text(setting.reason, style: text.bodySmall),
        if (detail != null) ...[
          const SizedBox(height: 4),
          Text(
            detail,
            key: ValueKey('display-readout-${setting.id}'),
            style: text.bodyMedium,
          ),
        ],
        if (hint != null) ...[
          const SizedBox(height: 4),
          Text(
            hint,
            key: ValueKey('display-hint-${setting.id}'),
            style: text.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
    if (setting.kind == .info || output == null) {
      return SettingRow(id: setting.id, label: label);
    }
    return SettingRow(
      id: setting.id,
      label: label,
      control: Semantics(label: setting.title, child: _control(output)),
    );
  }

  String? _readout(DisplayOutput output) => switch (setting.id) {
    displayPositionId when !output.disabled =>
      'Now at ${output.x}, ${output.y}',
    displayResolutionId => '${output.width} × ${output.height}',
    displayDesktopModeId => output.desktopMode,
    displaySignalModeId => output.signalMode,
    displayColorSpaceId => output.colorSpace,
    displayDeviceId => switch ([
      if (output.description.isNotEmpty) output.description,
      if (output.physicalWidth > 0)
        '${output.physicalWidth} × ${output.physicalHeight} mm',
    ]) {
      [] => 'Not reported by this display',
      final parts => parts.join('\n'),
    },
    displayBrightnessId => switch (controller.brightness[output.name]) {
      DisplayBrightness(percent: final int value) => '$value%',
      _ => null,
    },
    _ => null,
  };

  String? _hint(DisplayOutput output) {
    if (setting.id == displayOutputId || setting.id == displayDetectId) {
      return null;
    }
    if (setting.id == displayLayoutId) return null;
    if (setting.kind != .info && output.disabled) {
      return 'This display is not in use.';
    }
    final geometry = {
      displayPositionId,
      displayScaleId,
      displayResolutionId,
      displayRefreshId,
      displayOrientationId,
    };
    if (geometry.contains(setting.id) && output.mirror.isNotEmpty) {
      return 'Follows ${output.mirror} while mirroring.';
    }
    return switch (setting.id) {
      displayBrightnessId => switch (controller.brightness[output.name]) {
        null => 'Reading brightness…',
        DisplayBrightness(percent: null, reason: final reason) => reason,
        _ => null,
      },
      displayHdrId when !output.hdrCapable =>
        'This display does not report HDR support.',
      displayVrrId when !output.vrrCapable =>
        'This display does not report variable refresh rate support.',
      _ => null,
    };
  }

  bool _enabled(DisplayOutput output) {
    if (!controller.canEdit || output.disabled) return false;
    return !const {
          displayPositionId,
          displayScaleId,
          displayResolutionId,
          displayRefreshId,
          displayOrientationId,
        }.contains(setting.id) ||
        output.mirror.isEmpty;
  }

  Widget _choice(
    DisplayOutput output,
    String value,
    Map<String, String> entries, {
    bool? enabled,
  }) => DisplayChoice(
    key: ValueKey(
      'display-choice-${setting.id}-${output.name}-$value-${controller.revision}',
    ),
    id: setting.id,
    value: value,
    entries: entries,
    onChanged: (enabled ?? _enabled(output))
        ? (next) => controller.change(setting.id, output.name, next)
        : null,
  );

  Widget _control(DisplayOutput output) {
    final values = output.values;
    switch (setting.id) {
      case displayOutputId:
        return DisplayChoice(
          key: ValueKey('display-choice-output-${output.name}'),
          id: setting.id,
          value: output.name,
          entries: {for (final o in controller.outputs) o.name: o.label},
          onChanged: controller.select,
        );
      case displayPositionId:
        return _DisplayCoordinates(
          key: ValueKey('display-position-${output.name}'),
          id: setting.id,
          x: output.x,
          y: output.y,
          enabled: _enabled(output),
          onSubmitted: (value) =>
              controller.change(setting.id, output.name, value),
        );
      case displayBrightnessId:
        final percent = controller.brightness[output.name]?.percent;
        void write(double value) =>
            controller.setBrightness(output.name, value.round());
        return SizedBox(
          key: ValueKey(
            'display-brightness-${output.name}-${controller.revision}',
          ),
          width: 232,
          child: SettingsSlider(
            key: const ValueKey('display-control-$displayBrightnessId'),
            value: (percent ?? 0).toDouble(),
            max: 100,
            divisions: 100,
            label: (value) => '${value.round()}%',
            // Brightness follows the drag; the controller coalesces writes.
            onPreview: (value) {
              if (value != null) write(value);
            },
            onChanged: percent == null || output.disabled ? null : write,
          ),
        );
      case displayColorId:
        final cm = values['cm'] ?? 'srgb';
        return _choice(output, cm, {
          for (final entry in _colorPresets.entries)
            if (entry.key == cm ||
                (!_hdrPresets.contains(entry.key) &&
                    (!_wideOnlyPresets.contains(entry.key) ||
                        output.wideGamutCapable)) ||
                (_hdrPresets.contains(entry.key) && output.hdrCapable))
              entry.key: entry.value,
        });
      case displayHdrId:
        final on = _hdrPresets.contains(values['cm']);
        return Switch(
          key: ValueKey('display-control-${setting.id}'),
          value: on,
          onChanged: _enabled(output) && output.hdrCapable
              ? (next) => controller.change(setting.id, output.name, '$next')
              : null,
        );
      case displayScaleId:
        final scale = values['scale'] ?? 'auto';
        return _choice(output, scale, {
          'auto': 'Automatic',
          if (scale != 'auto' && !output.scaleOptions.contains(scale))
            scale: _percent(scale),
          for (final option in output.scaleOptions) option: _percent(option),
        });
      case displayResolutionId:
        return _ResolutionControl(
          key: ValueKey(
            'display-resolution-${output.name}-${controller.revision}',
          ),
          output: output,
          enabled: _enabled(output),
          onChanged: (value) =>
              controller.change(setting.id, output.name, value),
        );
      case displayRefreshId:
        final rates = <String, String>{
          for (final mode in output.modes)
            if (mode.width == output.width && mode.height == output.height)
              mode.refresh.toStringAsFixed(2): _rate(mode.refresh),
        };
        final current = output.refreshRate.toStringAsFixed(2);
        rates.putIfAbsent(current, () => _rate(output.refreshRate));
        return _choice(output, current, rates);
      case displayOrientationId:
        return SizedBox(
          width: 232,
          child: Column(
            crossAxisAlignment: .stretch,
            children: [
              DisplayChoice(
                key: ValueKey(
                  'display-rotation-${output.name}-${output.transform}-${controller.revision}',
                ),
                id: setting.id,
                label: 'Rotation',
                value: '${output.transform % 4}',
                entries: _rotations,
                onChanged: _enabled(output)
                    ? (value) => controller.change(
                        setting.id,
                        output.name,
                        '${int.parse(value) + (output.transform >= 4 ? 4 : 0)}',
                      )
                    : null,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Expanded(child: Text('Flip')),
                  Switch(
                    key: const ValueKey('display-flip'),
                    value: output.transform >= 4,
                    onChanged: _enabled(output)
                        ? (flip) => controller.change(
                            setting.id,
                            output.name,
                            '${output.transform % 4 + (flip ? 4 : 0)}',
                          )
                        : null,
                  ),
                ],
              ),
            ],
          ),
        );
      case displayLayoutId:
        final others = controller.outputs.where(
          (o) => o.name != output.name && o.inLayout,
        );
        final current = output.disabled
            ? 'disable'
            : output.mirror.isEmpty
            ? 'extend'
            : 'mirror:${output.mirror}';
        return _choice(output, current, {
          'extend': 'Extend desktop',
          current: output.mirror.isEmpty
              ? (output.disabled ? 'Do not use' : 'Extend desktop')
              : 'Mirror ${output.mirror}',
          for (final other in others)
            'mirror:${other.name}': 'Mirror ${other.name}',
          'disable': 'Do not use',
        }, enabled: controller.canEdit);
      case displayBitDepthId:
        return _choice(output, values['bitdepth'] ?? '8', {
          '8': '8-bit',
          '10': '10-bit',
        });
      case displayVrrId:
        final vrr = values['vrr'] ?? '';
        return _choice(output, vrr, {
          '': 'Use Hyprland default',
          '0': 'Off',
          if (output.vrrCapable || vrr == '1') '1': 'On',
          if (output.vrrCapable || vrr == '2') '2': 'Fullscreen only',
          if (output.vrrCapable || vrr == '3')
            '3': 'Fullscreen games and video',
        });
      case displayEotfId:
        return _choice(output, values['sdr_eotf'] ?? 'default', _eotf);
      case displaySupportsHdrId:
        return _choice(output, values['supports_hdr'] ?? '0', _capability);
      case displaySupportsWideId:
        return _choice(
          output,
          values['supports_wide_color'] ?? '0',
          _capability,
        );
    }
    final field = displayTextFields[setting.id]!;
    return DisplayTextField(
      key: ValueKey('display-text-${setting.id}-${output.name}'),
      id: setting.id,
      value: values[field] ?? '',
      enabled: _enabled(output),
      onSubmitted: (value) => controller.change(setting.id, output.name, value),
    );
  }
}

class _DisplayCoordinates extends StatefulWidget {
  const _DisplayCoordinates({
    super.key,
    required this.id,
    required this.x,
    required this.y,
    required this.enabled,
    required this.onSubmitted,
  });
  final String id;
  final int x;
  final int y;
  final bool enabled;
  final Future<void> Function(String) onSubmitted;

  @override
  State<_DisplayCoordinates> createState() => _DisplayCoordinatesState();
}

class _DisplayCoordinatesState extends State<_DisplayCoordinates> {
  late final _x = TextEditingController(text: '${widget.x}');
  late final _y = TextEditingController(text: '${widget.y}');
  final _focus = FocusNode();
  String? _submitted;

  @override
  void didUpdateWidget(covariant _DisplayCoordinates oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focus.hasFocus && _submitted == null) _readback();
  }

  void _readback() {
    _x.text = '${widget.x}';
    _y.text = '${widget.y}';
  }

  Future<void> _commit() async {
    final value = '${_x.text.trim()}x${_y.text.trim()}';
    if (value == '${widget.x}x${widget.y}' || value == _submitted) return;
    _submitted = value;
    await widget.onSubmitted(value);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _submitted != value) return;
      _submitted = null;
      if ('${_x.text.trim()}x${_y.text.trim()}' == value) _readback();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    _x.dispose();
    _y.dispose();
    super.dispose();
  }

  Widget _field(String label, TextEditingController text) => Expanded(
    child: TextField(
      key: ValueKey('display-control-${widget.id}-${label.toLowerCase()}'),
      controller: text,
      enabled: widget.enabled,
      keyboardType: const TextInputType.numberWithOptions(signed: true),
      decoration: InputDecoration(
        labelText: label,
        isDense: true,
        border: const OutlineInputBorder(borderRadius: .all(.circular(14))),
      ),
      onSubmitted: (_) => _commit(),
    ),
  );

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 232,
    child: Focus(
      focusNode: _focus,
      onFocusChange: (focused) {
        if (!focused && mounted) _commit();
      },
      child: Row(
        children: [_field('X', _x), const SizedBox(width: 12), _field('Y', _y)],
      ),
    ),
  );
}

class _ResolutionControl extends StatefulWidget {
  const _ResolutionControl({
    super.key,
    required this.output,
    required this.enabled,
    required this.onChanged,
  });
  final DisplayOutput output;
  final bool enabled;
  final Future<void> Function(String) onChanged;

  @override
  State<_ResolutionControl> createState() => _ResolutionControlState();
}

class _ResolutionControlState extends State<_ResolutionControl> {
  late bool _custom = widget.output.values['mode'] != 'preferred';

  @override
  void didUpdateWidget(covariant _ResolutionControl oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.output.values['mode'] != widget.output.values['mode']) {
      _custom = widget.output.values['mode'] != 'preferred';
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 232,
    child: Column(
      crossAxisAlignment: .stretch,
      children: [
        DisplayChoice(
          id: displayResolutionId,
          value: _custom ? 'custom' : 'preferred',
          entries: const {'preferred': 'Preferred', 'custom': 'Custom'},
          onChanged: widget.enabled
              ? (value) {
                  setState(() => _custom = value == 'custom');
                  widget.onChanged(
                    _custom
                        ? '${widget.output.width}x${widget.output.height}'
                        : 'preferred',
                  );
                }
              : null,
        ),
        if (_custom) ...[
          const SizedBox(height: 12),
          _DisplayCoordinates(
            id: displayResolutionId,
            x: widget.output.width,
            y: widget.output.height,
            enabled: widget.enabled,
            onSubmitted: widget.onChanged,
          ),
        ],
      ],
    ),
  );
}
