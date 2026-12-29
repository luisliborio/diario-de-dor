import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tema.dart';

/// Pequenas peças de desenho usadas pelos gráficos do dashboard.

class Cartao extends StatelessWidget {
  const Cartao({
    super.key,
    required this.titulo,
    this.subtitulo,
    required this.filho,
    this.legenda = const [],
  });
  final String titulo;
  final String? subtitulo;
  final Widget filho;
  final List<(Color, String)> legenda;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final mut = Theme.of(context).colorScheme.onSurfaceVariant;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              titulo,
              style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            if (subtitulo != null)
              Text(subtitulo!, style: t.bodySmall?.copyWith(color: mut)),
            const SizedBox(height: 10),
            filho,
            if (legenda.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 14,
                runSpacing: 4,
                children: [
                  for (final (cor, nome) in legenda)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: cor,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                        const SizedBox(width: 5),
                        Text(nome, style: t.bodySmall),
                      ],
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Eixos e grade comuns: área de desenho com margem para os rótulos.
class Moldura {
  Moldura(
    this.size, {
    required this.minY,
    required this.maxY,
    required this.n,
    this.esq = 28,
    this.base = 20,
    this.dir = 6,
  });
  final Size size;
  final double minY, maxY, esq, base, dir;
  final int n;

  Rect get area => Rect.fromLTRB(esq, 6, size.width - dir, size.height - base);
  double x(num i) =>
      n <= 1 ? area.center.dx : area.left + area.width * (i + 0.5) / n;
  double larguraDia() => area.width / math.max(1, n);
  double y(num v) => area.bottom - (v - minY) / (maxY - minY) * area.height;

  void grade(
    Canvas c,
    Color cor,
    Color texto,
    List<num> marcas, {
    String Function(num)? rotulo,
  }) {
    final p = Paint()
      ..color = cor
      ..strokeWidth = 1;
    for (final m in marcas) {
      c.drawLine(Offset(area.left, y(m)), Offset(area.right, y(m)), p);
      texto_(
        c,
        rotulo?.call(m) ?? '$m',
        Offset(area.left - 4, y(m)),
        texto,
        alinhar: 1,
      );
    }
  }

  void rotulosX(Canvas c, List<(int, String)> rotulos, Color texto) {
    var ultimo = -1e9;
    for (final (i, s) in rotulos) {
      final px = x(i);
      if (px - ultimo < 48) continue;
      texto_(c, s, Offset(px, area.bottom + 11), texto, alinhar: 0);
      ultimo = px;
    }
  }
}

/// Escreve um texto pequeno; alinhar 0 = centro, 1 = à direita do ponto, -1 = à esquerda.
void texto_(
  Canvas c,
  String s,
  Offset o,
  Color cor, {
  double alinhar = -1,
  double tamanho = 10,
}) {
  final tp = TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(fontSize: tamanho, color: cor),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final dx = switch (alinhar) {
    0 => -tp.width / 2,
    1 => -tp.width,
    _ => 0.0,
  };
  tp.paint(c, o + Offset(dx, -tp.height / 2));
}

/// Desenha uma linha pelos pontos. Com [conectar], pula os dias sem valor em
/// vez de interromper a linha (bom para médias móveis).
void linha(
  Canvas c,
  List<Offset?> pontos,
  Color cor,
  double largura, {
  bool conectar = false,
}) {
  if (conectar) pontos = pontos.whereType<Offset>().toList();
  final p = Paint()
    ..color = cor
    ..strokeWidth = largura
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round;
  Path? path;
  for (final o in pontos) {
    if (o == null) {
      if (path != null) c.drawPath(path, p);
      path = null;
    } else if (path == null) {
      path = Path()..moveTo(o.dx, o.dy);
    } else {
      path.lineTo(o.dx, o.dy);
    }
  }
  if (path != null) c.drawPath(path, p);
}

void faixa(Canvas c, List<Offset?> cima, List<Offset?> baixo, Color cor) {
  final p = Paint()..color = cor;
  var ini = 0;
  while (ini < cima.length) {
    while (ini < cima.length && (cima[ini] == null || baixo[ini] == null)) {
      ini++;
    }
    var fim = ini;
    while (fim < cima.length && cima[fim] != null && baixo[fim] != null) {
      fim++;
    }
    if (fim - ini >= 2) {
      final path = Path()..moveTo(cima[ini]!.dx, cima[ini]!.dy);
      for (var k = ini + 1; k < fim; k++) {
        path.lineTo(cima[k]!.dx, cima[k]!.dy);
      }
      for (var k = fim - 1; k >= ini; k--) {
        path.lineTo(baixo[k]!.dx, baixo[k]!.dy);
      }
      c.drawPath(path..close(), p);
    }
    ini = fim;
  }
}

void losango(Canvas c, Offset o, double r, Color cor) {
  c.drawPath(
    Path()
      ..moveTo(o.dx, o.dy - r)
      ..lineTo(o.dx + r, o.dy)
      ..lineTo(o.dx, o.dy + r)
      ..lineTo(o.dx - r, o.dy)
      ..close(),
    Paint()..color = cor,
  );
}

class Pintor extends CustomPainter {
  Pintor(this.desenhar, this.chave);
  final void Function(Canvas, Size) desenhar;
  final Object chave;

  @override
  void paint(Canvas canvas, Size size) => desenhar(canvas, size);

  @override
  bool shouldRepaint(Pintor old) => old.chave != chave;
}

Widget grafico(
  double altura,
  Object chave,
  void Function(Canvas, Size) desenhar, {
  String? descricao,
}) => Semantics(
  label: descricao,
  child: SizedBox(
    height: altura,
    width: double.infinity,
    child: CustomPaint(painter: Pintor(desenhar, chave)),
  ),
);

/// Cartões em pares quando há largura; um embaixo do outro no celular. Se
/// sobrar um, ele ocupa a linha inteira.
class LadoALado extends StatelessWidget {
  const LadoALado(this.cartoes, {super.key});
  final List<Widget> cartoes;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, l) {
      if (l.maxWidth < larguraComputador - 100) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: cartoes,
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < cartoes.length; i += 2)
            if (i + 1 == cartoes.length)
              cartoes[i]
            else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: cartoes[i]),
                  const SizedBox(width: 12),
                  Expanded(child: cartoes[i + 1]),
                ],
              ),
        ],
      );
    },
  );
}
