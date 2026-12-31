import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tema.dart';

/// Barra colorida com números. Tocar ou arrastar na horizontal escolhe um
/// deles; só salva ao soltar o dedo. Rolar a tela com o dedo sobre a barra não
/// muda o valor.
class BarraDeslizante extends StatefulWidget {
  const BarraDeslizante({
    super.key,
    required this.rotulo,
    required this.numeros,
    required this.cores,
    required this.posicao,
    required this.aoEscolher,
    this.textoAtual,
  });

  /// Nota de dor, de 0 a 10.
  BarraDeslizante.dor({
    super.key,
    required this.rotulo,
    required int? valor,
    required this.aoEscolher,
  }) : numeros = [for (var i = 0; i <= 10; i++) '$i'],
       cores = coresDor,
       posicao = valor?.toDouble(),
       textoAtual = null;

  final String rotulo;
  final List<String> numeros;

  /// Uma cor por número.
  final List<Color> cores;

  /// Índice do número marcado; nulo quando ainda não foi preenchido. Um valor
  /// antigo fora da escala fica entre dois números, ou além do último.
  final double? posicao;

  /// Texto da marca quando o valor não é um dos números.
  final String? textoAtual;

  /// Recebe o índice do número escolhido.
  final ValueChanged<int> aoEscolher;

  @override
  State<BarraDeslizante> createState() => _BarraDeslizanteState();
}

class _BarraDeslizanteState extends State<BarraDeslizante> {
  static const _altura = 42.0;
  static const _tinta = Color(0xFF1B1F27);

  /// Número sob o dedo durante o arrasto.
  int? _arrastando;
  bool _focado = false;

  final _elo = LayerLink();
  final _camada = OverlayPortalController()..show();

  int _em(double x, double largura) =>
      (x / largura * _n).floor().clamp(0, _n - 1);

  int get _n => widget.numeros.length;

  /// Vizinho do valor atual, para cima (1) ou para baixo (-1).
  int _vizinho(int d) {
    final p = widget.posicao;
    if (p == null) return 0;
    return (d > 0 ? p.floor() + 1 : p.ceil() - 1).clamp(0, _n - 1);
  }

  void _mover(int v) {
    if (v == _arrastando) return;
    HapticFeedback.selectionClick();
    setState(() => _arrastando = v);
  }

  void _soltar() {
    final v = _arrastando;
    setState(() => _arrastando = null);
    if (v != null) _escolher(v);
  }

  void _escolher(int v) {
    if (v != widget.posicao) widget.aoEscolher(v);
  }

  void _passo(int d) => _escolher(_vizinho(d));

  /// Com a barra em foco no computador, as setas para cima e para baixo mudam
  /// o número (as laterais mudam de dia).
  KeyEventResult _tecla(FocusNode _, KeyEvent e) {
    final d = switch (e.logicalKey) {
      LogicalKeyboardKey.arrowUp => 1,
      LogicalKeyboardKey.arrowDown => -1,
      _ => 0,
    };
    if (d == 0 || e is KeyUpEvent) return KeyEventResult.ignored;
    _passo(d);
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final p = _arrastando?.toDouble() ?? widget.posicao;
    final salvo = widget.posicao == null ? null : _texto(widget.posicao!);
    // Onde a marca fica: sempre dentro da barra.
    final v = p?.clamp(0.0, _n - 1.0);
    return Semantics(
      container: true,
      slider: true,
      label: widget.rotulo,
      value: salvo ?? 'não preenchido',
      increasedValue: widget.numeros[_vizinho(1)],
      decreasedValue: widget.numeros[_vizinho(-1)],
      onIncrease: () => _passo(1),
      onDecrease: () => _passo(-1),
      child: ExcludeSemantics(
        child: Focus(
          onKeyEvent: _tecla,
          onFocusChange: (f) => setState(() => _focado = f),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: LayoutBuilder(
              builder: (context, l) {
                final largura = l.maxWidth;
                final passo = largura / _n;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (d) {
                    HapticFeedback.selectionClick();
                    _escolher(_em(d.localPosition.dx, largura));
                  },
                  onHorizontalDragStart: (d) =>
                      _mover(_em(d.localPosition.dx, largura)),
                  onHorizontalDragUpdate: (d) =>
                      _mover(_em(d.localPosition.dx, largura)),
                  onHorizontalDragEnd: (_) => _soltar(),
                  onHorizontalDragCancel: () =>
                      setState(() => _arrastando = null),
                  child: _comPopup(
                    largura,
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(child: _barra(cores, v == null)),
                        if (v != null)
                          Positioned(
                            left: passo * (v + 0.5) - 19,
                            top: (_altura - 38) / 2,
                            child: _marca(_cor(v), _texto(p!)),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// O número grande acima da barra fica numa camada por cima de tudo, para
  /// não ser cortado pelo cabeçalho fixo da tela.
  Widget _comPopup(double largura, Widget barra) => OverlayPortal(
    controller: _camada,
    overlayChildBuilder: (_) {
      final v = _arrastando;
      if (v == null) return const SizedBox.shrink();
      final x = largura / _n * (v + 0.5) - 30;
      return Positioned(
        left: 0,
        top: 0,
        child: CompositedTransformFollower(
          link: _elo,
          showWhenUnlinked: false,
          offset: Offset(x.clamp(0, largura - 60), -70),
          child: IgnorePointer(child: _popup(v)),
        ),
      );
    },
    child: CompositedTransformTarget(
      link: _elo,
      child: SizedBox(height: _altura, child: barra),
    ),
  );

  String _texto(double p) => p == p.floor() && p >= 0 && p < _n
      ? widget.numeros[p.toInt()]
      : widget.textoAtual ?? '';

  Color _cor(double p) =>
      Color.lerp(widget.cores[p.floor()], widget.cores[p.ceil()], p % 1)!;

  /// Faixa translúcida com os números; mais apagada enquanto não preenchida.
  Widget _barra(ColorScheme cores, bool vazia) {
    final alfa = vazia ? 0.3 : 0.6;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_altura / 2),
        border: _focado ? Border.all(color: cores.primary, width: 2) : null,
        gradient: LinearGradient(
          colors: [for (final c in widget.cores) c.withValues(alpha: alfa)],
          // Cada cor fica no centro do seu número.
          stops: [for (var i = 0; i < _n; i++) (i + 0.5) / _n],
        ),
      ),
      child: Row(
        children: [
          for (var i = 0; i < _n; i++)
            Expanded(
              child: Text(
                widget.numeros[i],
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: cores.onSurface.withValues(alpha: 0.65),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _marca(Color cor, String texto) => Container(
    key: const ValueKey('marca'),
    width: 38,
    height: 38,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: cor,
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 2.5),
      boxShadow: const [
        BoxShadow(color: Colors.black38, blurRadius: 5, offset: Offset(0, 1)),
      ],
    ),
    child: Text(
      texto,
      style: TextStyle(
        fontSize: texto.length < 3 ? 18 : 14,
        fontWeight: FontWeight.w700,
        color: _tinta,
      ),
    ),
  );

  Widget _popup(int v) => Container(
    key: const ValueKey('popup'),
    width: 60,
    height: 60,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: _cor(v.toDouble()),
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [
        BoxShadow(color: Colors.black38, blurRadius: 10, offset: Offset(0, 3)),
      ],
    ),
    child: Text(
      widget.numeros[v],
      style: const TextStyle(
        fontSize: 34,
        height: 1,
        fontWeight: FontWeight.w700,
        color: _tinta,
      ),
    ),
  );
}
