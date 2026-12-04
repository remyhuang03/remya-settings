import 'features/storage/application/storage_controller.dart';
import 'features/camera/application/camera_controller.dart';
import 'features/updates/application/updates_controller.dart';
import 'features/sound/application/sound_controller.dart';

import 'package:remya_ui/settings_ui.dart' show RemyaAccountController;

import 'features/bluetooth/application/bluetooth_controller.dart';
import 'features/applications/application/applications_controller.dart';
import 'features/default_apps/application/default_apps_controller.dart';
import 'features/startup/application/startup_controller.dart';
import 'features/network/application/network_controller.dart';
import 'features/system_information/application/hostname_controller.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart';

import 'features/background/application/background_controller.dart';
import 'features/display/application/display_controller.dart';
import 'features/fonts/application/fonts_controller.dart';
import 'features/integration/settings_scheduler.dart';
import 'features/night_light/application/night_light_controller.dart';
import 'app.dart';
import 'features/appearance/application/appearance_controller.dart';
import 'features/integration/service_controllers.dart';

import 'package:remya_client/remya_client.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      "Remy'a Settings",
    ], await rootBundle.loadString('LICENSE'));
    yield LicenseEntryWithLineBreaks([
      'Rust backend dependencies',
    ], await rootBundle.loadString('assets/licenses/rust-dependencies.txt'));
  });
  final client = SettingsClient();
  final appearance = AppearanceController(client);
  final dateTime = ServiceDateTimeController(client);
  final display = DisplayController(ServiceDisplayBackend(client));
  final nightLight = NightLightController(
    read: () => client.call('Get', ['night-light']),
    write: (id, value) => client.call('Set', [id, value]),
    resolve: (source) => client.call('Resolve', ['night-light', source]),
  );
  final hostname = HostnameController(
    read: client.readHostname,
    renameName: client.renameHostname,
    resolve: client.resolveHostname,
  );
  final background = BackgroundController(
    read: () => client.call('Get', ['background']),
    write: (id, value) => client.call('Set', [id, value]),
    resolve: (source) => client.call('Resolve', ['background', source]),
  );
  final fonts = FontsController(
    read: () => client.call('Get', ['fonts']),
    write: (id, value) => client.call('Set', [id, value]),
  );
  final defaultApps = DefaultAppsController(
    read: client.readDefaultApps,
    applications: client.searchDefaultApplications,
    searchTypes: client.searchDefaultTypes,
    write: (id, app, types) =>
        client.setDefaultApplication(id, app, types: types),
    reset: client.resetDefaultApplications,
    resolve: client.resolveDefaultApps,
  );
  final startup = StartupController(
    read: client.readStartup,
    candidates: client.startupCandidates,
    write: client.changeStartup,
    resolve: client.resolveStartup,
  );
  final appImages = AppImagesController(
    read: client.readAppImages,
    write: (id, value) => client.call('Set', [id, value]),
    setSource: client.setAppImageSource,
    setReleaseFilter: client.setAppImageReleaseFilter,
  );
  final applications = ApplicationsController(
    read: client.readInstalledApplications,
    remove: client.uninstallApplication,
    readExternalTools: client.readExternalTools,
    openExternalTool: client.openExternalTool,
    appImages: appImages,
  );
  final bluetooth = BluetoothController(
    read: client.readBluetooth,
    write: (id, value) => client.call('Set', [id, value]),
  );
  final network = NetworkController(
    read: client.readNetwork,
    write: (id, value) => client.call('Set', [id, value]),
    resolve: client.resolveNetwork,
    readTraffic: client.readNetworkTraffic,
  );
  final account = RemyaAccountController.service(client: client);
  final cameras = CameraController(
    read: client.readCameras,
    write: client.changeCamera,
    resolve: client.resolveCamera,
  );
  final sound = SoundController(read: client.readSound, write: client.setSound);
  final updates = UpdatesController(
    read: client.readUpdates,
    write: (id, value) => client.call('Set', [id, value]),
  );
  final storage = StorageController(
    readStorage: client.readStorage,
    readCleanup: client.readCleanup,
    write: (id, value) => client.call('Set', [id, value]),
  );
  final navigation = ValueNotifier<String?>(null);
  void openPage(String page) {
    if (navigation.value == page) navigation.value = null;
    navigation.value = page;
  }

  const navigationChannel = MethodChannel('top.remya.navigation');
  navigationChannel.setMethodCallHandler((call) async {
    if (call.method != 'openPage') throw MissingPluginException();
    openPage(call.arguments as String);
  });
  final scheduler = SettingsScheduler([
    appearance.reload,
    dateTime.reload,
    display.reload,
    nightLight.reload,
    hostname.reload,
    background.reload,
    network.reload,
    bluetooth.reload,
    sound.reload,
    cameras.reload,
    updates.reload,
  ]);
  // The native window appears on the first frame, so load its complete theme first.
  await appearance.start();
  runApp(
    RemyaSettingsApp(
      account: account,
      appearance: appearance,
      client: client,
      dateTime: dateTime,
      display: display,
      nightLight: nightLight,
      hostname: hostname,
      background: background,
      fonts: fonts,
      defaultApps: defaultApps,
      startup: startup,
      storage: storage,
      applications: applications,
      network: network,
      bluetooth: bluetooth,
      sound: sound,
      cameras: cameras,
      updates: updates,
      navigation: navigation,
      scheduler: scheduler,
      systemInformation: client.readSystemInformation,
    ),
  );
  client.changes.listen((change) {
    switch (change.topic) {
      case 'navigation':
        openPage(change.value['page'] as String);
        const MethodChannel('top.remya.paths').invokeMethod<void>('show');
      case 'appearance':
        appearance.apply(change.value);
      case 'background':
        background.apply(change.value);
      case 'installed-apps':
        applications.reload();
        defaultApps.reload();
      case 'appimages':
        appImages.apply(change.value);
        applications.reload();
        defaultApps.reload();
      case 'startup':
        startup.reload();
      case 'storage' || 'cleanup':
        storage.apply(change.topic, change.value);
      case 'default-apps':
        defaultApps.reload();
      case 'fonts':
        fonts.reload();
      case 'bluetooth':
        bluetooth.apply(change.value);
      case 'updates':
        updates.apply(change.value);
      case 'cameras':
        cameras.apply(change.value);
      case 'sound':
        sound.apply(change.value);
      case 'network':
        network.apply(change.value);
      case 'date-time':
        dateTime.reload();
      case 'hostname':
        hostname.reload();
      case 'display':
        display.reload();
      case 'night-light':
        nightLight.apply(change.value);
    }
  });
  client.serviceAvailableChanges.listen((available) {
    if (available) updates.reconnect();
  }, onError: (Object error) => debugPrint('Core availability: $error'));
  final page = await navigationChannel.invokeMethod<String>('initialPage');
  navigation.value ??= page ?? 'home';
  await Future.wait([
    scheduler.refresh(),
    defaultApps.reload(),
    startup.reload(),
  ]);
}
