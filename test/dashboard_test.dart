import 'dart:math' as math;

import 'package:diario_de_dor/dados/analises.dart';
import 'package:diario_de_dor/dados/registro.dart';
import 'package:diario_de_dor/telas/dashboard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Dados inventados para desenhar o dashboard nos testes.
List<Registro> exemplo() {
  final rnd = math.Random(7);
  return [
    for (var i = 0; i < 200; i++)
      () {
        final sono = rnd.nextDouble() < .2,
            pe = rnd.nextDouble() < .25,
            est = rnd.nextDouble() < .1;
        final dor =
            (3 +
                    2 * math.sin(i / 20) +
                    (sono ? 1 : 0) +
                    (pe ? 1 : 0) +
                    rnd.nextInt(2))
                .round()
                .clamp(0, 10);
        return Registro(
          data: chaveDoDia(DateTime(2030, 1, 1 + i)),
          valores: {
            'dor_maxima': i % 17 == 5 ? null : dor,
            'dor_treino': rnd.nextDouble() < .4 ? (dor - 1).clamp(0, 10) : null,
            'sono_inadequado': sono,
            'muito_tempo_em_pe': pe,
            'estresse_alto': est,
            'dipirona_mg': [0, 0, 500, 1000, 2000][rnd.nextInt(5)],
            'ultracet': rnd.nextDouble() < .05,
            'contexto': i % 45 == 0 ? ['Mudança de medicação'] : <String>[],
          },
        );
      }(),
  ];
}

void main() {
  for (final (i, aba) in [
    'Visão geral',
    'Últimos 30 dias',
    'Mensal',
    'Calendário',
    'Marcadores',
    'Remédios',
    'Dados',
  ].indexed) {
    testWidgets('aba $aba desenha sem erro', (t) async {
      t.view.physicalSize = const Size(412 * 2, 1800 * 2);
      t.view.devicePixelRatio = 2;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Dashboard(
              registros: exemplo(),
              parametros: const Parametros(),
            ),
          ),
        ),
      );
      await t.ensureVisible(find.text(aba));
      await t.pumpAndSettle();
      await t.tap(find.text(aba));
      await t.pumpAndSettle();
      if (i == 0) await t.tap(find.text('Tudo'));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      // Para ver as imagens: flutter test --update-goldens --dart-define=OLHAR=true
      if (const bool.fromEnvironment('OLHAR')) {
        await expectLater(
          find.byType(Dashboard),
          matchesGoldenFile('/tmp/olhar/aba_$i.png'),
        );
      }
    });
  }

  testWidgets('sem registros mostra aviso', (t) async {
    await t.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Dashboard(registros: [], parametros: Parametros()),
        ),
      ),
    );
    expect(find.textContaining('Ainda não há registros'), findsOneWidget);
  });
}
