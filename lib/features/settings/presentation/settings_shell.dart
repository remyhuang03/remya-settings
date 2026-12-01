import '../../accessibility/presentation/interaction_page.dart';
import '../../backup/presentation/backup_page.dart';
import '../../search_index/presentation/search_index_page.dart';
import '../../ai/presentation/ai_providers_page.dart';
import '../../printers/presentation/printers_page.dart';
import '../../remya_apps/presentation/remya_apps_page.dart';
import '../../applications/presentation/application_icon.dart';
import '../../storage/application/storage_controller.dart';
import '../../storage/presentation/storage_page.dart';
import '../../storage/presentation/cleanup_page.dart';
import '../../power/presentation/battery_usage_page.dart';
import '../../power/presentation/power_page.dart';
import '../../camera/application/camera_controller.dart';
import '../../camera/presentation/camera_page.dart';
import '../../updates/application/updates_controller.dart';
import '../../updates/presentation/active_hours_page.dart';
import '../../updates/presentation/updates_page.dart';
import '../../sound/application/sound_controller.dart';
import '../../sound/presentation/sound_page.dart';
import '../../account/presentation/account_information_page.dart';
import '../../kiosk/presentation/kiosk_page.dart';
import '../../passkeys/presentation/passkeys_page.dart';
import '../../bluetooth/application/bluetooth_controller.dart';
import '../../bluetooth/presentation/bluetooth_page.dart';
import '../../applications/presentation/external_tools_page.dart';
import '../../network/application/network_controller.dart';
import '../../network/presentation/known_networks_page.dart';
import '../../network/presentation/network_status_page.dart';
import '../../network/presentation/wifi_page.dart';
import '../../network/presentation/airplane_page.dart';
import '../../network/presentation/ethernet_page.dart';
import '../../network/presentation/hotspot_page.dart';
import '../../network/presentation/proxy_page.dart';
import '../../network/presentation/vpn_page.dart';
import '../../applications/application/applications_controller.dart';
import '../../applications/presentation/appimages_page.dart';
import '../../applications/presentation/installed_apps_page.dart';
import '../../default_apps/application/default_apps_controller.dart';
import '../../startup/application/startup_controller.dart';
import '../../startup/presentation/startup_page.dart';
import '../../input/presentation/keyboard_shortcuts_page.dart';
import '../../input/presentation/mouse_page.dart';
import '../../input/presentation/touchpad_page.dart';
import '../../input/presentation/touchscreen_page.dart';
import '../../graphics/presentation/graphics_page.dart';
import '../../multitasking/presentation/multitasking_page.dart';
import '../../environment/presentation/environment_page.dart';
import '../../workspaces/presentation/workspaces_page.dart';
import '../../window_rules/presentation/window_rules_page.dart';
import '../../window_appearance/presentation/window_appearance_page.dart';
import '../../animations/presentation/animations_page.dart';
import '../../appearance/application/appearance_controller.dart';
import '../../themes/presentation/cursor_page.dart';
import '../../themes/presentation/themes_page.dart';
import '../../text_size/presentation/text_size_page.dart';
import '../../language/presentation/language_page.dart';
import '../../default_apps/presentation/default_apps_page.dart';

import 'package:remya_client/settings_contract.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_ui/settings_ui.dart';

import '../../about/presentation/about_page.dart';
import '../../fonts/application/fonts_controller.dart';
import '../../fonts/presentation/fonts_page.dart';
import '../domain/settings_catalog.dart';
import 'settings_content.dart';
import 'setting_reveal.dart';
import 'settings_category_group.dart';
import '../../integration/settings_scheduler.dart';
import 'settings_widgets.dart';

part 'settings_search.dart';

class SettingsShell extends StatefulWidget {
  const SettingsShell({
    super.key,
    required this.catalog,
    this.navigation,
    this.appearance,
    this.scheduler,
    this.status,
    this.systemInformation,
    this.account,
    this.sound,
    this.client,
    this.cameras,
    this.updates,
  });
  final AppearanceController? appearance;
  final RemyaAccountController? account;
  final SoundController? sound;
  final SettingsClient? client;
  final CameraController? cameras;
  final UpdatesController? updates;
  final SettingsCatalog catalog;
  final SystemInformationReader? systemInformation;
  final Widget? status;
  final SettingsScheduler? scheduler;
  final ValueNotifier<String?>? navigation;

  @override
  State<SettingsShell> createState() => _SettingsShellState();
}

class _SettingsShellState extends State<SettingsShell> {
  final _searchController = TextEditingController();
  final _searchFocus = FocusNode();
  final _compactSearchButton = FocusNode();
  final _shellFocus = FocusNode(skipTraversal: true);
  final _selectedResult = GlobalKey();
  FocusNode? _previousFocus;
  int _selected = 0;
  SettingReveal? _reveal;
  final _history = <({String category, String? page})>[];
  String _category = 'home';
  SettingsPageSpec? _page;
  String _query = '';
  bool _searchOpen = false;
  int _navigationRequest = 0;

  /// The page a navigation is loading or failed to load; the previous page stays shown.
  ({String category, SettingsPageSpec page, String? control})? _target;
  Future<String?>? _appVersion;

  void _focusSearch() {
    if (!_searchFocus.hasFocus) {
      _previousFocus = FocusManager.instance.primaryFocus;
    }
    setState(() => _searchOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_searchOpen) return;
      _searchFocus.requestFocus();
      _searchController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _searchController.text.length,
      );
    });
  }

  void _changeSearch(String value) {
    ++_navigationRequest;
    widget.catalog.search(value);
    setState(() {
      _target = null;
      _selected = 0;
      _query = value;
    });
  }

  void _dismissSearch() {
    _changeSearch('');
    _searchController.clear();
    setState(() => _searchOpen = false);
    final previous = _previousFocus;
    _previousFocus = null;
    if (previous?.context != null && previous!.canRequestFocus) {
      previous.requestFocus();
    } else {
      final fallback = _compactSearchButton.context == null
          ? _shellFocus
          : _compactSearchButton;
      fallback.requestFocus();
    }
  }

  int get _lastSearchResult =>
      widget.catalog.searching || widget.catalog.searchError != null
      ? -1
      : widget.catalog.searchResults.length - 1;

  void _stepSearch(int step) {
    final last = _lastSearchResult;
    if (last < 0) return;
    setState(() => _selected = (_selected + step).clamp(0, last));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_selectedResult.currentContext case final row?) {
        Scrollable.ensureVisible(
          row,
          alignmentPolicy: step > 0
              ? ScrollPositionAlignmentPolicy.keepVisibleAtEnd
              : ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        );
      }
    });
  }

  void _activateSearch() {
    final last = _lastSearchResult;
    if (last < 0) return;
    _openResult(widget.catalog.searchResults[_selected.clamp(0, last)]);
  }

  void _openResult(SettingsSearchResult hit) {
    if (hit.app case final app?) {
      openRemyaApp(context, widget.catalog, app, hit.page);
    } else {
      final page = widget.catalog.page(hit.page);
      _navigate(page.category, page, hit.setting?.id);
    }
  }

  @override
  void initState() {
    super.initState();
    widget.catalog.addListener(_catalogChanged);
    widget.navigation?.addListener(_externalNavigation);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _externalNavigation();
    });
  }

  void _externalNavigation() {
    final target = widget.navigation?.value;
    if (target == null ||
        (!const {
              'home',
              'about',
              'licenses',
              'system-information',
            }.contains(target) &&
            !widget.catalog.pages.any((page) => page.id == target))) {
      return;
    }
    if (const {'home', 'about', 'licenses'}.contains(target)) {
      _navigate(target);
    } else {
      _openPage(
        widget.catalog.page(target == 'system-information' ? 'about' : target),
      );
    }
  }

  @override
  void dispose() {
    widget.catalog.removeListener(_catalogChanged);
    widget.navigation?.removeListener(_externalNavigation);
    _searchController.dispose();
    _searchFocus.dispose();
    _compactSearchButton.dispose();
    _shellFocus.dispose();
    super.dispose();
  }

  void _catalogChanged() {
    if (!mounted) return;
    setState(() {
      if (_page != null) _page = widget.catalog.page(_page!.id);
    });
  }

  void _navigate(
    String category, [
    SettingsPageSpec? page,
    String? control,
  ]) async {
    final request = ++_navigationRequest;
    widget.scheduler?.refresh();
    setState(() => _target = null);
    // Registrations change as apps are installed, so reread them on every visit.
    if (category == 'remya-apps') widget.catalog.loadApps();
    if (!const {'home', 'about', 'licenses', 'remya-apps'}.contains(category)) {
      final pages = widget.catalog.inCategory(category);
      if (pages.isEmpty) return;
      page ??= pages.first;
    }
    final target = page?.id ?? (category == 'about' ? 'about' : null);
    if (target != null) {
      final pending = widget.catalog.openPage(target);
      setState(
        () => _target = (
          category: category,
          page: widget.catalog.page(target),
          control: control,
        ),
      );
      await pending;
      if (!mounted ||
          request != _navigationRequest ||
          widget.catalog.pageErrors.containsKey(target)) {
        return;
      }
      _target = null;
      if (page != null) page = widget.catalog.page(target);
    }
    if (_category == category && _page?.id == page?.id && _query.isEmpty) {
      return;
    }
    widget.catalog.search('');
    setState(() {
      if (_category != category || _page?.id != page?.id) {
        _history.add((category: _category, page: _page?.id));
      }
      _searchOpen = false;
      if (_searchFocus.hasFocus) _shellFocus.requestFocus();
      _category = category;
      _page = page;
      _reveal = control == null ? null : SettingReveal(control);
      _query = '';
      _searchController.clear();
    });
  }

  void _openPage(SettingsPageSpec page) => _navigate(page.category, page);

  void _cyclePage(int offset) {
    if (_page == null || _query.isNotEmpty) return;
    final pages = widget.catalog.inCategory(_category);
    if (pages.length < 2) return;
    final current = _target?.page.id ?? _page!.id;
    final index = pages.indexWhere((page) => page.id == current);
    _openPage(pages[(index + offset) % pages.length]);
  }

  void _back() {
    if (_query.isNotEmpty || _searchOpen) {
      _dismissSearch();
      return;
    }
    if (_history.isEmpty) return;
    _navigationRequest++;
    final location = _history.removeLast();
    setState(() {
      _target = null;
      _category = location.category;
      _reveal = null;
      _page = location.page == null
          ? null
          : widget.catalog.page(location.page!);
    });
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      const SingleActivator(LogicalKeyboardKey.keyK, control: true):
          _focusSearch,
      const SingleActivator(LogicalKeyboardKey.keyF, control: true):
          _focusSearch,
      const SingleActivator(LogicalKeyboardKey.keyE, control: true):
          _focusSearch,
      const SingleActivator(LogicalKeyboardKey.arrowLeft, alt: true): _back,
      const SingleActivator(LogicalKeyboardKey.pageDown, control: true): () =>
          _cyclePage(1),
      const SingleActivator(LogicalKeyboardKey.pageUp, control: true): () =>
          _cyclePage(-1),
      const SingleActivator(LogicalKeyboardKey.escape): () {
        if (_query.isNotEmpty || _searchOpen || _searchFocus.hasFocus) {
          _dismissSearch();
        }
      },
    },
    child: Focus(
      autofocus: true,
      skipTraversal: true,
      focusNode: _shellFocus,
      child: RemyaSettingsLayout(
        bottom: widget.status,
        loading: _loading,
        sidebar: _sidebar,
        content: _SearchableContent(
          search: _searchOpen || _query.isNotEmpty ? _search() : null,
          child: SettingRevealScope(reveal: _reveal, child: _body()),
        ),
      ),
    ),
  );

  /// The requested or shown page is loading, or search waits for results.
  bool get _loading {
    final catalog = widget.catalog;
    final id = _target?.page.id ?? _page?.id;
    return _query.isNotEmpty
        ? catalog.searching
        : id != null && catalog.loadingPages.contains(id) ||
              _category == 'remya-apps' && catalog.loadingApps;
  }

  Widget _search() => _SearchField(
    controller: _searchController,
    focus: _searchFocus,
    onChange: _changeSearch,
    onStep: _stepSearch,
    onActivate: _activateSearch,
  );

  Widget _sidebar(bool compact) => RemyaSidebar(
    compact: compact,
    search: compact
        ? IconButton(
            focusNode: _compactSearchButton,
            tooltip: 'Find a setting (Ctrl+K)',
            onPressed: _focusSearch,
            icon: const Icon(Icons.search_rounded),
          )
        : _search(),
    children: [
      _navigationTile('home', 'Home', Icons.home_outlined, compact),
      const SizedBox(height: 6),
      for (final group in SettingsCategoryGroup.values)
        RemyaSidebarGroup(
          key: ValueKey('nav-group-${group.name}'),
          title: group.title,
          compact: compact,
          children: [
            for (final category in group.categories(widget.catalog))
              _navigationTile(
                category.id,
                category.title,
                categoryIcon(category.icon),
                compact,
              ),
          ],
        ),
      const SizedBox(height: 6),
      _navigationTile('about', 'About', Icons.info_outline_rounded, compact),
    ],
  );

  Widget _navigationTile(
    String id,
    String title,
    IconData icon,
    bool compact,
  ) => RemyaSidebarItem(
    key: ValueKey('nav-$id'),
    title: title,
    icon: const {'home', 'about'}.contains(id)
        ? Icon(icon, size: 22)
        : SettingsCategoryIcon(category: widget.catalog.category(id), size: 34),
    selected:
        _query.isEmpty &&
        (_category == id || id == 'about' && _category == 'licenses'),
    compact: compact,
    onTap: () => _navigate(id),
  );

  Widget _header() {
    final title = _query.isNotEmpty
        ? 'Search settings'
        : switch (_category) {
            'home' => 'Home',
            'about' => 'About',
            'licenses' => 'Licenses',
            _ => widget.catalog.category(_category).title,
          };
    final category = widget.catalog.categories
        .where((c) => c.id == _category)
        .firstOrNull;
    final pages = category == null
        ? const <SettingsPageSpec>[]
        : widget.catalog.inCategory(_category);
    return RemyaPageHeader(
      title: title,
      onBack: _history.isNotEmpty || _query.isNotEmpty ? _back : null,
      tabs: _page != null && _query.isEmpty && pages.length > 1
          ? CategoryPagePicker(
              category: category!,
              pages: pages,
              selected: _page!,
              onSelected: _openPage,
            )
          : null,
    );
  }

  Widget _body() {
    if (_category == 'licenses' && _query.isEmpty) {
      return RemyaContentFrame(
        header: _header(),
        fill: true,
        child: const RemyaLicensesView(),
      );
    }
    final Widget content;
    if (_query.trim().isNotEmpty) {
      content = _SearchResults(
        query: _query,
        catalog: widget.catalog,
        selected: _selected,
        selectedKey: _selectedResult,
        onOpen: _openResult,
      );
    } else if (const {
          'sound-volume',
          'volume-mixer',
          'sound-devices',
        }.contains(_page?.id) &&
        widget.sound != null) {
      content = SoundPage(
        key: ValueKey(_page!.id),
        controller: widget.sound!,
        page: _page!,
        catalog: widget.catalog,
        client: widget.client,
      );
    } else if (_page?.id == 'printers' && widget.client != null) {
      content = PrintersPage(client: widget.client!, page: _page!);
    } else if (_inputPage(_page) case final page?) {
      content = page;
    } else if (_page?.id == 'ai-providers' && widget.client != null) {
      content = AiProvidersPage(client: widget.client!);
    } else if (_page?.id == 'battery-usage' && widget.client != null) {
      content = BatteryUsagePage(client: widget.client!, page: _page!);
    } else if ((_page?.id == 'power' || _page?.id == 'battery-saver') &&
        widget.client != null) {
      content = PowerPage(
        key: ValueKey(_page!.id),
        catalog: widget.catalog,
        page: _page!,
        client: widget.client!,
        onPage: (id) => _openPage(widget.catalog.page(id)),
      );
    } else if (_page?.id == 'cameras' && widget.cameras != null) {
      content = CameraPage(controller: widget.cameras!);
    } else if (_page?.id == 'updates' && widget.updates != null) {
      content = UpdatesPage(controller: widget.updates!);
    } else if (_page?.id == 'active-hours' && widget.updates != null) {
      content = ActiveHoursPage(controller: widget.updates!);
    } else if (_page?.id == 'storage' &&
        StorageScope.maybeOf(context) != null) {
      content = StoragePage(
        controller: StorageScope.maybeOf(context)!,
        onPage: (id) => _openPage(widget.catalog.page(id)),
      );
    } else if (_page?.id == 'cleanup' &&
        StorageScope.maybeOf(context) != null) {
      content = CleanupPage(controller: StorageScope.maybeOf(context)!);
    } else if (_page?.id == 'installed' &&
        ApplicationsScope.maybeOf(context) != null) {
      final controller = ApplicationsScope.maybeOf(context)!;
      content = InstalledAppsPage(controller: controller);
    } else if (_page?.id == 'fonts' && FontsScope.maybeOf(context) != null) {
      content = FontsPage(
        page: _page!,
        controller: FontsScope.maybeOf(context)!,
        catalog: widget.catalog,
        client: widget.client,
        onAppFonts: () => _openPage(widget.catalog.page('themes')),
      );
    } else if (const {
          'time-more',
          'system-more',
          'appearance-more',
        }.contains(_page?.id) &&
        ApplicationsScope.maybeOf(context) != null) {
      final controller = ApplicationsScope.maybeOf(context)!;
      content = ExternalToolsPage(
        key: ValueKey(_page!.id),
        page: _page!,
        read: () =>
            controller.readExternalTools(_page!.id.split('-more').first),
        open: controller.openExternalTool,
      );
    } else if (_page?.id == 'appimages' &&
        ApplicationsScope.maybeOf(context)?.appImages != null) {
      content = AppImagesPage(
        controller: ApplicationsScope.maybeOf(context)!.appImages!,
      );
    } else if (_page?.id == 'backup' && widget.client != null) {
      content = BackupPage(client: widget.client!);
    } else if (_page?.id == 'search-index' && widget.client != null) {
      content = SearchIndexPage(client: widget.client!);
    } else if (_page?.id == 'airplane' && widget.client != null) {
      content = AirplanePage(client: widget.client!);
    } else if (_page?.id == 'proxy' && widget.client != null) {
      content = ProxyPage(client: widget.client!);
    } else if (_page?.id == 'bluetooth' &&
        BluetoothScope.maybeOf(context) != null) {
      content = BluetoothPage(controller: BluetoothScope.maybeOf(context)!);
    } else if (_networkPage(_page) case final page?) {
      content = page;
    } else if (_page?.id == 'your-info' && widget.account != null) {
      content = AccountInformationPage(controller: widget.account!);
    } else if (_page?.id == 'passkeys' && widget.client != null) {
      content = PasskeysPage(client: widget.client!);
    } else if (_page?.id == 'kiosk' && widget.client != null) {
      content = KioskPage(client: widget.client!);
    } else if (_page?.id == 'startup' &&
        StartupScope.maybeOf(context) != null) {
      content = StartupPage(
        key: const ValueKey('startup-page'),
        controller: StartupScope.maybeOf(context)!,
      );
    } else if (_page?.id == 'defaults' &&
        DefaultAppsScope.maybeOf(context) != null) {
      content = DefaultAppsPage(
        key: const ValueKey('default-apps-page'),
        controller: DefaultAppsScope.maybeOf(context)!,
      );
    } else if (_page != null) {
      content = SettingsDetail(
        catalog: widget.catalog,
        page: _page!,
        systemInformation: widget.systemInformation,
        client: widget.client,
        onPage: _openPage,
      );
    } else if (_category == 'remya-apps') {
      content = RemyaAppsPage(catalog: widget.catalog);
    } else if (_category == 'home') {
      content = SettingsHome(catalog: widget.catalog, onCategory: _navigate);
    } else if (_category == 'about') {
      content = AboutPage(
        catalog: widget.catalog,
        onLicenses: () => _navigate('licenses'),
        version: _appVersion ??= remyaAppVersion(),
      );
    } else {
      content = const SizedBox.shrink();
    }
    return RemyaContentFrame(
      key: ValueKey('content-$_category-${_page?.id}-${_query.isNotEmpty}'),
      header: _header(),
      child: Column(
        crossAxisAlignment: .stretch,
        children: [
          if (widget.catalog.error case final error?)
            SettingsErrorCard(
              message: "Lost contact with Remy'a Core: $error",
              onRetry: widget.catalog.reload,
            ),
          if (_query.isEmpty || _target != null) ?_pageStatus(),
          content,
        ],
      ),
    );
  }

  /// Failure of the requested page; the previously shown page stays below.
  /// Loading shows only the bar of [RemyaSettingsLayout].
  Widget? _pageStatus() {
    final catalog = widget.catalog;
    final target = _target;
    final id = target?.page.id ?? _page?.id;
    if (id == null || catalog.loadingPages.contains(id)) return null;
    final title = catalog.page(id).title;
    final error = catalog.pageErrors[id];
    if (error == null) return null;
    return SettingsErrorCard(
      message: target == null
          ? 'Could not refresh $title. Showing the last loaded values. $error'
          : 'Could not open $title: $error',
      onRetry: target == null
          ? () => catalog.openPage(id)
          : () => _navigate(target.category, target.page, target.control),
    );
  }

  Widget? _inputPage(SettingsPageSpec? page) {
    final client = widget.client;
    if (page == null || client == null) return null;
    final key = ValueKey('input-${page.id}');
    final catalog = widget.catalog;
    return switch (page.id) {
      'mouse' => MousePage(
        key: key,
        catalog: catalog,
        page: page,
        client: client,
      ),
      'touchpad' => TouchpadPage(
        key: key,
        catalog: catalog,
        page: page,
        client: client,
      ),
      'touch' => TouchscreenPage(
        key: key,
        catalog: catalog,
        page: page,
        client: client,
      ),
      'keyboard-shortcuts' => KeyboardShortcutsPage(
        key: key,
        catalog: catalog,
        page: page,
        client: client,
      ),
      'multitasking' => MultitaskingPage(
        key: key,
        catalog: catalog,
        page: page,
        client: client,
      ),
      'graphics' => GraphicsPage(
        key: key,
        catalog: catalog,
        page: page,
        client: client,
      ),
      'language' => LanguagePage(
        key: key,
        catalog: catalog,
        page: page,
        client: client,
      ),
      'workspaces' => WorkspacesPage(
        key: key,
        catalog: catalog,
        page: page,
        client: client,
      ),
      'window-rules' => WindowRulesPage(
        key: key,
        catalog: catalog,
        page: page,
        client: client,
      ),
      'environment-variables' => EnvironmentPage(
        key: key,
        catalog: catalog,
        page: page,
        client: client,
      ),
      'window-appearance' => WindowAppearancePage(
        key: key,
        catalog: catalog,
        page: page,
        client: client,
      ),
      'animations' => AnimationsPage(
        key: key,
        catalog: catalog,
        page: page,
        client: client,
      ),
      'cursor' => CursorPage(
        key: key,
        catalog: catalog,
        page: page,
        client: client,
        onPage: _openPage,
      ),
      'themes' => ThemesPage(
        key: key,
        appearance: widget.appearance,
        catalog: catalog,
        page: page,
        client: client,
        onPage: _openPage,
      ),
      'accessibility-interaction' => InteractionPage(
        key: key,
        catalog: catalog,
        page: page,
        client: client,
        onPage: _openPage,
      ),
      'accessibility-vision' => TextSizePage(
        key: key,
        catalog: catalog,
        page: page,
        client: client,
        onPage: _openPage,
      ),
      _ => null,
    };
  }

  Widget? _networkPage(SettingsPageSpec? page) {
    final controller = NetworkScope.maybeOf(context);
    if (page == null || controller == null) return null;
    return switch (page.id) {
      'network-status' => NetworkStatusPage(
        controller: controller,
        catalog: widget.catalog,
        page: page,
        onPage: _openPage,
      ),
      'wifi' => WifiPage(
        controller: controller,
        catalog: widget.catalog,
        page: page,
        onPage: _openPage,
      ),
      'known-networks' => KnownNetworksPage(controller: controller, page: page),
      'ethernet' => EthernetPage(controller: controller),
      'vpn' => VpnPage(controller: controller),
      'hotspot' => HotspotPage(controller: controller),
      _ => null,
    };
  }
}
