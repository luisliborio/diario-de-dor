import 'package:material_ui/material_ui.dart';

/// Uma linha de lista com uma luz ao lado: apagada, ou verde quando marcada.
class LinhaComLuz extends StatelessWidget {
  const LinhaComLuz({
    super.key,
    required this.rotulo,
    required this.ligada,
    required this.aoMudar,
  });

  final String rotulo;
  final bool ligada;
  final ValueChanged<bool> aoMudar;

  static const _verde = Color(0xFF2ECC71);

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: Semantics(
        checked: ligada,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => aoMudar(!ligada),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 42),
            child: Row(
              children: [
                const SizedBox(width: 6),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: ligada
                        ? _verde
                        : cores.onSurface.withValues(alpha: 0.10),
                    border: Border.all(
                      color: ligada
                          ? _verde
                          : cores.onSurface.withValues(alpha: 0.30),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: _verde.withValues(alpha: ligada ? 0.65 : 0),
                        blurRadius: 9,
                        spreadRadius: 1.5,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    rotulo,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: ligada ? FontWeight.w600 : FontWeight.w400,
                      color: ligada ? cores.onSurface : cores.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Várias opções dentro de um só contorno, em colunas alinhadas e separadas
/// por linhas finas. As marcadas ficam preenchidas.
class PainelDeOpcoes extends StatelessWidget {
  const PainelDeOpcoes({
    super.key,
    required this.opcoes,
    required this.marcada,
    required this.aoMudar,
  });

  final List<String> opcoes;
  final bool Function(int i) marcada;
  final void Function(int i, bool valor) aoMudar;

  @override
  Widget build(BuildContext context) {
    final cores = Theme.of(context).colorScheme;
    final linha = BorderSide(color: cores.outlineVariant);
    return LayoutBuilder(
      builder: (context, l) {
        final colunas = opcoes.length <= 3
            ? opcoes.length
            : l.maxWidth >= 480
            ? 3
            : 2;
        return Material(
          color: Colors.transparent,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: linha,
          ),
          child: Column(
            children: [
              for (var i = 0; i < opcoes.length; i += colunas)
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var j = i; j < i + colunas; j++)
                        Expanded(
                          child: DecoratedBox(
                            position: DecorationPosition.foreground,
                            decoration: BoxDecoration(
                              border: Border(
                                top: i > 0 ? linha : BorderSide.none,
                                left: j > i ? linha : BorderSide.none,
                              ),
                            ),
                            child: j < opcoes.length
                                ? _opcao(cores, j)
                                : const SizedBox.shrink(),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _opcao(ColorScheme cores, int i) {
    final sim = marcada(i);
    return MergeSemantics(
      child: Semantics(
        checked: sim,
        child: Ink(
          color: sim ? cores.primaryContainer : Colors.transparent,
          child: InkWell(
            onTap: () => aoMudar(i, !sim),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(
                opcoes[i],
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.15,
                  fontWeight: sim ? FontWeight.w600 : FontWeight.w400,
                  color: sim
                      ? cores.onPrimaryContainer
                      : cores.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
