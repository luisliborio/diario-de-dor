import 'dart:io';

import 'package:diario_de_dor/dados/diario.dart';
import 'package:diario_de_dor/telas/registro.dart';
import 'package:diario_de_dor/tema.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';

const _olhar = bool.fromEnvironment('OLHAR');

/// Centro do número [n] na barra da dor máxima.
Offset ponto(WidgetTester t, int n) {
  final r = t.getRect(find.byKey(const ValueKey('escala-dor_maxima')));
  return Offset(r.left + r.width * (n + 0.5) / 11, r.center.dy);
}

void main() {
  late Diario diario;
  final hoje = DateTime(2026, 12, 13, 10);

  Future<void> abrir(
    WidgetTester t, {
    Brightness brilho = Brightness.light,
  }) async {
    await t.runAsync(() async {
      final db = await newDatabaseFactoryMemory().openDatabase('t');
      diario = Diario(db, null);
      await diario.carregar();
    });
    t.view.physicalSize = const Size(412 * 3, 2400 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    addTearDown(() => t.pump(const Duration(seconds: 2)));
    await t.pumpWidget(
      MaterialApp(
        theme: tema(brilho),
        home: Scaffold(
          body: TelaRegistro(diario: diario, hoje: hoje),
        ),
      ),
    );
  }

  testWidgets('um toque registra a dor do dia', (t) async {
    await abrir(t);
    expect(find.text('Hoje'), findsOneWidget);
    await t.tapAt(ponto(t, 4));
    await t.pump();
    expect(diario.dia('2026-12-13')['dor_maxima'], 4);
    expect(find.textContaining('· registrado'), findsOneWidget);
  });

  testWidgets('arrastar mostra o número acima e só salva ao soltar', (t) async {
    await abrir(t);
    final popup = find.byKey(const ValueKey('popup'));
    final g = await t.startGesture(ponto(t, 2));
    await g.moveTo(ponto(t, 5));
    await g.moveTo(ponto(t, 7));
    await t.pump();
    expect(
      find.descendant(of: popup, matching: find.text('7')),
      findsOneWidget,
    );
    expect(t.getRect(popup).bottom, lessThan(ponto(t, 7).dy - 22));
    expect(diario.dia('2026-12-13')['dor_maxima'], isNull);
    // Passar da ponta fica no 10.
    await g.moveTo(ponto(t, 10) + const Offset(40, 0));
    await g.up();
    await t.pump();
    expect(popup, findsNothing);
    expect(diario.dia('2026-12-13')['dor_maxima'], 10);
  });

  testWidgets('rolar a tela sobre a barra não muda a nota', (t) async {
    await abrir(t);
    t.view.physicalSize = const Size(412 * 3, 500 * 3);
    await t.pump();
    final antes = ponto(t, 5).dy;
    await t.dragFrom(ponto(t, 5), const Offset(10, -120));
    await t.pump();
    expect(ponto(t, 5).dy, lessThan(antes));
    expect(diario.dia('2026-12-13')['dor_maxima'], isNull);
  });

  testWidgets('zero é diferente de não preenchido, e dá para limpar', (
    t,
  ) async {
    await abrir(t);
    final marca = find.byKey(const ValueKey('marca'));
    expect(marca, findsNothing);
    await t.tapAt(ponto(t, 0));
    await t.pump();
    expect(marca, findsOneWidget);
    expect(diario.dia('2026-12-13')['dor_maxima'], 0);
    await t.tap(find.text('limpar'));
    await t.pump();
    expect(marca, findsNothing);
    expect(diario.dia('2026-12-13')['dor_maxima'], isNull);
  });

  for (final brilho in Brightness.values) {
    testWidgets('imagens da barra: ${brilho.name}', skip: !_olhar, (t) async {
      await t.runAsync(() async {
        final f = FontLoader('Roboto')
          ..addFont(
            File(
              '/opt/sdk/flutter/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
            ).readAsBytes().then((b) => ByteData.sublistView(b)),
          );
        await f.load();
      });
      await abrir(t, brilho: brilho);
      t.view.physicalSize = const Size(412 * 3, 640 * 3);
      await t.pump();
      Future<void> foto(String n) => expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('/tmp/olhar/${brilho.name}_$n.png'),
      );
      await foto('1vazio');
      final g = await t.startGesture(ponto(t, 2));
      await g.moveTo(ponto(t, 5));
      await g.moveTo(ponto(t, 7));
      await t.pump();
      await foto('2arrasto');
      await g.up();
      await t.pump(const Duration(seconds: 3));
      await t.pumpAndSettle();
      await foto('3solto');
    });
  }

  testWidgets('marcadores e contexto aceitam várias escolhas', (t) async {
    await abrir(t);
    await t.tap(find.text('Sono inadequado'));
    await t.pump();
    await t.tap(find.text('Estresse alto'));
    await t.pump();
    await t.tap(find.text('Contexto do dia'));
    await t.pump();
    await t.tap(find.text('Viagem'));
    await t.pump();
    await t.tap(find.text('Aula'));
    await t.pump();
    final r = diario.dia('2026-12-13');
    expect(r['sono_inadequado'], isTrue);
    expect(r['estresse_alto'], isTrue);
    expect(r['contexto'], ['Viagem', 'Aula']);
  });

  testWidgets('voltar um dia edita ontem, não hoje', (t) async {
    await abrir(t);
    await t.tap(find.byTooltip('Dia anterior'));
    await t.pump();
    expect(find.text('Ontem'), findsOneWidget);
    await t.tapAt(ponto(t, 6));
    await t.pump();
    expect(diario.dia('2026-12-12')['dor_maxima'], 6);
    expect(diario.dia('2026-12-13')['dor_maxima'], isNull);
  });

  testWidgets('treino só pede a dor quando o interruptor está ligado', (
    t,
  ) async {
    await abrir(t);
    expect(find.text('Dor no treino'), findsNothing);
    await t.tap(find.text('Treinei hoje'));
    await t.pump();
    expect(find.text('Dor no treino'), findsOneWidget);
  });
}
