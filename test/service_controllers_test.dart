import 'package:remya_ui/remya_ui.dart';

import 'dart:io';

import 'package:remya_settings/features/integration/settings_scheduler.dart';
import 'package:remya_settings/features/settings/application/feature_options_controller.dart';

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_settings/features/date_time/presentation/date_time_settings.dart';
import 'package:remya_settings/features/integration/service_controllers.dart';
import 'package:remya_settings/features/date_time/application/date_time_controller.dart';
import 'package:remya_settings/features/applications/application/applications_controller.dart';
import 'package:remya_settings/features/default_apps/application/default_apps_controller.dart';
import 'package:remya_client/remya_client.dart';

class FakeService extends SettingsClient {
  final calls = <(String, List<String>)>[];
  Completer<void>? gate;
  Completer<void>? readGate;
  bool fail = false;
  bool ntp = false;
  Map<String, Object?> saved = {'timezone': 'UTC'};
  bool conflict = false;
  @override
  Future<Map<String, dynamic>> call(
    String method, [
    List<String> arguments = const [],
  ]) async {
    calls.add((method, arguments));
    if (method == 'Set') {
      await gate?.future;
      if (fail) throw StateError('Write failed');
    }
    if (arguments.firstOrNull == 'timezones') {
      return {
        'options': ['UTC'],
        'labels': {'UTC': 'UTC (GMT+00:00)'},
      };
    }
    final reply = {
      'unix_micros': '1793408409410434',
      'local_time': '2026-10-31T09:00:09',
      'timezone': 'UTC',
      'ntp': ntp,
      'ntp_synchronized': ntp,
      'time_servers': <String>[],
      'active_time_server': '',
      'sync_error': null,
      'saved_timezone': 'UTC',
      'saved': saved,
      'conflict': conflict,
    };
    if (method == 'Get') await readGate?.future;
    return reply;
  }
}

void main() {
  group('AppImagesController', () {
    Map<String, dynamic> state({Object? job, Object? available}) => {
      'apps': [
        {
          'id': 'A.AppImage',
          'name': 'A',
          'path': '/h/A.AppImage',
          'size': 1,
          'integrated': true,
          'source': 'https://github.com/o/r',
          'source_origin': 'custom',
          'updates': true,
          'checked': false,
          'job': job,
          'available': available,
        },
      ],
      'installing': <String>[],
      'directory': '/h',
      'auto_check': true,
      'auto_update': false,
      'last_check': 0,
      'error': null,
    };
    test(
      'live progress replaces state and rejected writes stay visible',
      () async {
        final writes = <String>[];
        final controller = AppImagesController(
          read: () async => state(),
          write: (id, value) async {
            writes.add('$id=$value');
            if (id.endsWith('cancel')) throw StateError('refused');
            return {};
          },
          setSource: (_, _, _) async => throw StateError('bad source'),
          setReleaseFilter: (_, _, _) async => {},
        );
        addTearDown(controller.dispose);
        controller.apply(
          state(job: {'status': 'downloading', 'bytes': 5, 'total': 10}),
        );
        expect(controller.busy, isTrue);
        expect(controller.apps.single.job!['bytes'], 5);
        controller.apply(state(available: {'version': '2', 'size': 3}));
        expect(controller.updatable.single.id, 'A.AppImage');
        expect(await controller.run('appimages.update', 'A.AppImage'), isTrue);
        expect(writes.single, 'appimages.update=A.AppImage');
        expect(await controller.run('appimages.cancel', 'A.AppImage'), isFalse);
        expect(controller.errorMessage, contains('refused'));
        expect(
          await controller.saveSource(controller.apps.single, 'x', true),
          isFalse,
        );
        expect(controller.errorMessage, contains('bad source'));
      },
    );
  });
  test(
    'failed app operations retain fresh state and unresolved conflicts',
    () async {
      final snapshot = <String, dynamic>{
        'initialized': true,
        'writable': true,
        'conflict': true,
        'saved': {'application/pdf': 'saved.desktop'},
        'system': {'application/pdf': 'system.desktop'},
        'groups': <Object>[],
      };
      final defaults = DefaultAppsController(
        read: () async => snapshot,
        applications: (_) async => {'applications': []},
        searchTypes: (_) async => {'types': []},
        write: (_, _, _) async => throw StateError('write denied'),
        reset: () async => snapshot,
        resolve: (_) async => snapshot,
      );
      addTearDown(defaults.dispose);
      await defaults.set('defaults.pdf', 'new.desktop', []);
      expect(defaults.errorMessage, contains('write denied'));
      expect(defaults.system, snapshot['system']);
      expect(defaults.hasConflict, isTrue);
      expect(defaults.canChange, isFalse);
      expect(defaults.isBusy, isFalse);

      final manual = {
        'id': 'manual.desktop',
        'name': 'Manual application',
        'uninstallable': false,
      };
      final installed = ApplicationsController(
        readExternalTools: (_) async => {'tools': []},
        openExternalTool: (_) async => {},
        read: () async => {
          'applications': [manual],
          'warnings': [],
        },
        remove: (_, _) async => throw StateError('package is required'),
      );
      addTearDown(installed.dispose);
      await installed.uninstall(
        InstalledApplication({
          'id': 'native.desktop',
          'name': 'Native application',
          'token': '1.0',
          'uninstallable': true,
        }),
      );
      expect(installed.errorMessage, contains('package is required'));
      expect(installed.applications.single.id, 'manual.desktop');
      expect(installed.applications.single.canUninstall, isFalse);
      expect(installed.isBusy, isFalse);
    },
  );
  test(
    'the theme contract carries a seed without changing the theme schema',
    () {
      final config = ThemeConfig.fromMap({
        'version': 1,
        'theme': {'style_variant': 'vibrant', 'theme_mode': 'dark'},
      });
      expect(config.seedColor, isNull);
      expect(
        (config.toMap()['theme'] as Map).keys,
        isNot(contains('seed_color')),
      );
      final seeded = config.withSeed('#123456');
      expect(
        (seeded.toMap()['theme'] as Map).keys,
        isNot(contains('seed_color')),
      );
      expect(seeded.toJson(), contains('#123456'));
      expect(RemyaTheme.fromConfig(seeded).seedColor, const Color(0xFF123456));
      expect(RemyaTheme.fromConfig(config).seedColor, RemyaTheme.defaultSeed);
      expect(ThemeConfig.seedFromAccent({'color': '#ABCDEF'}), '#ABCDEF');
      expect(ThemeConfig.seedFromAccent({'color': 'red'}), isNull);
      expect(
        ThemeConfig.seedFromAccentFile(
          'version = 1\nsource = "custom"\ncolor = "#010203"\n',
        ),
        '#010203',
      );
    },
  );
  test(
    'GUI delegates writes and conflict operations without local persistence',
    () async {
      final service = FakeService();
      final controller = ServiceDateTimeController(service);
      addTearDown(controller.dispose);
      addTearDown(service.close);
      await controller.reload();
      await controller.setTimezone('UTC');
      expect(service.calls.where((call) => call.$1 == 'Set').single.$2, [
        timezoneSettingId,
        'UTC',
      ]);
      await controller.useSystemConfiguration();
      expect(service.calls.where((call) => call.$1 == 'Resolve').single.$2, [
        'date-time',
        'system',
      ]);
    },
  );
  test('date/time conflicts describe changed preferences rather than the unchanged timezone', () async {
    final service = FakeService()
      ..saved = {'timezone': 'UTC', 'ntp': true, 'time_servers': <String>[]}
      ..conflict = true;
    final controller = ServiceDateTimeController(service);
    addTearDown(controller.dispose);
    addTearDown(service.close);
    await controller.reload();
    expect(
      controller.conflictSummary,
      'Automatic time\nSystem: Off\nSettings: On',
    );
    service.saved = {
      'timezone': 'Asia/Taipei',
      'ntp': true,
      'time_servers': ['time.example.org'],
    };
    await controller.reload();
    expect(
      controller.conflictSummary,
      contains('Time zone\nSystem: UTC\nSettings: Asia/Taipei'),
    );
    expect(
      controller.conflictSummary,
      contains('Automatic time\nSystem: Off\nSettings: On'),
    );
    expect(
      controller.conflictSummary,
      contains('Time servers\nSystem: Automatic\nSettings: time.example.org'),
    );
    service.conflict = false;
    await controller.reload();
    expect(controller.conflictSummary, isEmpty);
  });
  test(
    'manual time hides immediately while automatic-time write is pending',
    () async {
      final service = FakeService();
      final controller = ServiceDateTimeController(service);
      addTearDown(controller.dispose);
      addTearDown(service.close);
      await controller.reload();
      service.gate = Completer<void>();
      final pending = controller.setAutomaticTime(true);
      expect(controller.hideManualTime, isTrue);
      expect(controller.isBusy, isTrue);
      service.gate!.complete();
      await pending;
      expect(controller.isBusy, isFalse);
    },
  );
  test('retry repeats the failed write rather than only refreshing', () async {
    final service = FakeService();
    final controller = ServiceDateTimeController(service);
    addTearDown(controller.dispose);
    addTearDown(service.close);
    await controller.reload();
    service.fail = true;
    await expectLater(controller.setTimezone('UTC'), throwsStateError);
    service.fail = false;
    await controller.retry();
    final writes = service.calls.where((call) => call.$1 == 'Set').toList();
    expect(writes.length, 2);
    expect(writes.first.$1, writes.last.$1);
    expect(writes.first.$2, writes.last.$2);
    expect(controller.errorMessage, isNull);
  });

  test('a delayed date/time read cannot revert a successful write', () async {
    final service = FakeService();
    addTearDown(service.close);
    final controller = ServiceDateTimeController(service);
    addTearDown(controller.dispose);
    await controller.reload();
    final gate = service.readGate = Completer<void>();
    final stale = controller.reload();
    service.ntp = true;
    await controller.setAutomaticTime(true);
    gate.complete();
    await stale;
    expect(controller.state?.ntp, isTrue);
  });

  test(
    'feature writes invalidate older reads and reread queued signals',
    () async {
      final client = _FeatureClient();
      addTearDown(client.close);
      final controller = FeatureOptionsController(client);
      addTearDown(controller.dispose);
      final pending = controller.reload();
      await client.readStarted.future;
      await controller.set('mouse.primary-button', true);
      client.readGate.complete();
      await pending;
      expect(client.reads, 2);
      expect(controller.option('mouse.primary-button'), isTrue);
    },
  );

  testWidgets('writes and refreshes preserve dropdown state, focus and draft', (
    tester,
  ) async {
    final service = FakeService();
    final controller = ServiceDateTimeController(service);
    addTearDown(controller.dispose);
    addTearDown(service.close);
    await controller.reload();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DateTimeScope(
            controller: controller,
            child: const Column(
              children: [
                DateTimeSettingControl(timezoneSettingId),
                DateTimeSettingControl(automaticTimeSettingId),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final zone = find.descendant(
      of: find.byKey(const ValueKey('timezone-combobox')),
      matching: find.byType(FilledButton),
    );
    final zoneState = tester.state(zone);
    await tester.tap(zone);
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('timezone-search'));
    await tester.enterText(field, 'draft');
    await tester.pumpAndSettle();
    final editable = find.descendant(
      of: field,
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
    service.gate = Completer<void>();
    final pending = controller.setTimeServers(['pool.ntp.org']);
    await tester.pump();
    expect(identical(tester.state(zone), zoneState), isTrue);
    expect(tester.widget<ButtonStyleButton>(zone).onPressed, isNull);
    expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNotNull);
    await controller.reload();
    await tester.pump();
    expect(controller.isBusy, isTrue);
    expect(tester.widget<EditableText>(editable).controller.text, 'draft');
    service.gate!.complete();
    await pending;
    await tester.pumpAndSettle();
    expect(identical(tester.state(zone), zoneState), isTrue);
    expect(tester.widget<EditableText>(editable).focusNode.hasFocus, isTrue);
    expect(tester.widget<EditableText>(editable).controller.text, 'draft');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('missing debug build reports the build command instead of using release config', () async {
    await expectLater(
      openRemyaSettings(debugExecutable: File('/nonexistent/remya_settings')),
      throwsA(
        isA<FileSystemException>().having(
          (error) => error.message,
          'build guidance',
          contains('fvm flutter build linux --debug'),
        ),
      ),
    );
  });

  test('runs independent checks concurrently, coalesces rounds and isolates failure', () async {
    final gate = Completer<void>();
    var first = 0;
    var second = 0;
    final scheduler = SettingsScheduler([
      () async {
        first++;
        await gate.future;
        throw StateError('one backend failed');
      },
      () async {
        second++;
        await gate.future;
      },
    ]);
    final round = scheduler.refresh();
    expect(identical(round, scheduler.refresh()), isTrue);
    expect(first, 1);
    expect(second, 1);
    gate.complete();
    await round;
    await scheduler.refresh();
    expect(first, 2);
    expect(second, 2);
    scheduler.dispose();
    await scheduler.refresh();
    expect(first, 2);
  });

  test(
    'service snapshots and signals use the same validated theme contract',
    () async {
      final client = _Client();
      addTearDown(client.close);
      final preferences = SettingsThemeController.service(client: client);
      await preferences.start();
      expect(preferences.error, isNull);
      expect(preferences.theme.mode, ThemeMode.dark);
      expect(preferences.theme.styleVariant, DynamicSchemeVariant.neutral);
      client.current = const ThemeConfig(styleVariant: 'vibrant').toMap();
      client.events.add((topic: 'theme', value: client.current));
      await pumpEventQueue();
      expect(preferences.theme.mode, ThemeMode.light);
      expect(preferences.theme.styleVariant, DynamicSchemeVariant.vibrant);
      final valid = preferences.theme;
      client.events.add((topic: 'theme', value: {'version': 999}));
      expect(preferences.error, isNotNull);
      expect(preferences.theme, same(valid));
      await preferences.reload();
      expect(preferences.error, isNull);
      client.failure = StateError('Service unavailable');
      await preferences.reload();
      expect(preferences.error, isNotNull);
      expect(preferences.theme.styleVariant, DynamicSchemeVariant.vibrant);
      client.failure = null;
      await preferences.reload();
      expect(preferences.error, isNull);
      preferences.dispose();
      expect(client.closed, isFalse);
    },
  );
}

class _FeatureClient extends SettingsClient {
  final _events = StreamController<SettingsChange>.broadcast(sync: true);
  final readStarted = Completer<void>();
  final readGate = Completer<void>();
  int reads = 0;
  bool value = false;

  @override
  Stream<SettingsChange> get changes => _events.stream;

  Map<String, dynamic> get reply => {
    'options': {'mouse.primary-button': value},
  };

  @override
  Future<Map<String, dynamic>> call(
    String method, [
    List<String> arguments = const [],
  ]) async {
    if (method == 'Set') {
      _events.add((topic: 'input', value: reply));
      value = true;
      return reply;
    }
    final snapshot = reply;
    if (++reads == 1) {
      readStarted.complete();
      await readGate.future;
    }
    return snapshot;
  }

  @override
  Future<void> close() async {
    await _events.close();
    await super.close();
  }
}

class _Client extends SettingsClient {
  final events = StreamController<SettingsChange>.broadcast(sync: true);
  Map<String, dynamic> current = const ThemeConfig(
    styleVariant: 'neutral',
    mode: 'dark',
  ).toMap();
  Object? failure;
  bool closed = false;

  @override
  Stream<SettingsChange> get changes => events.stream;

  @override
  Future<Map<String, dynamic>> call(
    String method, [
    List<String> arguments = const [],
  ]) async {
    if (failure case final error?) throw error;
    if (arguments.singleOrNull == 'typography') {
      return const TypographyConfig().toMap();
    }
    return current;
  }

  @override
  Future<void> close() async {
    closed = true;
    await events.close();
    await super.close();
  }
}
