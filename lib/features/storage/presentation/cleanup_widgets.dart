import 'package:material_ui/material_ui.dart';

import '../../applications/presentation/application_metadata.dart';

/// One recommendation: selection, summary and size; expands to its details.
class CleanupRecommendation extends StatefulWidget {
  const CleanupRecommendation({
    super.key,
    required this.icon,
    required this.title,
    required this.explanation,
    required this.bytes,
    this.checkbox,
    this.details,
    this.error,
    this.note,
    this.locked = false,
  });
  final IconData icon;
  final String title, explanation;
  final num? bytes;
  final Widget? checkbox, details;
  final String? error, note;
  final bool locked;

  @override
  State<CleanupRecommendation> createState() => _RecommendationState();
}

class _RecommendationState extends State<CleanupRecommendation> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final error = widget.error;
    final expandable = widget.details != null && error == null;
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        InkWell(
          onTap: expandable
              ? () => setState(() => _expanded = !_expanded)
              : null,
          child: Padding(
            padding: const .fromLTRB(12, 12, 12, 12),
            child: Row(
              children: [
                SizedBox(
                  width: 48,
                  child: error == null ? widget.checkbox : null,
                ),
                Icon(widget.icon, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: .start,
                    spacing: 2,
                    children: [
                      Text(widget.title, style: theme.textTheme.bodyLarge),
                      if (error != null)
                        Row(
                          spacing: 6,
                          children: [
                            Icon(
                              Icons.error_outline_rounded,
                              size: 16,
                              color: theme.colorScheme.error,
                            ),
                            Expanded(child: Text(error, style: muted)),
                          ],
                        )
                      else
                        Text(widget.explanation, style: muted),
                      if (widget.note case final note?)
                        Text(note, style: muted),
                      if (widget.locked && error == null)
                        Row(
                          spacing: 6,
                          children: [
                            Icon(
                              Icons.lock_outline_rounded,
                              size: 14,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            Text(
                              'Requires administrator authorization',
                              style: muted,
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                if (error == null && widget.bytes != null)
                  Padding(
                    padding: const .only(left: 16),
                    child: Text(
                      formatBytes(widget.bytes!),
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                SizedBox(
                  width: 48,
                  child: expandable
                      ? IconButton(
                          tooltip: _expanded
                              ? 'Hide ${widget.title.toLowerCase()}'
                              : 'Show ${widget.title.toLowerCase()}',
                          onPressed: () =>
                              setState(() => _expanded = !_expanded),
                          icon: AnimatedRotation(
                            turns: _expanded ? .5 : 0,
                            duration: const Duration(milliseconds: 200),
                            child: const Icon(Icons.expand_more_rounded),
                          ),
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          alignment: .topCenter,
          child: _expanded && expandable
              ? Padding(
                  padding: const .fromLTRB(60, 0, 20, 16),
                  child: widget.details,
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// The largest items first, with the rest one click away.
class CleanupItemList extends StatefulWidget {
  const CleanupItemList({
    super.key,
    required this.items,
    required this.itemBuilder,
  });
  final List<Map> items;
  final Widget Function(Map) itemBuilder;
  @override
  State<CleanupItemList> createState() => _ItemListState();
}

class _ItemListState extends State<CleanupItemList> {
  static const _preview = 8;
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final items = widget.items;
    if (items.isEmpty) return const Text('Nothing to clean up');
    final shown = _all ? items : items.take(_preview);
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      borderRadius: .circular(16),
      clipBehavior: .antiAlias,
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          for (final item in shown) widget.itemBuilder(item),
          if (items.length > _preview)
            Align(
              alignment: .centerLeft,
              child: Padding(
                padding: const .all(4),
                child: TextButton(
                  onPressed: () => setState(() => _all = !_all),
                  child: Text(_all ? 'Show fewer' : 'Show all ${items.length}'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One selectable item with its size and an optional share of the largest.
class CleanupItemRow extends StatelessWidget {
  const CleanupItemRow({
    super.key,
    required this.checked,
    required this.onChanged,
    required this.title,
    required this.bytes,
    this.subtitle,
    this.date,
    this.share,
    this.trailing,
  });
  final bool checked;
  final ValueChanged<bool?>? onChanged;
  final String title;
  final String? subtitle;
  final Widget? date, trailing;
  final num bytes;
  final double? share;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return InkWell(
      onTap: onChanged == null ? null : () => onChanged!(!checked),
      child: Padding(
        padding: const .symmetric(horizontal: 4, vertical: 4),
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              Checkbox(value: checked, onChanged: onChanged),
              const SizedBox(width: 4),
              Expanded(
                child: Column(
                  crossAxisAlignment: .start,
                  children: [
                    Text(title, overflow: .ellipsis),
                    if (subtitle case final subtitle?)
                      Text(subtitle, style: muted, overflow: .ellipsis),
                    ?date,
                  ],
                ),
              ),
              // The proportion bar is a wide-window extra; size stays readable.
              if (share != null && constraints.maxWidth >= 480)
                Padding(
                  padding: const .only(left: 16),
                  child: SizedBox(
                    width: 120,
                    child: LinearProgressIndicator(
                      value: share,
                      minHeight: 6,
                      borderRadius: .circular(3),
                    ),
                  ),
                ),
              SizedBox(
                width: 80,
                child: Text(formatBytes(bytes), textAlign: .end),
              ),
              if (trailing case final trailing?)
                trailing
              else
                const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lists what a cleanup permanently deletes and what it moves to the Trash.
class CleanupConfirmDialog extends StatelessWidget {
  const CleanupConfirmDialog({
    super.key,
    required this.permanent,
    required this.trashed,
    required this.bytes,
  });
  final List<String> permanent, trashed;
  final num bytes;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget group(String title, List<String> items) => Column(
      crossAxisAlignment: .start,
      children: [
        Text(title, style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        for (final item in items)
          Padding(
            padding: const .symmetric(vertical: 2),
            child: Text(item, style: theme.textTheme.bodyMedium),
          ),
      ],
    );
    return AlertDialog(
      icon: const Icon(Icons.cleaning_services_outlined),
      title: Text('Clean up ${formatBytes(bytes)}?'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: .start,
            mainAxisSize: .min,
            spacing: 16,
            children: [
              if (permanent.isNotEmpty) group('Permanently delete', permanent),
              if (trashed.isNotEmpty) group('Move to Trash', trashed),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Clean up'),
        ),
      ],
    );
  }
}
