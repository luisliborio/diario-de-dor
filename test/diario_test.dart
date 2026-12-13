import 'package:diario_de_dor/dados/diario.dart';
import 'package:diario_de_dor/dados/registro.dart';
import 'package:diario_de_dor/dados/remoto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sembast/sembast_memory.dart';

/// Banco online falso, guardado em memória.
class RemotoFalso implements Remoto {
  final linhas = <String, Map<String, Object?>>{};
  Map<String, dynamic>? ajustes;

  @override
  Future<Map<String, dynamic>?> buscarAjustes() async => ajustes;

  @override
  Future<void> salvarAjustes(Map<String, Object?> valores) async =>
      ajustes = {...?ajustes, ...valores};
  bool offline = false;

  @override
  Future<void> enviar(List<Map<String, Object?>> novas) async {
    if (offline) throw Exception('sem rede');
    for (final l in novas) {
      linhas[l['data'] as String] = Map.of(l);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> buscarDesde(DateTime? desde) async {
    if (offline) throw Exception('sem rede');
    return [
      for (final l in linhas.values)
        if (desde == null ||
            DateTime.parse(l['atualizado_em'] as String).isAfter(desde))
          Map<String, dynamic>.of(l),
    ];
  }
}

Future<Diario> novo(RemotoFalso remoto, [String nome = 'a']) async {
  final db = await newDatabaseFactoryMemory().openDatabase(nome);
  final d = Diario(db, remoto, espera: const Duration(milliseconds: 1));
  await d.carregar();
  return d;
}

void main() {
  test(
    'alteração fica salva no aparelho e marcada como pendente sem rede',
    () async {
      final remoto = RemotoFalso()..offline = true;
      final d = await novo(remoto);
      await d.alterar('2026-12-13', 'dor_maxima', 4);
      await d.sincronizar();
      expect(d.dia('2026-12-13')['dor_maxima'], 4);
      expect(d.dia('2026-12-13').pendente, isTrue);
      expect(d.estado, EstadoSync.semConexao);
      expect(remoto.linhas, isEmpty);
    },
  );

  test('quando a rede volta, envia o pendente', () async {
    final remoto = RemotoFalso()..offline = true;
    final d = await novo(remoto);
    await d.alterar('2026-12-13', 'contexto', ['Viagem', 'Aula']);
    await d.sincronizar();
    remoto.offline = false;
    await d.sincronizar();
    expect(remoto.linhas['2026-12-13']!['contexto'], ['Viagem', 'Aula']);
    expect(d.dia('2026-12-13').pendente, isFalse);
    expect(d.estado, EstadoSync.sincronizado);
  });

  test('traz do banco o que foi registrado em outro aparelho', () async {
    final remoto = RemotoFalso();
    final outro = await novo(remoto, 'b');
    await outro.alterar('2026-12-10', 'dor_maxima', 7);
    await outro.sincronizar();

    final d = await novo(remoto);
    await d.sincronizar();
    expect(d.dia('2026-12-10')['dor_maxima'], 7);
    expect(d.dia('2026-12-10').registrado, isTrue);
  });

  test('em conflito, vale a edição mais recente', () async {
    final remoto = RemotoFalso();
    final d = await novo(remoto);
    await d.alterar('2026-12-11', 'dor_maxima', 2);
    await d.sincronizar();

    // Outro aparelho grava depois um valor diferente.
    remoto.linhas['2026-12-11'] = Registro(data: '2026-12-11')
        .com(
          'dor_maxima',
          9,
          agora: DateTime.now().add(const Duration(minutes: 1)),
        )
        .paraBanco();
    await d.sincronizar();
    expect(d.dia('2026-12-11')['dor_maxima'], 9);
  });

  test('registro converte para o banco e volta igual', () {
    final r = Registro(data: '2026-12-01')
        .com('dor_maxima', 5)
        .com('sono_inadequado', true)
        .com('contexto', ['Doença'])
        .com('obs', 'teste');
    final volta = Registro.doBanco(Map<String, dynamic>.from(r.paraBanco()));
    expect(volta.valores, r.valores);
    expect(volta.atualizadoEm, r.atualizadoEm);
  });

  test('importação não substitui dias já registrados no app', () async {
    final remoto = RemotoFalso();
    final d = await novo(remoto);
    await d.alterar('2026-12-12', 'dor_maxima', 3);
    final planilha = [
      Registro(
        data: '2026-12-11',
        valores: {'dor_maxima': 7},
        origem: 'importacao',
      ),
      Registro(
        data: '2026-12-12',
        valores: {'dor_maxima': 9},
        origem: 'importacao',
      ),
    ];
    expect(d.jaNoApp(planilha), 1);
    expect(await d.importar(planilha), 1);
    expect(d.dia('2026-12-11')['dor_maxima'], 7);
    expect(d.dia('2026-12-12')['dor_maxima'], 3);
    expect(remoto.linhas['2026-12-11']!['origem'], 'importacao');

    // Importar de novo atualiza os dias importados, sem duplicar.
    planilha[0] = Registro(
      data: '2026-12-11',
      valores: {'dor_maxima': 8},
      origem: 'importacao',
    );
    await d.importar(planilha);
    expect(d.dia('2026-12-11')['dor_maxima'], 8);
    expect(remoto.linhas, hasLength(2));
  });

  test('chave do dia usa a data local', () {
    expect(chaveDoDia(DateTime(2026, 1, 5, 23, 59)), '2026-01-05');
    expect(diaDaChave('2026-01-05'), DateTime(2026, 1, 5));
  });
}
