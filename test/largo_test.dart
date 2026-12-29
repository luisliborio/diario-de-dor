import 'package:diario_de_dor/dados/analises.dart';
import 'package:diario_de_dor/dados/diario.dart';
import 'package:diario_de_dor/dados/registro.dart';
import 'package:diario_de_dor/telas/casca.dart';
import 'package:diario_de_dor/telas/dashboard.dart';
import 'package:diario_de_dor/telas/registro.dart';
import 'package:diario_de_dor/tema.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';

import 'dashboard_test.dart' show exemplo;

const _olhar = bool.fromEnvironment('OLHAR');

void main() {
  late Diario diario;
  late Database db;

  Future<void> abrir(WidgetTester t, Size tamanho, {int aba = 0}) async {
    await t.runAsync(() async {
      db = await newDatabaseFactoryMemory().openDatabase('t');
      diario = Diario(db, null);
      await diario.carregar();
    });
    t.view.physicalSize = tamanho;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    addTearDown(() => t.pump(const Duration(seconds: 3)));
    await t.pumpWidget(
      MaterialApp(
        theme: tema(Brightness.light),
        home: MolduraDoApp(
          aba: aba,
          aoMudar: (_) {},
          child: aba == 0
              ? TelaRegistro(diario: diario, hoje: DateTime(2026, 12, 13, 10))
              : Dashboard(registros: exemplo(), parametros: const Parametros()),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('no computador: menu ao lado e o dia todo sem rolar', (t) async {
    await abrir(t, const Size(1366, 700));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    // Contexto e observação já abertos, em colunas diferentes.
    expect(find.text('Viagem'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(
      t.getTopLeft(find.text('Marcadores')).dx,
      greaterThan(t.getTopRight(find.text('Dipirona')).dx),
    );
    expect(t.getBottomLeft(find.byType(TextField)).dy, lessThan(700));
    if (_olhar) {
      await expectLater(
        find.byType(MolduraDoApp),
        matchesGoldenFile('/tmp/olhar/largo_registro.png'),
      );
    }
  });

  testWidgets('no celular continua o menu embaixo', (t) async {
    await abrir(t, const Size(412, 900));
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('setas mudam de dia, menos ao escrever', (t) async {
    await abrir(t, const Size(1366, 800));
    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await t.pump();
    expect(find.text('Ontem'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowRight); // não passa de hoje
    await t.pump();
    expect(find.text('Hoje'), findsOneWidget);

    await t.enterText(find.byType(TextField), 'abc');
    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await t.pump();
    expect(find.text('Hoje'), findsOneWidget);
    // Salva sozinho depois de uma pausa.
    await t.pump(const Duration(seconds: 2));
    expect(diario.dia('2026-12-13')['obs'], 'abc');
  });

  testWidgets('observação vinda do banco aparece e não é apagada', (t) async {
    await abrir(t, const Size(1366, 800));
    // Como a sincronização faz: o valor muda com a tela já aberta.
    await t.runAsync(
      () => diario.alterar('2026-12-13', 'obs', 'veio do celular'),
    );
    await t.pump();
    expect(find.text('veio do celular'), findsOneWidget);
    await t.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await t.pumpAndSettle();
    expect(diario.dia('2026-12-13')['obs'], 'veio do celular');
    expect(diario.dia('2026-12-12')['obs'], '');
  });

  for (final (i, nome) in [
    'Visão geral',
    'Últimos 30 dias',
    'Mensal',
    'Calendário',
    'Marcadores',
    'Remédios',
    'Dados',
  ].indexed) {
    testWidgets('dashboard largo: $nome', (t) async {
      await abrir(t, const Size(1440, 900), aba: 1);
      await t.tap(find.text(nome));
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
      if (_olhar) {
        await expectLater(
          find.byType(MolduraDoApp),
          matchesGoldenFile('/tmp/olhar/largo_$i.png'),
        );
      }
    });
  }

  test('apagar a cópia local não deixa registros', () async {
    final fabrica = newDatabaseFactoryMemory();
    final d = Diario(await fabrica.openDatabase('x'), null);
    await d.carregar();
    await d.alterar('2026-12-13', 'dor_maxima', 5);
    expect(d.pendentes, 1);
    await d.apagarLocal();
    final outro = Diario(await fabrica.openDatabase('x'), null);
    await outro.carregar();
    expect(outro.dias, <String, Registro>{});
  });
}
