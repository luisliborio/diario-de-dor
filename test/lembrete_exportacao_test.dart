import 'package:diario_de_dor/dados/exportacao.dart';
import 'package:diario_de_dor/dados/importacao.dart';
import 'package:diario_de_dor/dados/registro.dart';
import 'package:diario_de_dor/lembrete.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('lembrete', () {
    test('pula hoje se o horário já passou e os dias registrados', () {
      final agora = DateTime(2026, 12, 14, 22, 0);
      final m = proximosLembretes(agora, 21 * 60, {'2026-12-16'}, dias: 4);
      expect(m, [DateTime(2026, 12, 15, 21), DateTime(2026, 12, 17, 21)]);
    });

    test('inclui hoje se ainda não passou e não foi registrado', () {
      final agora = DateTime(2026, 12, 14, 8, 30);
      final m = proximosLembretes(agora, 20 * 60 + 15, {}, dias: 2);
      expect(m.first, DateTime(2026, 12, 14, 20, 15));
      expect(m, hasLength(2));
    });

    test('não lembra hoje se hoje já foi registrado', () {
      final agora = DateTime(2026, 12, 14, 8);
      final m = proximosLembretes(agora, 21 * 60, {'2026-12-14'}, dias: 1);
      expect(m, isEmpty);
    });

    test('virada de mês', () {
      final m = proximosLembretes(
        DateTime(2026, 12, 31, 23),
        9 * 60,
        {},
        dias: 2,
      );
      expect(m, [DateTime(2027, 1, 1, 9)]);
    });
  });

  group('exportação', () {
    test('o CSV exportado volta igual pela importação', () {
      final dias = [
        Registro(
          data: '2026-12-02',
          valores: {
            'dor_maxima': 4,
            'dor_treino': null,
            'dipirona_mg': 1000,
            'sono_inadequado': true,
            'contexto': ['Viagem', 'Aula'],
            'obs': 'texto com, vírgula; ponto e "aspas"\nem duas linhas',
          },
        ),
        Registro(
          data: '2026-12-01',
          valores: {'dor_maxima': 7, 'dor_treino': 3, 'contratura': true},
        ),
        Registro(data: '2026-12-03', valores: {'obs': 'sem dor anotada'}),
      ];
      final csv = exportarCsv(dias);
      expect(csv.split('\r\n').first, startsWith('Data;Máxima do dia'));
      final lido = lerPlanilha(csv);
      expect(lido.problemas, isEmpty);
      expect(lido.registros.map((r) => r.data), [
        '2026-12-01',
        '2026-12-02',
        '2026-12-03',
      ]);
      final r = lido.registros[1];
      expect(r['dor_maxima'], 4);
      expect(r['dipirona_mg'], 1000);
      expect(r['sono_inadequado'], true);
      expect(r['contratura'], false);
      expect(r['contexto'], ['Viagem', 'Aula']);
      expect(r['obs'], 'texto com, vírgula; ponto e "aspas"\nem duas linhas');
      final semObs = exportarCsv(dias, comObs: false);
      expect(semObs, isNot(contains('Obs')));
      expect(semObs, isNot(contains('aspas')));
      expect(lerPlanilha(semObs).problemas, isEmpty);
      expect(lido.registros[0]['dor_treino'], 3);
    });

    test('nome do arquivo', () {
      expect(
        nomeDoArquivo(DateTime(2026, 12, 4)),
        'diario-de-dor-2026-12-04.csv',
      );
    });
  });
}
