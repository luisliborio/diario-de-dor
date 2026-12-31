import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../tema.dart';

/// Barra de 0 a 10 com as cores da escala de dor. Tocar ou arrastar na
/// horizontal escolhe o número; só salva ao soltar o dedo. Rolar a tela com o
/// dedo sobre a barra não muda o valor.
class EscalaDor extends StatefulWidget {
  const EscalaDor({
    super.key,
    required this.rotulo,
    required this.valor,
    required this.aoEscolher,
  });

  final String rotulo;

  /// Nulo quando ainda não foi preenchido.
  final int? valor;
  final ValueChanged<int> aoEscolher;

  @override
  State<EscalaDor> createState() => _EscalaDorState();
}

class _EscalaDorState extends State<EscalaDor> {
  static const _altura = 42.0;
  static const _tinta = Color(0xFF1B1F27);

  /// Número sob o dedo durante o arrasto.
  int? _arrastando;
  bool _focado = false;

  final _elo = LayerLink();
  final _camada = OverlayPortalController()..show();

  int _em(double x, double largura) =>
      (x / largura * coresDor.length).floor().clamp(0, 10);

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
    if (v != widget.valor) widget.aoEscolher(v);
  }

  void _passo(int d) =>
      _escolher(widget.valor == null ? 0 : (widget.valor! + d).clamp(0, 10));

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
    final v = _arrastando ?? widget.valor;
    final salvo = widget.valor;
    return Semantics(
      container: true,
      slider: true,
      label: widget.rotulo,
      value: salvo == null ? 'não preenchido' : '$salvo',
      increasedValue: '${salvo == null ? 0 : (salvo + 1).clamp(0, 10)}',
      decreasedValue: '${salvo == null ? 0 : (salvo - 1).clamp(0, 10)}',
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
                final passo = largura / coresDor.length;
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
                        Positioned.fill(child: _barra(cores, v)),
                        if (v != null)
                          Positioned(
                            left: passo * (v + 0.5) - 19,
                            top: (_altura - 38) / 2,
                            child: _marca(cores, v),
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
      final x = largura / coresDor.length * (v + 0.5) - 30;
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

  /// Faixa translúcida com os números; mais apagada enquanto não preenchida.
  Widget _barra(ColorScheme cores, int? v) {
    final alfa = v == null ? 0.3 : 0.6;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(_altura / 2),
        border: _focado ? Border.all(color: cores.primary, width: 2) : null,
        gradient: LinearGradient(
          colors: [for (final c in coresDor) c.withValues(alpha: alfa)],
          // Cada cor fica no centro do seu número.
          stops: [
            for (var i = 0; i < coresDor.length; i++)
              (i + 0.5) / coresDor.length,
          ],
        ),
      ),
      child: Row(
        children: [
          for (var i = 0; i < coresDor.length; i++)
            Expanded(
              child: Text(
                '$i',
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

  Widget _marca(ColorScheme cores, int v) => Container(
    key: const ValueKey('marca'),
    width: 38,
    height: 38,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: coresDor[v],
      shape: BoxShape.circle,
      border: Border.all(color: Colors.white, width: 2.5),
      boxShadow: const [
        BoxShadow(color: Colors.black38, blurRadius: 5, offset: Offset(0, 1)),
      ],
    ),
    child: Text(
      '$v',
      style: const TextStyle(
        fontSize: 18,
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
      color: coresDor[v],
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [
        BoxShadow(color: Colors.black38, blurRadius: 10, offset: Offset(0, 3)),
      ],
    ),
    child: Text(
      '$v',
      style: const TextStyle(
        fontSize: 34,
        height: 1,
        fontWeight: FontWeight.w700,
        color: _tinta,
      ),
    ),
  );
}
