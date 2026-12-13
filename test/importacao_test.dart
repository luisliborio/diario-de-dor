import 'package:diario_de_dor/dados/importacao.dart';
import 'package:diario_de_dor/dados/registro.dart';
import 'package:flutter_test/flutter_test.dart';

// Dados inventados, no mesmo formato do CSV baixado da planilha.
const csvExemplo = '''﻿,Dor,,,,,,,,,,,,
Nov,Máxima do dia,Treino,Dipirona (mg),Sono inadequado,Muito tempo em pé,Estresse alto,Dia atípico,Contratura,Contexto,Ultracet,Diclofenaco,Dorflex,Obs.:
01/11/2030,5,,,FALSE,FALSE,FALSE,FALSE,FALSE,,FALSE,FALSE,FALSE,
02/11/2030,6,4,1000,TRUE,TRUE,FALSE,FALSE,FALSE,Viagem,FALSE,FALSE,FALSE,"texto, com vírgula"
03/11/2030,3,2,,FALSE,FALSE,TRUE,FALSE,FALSE,,TRUE,FALSE,FALSE,
04/11/2030,12,,,FALSE,FALSE,FALSE,FALSE,FALSE,,FALSE,FALSE,FALSE,
05/11/2030,,,,FALSE,FALSE,FALSE,FALSE,FALSE,,FALSE,FALSE,FALSE,
06/11/2030,,,,FALSE,FALSE,FALSE,FALSE,FALSE,,FALSE,FALSE,FALSE,
''';

void main() {
  test('lê o CSV da planilha', () {
    final l = lerPlanilha(csvExemplo);
    expect(l.registros.map((r) => r.data), [
      '2030-11-01',
      '2030-11-02',
      '2030-11-03',
    ]);
    expect(l.vazias, 2);
    expect(l.problemas, hasLength(1));
    expect(l.problemas.first, contains('04/11/2030'));

    final r = l.registros[1];
    expect(r['dor_maxima'], 6);
    expect(r['dor_treino'], 4);
    expect(r['dipirona_mg'], 1000);
    expect(r['sono_inadequado'], isTrue);
    expect(r['muito_tempo_em_pe'], isTrue);
    expect(r['contexto'], ['Viagem']);
    expect(r['obs'], 'texto, com vírgula');
    expect(r.origem, 'importacao');
    expect(l.registros.first['dor_treino'], isNull);
    expect(l.registros.first['dipirona_mg'], 0);
  });

  test('avisa quando o arquivo não é a aba certa', () {
    final l = lerPlanilha('a,b\n1,2\n');
    expect(l.registros, isEmpty);
    expect(l.problemas.single, contains('Máxima do dia'));
  });

  test('resumo mensal faz as mesmas contas da aba Mensal', () {
    final rs = [
      for (final (i, dor, treino, sono) in [
        (1, 5, null, false),
        (2, 6, 4, true),
        (3, 3, 2, false),
        (4, 2, null, false),
      ])
        Registro(data: '2030-11-0$i')
            .com('dor_maxima', dor)
            .com('dor_treino', treino)
            .com('sono_inadequado', sono),
      Registro(data: '2030-12-01').com('dor_maxima', 7),
      Registro(data: '2030-12-02'), // sem dor máxima: não conta
    ];
    final m = resumoMensal(rs);
    expect(m.map((x) => x.mes), ['2030-11', '2030-12']);
    expect(m[0].dias, 4);
    expect(m[0].media, 4.0);
    expect(m[0].dp, closeTo(1.826, 0.001)); // desvio amostral
    expect(m[0].minimo, 2);
    expect(m[0].maximo, 6);
    expect(m[0].dorTreino, 3.0);
    expect(m[0].treinos, 2);
    expect(m[0].pctSono, 0.25);
    expect(m[1].dias, 1);
    expect(m[1].dp, isNull);
  });
}
