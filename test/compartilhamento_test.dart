import 'package:diario_de_dor/dados/compartilhamento.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lê o token do endereço do link', () {
    final t = 'ab' * 24;
    expect(tokenDoEndereco(Uri.parse(linkDoToken(t))), t);
    expect(tokenDoEndereco(Uri.parse('$enderecoSite#/v=$t')), t);
    expect(tokenDoEndereco(Uri.parse(enderecoSite)), isNull);
    expect(tokenDoEndereco(Uri.parse('$enderecoSite#v=<script>')), isNull);
  });

  test('converte a resposta do banco para registros e parâmetros', () {
    final d = dadosDoJson({
      'ajustes': {'janela_curta': 5, 'palavras_medicacao': 'x|y'},
      'registros': [
        {
          'data': '2030-01-02',
          'dor_maxima': 4,
          'contexto': ['Aula'],
          'atualizado_em': '2030-01-02T10:00:00Z',
        },
      ],
    });
    expect(d.parametros.janelaCurta, 5);
    expect(d.parametros.janelaLonga, 28);
    expect(d.parametros.palavrasMedicacao, 'x|y');
    expect(d.registros.single['dor_maxima'], 4);
    expect(d.registros.single['contexto'], ['Aula']);
    expect(d.registros.single['obs'], '');
  });
}
