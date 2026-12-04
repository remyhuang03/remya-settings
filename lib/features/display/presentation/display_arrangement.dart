import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/settings_ui.dart';

import '../application/display_controller.dart';

/// Interactive arrangement of the real outputs.
class DisplayArrangement extends StatefulWidget {
  const DisplayArrangement({super.key, required this.controller});
  final DisplayController controller;
  @override
  State<DisplayArrangement> createState() => _DisplayArrangementState();
}

class _DisplayArrangementState extends State<DisplayArrangement> {
  static const _height = 240.0;
  String? _dragging;
  Rect? _dragRect;

  @override
  void initState() {
    super.initState();
    // Brightness can touch slow I2C buses, so it is read only when this page opens.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.controller.loadBrightness();
    });
  }

  void _finishDrag(DisplayOutput output, List<Rect> others) {
    final rect = _dragRect;
    setState(() {
      _dragging = null;
      _dragRect = null;
    });
    if (rect == null) return;
    final place = snapDisplayPosition(rect, others);
    final moved = place.dx.toInt() != output.x || place.dy.toInt() != output.y;
    if (moved) {
      widget.controller.change(
        displayPositionId,
        output.name,
        '${place.dx.toInt()}x${place.dy.toInt()}',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final text = Theme.of(context).textTheme;
    final active = controller.outputs.where((o) => o.inLayout).toList();
    final idle = controller.outputs.where((o) => !o.inLayout).toList();
    return SettingsSurface(
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Display arrangement', style: text.titleMedium),
              ),
              IconButton(
                key: const ValueKey('display-refresh'),
                tooltip: 'Refresh displays',
                onPressed: controller.isBusy ? null : controller.detect,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SelectionContainer.disabled(
            child: LayoutBuilder(
              builder: (context, constraints) =>
                  _canvas(active, constraints.maxWidth),
            ),
          ),
          if (idle.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final output in idle)
                  ChoiceChip(
                    key: ValueKey('display-idle-${output.name}'),
                    selected: controller.selected?.name == output.name,
                    avatar: Icon(
                      output.disabled
                          ? Icons.desktop_access_disabled_outlined
                          : Icons.content_copy_rounded,
                      size: 18,
                    ),
                    label: Text(
                      output.disabled
                          ? '${output.name} (not in use)'
                          : '${output.name} (mirrors ${output.mirror})',
                    ),
                    onSelected: (_) => controller.select(output.name),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _canvas(List<DisplayOutput> active, double width) {
    final controller = widget.controller;
    final rects = {for (final o in active) o.name: o.logicalRect};
    final bounds = rects.values.fold<Rect?>(
      null,
      (all, rect) => all == null ? rect : all.expandToInclude(rect),
    );
    if (bounds == null) return const SizedBox.shrink();
    const margin = 12.0;
    final factor = [
      (width - margin * 2) / bounds.width,
      (_height - margin * 2) / bounds.height,
    ].reduce((a, b) => a < b ? a : b);
    final origin = Offset(
      (width - bounds.width * factor) / 2,
      (_height - bounds.height * factor) / 2,
    );
    Rect place(Rect rect) => Rect.fromLTWH(
      origin.dx + (rect.left - bounds.left) * factor,
      origin.dy + (rect.top - bounds.top) * factor,
      rect.width * factor,
      rect.height * factor,
    );
    return SizedBox(
      key: const ValueKey('display-arrangement'),
      height: _height,
      child: Stack(
        children: [
          for (final (index, output) in active.indexed)
            Positioned.fromRect(
              rect: place(
                output.name == _dragging
                    ? (_dragRect ?? rects[output.name]!)
                    : rects[output.name]!,
              ),
              child: _DisplayTile(
                output: output,
                number: index + 1,
                selected: controller.selected?.name == output.name,
                onTap: () => controller.select(output.name),
                onPanStart: controller.canEdit && active.length > 1
                    ? () => setState(() {
                        controller.select(output.name);
                        _dragging = output.name;
                        _dragRect = rects[output.name];
                      })
                    : null,
                onPanUpdate: (delta) => setState(() {
                  _dragRect = _dragRect?.shift(delta / factor);
                }),
                onPanEnd: () => _finishDrag(output, [
                  for (final other in active)
                    if (other.name != output.name) rects[other.name]!,
                ]),
              ),
            ),
        ],
      ),
    );
  }
}

class _DisplayTile extends StatefulWidget {
  const _DisplayTile({
    required this.output,
    required this.number,
    required this.selected,
    required this.onTap,
    required this.onPanStart,
    required this.onPanUpdate,
    required this.onPanEnd,
  });
  final DisplayOutput output;
  final int number;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onPanStart;
  final ValueChanged<Offset> onPanUpdate;
  final VoidCallback onPanEnd;

  @override
  State<_DisplayTile> createState() => _DisplayTileState();
}

class _DisplayTileState extends State<_DisplayTile> {
  static const _slop = 4.0;
  Offset _travel = .zero;
  bool _dragging = false;

  void _move(PointerMoveEvent event) {
    if (widget.onPanStart == null) return;
    if (!_dragging) {
      _travel += event.delta;
      if (_travel.distance < _slop) return;
      _dragging = true;
      widget.onPanStart!();
      widget.onPanUpdate(_travel);
      return;
    }
    widget.onPanUpdate(event.delta);
  }

  void _up(PointerUpEvent event) {
    if (_dragging) {
      widget.onPanEnd();
    } else if (widget.onPanStart != null) {
      widget.onTap();
    }
    _reset();
  }

  void _reset() {
    _travel = .zero;
    _dragging = false;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final selected = widget.selected;
    final foreground = selected
        ? colors.onPrimaryContainer
        : colors.onSecondaryContainer;
    final tile = Material(
      color: selected ? colors.primaryContainer : colors.secondaryContainer,
      shape: RoundedRectangleBorder(
        borderRadius: .circular(16),
        side: BorderSide(
          color: selected ? colors.primary : colors.outlineVariant,
          width: selected ? 3 : 1,
        ),
      ),
      clipBehavior: .antiAlias,
      child: InkWell(
        onTap: widget.onTap,
        child: Center(
          child: FittedBox(
            fit: .scaleDown,
            child: Padding(
              padding: const .all(8),
              child: Column(
                mainAxisSize: .min,
                children: [
                  Text(
                    '${widget.number}',
                    style: Theme.of(context).textTheme.headlineMedium
                        ?.copyWith(color: foreground),
                  ),
                  Text(
                    widget.output.name,
                    style: Theme.of(context).textTheme.labelMedium
                        ?.copyWith(color: foreground),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return Semantics(
      selected: selected,
      label: 'Display ${widget.number}, ${widget.output.label}',
      child: Listener(
        key: ValueKey('display-tile-${widget.output.name}'),
        onPointerMove: _move,
        onPointerUp: _up,
        onPointerCancel: (_) => _reset(),
        // Claims the pointer so the page cannot scroll a touch drag away from the tile;
        // keyboard activation still reaches the InkWell.
        child: widget.onPanStart == null
            ? tile
            : RawGestureDetector(
                gestures: {
                  EagerGestureRecognizer:
                      GestureRecognizerFactoryWithHandlers<
                        EagerGestureRecognizer
                      >(EagerGestureRecognizer.new, (_) {}),
                },
                child: tile,
              ),
      ),
    );
  }
}
