import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:remya_client/remya_client.dart';
import 'package:remya_ui/remya_ui.dart';

class _FixedCore extends SettingsClient {
  _FixedCore(this.config);

  final FormatsConfig config;

  @override
  Stream<SettingsChange> get changes => const Stream.empty();

  @override
  Future<Map<String, dynamic>> call(
    String method, [
    List<String> arguments = const [],
  ]) async => config.toMap();

  @override
  Future<void> close() async {}
}

/// A `MaterialApp.builder` with formats that do not depend on the test
/// machine's locale.
Future<TransitionBuilder> fixedFormats([
  FormatsConfig config = const FormatsConfig(timeFormat: '24h'),
]) async {
  final controller = RemyaFormatsController(
    client: _FixedCore(config),
    locale: 'en_US',
  );
  addTearDown(controller.dispose);
  await controller.start();
  return (context, child) =>
      RemyaFormatsScope(controller: controller, child: child!);
}
