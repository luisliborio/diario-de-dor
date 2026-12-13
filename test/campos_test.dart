import 'dart:io';

import 'package:diario_de_dor/campos.dart';
import 'package:diario_de_dor/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cada campo tem um id único', () {
    final ids = campos.map((c) => c.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  test('todo campo do catálogo existe na tabela registros', () {
    final sql = Directory('supabase/migrations')
        .listSync()
        .whereType<File>()
        .map((f) => f.readAsStringSync())
        .join('\n');
    for (final c in campos) {
      expect(
        RegExp('\\n\\s+${c.id}\\s').hasMatch(sql),
        isTrue,
        reason: 'coluna ${c.id} não encontrada nas migrações',
      );
    }
  });

  test('contexto aceita os 12 contextos da planilha', () {
    final ctx = campos.singleWhere((c) => c.id == 'contexto');
    expect(ctx.tipo, TipoCampo.multipla);
    expect(ctx.opcoes, hasLength(12));
  });

  testWidgets('sem configuração, o app avisa em vez de quebrar', (t) async {
    await t.pumpWidget(const DiarioApp());
    expect(find.byType(ConfigFaltando), findsOneWidget);
  });
}
