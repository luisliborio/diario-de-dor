import 'package:material_ui/material_ui.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

import '../campos.dart';
import '../dados/registro.dart';
import '../tema.dart';
import 'exportar.dart';

const _corRemedio = Color(0xFF00838F);
const _coresMarcador = {
  'sono_inadequado': corSono,
  'muito_tempo_em_pe': corEmPe,
  'estresse_alto': corEstresse,
  'dia_atipico': Color(0xFF1F77B4),
  'contratura': Color(0xFF8C564B),
};
const _escuro = Color(0xFF1B1F27);

/// Última aba do dashboard: os dados brutos, como na planilha, e o botão que
/// exporta o histórico completo.
class AbaDados extends StatefulWidget {
  const AbaDados({
    super.key,
    required this.registros,
    required this.desde,
    required this.mostrarObs,
  });
  final Iterable<Registro> registros;

  /// Primeiro dia mostrado (aaaa-mm-dd). Nulo = todos.
  final String? desde;

  /// Sem observações, a coluna some da tabela e do arquivo.
  final bool mostrarObs;

  @override
  State<AbaDados> createState() => _AbaDadosState();
}

class _AbaDadosState extends State<AbaDados> {
  final _vertical = ScrollController();
  final _horizontal = ScrollController();

  @override
  void dispose() {
    _vertical.dispose();
    _horizontal.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final desde = widget.desde;
    final dias = [
      for (final r in widget.registros)
        if (r.temDado && (desde == null || r.data.compareTo(desde) >= 0)) r,
    ]..sort((a, b) => b.data.compareTo(a.data));
    final colunas = [
      for (final c in campos)
        if (widget.mostrarObs || c.id != 'obs') c,
    ];
    final cs = Theme.of(context).colorScheme;
    final divisoria = BorderSide(color: cs.outlineVariant, width: .5);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${dias.length} dias. Toque em um dia para ver tudo.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              FilledButton.icon(
                icon: const Icon(Icons.download),
                label: const Text('Exportar CSV'),
                onPressed: () => salvarCsv(
                  context,
                  widget.registros,
                  comObs: widget.mostrarObs,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: Scrollbar(
            controller: _horizontal,
            thumbVisibility: true,
            notificationPredicate: (n) => n.metrics.axis == Axis.horizontal,
            child: Scrollbar(
              controller: _vertical,
              notificationPredicate: (n) => n.metrics.axis == Axis.vertical,
              child: ScrollConfiguration(
                behavior: ScrollConfiguration.of(context)
                    .copyWith(scrollbars: false),
                child: TableView.builder(
                  verticalDetails: ScrollableDetails.vertical(
                    controller: _vertical,
                  ),
                  horizontalDetails: ScrollableDetails.horizontal(
                    controller: _horizontal,
                  ),
                  pinnedRowCount: 1,
                  pinnedColumnCount: 1,
                  rowCount: dias.length + 1,
                  columnCount: colunas.length + 1,
                  columnBuilder: (i) => TableSpan(
                    extent: FixedTableSpanExtent(
                      i == 0 ? 84 : _largura(colunas[i - 1]),
                    ),
                    foregroundDecoration: TableSpanDecoration(
                      border: TableSpanBorder(trailing: divisoria),
                    ),
                  ),
                  rowBuilder: (i) => TableSpan(
                    extent: FixedTableSpanExtent(i == 0 ? 52 : 34),
                    foregroundDecoration: TableSpanDecoration(
                      border: TableSpanBorder(trailing: divisoria),
                    ),
                  ),
                  cellBuilder: (context, v) => TableViewCell(
                    child: v.row == 0
                        ? _cabecalho(
                            cs,
                            v.column == 0 ? null : colunas[v.column - 1],
                          )
                        : GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _detalhar(dias[v.row - 1], colunas),
                            child: v.column == 0
                                ? _caixa(
                                    cs.surfaceContainer,
                                    Text(
                                      _dataCurta(dias[v.row - 1].data),
                                      maxLines: 1,
                                      softWrap: false,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  )
                                : _celula(
                                    cs,
                                    colunas[v.column - 1],
                                    dias[v.row - 1],
                                    v.row.isEven,
                                  ),
                          ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _detalhar(Registro r, List<Campo> colunas) {
    final linhas = [
      for (final c in colunas)
        if (_texto(c, r[c.id]) case final t when t.isNotEmpty) (c.rotulo, t),
    ];
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(_dataCurta(r.data)),
        content: SelectionArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (rotulo, valor) in linhas)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: '$rotulo: ',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        TextSpan(text: valor),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fechar'),
          ),
        ],
      ),
    );
  }
}

double _largura(Campo c) => switch (c.tipo) {
  TipoCampo.escala || TipoCampo.escalaOpcional => 68,
  TipoCampo.numero => 82,
  TipoCampo.marcador => 98,
  TipoCampo.multipla => 220,
  TipoCampo.texto => 380,
};

/// dd/mm/aa
String _dataCurta(String chave) =>
    '${chave.substring(8)}/${chave.substring(5, 7)}/${chave.substring(2, 4)}';

/// Vazio quando não há nada a mostrar (não marcado, zero, sem texto).
String _texto(Campo c, Object? v) => switch (c.tipo) {
  TipoCampo.marcador => v == true ? 'sim' : '',
  TipoCampo.multipla => v is List ? v.join(', ') : '',
  TipoCampo.numero =>
    v == null || v == 0
        ? ''
        : c.unidade == null
        ? '$v'
        : '$v ${c.unidade}',
  _ => v?.toString() ?? '',
};

Widget _caixa(Color fundo, Widget filho, {bool centro = true}) => Container(
  color: fundo,
  alignment: centro ? Alignment.center : Alignment.centerLeft,
  padding: const EdgeInsets.symmetric(horizontal: 6),
  child: filho,
);

Widget _cabecalho(ColorScheme cs, Campo? c) => _caixa(
  cs.primary,
  Text(
    c == null ? 'Data' : c.colunaPlanilha ?? c.rotulo,
    textAlign: TextAlign.center,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      color: cs.onPrimary,
      fontSize: 12,
      fontWeight: FontWeight.w600,
    ),
  ),
);

Widget _celula(ColorScheme cs, Campo c, Registro r, bool par) {
  final v = r[c.id];
  final fundo = par ? cs.surfaceContainerLow : cs.surface;
  if (c.tipo == TipoCampo.marcador) {
    if (v != true) return ColoredBox(color: fundo);
    return _caixa(
      _coresMarcador[c.id] ?? _corRemedio,
      Icon(Icons.check, size: 18, color: Colors.white, semanticLabel: c.rotulo),
    );
  }
  final texto = _texto(c, v);
  final esquerda = c.tipo == TipoCampo.multipla || c.tipo == TipoCampo.texto;
  final cor = switch (c.tipo) {
    TipoCampo.escala ||
    TipoCampo.escalaOpcional when v is int => coresDor[v.clamp(0, 10)],
    // Quanto maior a dose, mais forte a cor (cheia a partir de 3 g).
    TipoCampo.numero when v is num && v > 0 => Color.lerp(
      const Color(0xFFD5EEF1),
      const Color(0xFF5DB7C2),
      (v / 3000).clamp(0, 1).toDouble(),
    )!,
    _ => null,
  };
  return _caixa(
    cor ?? fundo,
    Text(
      c.tipo == TipoCampo.numero && texto.isNotEmpty ? '$v' : texto,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 13, color: cor == null ? null : _escuro),
    ),
    centro: !esquerda,
  );
}
