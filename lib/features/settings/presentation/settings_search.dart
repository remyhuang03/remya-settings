part of 'settings_shell.dart';

class _SearchableContent extends StatelessWidget {
  const _SearchableContent({required this.search, required this.child});
  final Widget? search;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    key: const ValueKey('settings-main-content'),
    crossAxisAlignment: .stretch,
    children: [
      if (MediaQuery.sizeOf(context).width < remyaCompactSidebarWidth &&
          search != null)
        Padding(
          padding: EdgeInsets.fromLTRB(
            remyaContentPadding(context),
            12,
            remyaContentPadding(context),
            0,
          ),
          child: search,
        ),
      Expanded(child: child),
    ],
  );
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.focus,
    required this.onChange,
    required this.onStep,
    required this.onActivate,
  });

  final TextEditingController controller;
  final FocusNode focus;
  final ValueChanged<String> onChange;
  final ValueChanged<int> onStep;
  final VoidCallback onActivate;

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      if (controller.text.trim().isNotEmpty) ...{
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => onStep(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => onStep(-1),
        const SingleActivator(LogicalKeyboardKey.enter, includeRepeats: false):
            onActivate,
        const SingleActivator(
          LogicalKeyboardKey.numpadEnter,
          includeRepeats: false,
        ): onActivate,
      },
    },
    child: RemyaSearchField(
      key: const ValueKey('settings-search'),
      controller: controller,
      focusNode: focus,
      onChanged: onChange,
    ),
  );
}

class _SearchResults extends StatelessWidget {
  const _SearchResults({
    required this.query,
    required this.catalog,
    required this.selected,
    required this.selectedKey,
    required this.onOpen,
  });

  final String query;
  final SettingsCatalog catalog;
  final int selected;
  final GlobalKey selectedKey;
  final ValueChanged<SettingsSearchResult> onOpen;

  @override
  Widget build(BuildContext context) {
    if (catalog.searchError case final error?) {
      return SettingsErrorCard(
        message: "Search failed in Remy'a Core: $error",
        onRetry: catalog.retrySearch,
      );
    }
    if (catalog.searching) return const Text('Searching settings…');
    final hits = catalog.searchResults;
    if (hits.isEmpty) {
      return const SettingsSurface(
        child: Column(
          children: [
            Icon(Icons.search_off_rounded, size: 40),
            SizedBox(height: 12),
            Text('No settings found'),
            Text('Try a setting name, page ID or Hyprland option.'),
          ],
        ),
      );
    }
    final active = selected.clamp(0, hits.length - 1);
    return Column(
      crossAxisAlignment: .stretch,
      children: [
        Text(
          '${hits.length} ${hits.length == 1 ? 'result' : 'results'} for “$query”',
        ),
        const SizedBox(height: 12),
        SettingsSurface(
          padding: .zero,
          child: Column(
            children: [
              for (final (index, hit) in hits.indexed)
                _SearchResultTile(
                  key: index == active
                      ? selectedKey
                      : ValueKey((hit.app, hit.id)),
                  hit: hit,
                  catalog: catalog,
                  selected: index == active,
                  onTap: () => onOpen(hit),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SearchResultTile extends StatelessWidget {
  const _SearchResultTile({
    super.key,
    required this.hit,
    required this.catalog,
    required this.selected,
    required this.onTap,
  });

  final SettingsSearchResult hit;
  final SettingsCatalog catalog;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final page = hit.app == null ? catalog.page(hit.page) : null;
    final category = page == null ? null : catalog.category(page.category);
    final registration = catalog.apps
        ?.where((item) => item.id == hit.app)
        .firstOrNull;
    final subtitle = category == null
        ? 'Opens in the ${catalog.appTitle(hit.app!)} settings window'
        : hit.setting == null
        ? category.title
        : '${category.title} › ${page!.title}';
    return ListTile(
      selected: selected,
      selectedTileColor: colors.secondaryContainer,
      selectedColor: colors.onSecondaryContainer,
      leading: page != null
          ? Icon(pageIcon(page, category!))
          : ApplicationIcon(icon: registration?.icon, size: 24),
      title: Text(hit.setting?.title ?? hit.title),
      subtitle: Text(subtitle),
      trailing: page != null && page.availability != .available
          ? AvailabilityBadge(page.availability, reason: page.reason)
          : Icon(
              page == null
                  ? Icons.open_in_new_rounded
                  : Icons.chevron_right_rounded,
            ),
      onTap: onTap,
    );
  }
}
