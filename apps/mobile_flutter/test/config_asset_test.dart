import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('la configuración entregada no habilita registro con política de prueba', () {
    final config = jsonDecode(File('assets/config.json').readAsStringSync())
        as Map<String, dynamic>;
    expect(config['politica'], isNull);
  });
}
