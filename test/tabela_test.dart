import 'package:diario_de_dor/dados/registro.dart';
import 'package:diario_de_dor/telas/tabela.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> abrir(WidgetTester t, {String? desde, bool obs = true}) async {
    t.view.physicalSize = const Size(2000, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AbaDados(
            desde: desde,
            mostrarObs: obs,
            registros: [
              Registro(
                data: '2030-01-01',
                valores: {'dor_maxima': 3, 'obs': 'texto do dia'},
              ),
              Registro(
                data: '2030-01-02',
                valores: {'dor_maxima': 8, 'contratura': true},
              ),
              Registro(data: '2030-01-03', valores: {'dipirona_mg': 500}),
              Registro(data: '2030-01-04'),
            ],
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
  }

  testWidgets('mostra os dias preenchidos, do mais recente ao mais antigo', (
    t,
  ) async {
    await abrir(t);
    expect(find.text('04/01/30'), findsNothing); // dia vazio
    double y(String s) => t.getTopLeft(find.text(s)).dy;
    expect(y('03/01/30'), lessThan(y('02/01/30')));
    expect(y('02/01/30'), lessThan(y('01/01/30')));
    expect(find.text('500'), findsOneWidget);
    expect(find.byIcon(Icons.check), findsOneWidget);

    await t.tap(find.text('01/01/30'));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('Dor máxima do dia: 3'), findsOneWidget);
  });

  testWidgets('respeita o período e esconde as observações', (t) async {
    await abrir(t, desde: '2030-01-02', obs: false);
    expect(find.text('01/01/30'), findsNothing);
    expect(find.text('02/01/30'), findsOneWidget);
    expect(find.text('Obs.:'), findsNothing);
    await abrir(t, obs: false);
    expect(find.text('texto do dia'), findsNothing);
  });
}
