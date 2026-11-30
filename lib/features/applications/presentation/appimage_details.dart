import 'package:material_ui/material_ui.dart';
import 'package:remya_client/remya_client.dart';
import 'package:remya_ui/settings_ui.dart';

import '../application/appimages_controller.dart';
import 'appimage_widgets.dart';
import 'application_metadata.dart';

Future<void> showAppImageDetails(
  BuildContext context,
  String id,
  AppImagesController controller,
) => showDialog<void>(
  context: context,
  builder: (_) => _AppImageDetails(id: id, controller: controller),
);

class _AppImageDetails extends StatefulWidget {
  const _AppImageDetails({required this.id, required this.controller});
  final String id;
  final AppImagesController controller;
  @override
  State<_AppImageDetails> createState() => _AppImageDetailsState();
}

class _AppImageDetailsState extends State<_AppImageDetails> {
  bool _editingSource = false;

  AppImagesController get _controller => widget.controller;
  AppImageEntry? get _app =>
      _controller.apps.where((a) => a.id == widget.id).firstOrNull;

  /// Shows at once which version the new rules select.
  Future<void> _recheck() async {
    if (_app case final app? when app.source != null) {
      await _controller.run(appImagesCheckSettingId, app.id);
    }
  }

  Future<String?> _saveSource(AppImageEntry app, String text) async {
    final saved = await _controller.saveSource(
      app,
      text.isEmpty ? null : text,
      app.updates,
    );
    if (!saved) {
      final error = _controller.takeRequestError() ?? '';
      return error.contains('InvalidArgument')
          ? 'Use a GitHub repository URL or an https .zsync URL.'
          : error;
    }
    if (mounted) setState(() => _editingSource = false);
    await _recheck();
    return null;
  }

  Future<String?> _saveFilter(
    AppImageEntry app,
    bool? prereleases,
    String? pattern,
  ) async {
    final saved = await _controller.saveReleaseFilter(
      app,
      prereleases: prereleases,
      versionPattern: pattern,
    );
    if (!saved) {
      final error = _controller.takeRequestError() ?? '';
      return error.contains('InvalidArgument')
          ? 'Invalid version pattern: ${error.split('Invalid version pattern:').last.trim()}'
          : error;
    }
    await _recheck();
    return null;
  }

  Future<void> _trash(AppImageEntry app) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Move ${app.name} to Trash?'),
        content: const Text(
          'The launcher is removed too. You can restore the file from Trash; application data in your home folder is kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            style: destructiveFilledButtonStyle(context),
            onPressed: () => Navigator.pop(context, true),
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Move to Trash'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    Navigator.pop(context);
    await _controller.run(appImagesUninstallSettingId, app.id);
  }

  static const _origins = {
    'embedded': 'Published by the application',
    'desktop': 'From the launcher entry',
    'custom': 'Set by you',
  };

  Widget _status(AppImageEntry app, bool busy) {
    if (app.job case final job?) {
      return Padding(
        padding: const .symmetric(horizontal: 20, vertical: 12),
        child: AppImageProgress(job: job, app: app, controller: _controller),
      );
    }
    final status = appImageStatus(app);
    return SettingRow(
      id: 'appimage-status',
      label: app.error != null
          ? AppImageStatusLine(
              icon: Icons.error_outline_rounded,
              text: app.error!,
              error: true,
            )
          : AppImageStatusLine(
              icon: status?.$1 ?? Icons.help_outline_rounded,
              text: status?.$2 ?? 'Not checked yet',
            ),
      control: app.available != null
          ? SettingsButton(
              key: const ValueKey('appimage-details-update'),
              variant: .filled,
              onPressed: () =>
                  _controller.run(appImagesUpdateSettingId, app.id),
              icon: const Icon(Icons.system_update_alt_rounded),
              label: 'Update',
            )
          : SettingsButton(
              key: const ValueKey('appimage-details-check'),
              onPressed: () => _controller.run(appImagesCheckSettingId, app.id),
              icon: const Icon(Icons.refresh_rounded),
              label: 'Check',
            ),
    );
  }

  List<Widget> _updateRows(AppImageEntry app, bool busy) => [
    if (app.source != null) ...[
      _status(app, busy),
      SettingRow(
        id: 'appimage-updates-row',
        label: const SettingLabel(
          'Include in updates',
          description: 'Off leaves this application out of automatic checks and Update all.',
        ),
        control: Switch(
          key: const ValueKey('appimage-updates'),
          value: app.updates,
          onChanged: busy
              ? null
              : (value) => _controller.saveSource(
                  app,
                  app.sourceOrigin == 'custom' ? app.source : null,
                  value,
                ),
        ),
      ),
    ],
    if (app.filterable) ...[
      SettingRow(
        id: 'appimage-prereleases',
        label: const SettingLabel(
          'Pre-releases',
          description:
              'Releases the project marks as beta, candidate or nightly.',
        ),
        control: SettingsSegmentedButton<bool>.choices(
          choices: const {false: 'Skip', true: 'Include'},
          selected: app.prereleases,
          onSelected: busy
              ? null
              : (value) => _saveFilter(app, value, app.versionPattern),
        ),
      ),
      Padding(
        padding: const .all(20),
        child: _SavedField(
          key: const ValueKey('appimage-pattern'),
          value: app.versionPattern ?? '',
          label: 'Version pattern',
          hint: r'^v1\.',
          helper: 'Regular expression matched against release tags. Leave empty to accept every version. A pattern can also move to an older release.',
          enabled: !busy,
          save: (text) => _saveFilter(app, app.prereleases, text),
        ),
      ),
    ],
    SettingRow(
      id: 'appimage-source-row',
      label: SettingLabel(
        'Update source',
        description: app.source == null
            ? 'None, so this application cannot be updated here.'
            : '${app.source}\n${_origins[app.sourceOrigin]}',
      ),
      control: SettingsButton(
        key: const ValueKey('appimage-source-edit'),
        onPressed: busy
            ? null
            : () => setState(() => _editingSource = !_editingSource),
        label: _editingSource
            ? 'Cancel'
            : app.source == null
            ? 'Add'
            : 'Change',
      ),
    ),
    if (_editingSource)
      Padding(
        padding: const .all(20),
        child: _SavedField(
          key: const ValueKey('appimage-source'),
          value: app.sourceOrigin == 'custom' ? app.source! : '',
          label: 'Custom source',
          hint: 'https://github.com/owner/repository',
          helper: 'Leave empty to use the source published by the application.',
          enabled: !busy,
          save: (text) => _saveSource(app, text),
        ),
      ),
  ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _controller,
    builder: (context, _) {
      final app = _app;
      if (app == null) {
        return AlertDialog(
          title: const Text('AppImage removed'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        );
      }
      final busy = app.job != null;
      return AlertDialog(
        title: Row(
          children: [
            AppImageIcon(app: app),
            const SizedBox(width: 16),
            Expanded(
              child: SettingLabel(
                app.name,
                description: app.version == null
                    ? null
                    : 'Version ${app.version}',
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: 600,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: .stretch,
              mainAxisSize: .min,
              children: [
                if (_controller.errorMessage case final error?)
                  SettingsErrorCard(message: error, actionLabel: null),
                SettingsSurface(
                  padding: .zero,
                  child: settingsRows(_updateRows(app, busy)),
                ),
                SettingsGroup(
                  title: 'Application',
                  children: [
                    SettingsLinkRow(title: 'Location', subtitle: app.path),
                    SettingsLinkRow(
                      title: 'Size',
                      subtitle: formatBytes(app.size),
                    ),
                    if (!app.integrated)
                      SettingRow(
                        id: 'appimage-launcher',
                        label: const SettingLabel('Not in app launcher'),
                        control: SettingsButton(
                          key: const ValueKey('appimage-integrate'),
                          onPressed: busy
                              ? null
                              : () => _controller.run(
                                  appImagesIntegrateSettingId,
                                  app.id,
                                ),
                          icon: const Icon(Icons.add_box_outlined),
                          label: 'Add to launcher',
                        ),
                      ),
                    SettingRow(
                      id: 'appimage-remove',
                      label: const SettingLabel(
                        'Remove',
                        description:
                            'Application data in your home folder is kept.',
                      ),
                      control: SettingsButton(
                        key: const ValueKey('appimage-trash'),
                        variant: .destructive,
                        onPressed: busy ? null : () => _trash(app),
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: 'Move to Trash',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
          FilledButton.icon(
            key: const ValueKey('appimage-open'),
            onPressed: () => _controller.run(appImagesOpenSettingId, app.id),
            icon: const Icon(Icons.open_in_new_rounded),
            label: const Text('Open'),
          ),
        ],
      );
    },
  );
}

/// A text setting saved with Enter or the confirm button shown while it differs.
class _SavedField extends StatefulWidget {
  const _SavedField({
    super.key,
    required this.value,
    required this.label,
    required this.hint,
    required this.helper,
    required this.enabled,
    required this.save,
  });
  final String value;
  final String label;
  final String hint;
  final String helper;
  final bool enabled;

  /// Returns the failure to show, or null after saving.
  final Future<String?> Function(String text) save;
  @override
  State<_SavedField> createState() => _SavedFieldState();
}

class _SavedFieldState extends State<_SavedField> {
  late final _text = TextEditingController(text: widget.value);
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final error = await widget.save(_text.text.trim());
    if (mounted) setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    enabled: widget.enabled,
    onChanged: (_) => setState(() => _error = null),
    onSubmitted: (_) => _save(),
    decoration: InputDecoration(
      labelText: widget.label,
      hintText: widget.hint,
      helperText: widget.helper,
      helperMaxLines: 3,
      errorText: _error,
      errorMaxLines: 3,
      suffixIcon: _text.text.trim() == widget.value
          ? null
          : IconButton(
              tooltip: 'Save',
              onPressed: widget.enabled ? _save : null,
              icon: const Icon(Icons.check_rounded),
            ),
    ),
  );
}
