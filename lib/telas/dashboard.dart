import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../dados/analises.dart';
import '../dados/importacao.dart';
import '../dados/registro.dart';
import '../tema.dart';
import 'graficos.dart';
import 'importar.dart' show TabelaMensal;
import 'tabela.dart';

const _mesesCurtos = [
  'jan',
  'fev',
  'mar',
  'abr',
  'mai',
  'jun',
  'jul',
  'ago',
  'set',
  'out',
  'nov',
  'dez',
];
String _mesAno(DateTime d) =>
    '${_mesesCurtos[d.month - 1]}/${(d.year % 100).toString().padLeft(2, '0')}';
String _sinal(double? v) =>
    v == null ? '–' : '${v >= 0 ? '+' : ''}${v.toStringAsFixed(1)}';

// Cores das séries, as mesmas da planilha.
const _corDia = Color(0xFF9DB9D3);
const _corMm7 = Color(0xFF1F4E79);
const _corMm28 = Color(0xFFC00000);
const _corFaixa = Color(0x33E6A0A0);
const _corTreino = Color(0xFF2E8B57);
const _corTreinoLongo = Color(0xFF165933);
const _corMedicacao = Color(0xFF7F7F7F);

enum Periodo {
  d30('30 dias', 30),
  m3('3 meses', 91),
  m6('6 meses', 182),
  tudo('Tudo', null);

  const Periodo(this.rotulo, this.dias);
  final String rotulo;
  final int? dias;
}

/// Dashboard com as análises da planilha. Recebe só os registros e os
/// parâmetros, então serve tanto para o app quanto para o link do médico.
class Dashboard extends StatefulWidget {
  const Dashboard({
    super.key,
    required this.registros,
    required this.parametros,
    this.mostrarObs = true,
  });
  final Iterable<Registro> registros;
  final Parametros parametros;
  final bool mostrarObs;

  @override
  State<Dashboard> createState() => _DashboardState();
}

class _DashboardState extends State<Dashboard> {
  Periodo _periodo = Periodo.m3;

  @override
  Widget build(BuildContext context) {
    final todos = serie(widget.registros, widget.parametros);
    if (todos.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Ainda não há registros para analisar.'),
        ),
      );
    }
    final n = _periodo.dias;
    final janela = n == null || todos.length <= n
        ? todos
        : todos.sublist(todos.length - n);
    final regsPeriodo = [
      for (final d in janela)
        if (d.registro != null) d.registro!,
    ];

    return DefaultTabController(
      length: 7,
      child: Column(
        children: [
          const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(text: 'Visão geral'),
              Tab(text: 'Últimos 30 dias'),
              Tab(text: 'Mensal'),
              Tab(text: 'Calendário'),
              Tab(text: 'Marcadores'),
              Tab(text: 'Remédios'),
              Tab(text: 'Dados'),
            ],
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            child: SegmentedButton<Periodo>(
              showSelectedIcon: false,
              segments: [
                for (final p in Periodo.values)
                  ButtonSegment(value: p, label: Text(p.rotulo)),
              ],
              selected: {_periodo},
              onSelectionChanged: (s) => setState(() => _periodo = s.first),
            ),
          ),
          Expanded(
            child: TabBarView(
              children: [
                _Aba([
                  _Resumo(janela),
                  _GraficoDor(janela),
                  _GraficoTreino(janela),
                ]),
                _Aba([
                  _Ultimos30(
                    todos.length <= 30
                        ? todos
                        : todos.sublist(todos.length - 30),
                  ),
                ]),
                _Aba([
                  Cartao(
                    titulo: 'Resumo mensal',
                    filho: TabelaMensal(registros: regsPeriodo),
                  ),
                  _Amplitude(resumoMensal(regsPeriodo)),
                  _PctMarcadores(resumoMensal(regsPeriodo)),
                  _TreinoMensal(resumoMensal(regsPeriodo)),
                ]),
                _Aba([_Calendario(janela)]),
                _Aba([_Marcadores(analisarMarcadores(janela), janela.length)]),
                _Aba([_Remedios(janela)]),
                AbaDados(
                  registros: widget.registros,
                  desde: n == null ? null : chaveDoDia(janela.first.data),
                  mostrarObs: widget.mostrarObs,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Aba extends StatelessWidget {
  const _Aba(this.filhos);
  final List<Widget> filhos;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
    children: [
      Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: filhos,
          ),
        ),
      ),
    ],
  );
}

List<(int, String)> _rotulosMes(List<Dia> dias) => [
  for (var i = 0; i < dias.length; i++)
    if (dias[i].data.day == 1 || i == 0) (i, _mesAno(dias[i].data)),
];

List<(int, String)> _rotulosDia(List<Dia> dias, int cada) => [
  for (var i = 0; i < dias.length; i++)
    if ((dias.length - 1 - i) % cada == 0)
      (i, '${dias[i].data.day}/${dias[i].data.month}'),
];

class _Resumo extends StatelessWidget {
  const _Resumo(this.dias);
  final List<Dia> dias;

  @override
  Widget build(BuildContext context) {
    final com = dias.where((d) => d.dor != null).toList();
    final ultimo = com.isEmpty ? null : com.last;
    final m = media([for (final d in com) d.dor!.toDouble()]);
    final t = Theme.of(context).textTheme;
    Widget numero(String rot, String val) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            val,
            style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          Text(rot, style: t.bodySmall),
        ],
      ),
    );
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            numero(
              'média de 7 dias',
              ultimo?.mmCurta?.toStringAsFixed(1) ?? '–',
            ),
            numero(
              'média de 28 dias',
              ultimo?.mmLonga?.toStringAsFixed(1) ?? '–',
            ),
            numero('média no período', m?.toStringAsFixed(1) ?? '–'),
            numero('dias registrados', '${com.length}'),
          ],
        ),
      ),
    );
  }
}

class _GraficoDor extends StatelessWidget {
  const _GraficoDor(this.dias);
  final List<Dia> dias;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Cartao(
      titulo: 'Dor máxima do dia',
      subtitulo: 'Diária, médias móveis e faixa de ±1 desvio padrão. Losangos = dias com "Mudança de medicação" no contexto.',
      legenda: const [
        (_corDia, 'Máxima do dia'),
        (_corMm7, 'Média 7 dias'),
        (_corMm28, 'Média 28 dias'),
        (Color(0x88E6A0A0), '±1 DP'),
        (_corMedicacao, 'Medicação'),
      ],
      filho: grafico(260, (dias.length, dias.lastOrNull?.data, cs.brightness), (
        c,
        s,
      ) {
        final m = Moldura(s, minY: 0, maxY: 10.6, n: dias.length);
        m.grade(
          c,
          cs.outlineVariant.withValues(alpha: .5),
          cs.onSurfaceVariant,
          const [0, 2, 4, 6, 8, 10],
        );
        Offset? p(int i, double? v) =>
            v == null ? null : Offset(m.x(i), m.y(v));
        faixa(
          c,
          [
            for (var i = 0; i < dias.length; i++)
              p(
                i,
                dias[i].dpLonga == null
                    ? null
                    : dias[i].mmLonga! + dias[i].dpLonga!,
              ),
          ],
          [
            for (var i = 0; i < dias.length; i++)
              p(
                i,
                dias[i].dpLonga == null
                    ? null
                    : dias[i].mmLonga! - dias[i].dpLonga!,
              ),
          ],
          _corFaixa,
        );
        linha(
          c,
          [for (var i = 0; i < dias.length; i++) p(i, dias[i].dor?.toDouble())],
          _corDia,
          1,
        );
        if (dias.length <= 120) {
          for (var i = 0; i < dias.length; i++) {
            if (dias[i].dor != null) {
              c.drawCircle(
                p(i, dias[i].dor!.toDouble())!,
                2,
                Paint()..color = _corDia,
              );
            }
          }
        }
        linha(
          c,
          [for (var i = 0; i < dias.length; i++) p(i, dias[i].mmCurta)],
          _corMm7,
          2,
          conectar: true,
        );
        linha(
          c,
          [for (var i = 0; i < dias.length; i++) p(i, dias[i].mmLonga)],
          _corMm28,
          2.5,
          conectar: true,
        );
        for (var i = 0; i < dias.length; i++) {
          if (dias[i].mudancaMedicacao) {
            losango(c, Offset(m.x(i), m.y(10.3)), 5, _corMedicacao);
          }
        }
        m.rotulosX(c, _rotulosMes(dias), cs.onSurfaceVariant);
      }, descricao: 'Gráfico da dor máxima diária com médias móveis'),
    );
  }
}

class _GraficoTreino extends StatelessWidget {
  const _GraficoTreino(this.dias);
  final List<Dia> dias;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      children: [
        Cartao(
          titulo: 'Dor no treino',
          subtitulo: 'Média dos últimos 5 e 20 treinos.',
          legenda: const [
            (_corTreino, 'Últimos 5'),
            (_corTreinoLongo, 'Últimos 20'),
          ],
          filho: grafico(
            200,
            (dias.length, dias.lastOrNull?.data, cs.brightness),
            (c, s) {
              final m = Moldura(s, minY: 0, maxY: 10, n: dias.length);
              m.grade(
                c,
                cs.outlineVariant.withValues(alpha: .5),
                cs.onSurfaceVariant,
                const [0, 2, 4, 6, 8, 10],
              );
              Offset? p(int i, double? v) =>
                  v == null ? null : Offset(m.x(i), m.y(v));
              linha(
                c,
                [
                  for (var i = 0; i < dias.length; i++)
                    p(i, dias[i].treinoCurta),
                ],
                _corTreino,
                2,
                conectar: true,
              );
              linha(
                c,
                [
                  for (var i = 0; i < dias.length; i++)
                    p(i, dias[i].treinoLonga),
                ],
                _corTreinoLongo,
                3,
                conectar: true,
              );
              m.rotulosX(c, _rotulosMes(dias), cs.onSurfaceVariant);
            },
          ),
        ),
        Cartao(
          titulo: 'Treinos por semana',
          subtitulo: 'Média de 14 e de 28 dias.',
          legenda: const [
            (Color(0xFFB2B2B2), '14 dias'),
            (Color(0xFF727272), '28 dias'),
          ],
          filho: grafico(
            160,
            (dias.length, dias.lastOrNull?.data, cs.brightness),
            (c, s) {
              final maxY = math.max(
                4.0,
                dias
                    .map((d) => d.treinosSemanaCurta ?? 0)
                    .fold(0.0, math.max)
                    .ceilToDouble(),
              );
              final m = Moldura(s, minY: 0, maxY: maxY, n: dias.length);
              m.grade(
                c,
                cs.outlineVariant.withValues(alpha: .5),
                cs.onSurfaceVariant,
                [for (var v = 0; v <= maxY; v += 2) v],
              );
              Offset? p(int i, double? v) =>
                  v == null ? null : Offset(m.x(i), m.y(v));
              linha(
                c,
                [
                  for (var i = 0; i < dias.length; i++)
                    p(i, dias[i].treinosSemanaCurta),
                ],
                const Color(0xFFB2B2B2),
                1.5,
                conectar: true,
              );
              linha(
                c,
                [
                  for (var i = 0; i < dias.length; i++)
                    p(i, dias[i].treinosSemanaLonga),
                ],
                const Color(0xFF727272),
                3,
                conectar: true,
              );
              m.rotulosX(c, _rotulosMes(dias), cs.onSurfaceVariant);
            },
          ),
        ),
      ],
    );
  }
}

class _Ultimos30 extends StatelessWidget {
  const _Ultimos30(this.dias);
  final List<Dia> dias;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    const faixas = [
      (10.9, corSono, 'Sono'),
      (11.6, corEmPe, 'Em pé'),
      (12.3, corEstresse, 'Estresse'),
      (13.0, _corMedicacao, 'Medicação'),
    ];
    return Cartao(
      titulo: 'Últimos 30 dias',
      subtitulo: dias.isEmpty
          ? null
          : 'Até ${dias.last.data.day}/${dias.last.data.month}. Marcadores e medicação nas faixas de cima.',
      legenda: const [
        (_corMm7, 'Média 7 dias'),
        (_corTreino, 'Dor no treino'),
        (corSono, 'Sono inadequado'),
        (corEmPe, 'Muito tempo em pé'),
        (corEstresse, 'Estresse alto'),
        (_corMedicacao, 'Mudança de medicação'),
      ],
      filho: grafico(300, (dias.length, dias.lastOrNull?.data, cs.brightness), (
        c,
        s,
      ) {
        final m = Moldura(s, minY: 0, maxY: 13.4, n: dias.length, esq: 52);
        m.grade(
          c,
          cs.outlineVariant.withValues(alpha: .5),
          cs.onSurfaceVariant,
          const [0, 2, 4, 6, 8, 10],
        );
        final w = m.larguraDia() * 0.72;
        for (var i = 0; i < dias.length; i++) {
          final d = dias[i];
          if (d.dor != null) {
            c.drawRRect(
              RRect.fromRectAndCorners(
                Rect.fromLTRB(
                  m.x(i) - w / 2,
                  m.y(d.dor!),
                  m.x(i) + w / 2,
                  m.y(0),
                ),
                topLeft: const Radius.circular(3),
                topRight: const Radius.circular(3),
              ),
              Paint()..color = coresDor[d.dor!],
            );
          }
          if (d.treino != null) {
            c.drawCircle(
              Offset(m.x(i), m.y(d.treino!)),
              4,
              Paint()..color = _corTreino,
            );
          }
          final marcas = [d.sono, d.emPe, d.estresse, d.mudancaMedicacao];
          for (var k = 0; k < 4; k++) {
            if (marcas[k]) {
              losango(
                c,
                Offset(m.x(i), m.y(faixas[k].$1)),
                math.min(5, w / 2),
                faixas[k].$2,
              );
            }
          }
        }
        for (final (y, _, nome) in faixas) {
          texto_(
            c,
            nome,
            Offset(m.area.left - 4, m.y(y)),
            cs.onSurfaceVariant,
            alinhar: 1,
            tamanho: 8,
          );
        }
        linha(
          c,
          [
            for (var i = 0; i < dias.length; i++)
              dias[i].mmCurta == null
                  ? null
                  : Offset(m.x(i), m.y(dias[i].mmCurta!)),
          ],
          _corMm7,
          2,
          conectar: true,
        );
        m.rotulosX(c, _rotulosDia(dias, 5), cs.onSurfaceVariant);
      }),
    );
  }
}

class _Amplitude extends StatelessWidget {
  const _Amplitude(this.meses);
  final List<ResumoMes> meses;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Cartao(
      titulo: 'Amplitude mensal da dor máxima',
      subtitulo: 'Linha = mínimo a máximo; caixa = média ± 1 desvio padrão; ponto = média.',
      filho: grafico(
        220,
        (meses.length, cs.brightness, meses.lastOrNull?.media),
        (c, s) {
          final m = Moldura(s, minY: 0, maxY: 10, n: meses.length);
          m.grade(
            c,
            cs.outlineVariant.withValues(alpha: .5),
            cs.onSurfaceVariant,
            const [0, 2, 4, 6, 8, 10],
          );
          final w = math.min(28.0, m.larguraDia() * 0.5);
          for (var i = 0; i < meses.length; i++) {
            final r = meses[i];
            c.drawLine(
              Offset(m.x(i), m.y(r.minimo)),
              Offset(m.x(i), m.y(r.maximo)),
              Paint()
                ..color = cs.onSurfaceVariant
                ..strokeWidth = 1.5,
            );
            if (r.dp != null) {
              c.drawRect(
                Rect.fromLTRB(
                  m.x(i) - w / 2,
                  m.y(math.min(10, r.media + r.dp!)),
                  m.x(i) + w / 2,
                  m.y(math.max(0, r.media - r.dp!)),
                ),
                Paint()..color = _corMm7.withValues(alpha: .75),
              );
            }
            c.drawCircle(
              Offset(m.x(i), m.y(r.media)),
              3.5,
              Paint()..color = Colors.white,
            );
          }
          m.rotulosX(c, [
            for (var i = 0; i < meses.length; i++)
              (i, _mesAno(diaDaChave('${meses[i].mes}-01'))),
          ], cs.onSurfaceVariant);
        },
      ),
    );
  }
}

class _PctMarcadores extends StatelessWidget {
  const _PctMarcadores(this.meses);
  final List<ResumoMes> meses;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Cartao(
      titulo: '% de dias com cada marcador, por mês',
      legenda: const [
        (corSono, 'Sono inadequado'),
        (corEmPe, 'Muito tempo em pé'),
        (corEstresse, 'Estresse alto'),
      ],
      filho: grafico(
        200,
        (meses.length, cs.brightness, meses.lastOrNull?.pctSono),
        (c, s) {
          final maxY = math.max(
            0.5,
            [
              for (final r in meses) ...[r.pctSono, r.pctEmPe, r.pctEstresse],
            ].fold(0.0, math.max),
          );
          final topo = (maxY * 10).ceil() / 10;
          final m = Moldura(s, minY: 0, maxY: topo, n: meses.length, esq: 34);
          m.grade(
            c,
            cs.outlineVariant.withValues(alpha: .5),
            cs.onSurfaceVariant,
            [for (var v = 0.0; v <= topo + 1e-9; v += topo / 4) v],
            rotulo: (v) => '${(v * 100).round()}%',
          );
          final w = math.min(14.0, m.larguraDia() * 0.25);
          for (var i = 0; i < meses.length; i++) {
            final vals = [
              (meses[i].pctSono, corSono),
              (meses[i].pctEmPe, corEmPe),
              (meses[i].pctEstresse, corEstresse),
            ];
            for (var k = 0; k < 3; k++) {
              final cx = m.x(i) + (k - 1) * w;
              c.drawRect(
                Rect.fromLTRB(
                  cx - w / 2 + 1,
                  m.y(vals[k].$1),
                  cx + w / 2 - 1,
                  m.y(0),
                ),
                Paint()..color = vals[k].$2,
              );
            }
          }
          m.rotulosX(c, [
            for (var i = 0; i < meses.length; i++)
              (i, _mesAno(diaDaChave('${meses[i].mes}-01'))),
          ], cs.onSurfaceVariant);
        },
      ),
    );
  }
}

class _TreinoMensal extends StatelessWidget {
  const _TreinoMensal(this.meses);
  final List<ResumoMes> meses;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Cartao(
      titulo: 'Treino por mês',
      subtitulo:
          'Treinos por semana (barras) e dor média após o treino (linha).',
      legenda: const [
        (Color(0xFFBFBFBF), 'Treinos por semana'),
        (_corTreino, 'Dor após o treino'),
      ],
      filho: grafico(
        200,
        (meses.length, cs.brightness, meses.lastOrNull?.treinos),
        (c, s) {
          final m = Moldura(s, minY: 0, maxY: 7, n: meses.length);
          m.grade(
            c,
            cs.outlineVariant.withValues(alpha: .5),
            cs.onSurfaceVariant,
            const [0, 1, 2, 3, 4, 5, 6, 7],
          );
          final w = math.min(28.0, m.larguraDia() * 0.5);
          for (var i = 0; i < meses.length; i++) {
            final porSemana = meses[i].treinos * 7 / meses[i].dias;
            c.drawRect(
              Rect.fromLTRB(
                m.x(i) - w / 2,
                m.y(math.min(7, porSemana)),
                m.x(i) + w / 2,
                m.y(0),
              ),
              Paint()..color = const Color(0xFFBFBFBF),
            );
          }
          final pts = [
            for (var i = 0; i < meses.length; i++)
              meses[i].dorTreino == null
                  ? null
                  : Offset(m.x(i), m.y(math.min(7, meses[i].dorTreino!))),
          ];
          linha(c, pts, _corTreino, 3);
          for (final p in pts.whereType<Offset>()) {
            c.drawCircle(p, 4, Paint()..color = _corTreino);
          }
          m.rotulosX(c, [
            for (var i = 0; i < meses.length; i++)
              (i, _mesAno(diaDaChave('${meses[i].mes}-01'))),
          ], cs.onSurfaceVariant);
        },
      ),
    );
  }
}

class _Calendario extends StatelessWidget {
  const _Calendario(this.dias);
  final List<Dia> dias;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final porMes = <DateTime, List<Dia>>{};
    for (final d in dias) {
      porMes.putIfAbsent(DateTime(d.data.year, d.data.month), () => []).add(d);
    }
    final meses = porMes.keys.toList()..sort((a, b) => b.compareTo(a));
    const semana = ['D', 'S', 'T', 'Q', 'Q', 'S', 'S'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'Cor = dor máxima do dia. Pontinhos = nº de marcadores (sono, em pé, estresse).',
            style: t.bodySmall,
          ),
        ),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final mes in meses)
              SizedBox(
                width: 300,
                child: Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _mesAno(mes),
                          style: t.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        GridView.count(
                          crossAxisCount: 7,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 3,
                          crossAxisSpacing: 3,
                          children: [
                            for (final s in semana)
                              Center(child: Text(s, style: t.labelSmall)),
                            for (var k = 0; k < mes.weekday % 7; k++)
                              const SizedBox.shrink(),
                            for (
                              var dia = 1;
                              dia <= DateTime(mes.year, mes.month + 1, 0).day;
                              dia++
                            )
                              () {
                                final d = porMes[mes]!
                                    .where((x) => x.data.day == dia)
                                    .firstOrNull;
                                final dor = d?.dor;
                                return Tooltip(
                                  message: dor == null
                                      ? '$dia: sem registro'
                                      : '$dia: dor $dor, ${d!.marcadores} marcador(es)',
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: dor == null
                                          ? cs.surfaceContainerHighest
                                                .withValues(alpha: .5)
                                          : coresDor[dor],
                                      borderRadius: BorderRadius.circular(5),
                                    ),
                                    child: Stack(
                                      children: [
                                        Center(
                                          child: Text(
                                            dor == null ? '$dia' : '$dor',
                                            style: TextStyle(
                                              fontSize: 12,
                                              fontWeight: dor == null
                                                  ? FontWeight.w400
                                                  : FontWeight.w700,
                                              color: dor == null
                                                  ? cs.onSurfaceVariant
                                                  : const Color(0xFF1B1F27),
                                            ),
                                          ),
                                        ),
                                        if ((d?.marcadores ?? 0) > 0)
                                          Positioned(
                                            bottom: 2,
                                            left: 0,
                                            right: 0,
                                            child: Text(
                                              '•' * d!.marcadores,
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 8,
                                                height: 1,
                                                color: Color(0xFF1B1F27),
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              }(),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _Marcadores extends StatelessWidget {
  const _Marcadores(this.a, this.totalDias);
  final AnaliseMarcadores a;
  final int totalDias;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final efeitos = a.efeitos;
    final lim = [
      for (final e in efeitos) ...[
        e.icMesmoDia?.$1,
        e.icMesmoDia?.$2,
        e.icDiaSeguinte?.$1,
        e.icDiaSeguinte?.$2,
        e.mesmoDia,
        e.diaSeguinte,
      ],
    ].whereType<double>().fold(1.0, (m, v) => math.max(m, v.abs()));
    final escala = (lim + 0.5).ceilToDouble();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Cartao(
          titulo: 'Efeito de cada marcador na dor máxima',
          subtitulo: 'Pontos de dor a mais nos dias com o marcador, descontada a tendência (média de 28 dias). Traço = intervalo de confiança de 95%.',
          legenda: const [
            (_corMm28, 'Mesmo dia'),
            (Color(0xFFE88A8A), 'Dia seguinte'),
          ],
          filho: Column(
            children: [
              for (final e in efeitos)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 120,
                        child: Text(
                          '${e.nome}\n${e.dias} dias',
                          style: t.bodySmall,
                        ),
                      ),
                      Expanded(
                        child: grafico(
                          44,
                          (e.mesmoDia, e.diaSeguinte, escala, cs.brightness),
                          (c, s) {
                            double x(double v) =>
                                s.width / 2 + v / escala * (s.width / 2 - 8);
                            c.drawLine(
                              Offset(x(0), 0),
                              Offset(x(0), s.height),
                              Paint()
                                ..color = cs.outline
                                ..strokeWidth = 1,
                            );
                            void ponto(
                              double? v,
                              (double, double)? ic,
                              double y,
                              Color cor,
                            ) {
                              if (v == null) return;
                              if (ic != null) {
                                c.drawLine(
                                  Offset(x(ic.$1), y),
                                  Offset(x(ic.$2), y),
                                  Paint()
                                    ..color = cor
                                    ..strokeWidth = 2,
                                );
                              }
                              c.drawCircle(
                                Offset(x(v), y),
                                5,
                                Paint()..color = cor,
                              );
                              texto_(
                                c,
                                _sinal(v),
                                Offset(x(v), y - 11),
                                cs.onSurface,
                                alinhar: 0,
                                tamanho: 9,
                              );
                            }

                            ponto(
                              e.mesmoDia,
                              e.icMesmoDia,
                              s.height * 0.42,
                              _corMm28,
                            );
                            ponto(
                              e.diaSeguinte,
                              e.icDiaSeguinte,
                              s.height * 0.85,
                              const Color(0xFFE88A8A),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              Row(
                children: [
                  const SizedBox(width: 120),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(_sinal(-escala), style: t.labelSmall),
                        Text('0', style: t.labelSmall),
                        Text(_sinal(escala), style: t.labelSmall),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Cartao(
          titulo: 'Detalhe por marcador',
          filho: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 16,
              columns: const [
                DataColumn(label: Text('Marcador')),
                DataColumn(label: Text('Dias'), numeric: true),
                DataColumn(label: Text('Mesmo dia'), numeric: true),
                DataColumn(label: Text('IC 95%')),
                DataColumn(label: Text('Dia seguinte'), numeric: true),
                DataColumn(label: Text('IC 95%')),
                DataColumn(label: Text('Dias só\ncom ele'), numeric: true),
                DataColumn(label: Text('Efeito só\ncom ele'), numeric: true),
              ],
              rows: [
                for (final e in efeitos)
                  DataRow(
                    cells: [
                      DataCell(Text(e.nome)),
                      DataCell(Text('${e.dias}')),
                      DataCell(Text(_sinal(e.mesmoDia))),
                      DataCell(
                        Text(
                          e.icMesmoDia == null
                              ? '–'
                              : '${_sinal(e.icMesmoDia!.$1)} a ${_sinal(e.icMesmoDia!.$2)}',
                        ),
                      ),
                      DataCell(Text(_sinal(e.diaSeguinte))),
                      DataCell(
                        Text(
                          e.icDiaSeguinte == null
                              ? '–'
                              : '${_sinal(e.icDiaSeguinte!.$1)} a ${_sinal(e.icDiaSeguinte!.$2)}',
                        ),
                      ),
                      DataCell(Text('${e.diasSo}')),
                      DataCell(Text(_sinal(e.efeitoSo))),
                    ],
                  ),
              ],
            ),
          ),
        ),
        Cartao(
          titulo: 'Por número de marcadores no dia',
          filho: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columnSpacing: 16,
              columns: const [
                DataColumn(label: Text('Nº')),
                DataColumn(label: Text('Dias'), numeric: true),
                DataColumn(label: Text('Média da dor'), numeric: true),
                DataColumn(label: Text('Desvio vs\ntendência'), numeric: true),
              ],
              rows: [
                for (final l in a.porQuantidade)
                  DataRow(
                    cells: [
                      DataCell(Text('${l.quantidade}')),
                      DataCell(Text('${l.dias}')),
                      DataCell(Text(l.mediaDor?.toStringAsFixed(1) ?? '–')),
                      DataCell(Text(_sinal(l.desvioMedio))),
                    ],
                  ),
              ],
            ),
          ),
        ),
        Text(
          'Autocorrelação de 1 dia: ${a.autocorrelacao?.toStringAsFixed(2) ?? '–'} (fator do IC ${a.fator.toStringAsFixed(2)}).\n\n'
          'Como ler: dados observacionais de uma pessoa; associação não é causa. A dor de um dia pode piorar o sono '
          'ou aumentar o estresse percebido (causalidade reversa). Marcadores podem ocorrer juntos: veja o efeito só com '
          'o marcador. Dias seguidos não são independentes, por isso o intervalo é corrigido pela autocorrelação.',
          style: t.bodySmall,
        ),
      ],
    );
  }
}

class _Remedios extends StatelessWidget {
  const _Remedios(this.dias);
  final List<Dia> dias;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final t = Theme.of(context).textTheme;
    const outros = [
      ('ultracet', 'Ultracet', Color(0xFF1F77B4)),
      ('diclofenaco', 'Diclofenaco', Color(0xFF9467BD)),
      ('dorflex', 'Dorflex', Color(0xFF17BECF)),
    ];
    final com = dias.where((d) => d.registro != null).toList();
    final mediaDip = media([for (final d in com) d.dipirona.toDouble()]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Cartao(
          titulo: 'Dipirona e dor',
          subtitulo: 'Barras = dipirona (mg, escala à direita); linha = média de 7 dias da dor; faixas = outros remédios.',
          legenda: [
            (const Color(0xFFF2B880), 'Dipirona'),
            (_corMm7, 'Dor (média 7 dias)'),
            for (final o in outros) (o.$3, o.$2),
          ],
          filho: grafico(
            260,
            (dias.length, dias.lastOrNull?.data, cs.brightness),
            (c, s) {
              final maxMg = math
                  .max(2000, dias.map((d) => d.dipirona).fold(0, math.max))
                  .toDouble();
              final m = Moldura(
                s,
                minY: 0,
                maxY: 12.4,
                n: dias.length,
                dir: 34,
              );
              m.grade(
                c,
                cs.outlineVariant.withValues(alpha: .5),
                cs.onSurfaceVariant,
                const [0, 2, 4, 6, 8, 10],
              );
              for (final v in [0.0, maxMg / 2, maxMg]) {
                texto_(
                  c,
                  '${v.round()}',
                  Offset(m.area.right + 3, m.y(v / maxMg * 10)),
                  cs.onSurfaceVariant,
                  tamanho: 9,
                );
              }
              final w = math.max(1.0, m.larguraDia() * 0.7);
              for (var i = 0; i < dias.length; i++) {
                final d = dias[i];
                if (d.dipirona > 0) {
                  c.drawRect(
                    Rect.fromLTRB(
                      m.x(i) - w / 2,
                      m.y(d.dipirona / maxMg * 10),
                      m.x(i) + w / 2,
                      m.y(0),
                    ),
                    Paint()..color = const Color(0xFFF2B880),
                  );
                }
                for (var k = 0; k < outros.length; k++) {
                  if (d.registro?[outros[k].$1] == true) {
                    losango(
                      c,
                      Offset(m.x(i), m.y(10.8 + k * 0.7)),
                      math.min(4.5, math.max(2, w / 2)),
                      outros[k].$3,
                    );
                  }
                }
              }
              linha(
                c,
                [
                  for (var i = 0; i < dias.length; i++)
                    dias[i].mmCurta == null
                        ? null
                        : Offset(m.x(i), m.y(dias[i].mmCurta!)),
                ],
                _corMm7,
                2,
                conectar: true,
              );
              m.rotulosX(
                c,
                dias.length <= 31 ? _rotulosDia(dias, 5) : _rotulosMes(dias),
                cs.onSurfaceVariant,
              );
            },
          ),
        ),
        Cartao(
          titulo: 'No período',
          filho: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Dipirona: média de ${mediaDip?.round() ?? 0} mg por dia; usada em ${com.where((d) => d.dipirona > 0).length} de ${com.length} dias.',
                style: t.bodyMedium,
              ),
              for (final o in outros)
                Text(
                  '${o.$2}: ${com.where((d) => d.registro?[o.$1] == true).length} dias.',
                  style: t.bodyMedium,
                ),
            ],
          ),
        ),
      ],
    );
  }
}
