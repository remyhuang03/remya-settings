import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_client/settings_contract.dart';
import 'package:remya_settings/features/search_index/presentation/search_index_page.dart';

class _Client extends SettingsClient {
  final folders = <Map<String, Object>>[
    {
      'entry': r'$HOME',
      'path': '/home/test',
      'recursive': true,
      'writable': true,
    },
  ];
  final writes = <List<Object>>[];

  @override
  Stream<SettingsChange> get changes => const Stream.empty();

  @override
  Future<Map<String, dynamic>> call(
    String method, [
    List<String> arguments = const [],
  ]) async {
    if (method == 'Set') {
      final [id, value] = arguments;
      final payload = jsonDecode(value) as Map<String, dynamic>;
      writes.add([id, payload]);
      if (id == 'search-index.add-folder') {
        folders.add({
          'entry': payload['path'] as String,
          'path': payload['path'] as String,
          'recursive': payload['recursive'] as bool,
          'writable': true,
        });
      } else {
        folders.removeWhere((folder) => folder['entry'] == payload['entry']);
      }
    }
    return {
      'available': true,
      'folders': List.of(folders),
      'can_add_single': true,
      'can_add_recursive': true,
    };
  }
}

void main() {
  testWidgets(
    'chooses a folder scope and removes only the selected index entry',
    (tester) async {
      final client = _Client();
      addTearDown(client.close);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SearchIndexPage(
              client: client,
              pickFolder: () async => '/home/test/Selected',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Includes subfolders'), findsOneWidget);

      await tester.tap(find.text('Add folder'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('This folder only'));
      await tester.pumpAndSettle();
      expect(find.text('/home/test/Selected'), findsOneWidget);

      final selected = find.byTooltip(
        'Remove /home/test/Selected from the index',
      );
      await tester.tap(
        find.descendant(of: selected, matching: find.byType(FilledButton)),
      );
      await tester.pumpAndSettle();
      expect(find.text('/home/test/Selected'), findsNothing);
      expect(find.text('/home/test'), findsOneWidget);
      expect(client.writes, [
        [
          'search-index.add-folder',
          {'path': '/home/test/Selected', 'recursive': false},
        ],
        [
          'search-index.remove-folder',
          {'entry': '/home/test/Selected', 'recursive': false},
        ],
      ]);
    },
  );
}
