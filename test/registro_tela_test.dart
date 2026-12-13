import 'package:diario_de_dor/dados/diario.dart';
import 'package:diario_de_dor/telas/registro.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sembast/sembast_memory.dart';

void main() {
  late Diario diario;
  final hoje = DateTime(2026, 12, 13, 10);

  Future<void> abrir(WidgetTester t) async {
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
        home: Scaffold(
          body: TelaRegistro(diario: diario, hoje: hoje),
        ),
      ),
    );
  }

  testWidgets('um toque registra a dor do dia', (t) async {
    await abrir(t);
    expect(find.text('Hoje'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('escala-dor_maxima-4')));
    await t.pump();
    expect(diario.dia('2026-12-13')['dor_maxima'], 4);
    expect(find.textContaining('· registrado'), findsOneWidget);
  });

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
    await t.tap(find.byKey(const ValueKey('escala-dor_maxima-6')));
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
