import 'package:diario_de_dor/dados/analises.dart';
import 'package:diario_de_dor/dados/registro.dart';
import 'package:flutter_test/flutter_test.dart';

Registro dia(
  String data,
  int? dor, {
  int? treino,
  bool sono = false,
  bool pe = false,
  bool est = false,
  String obs = '',
  List<String> ctx = const [],
}) => Registro(
  data: data,
  valores: {
    'dor_maxima': dor,
    'dor_treino': treino,
    'sono_inadequado': sono,
    'muito_tempo_em_pe': pe,
    'estresse_alto': est,
    'obs': obs,
    'contexto': ctx,
  },
);

void main() {
  test('médias móveis contam dias de calendário e ignoram dias vazios', () {
    final s = serie([
      dia('2030-01-01', 2),
      dia('2030-01-02', 4),
      // 03 sem registro
      dia('2030-01-04', 6),
    ], const Parametros(janelaCurta: 2, janelaLonga: 3));
    expect(s.map((d) => d.dor), [2, 4, null, 6]);
    expect(s[1].mmCurta, 3.0);
    expect(s[3].mmCurta, 6.0); // janela de 2 dias: 03 (vazio) e 04
    expect(s[3].mmLonga, 5.0); // 02, 03, 04
    expect(s[3].desvio, 1.0);
    expect(s[1].dpLonga, closeTo(1.414, 0.001));
  });

  test('treino: média dos últimos N treinos e treinos por semana', () {
    final s = serie(
      [
        for (var i = 1; i <= 9; i++)
          dia('2030-01-0$i', 3, treino: i.isOdd ? i : null),
      ],
      const Parametros(
        treinosCurta: 2,
        treinosLonga: 4,
        densidadeDias: 4,
        janelaLonga: 8,
      ),
    );
    expect(s[2].treinoCurta, 2.0); // treinos 1 e 3
    expect(s[4].treinoLonga, isNull); // só 3 treinos até aqui
    expect(s[6].treinoLonga, 4.0); // 1,3,5,7
    expect(s[2].treinosSemanaCurta, isNull); // menos de 4 dias
    expect(s[3].treinosSemanaCurta, 2 * 7 / 4);
  });

  test('mudança de medicação pelo contexto ou por palavra na observação', () {
    final s = serie([
      dia('2030-01-01', 3, ctx: ['Mudança de medicação']),
      dia('2030-01-02', 3, obs: 'Troquei o Remédio X'),
      dia('2030-01-03', 3, obs: 'nada'),
    ], const Parametros(palavrasMedicacao: 'remédio x|outro'));
    expect(s.map((d) => d.mudancaMedicacao), [true, true, false]);
  });

  test('efeito dos marcadores: com menos sem, descontada a tendência', () {
    final regs = [
      for (var i = 0; i < 40; i++)
        dia(
          chaveDoDia(DateTime(2030, 1, 1 + i)),
          i % 4 == 0 ? 6 : 3,
          sono: i % 4 == 0,
          pe: i % 8 == 0,
        ),
    ];
    final a = analisarMarcadores(serie(regs));
    final sono = a.efeitos.first;
    expect(sono.dias, 10);
    expect(sono.mesmoDia!, greaterThan(2.5));
    expect(sono.icMesmoDia!.$1, lessThan(sono.mesmoDia!));
    expect(sono.diasSo, 5); // dias com sono e sem em pé
    expect(a.porQuantidade.map((l) => l.quantidade), [0, 1, 2]);
    expect(a.porQuantidade[0].dias, 30);
    expect(a.fator, greaterThanOrEqualTo(1));
  });
}
