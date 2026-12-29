import 'package:diario_de_dor/dados/compartilhamento.dart';
import 'package:diario_de_dor/telas/links.dart';
import 'package:diario_de_dor/telas/visualizar.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

final _token = 'ab' * 24;

class LinksFalsos implements Links {
  final lista = <LinkCompartilhado>[];
  final senhas = <String, String>{};

  void _trocar(String id, {bool? ativo, bool? obs}) {
    final i = lista.indexWhere((l) => l.id == id);
    final l = lista[i];
    lista[i] = LinkCompartilhado(
      id: l.id,
      nome: l.nome,
      token: l.token,
      ativo: ativo ?? l.ativo,
      mostrarObs: obs ?? l.mostrarObs,
    );
  }

  @override
  Future<List<LinkCompartilhado>> listar() async => [...lista];
  @override
  Future<void> criar(
    String nome,
    String senha, {
    required bool mostrarObs,
  }) async {
    lista.add(
      LinkCompartilhado(
        id: nome,
        nome: nome,
        token: _token,
        ativo: true,
        mostrarObs: mostrarObs,
      ),
    );
    senhas[nome] = senha;
  }

  @override
  Future<void> trocarSenha(String id, String senha) async => senhas[id] = senha;
  @override
  Future<void> ligar(String id, bool ativo) async => _trocar(id, ativo: ativo);
  @override
  Future<void> definirObs(String id, bool mostrar) async =>
      _trocar(id, obs: mostrar);
  @override
  Future<void> excluir(String id) async => lista.removeWhere((l) => l.id == id);
}

final _json = {
  'estado': 'ok',
  'mostrar_obs': true,
  'ajustes': {'janela_curta': 5},
  'registros': [
    {
      'data': '2030-01-02',
      'dor_maxima': 4,
      'contexto': ['Aula'],
      'atualizado_em': '2030-01-02T10:00:00Z',
    },
  ],
};

void main() {
  test('lê o token do endereço do link', () {
    expect(tokenDoEndereco(Uri.parse(linkDoToken(_token))), _token);
    expect(tokenDoEndereco(Uri.parse('$enderecoSite#/v=$_token')), _token);
    expect(tokenDoEndereco(Uri.parse(enderecoSite)), isNull);
    expect(tokenDoEndereco(Uri.parse('$enderecoSite#v=<script>')), isNull);
  });

  test('converte a resposta do banco', () {
    final d = respostaDoJson(_json);
    expect(d.estado, EstadoLink.ok);
    expect(d.mostrarObs, isTrue);
    expect(d.parametros.janelaCurta, 5);
    expect(d.parametros.janelaLonga, 28);
    expect(d.registros.single['dor_maxima'], 4);
    expect(d.registros.single['contexto'], ['Aula']);
    expect(d.registros.single['obs'], '');
    expect(respostaDoJson({'estado': 'senha'}).estado, EstadoLink.senha);
    expect(respostaDoJson({'estado': 'outro'}).estado, EstadoLink.invalido);
  });

  testWidgets('cria, copia, desliga, troca a senha e exclui um link', (
    t,
  ) async {
    String? copiado;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (c) async {
        if (c.method == 'Clipboard.setData') {
          copiado = (c.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    final banco = LinksFalsos();
    await t.pumpWidget(MaterialApp(home: TelaLinks(links: banco)));
    await t.pumpAndSettle();

    await t.tap(find.text('Novo link'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField).at(0), 'Fisio');
    await t.enterText(find.byType(TextFormField).at(1), '123');
    await t.tap(find.text('Criar'));
    await t.pumpAndSettle();
    expect(banco.lista, isEmpty); // senha curta
    await t.enterText(find.byType(TextFormField).at(1), 'segredo1');
    await t.tap(find.text('Criar'));
    await t.pumpAndSettle();
    expect(banco.senhas['Fisio'], 'segredo1');

    await t.tap(find.byTooltip('Copiar endereço'));
    await t.pumpAndSettle();
    expect(copiado, linkDoToken(_token));

    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    expect(banco.lista.single.ativo, isFalse);
    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    expect(banco.lista.single.ativo, isTrue);

    await t.tap(find.text('Trocar senha'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextFormField), 'segredo2');
    await t.tap(find.text('Salvar'));
    await t.pumpAndSettle();
    expect(banco.senhas['Fisio'], 'segredo2');

    await t.tap(find.text('Excluir'));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Excluir'));
    await t.pumpAndSettle();
    expect(banco.lista, isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('o link pede a senha e volta a pedir se for desligado', (
    t,
  ) async {
    var ligado = true;
    await t.pumpWidget(
      MaterialApp(
        home: TelaVisualizar(
          token: _token,
          ler: (s) async => respostaDoJson(
            !ligado
                ? {'estado': 'invalido'}
                : s == 'certa1'
                ? _json
                : {'estado': 'senha'},
          ),
        ),
      ),
    );
    await t.enterText(find.byType(TextField), 'errada');
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    expect(find.text('Senha incorreta.'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'certa1');
    await t.tap(find.text('Abrir'));
    await t.pumpAndSettle();
    expect(find.text('Visão geral'), findsOneWidget);
    ligado = false;
    await t.tap(find.byTooltip('Atualizar'));
    await t.pumpAndSettle();
    expect(find.text('Este link não existe ou foi desligado.'), findsOneWidget);
  });
}
