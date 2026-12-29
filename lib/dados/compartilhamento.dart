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

/// Menor senha aceita; o banco confere a mesma regra.
const tamanhoMinimoSenha = 6;

class LinkCompartilhado {
  LinkCompartilhado({
    required this.id,
    required this.nome,
    required this.token,
    required this.ativo,
    required this.mostrarObs,
    this.ultimoAcesso,
  });
  final String id, nome, token;
  final bool ativo, mostrarObs;
  final DateTime? ultimoAcesso;

  String get endereco => linkDoToken(token);

  factory LinkCompartilhado.doBanco(Map<String, dynamic> m) =>
      LinkCompartilhado(
        id: m['id'] as String,
        nome: m['nome'] as String,
        token: m['token'] as String,
        ativo: m['ativo'] == true,
        mostrarObs: m['mostrar_obs'] == true,
        ultimoAcesso: m['ultimo_acesso'] == null
            ? null
            : DateTime.parse(m['ultimo_acesso'] as String).toLocal(),
      );
}

/// O que a tela de links faz no banco. Interface para os testes usarem um falso.
abstract class Links {
  Future<List<LinkCompartilhado>> listar();
  Future<void> criar(String nome, String senha, {required bool mostrarObs});
  Future<void> trocarSenha(String id, String senha);
  Future<void> ligar(String id, bool ativo);
  Future<void> definirObs(String id, bool mostrar);
  Future<void> excluir(String id);
}

class LinksSupabase implements Links {
  LinksSupabase(this._c);
  final SupabaseClient _c;

  @override
  Future<List<LinkCompartilhado>> listar() async {
    final linhas = await _c
        .from('links_compartilhados')
        .select('id, nome, token, ativo, mostrar_obs, ultimo_acesso')
        .order('criado_em', ascending: false);
    return [for (final l in linhas) LinkCompartilhado.doBanco(l)];
  }

  @override
  Future<void> criar(String nome, String senha, {required bool mostrarObs}) =>
      _c.rpc(
        'criar_link',
        params: {'p_nome': nome, 'p_senha': senha, 'p_mostrar_obs': mostrarObs},
      );

  @override
  Future<void> trocarSenha(String id, String senha) =>
      _c.rpc('trocar_senha_link', params: {'p_id': id, 'p_senha': senha});

  @override
  Future<void> ligar(String id, bool ativo) => _mudar(id, {'ativo': ativo});

  @override
  Future<void> definirObs(String id, bool mostrar) =>
      _mudar(id, {'mostrar_obs': mostrar});

  @override
  Future<void> excluir(String id) =>
      _c.from('links_compartilhados').delete().eq('id', id);

  Future<void> _mudar(String id, Map<String, Object?> valores) =>
      _c.from('links_compartilhados').update(valores).eq('id', id);
}

enum EstadoLink { ok, senha, bloqueado, invalido }

/// O que quem abre o link recebe. Sem dados quando o estado não é "ok".
class RespostaLink {
  RespostaLink(
    this.estado, {
    this.registros = const [],
    this.parametros = const Parametros(),
    this.mostrarObs = false,
  });
  final EstadoLink estado;
  final List<Registro> registros;
  final Parametros parametros;
  final bool mostrarObs;
}

Future<RespostaLink> lerCompartilhado(
  SupabaseClient c,
  String token,
  String senha,
) async {
  final r = await c.rpc(
    'dados_compartilhados',
    params: {'p_token': token, 'p_senha': senha},
  );
  return respostaDoJson(Map<String, dynamic>.from(r as Map));
}

RespostaLink respostaDoJson(Map<String, dynamic> j) {
  final estado = EstadoLink.values.asNameMap()[j['estado']];
  if (estado != EstadoLink.ok) {
    return RespostaLink(estado ?? EstadoLink.invalido);
  }
  final a = j['ajustes'] as Map<String, dynamic>?;
  return RespostaLink(
    EstadoLink.ok,
    mostrarObs: j['mostrar_obs'] == true,
    registros: [
      for (final r in (j['registros'] as List? ?? const []))
        Registro.doBanco(Map<String, dynamic>.from(r as Map)),
    ],
    parametros: Parametros(
      janelaCurta: (a?['janela_curta'] as int?) ?? 7,
      janelaLonga: (a?['janela_longa'] as int?) ?? 28,
      treinosCurta: (a?['treinos_curta'] as int?) ?? 5,
      treinosLonga: (a?['treinos_longa'] as int?) ?? 20,
      densidadeDias: (a?['densidade_dias'] as int?) ?? 14,
    ),
  );
}
