import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_settings/features/text_size/presentation/text_size_page.dart';
import 'package:remya_client/settings_contract.dart';
import 'package:remya_ui/settings_ui.dart';

import 'input_test.dart' show catalog, pump;

class _Client extends SettingsClient {
  _Client(this.state, {this.orca = false});
  Map<String, dynamic> state;
  final bool orca;
  final desktop = <String, dynamic>{
    'options': <String, dynamic>{
      'magnifier.zoom-factor': 1.0,
      'magnifier.zoom-detached-camera': true,
      'magnifier.zoom-rigid': false,
      'magnifier.zoom-disable-aa': false,
    },
  };
  final calls = <List<String>>[];

  @override
  Stream<SettingsChange> get changes => const Stream.empty();

  @override
  Future<Map<String, dynamic>> call(
    String method, [
    List<String> arguments = const [],
  ]) async {
    calls.add([method, ...arguments]);
    if (arguments.first == 'external-tools:accessibility') {
      return {
        'tools': [
          if (orca) {'id': 'accessibility-more.orca'},
        ],
      };
    }
    if (arguments.first == 'accessibility-more.orca') return {};
    if (arguments.first == 'desktop') return desktop;
    if (method == 'Set' && arguments.first.startsWith('magnifier.')) {
      (desktop['options'] as Map)[arguments[0]] = jsonDecode(arguments[1]);
      return desktop;
    }
    if (method == 'Set') {
      state = {
        ...state,
        'options': {arguments[0]: jsonDecode(arguments[1])},
      };
    }
    return state;
  }
}

Map<String, dynamic> _state(double saved, [double? system]) => {
  'options': {textScaleId: saved},
  'saved': {textScaleId: saved},
  'system': {textScaleId: system ?? saved},
  'conflict': system != null,
  'conflicts': [if (system != null) textScaleId],
};

Widget _page(SettingsClient client) => TextSizePage(
  catalog: catalog,
  page: catalog.page('accessibility-vision'),
  client: client,
  onPage: (_) {},
);

double _sampleSize(WidgetTester tester) => tester
    .widget<Text>(find.byKey(const ValueKey('text-size-sample')))
    .style!
    .fontSize!;

void main() {
  testWidgets('the sample follows the slider and release writes a 5 % step', (
    tester,
  ) async {
    final client = _Client(_state(1));
    await pump(tester, _page(client));
    final base = _sampleSize(tester);
    final slider = tester.widget<Slider>(
      find.descendant(
        of: find.byKey(const ValueKey('$textScaleId-slider')),
        matching: find.byType(Slider),
      ),
    );
    expect(slider.divisions, 50);
    slider.onChanged!(1.5);
    await tester.pump();
    expect(_sampleSize(tester), base * 1.5);
    expect(find.text('Preview at 150%'), findsOneWidget);
    slider.onChangeEnd!(1.1500000000000001);
    await tester.pumpAndSettle();
    expect(client.calls.last, ['Set', textScaleId, '1.15']);
    expect(find.text('115%'), findsOneWidget);
  });

  testWidgets('a conflict names both sizes and blocks the slider', (
    tester,
  ) async {
    await pump(tester, _page(_Client(_state(1.25, 2))));
    expect(find.text('Text size: system 200%, Settings 125%'), findsOneWidget);
    final slider = tester.widget<Slider>(
      find.descendant(
        of: find.byKey(const ValueKey('$textScaleId-slider')),
        matching: find.byType(Slider),
      ),
    );
    expect(slider.onChanged, isNull);
  });

  testWidgets('zoom works by keyboard and its options follow the saved level', (
    tester,
  ) async {
    final client = _Client(_state(1));
    await pump(tester, _page(client));
    tester.view.physicalSize = const Size(340, 2000);
    await tester.pumpAndSettle();
    final options = find.text('Advanced');
    expect(options, findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(client.calls.last, ['Set', 'magnifier.zoom-factor', '1.25']);
    expect(options, findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pumpAndSettle();
    expect(client.calls.last, ['Set', 'magnifier.zoom-factor', '1.0']);
    expect(options, findsNothing);
  });

  testWidgets('Orca preferences reflect whether the external tool exists', (
    tester,
  ) async {
    await pump(tester, _page(_Client(_state(1))));
    final action = find.widgetWithText(SettingsButton, 'Open preferences');
    expect(tester.widget<SettingsButton>(action).onPressed, isNull);
    expect(find.text('Orca is not installed.'), findsOneWidget);

    final client = _Client(_state(1), orca: true);
    await tester.pumpWidget(const SizedBox.shrink());
    await pump(tester, _page(client));
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(client.calls.last, ['Set', 'accessibility-more.orca', 'open']);
  });
}
