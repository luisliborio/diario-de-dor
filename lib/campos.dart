/// Catálogo dos campos do registro diário.
///
/// É a única lista de campos do app: a tela de entrada, a importação da
/// planilha e o dashboard leem daqui. No futuro, quando cada usuário puder
/// editar seus campos, esta lista passa a vir do banco.
library;

enum TipoCampo {
  /// Nota de 0 a 10.
  escala,

  /// Escala de 0 a 10 que só aparece quando um interruptor está ligado.
  escalaOpcional,

  /// Número com sugestões rápidas.
  numero,

  /// Sim ou não.
  marcador,

  /// Várias escolhas de uma lista.
  multipla,

  /// Texto livre.
  texto,
}

class Campo {
  const Campo({
    required this.id,
    required this.rotulo,
    required this.tipo,
    required this.grupo,
    this.opcoes = const [],
    this.unidade,
    this.colunaPlanilha,
    this.obrigatorio = false,
  });

  /// Nome da coluna no banco.
  final String id;
  final String rotulo;
  final TipoCampo tipo;

  /// Bloco da tela de entrada onde o campo aparece.
  final String grupo;
  final List<String> opcoes;
  final String? unidade;

  /// Cabeçalho da coluna correspondente na planilha original (importação).
  final String? colunaPlanilha;
  final bool obrigatorio;
}

const contextos = [
  'Viagem',
  'Mudança',
  'Trabalho intenso',
  'Aula',
  'Horário trocado',
  'Esforço físico',
  'Treino novo / progressão',
  'Doença',
  'Mudança de medicação',
  'Outro analgésico',
  'Shutdown',
  'Dia em repouso',
];

const campos = <Campo>[
  Campo(
    id: 'dor_maxima',
    rotulo: 'Dor máxima do dia',
    tipo: TipoCampo.escala,
    grupo: 'Dor máxima do dia',
    colunaPlanilha: 'Máxima do dia',
    obrigatorio: true,
  ),
  Campo(
    id: 'dor_treino',
    rotulo: 'Dor no treino',
    tipo: TipoCampo.escalaOpcional,
    grupo: 'Treino',
    colunaPlanilha: 'Treino',
  ),
  Campo(
    id: 'dipirona_mg',
    rotulo: 'Dipirona',
    tipo: TipoCampo.numero,
    grupo: 'Dipirona',
    opcoes: ['0', '500', '1000', '1500', '2000'],
    unidade: 'mg',
    colunaPlanilha: 'Dipirona (mg)',
  ),
  Campo(
    id: 'sono_inadequado',
    rotulo: 'Sono inadequado',
    tipo: TipoCampo.marcador,
    grupo: 'Marcadores',
    colunaPlanilha: 'Sono inadequado',
  ),
  Campo(
    id: 'muito_tempo_em_pe',
    rotulo: 'Muito tempo em pé',
    tipo: TipoCampo.marcador,
    grupo: 'Marcadores',
    colunaPlanilha: 'Muito tempo em pé',
  ),
  Campo(
    id: 'estresse_alto',
    rotulo: 'Estresse alto',
    tipo: TipoCampo.marcador,
    grupo: 'Marcadores',
    colunaPlanilha: 'Estresse alto',
  ),
  Campo(
    id: 'dia_atipico',
    rotulo: 'Dia atípico',
    tipo: TipoCampo.marcador,
    grupo: 'Marcadores',
    colunaPlanilha: 'Dia atípico',
  ),
  Campo(
    id: 'contratura',
    rotulo: 'Contratura',
    tipo: TipoCampo.marcador,
    grupo: 'Marcadores',
    colunaPlanilha: 'Contratura',
  ),
  Campo(
    id: 'contexto',
    rotulo: 'Contexto do dia',
    tipo: TipoCampo.multipla,
    grupo: 'Contexto do dia',
    opcoes: contextos,
    colunaPlanilha: 'Contexto',
  ),
  Campo(
    id: 'ultracet',
    rotulo: 'Ultracet',
    tipo: TipoCampo.marcador,
    grupo: 'Outros remédios',
    colunaPlanilha: 'Ultracet',
  ),
  Campo(
    id: 'diclofenaco',
    rotulo: 'Diclofenaco',
    tipo: TipoCampo.marcador,
    grupo: 'Outros remédios',
    colunaPlanilha: 'Diclofenaco',
  ),
  Campo(
    id: 'dorflex',
    rotulo: 'Dorflex',
    tipo: TipoCampo.marcador,
    grupo: 'Outros remédios',
    colunaPlanilha: 'Dorflex',
  ),
  Campo(
    id: 'obs',
    rotulo: 'Observação',
    tipo: TipoCampo.texto,
    grupo: 'Observação',
    colunaPlanilha: 'Obs.:',
  ),
];
