import 'package:supabase_flutter/supabase_flutter.dart';

import 'analises.dart';
import 'registro.dart';

/// Endereço do site do dashboard. O token vai depois do "#", que o navegador
/// não envia ao servidor.
const enderecoSite = 'https://luisliborio.github.io/diario-de-dor/';

String linkDoToken(String token) => '$enderecoSite#v=$token';

/// Token de um link aberto no navegador (parte "#v=..." do endereço).
String? tokenDoEndereco(Uri endereco) {
  final f = endereco.fragment;
  final m = RegExp(r'(?:^|[/&])v=([0-9a-f]{16,128})').firstMatch(f);
  return m?.group(1);
}

class LinkCompartilhado {
  LinkCompartilhado(
    this.id,
    this.nome,
    this.criadoEm,
    this.ultimoAcesso,
    this.revogadoEm,
    this.mostrarObs,
  );
  final String id, nome;
  final DateTime criadoEm;
  final DateTime? ultimoAcesso, revogadoEm;
  final bool mostrarObs;
  bool get ativo => revogadoEm == null;

  factory LinkCompartilhado.doBanco(Map<String, dynamic> m) {
    DateTime? d(String k) =>
        m[k] == null ? null : DateTime.parse(m[k] as String).toLocal();
    return LinkCompartilhado(
      m['id'] as String,
      m['nome'] as String,
      d('criado_em')!,
      d('ultimo_acesso'),
      d('revogado_em'),
      m['mostrar_obs'] == true,
    );
  }
}

class Compartilhamento {
  Compartilhamento(this._c);
  final SupabaseClient _c;

  Future<List<LinkCompartilhado>> listar() async {
    final linhas = await _c
        .from('links_compartilhados')
        .select()
        .order('criado_em', ascending: false);
    return [for (final l in linhas) LinkCompartilhado.doBanco(l)];
  }

  /// Cria um link e devolve o endereço completo. O token só existe aqui:
  /// o banco guarda apenas o hash dele.
  Future<String> criar(String nome, {bool mostrarObs = false}) async {
    final token = await _c.rpc(
      'criar_link',
      params: {'p_nome': nome, 'p_mostrar_obs': mostrarObs},
    ) as String;
    return linkDoToken(token);
  }

  Future<void> revogar(String id) => _c
      .from('links_compartilhados')
      .update({'revogado_em': DateTime.now().toUtc().toIso8601String()})
      .eq('id', id);
}

/// O que quem abre o link recebe.
class DadosCompartilhados {
  DadosCompartilhados(this.registros, this.parametros);
  final List<Registro> registros;
  final Parametros parametros;
}

/// Lê os dados pelo token. Nulo se o link não existe ou foi revogado.
Future<DadosCompartilhados?> lerCompartilhado(
  SupabaseClient c,
  String token,
) async {
  final r = await c.rpc('dados_compartilhados', params: {'p_token': token});
  if (r == null) return null;
  return dadosDoJson(Map<String, dynamic>.from(r as Map));
}

DadosCompartilhados dadosDoJson(Map<String, dynamic> j) {
  final a = j['ajustes'] as Map<String, dynamic>?;
  return DadosCompartilhados(
    [
      for (final r in (j['registros'] as List? ?? const []))
        Registro.doBanco(Map<String, dynamic>.from(r as Map)),
    ],
    Parametros(
      janelaCurta: (a?['janela_curta'] as int?) ?? 7,
      janelaLonga: (a?['janela_longa'] as int?) ?? 28,
      treinosCurta: (a?['treinos_curta'] as int?) ?? 5,
      treinosLonga: (a?['treinos_longa'] as int?) ?? 20,
      densidadeDias: (a?['densidade_dias'] as int?) ?? 14,
      palavrasMedicacao: (a?['palavras_medicacao'] as String?) ?? '',
    ),
  );
}
