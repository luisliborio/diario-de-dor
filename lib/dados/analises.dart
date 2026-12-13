import 'dart:math' as math;

import 'registro.dart';

/// Parâmetros das análises, os mesmos da aba Cálculos da planilha.
class Parametros {
  const Parametros({
    this.janelaCurta = 7,
    this.janelaLonga = 28,
    this.treinosCurta = 5,
    this.treinosLonga = 20,
    this.densidadeDias = 14,
    this.palavrasMedicacao = '',
  });

  final int janelaCurta, janelaLonga, treinosCurta, treinosLonga, densidadeDias;

  /// Expressão regular, ex.: "remédio a|remédio b".
  final String palavrasMedicacao;
}

/// Um dia da série, com tudo o que os gráficos usam. Campos nulos = sem valor.
class Dia {
  Dia(this.data, this.registro);

  final DateTime data;
  final Registro? registro;

  int? get dor => registro?['dor_maxima'] as int?;
  int? get treino => dor == null ? null : registro?['dor_treino'] as int?;
  bool _m(String id) => registro?[id] == true;
  bool get sono => _m('sono_inadequado');
  bool get emPe => _m('muito_tempo_em_pe');
  bool get estresse => _m('estresse_alto');
  int get marcadores => [sono, emPe, estresse].where((x) => x).length;
  int get dipirona => (registro?['dipirona_mg'] as int?) ?? 0;

  double? mmCurta, mmLonga, dpLonga;
  double? treinoCurta, treinoLonga, treinosSemanaCurta, treinosSemanaLonga;

  /// Máxima do dia menos a média móvel longa (a "tendência").
  double? desvio;

  /// Desvio do dia seguinte.
  double? desvioSeguinte;
  bool mudancaMedicacao = false;
}

/// Monta a série dia a dia, do primeiro ao último registro, com as mesmas
/// fórmulas da aba Cálculos (janelas contadas em dias de calendário).
List<Dia> serie(
  Iterable<Registro> registros, [
  Parametros p = const Parametros(),
]) {
  final porData = {for (final r in registros) r.data: r};
  final datas =
      porData.values.where((r) => r.registrado).map((r) => r.data).toList()
        ..sort();
  if (datas.isEmpty) return [];
  final ini = diaDaChave(datas.first), fim = diaDaChave(datas.last);
  RegExp? palavras;
  if (p.palavrasMedicacao.trim().isNotEmpty) {
    try {
      palavras = RegExp(p.palavrasMedicacao.trim().toLowerCase());
    } on FormatException {
      palavras = null;
    }
  }

  final dias = <Dia>[];
  for (var d = ini; !d.isAfter(fim); d = DateTime(d.year, d.month, d.day + 1)) {
    dias.add(Dia(d, porData[chaveDoDia(d)]));
  }
  final treinos = <int>[];
  for (var i = 0; i < dias.length; i++) {
    final d = dias[i];
    if (d.treino != null) treinos.add(d.treino!);
    if (d.dor == null) continue;
    List<double> janela(int n) => [
      for (var k = math.max(0, i - n + 1); k <= i; k++)
        if (dias[k].dor != null) dias[k].dor!.toDouble(),
    ];
    d.mmCurta = media(janela(p.janelaCurta));
    final longa = janela(p.janelaLonga);
    d.mmLonga = media(longa);
    d.dpLonga = dp(longa);
    d.desvio = d.dor! - d.mmLonga!;
    if (treinos.length >= p.treinosCurta) {
      d.treinoCurta = media([
        for (final t in treinos.sublist(treinos.length - p.treinosCurta))
          t.toDouble(),
      ]);
    }
    if (treinos.length >= p.treinosLonga) {
      d.treinoLonga = media([
        for (final t in treinos.sublist(treinos.length - p.treinosLonga))
          t.toDouble(),
      ]);
    }
    double? densidade(int n) => i + 1 < n
        ? null
        : [for (var k = i - n + 1; k <= i; k++) dias[k].treino]
                  .whereType<int>()
                  .length *
              7 /
              n;
    d.treinosSemanaCurta = densidade(p.densidadeDias);
    d.treinosSemanaLonga = densidade(p.janelaLonga);
    final ctx = (d.registro?['contexto'] as List?) ?? const [];
    final obs = ((d.registro?['obs'] as String?) ?? '').toLowerCase();
    d.mudancaMedicacao =
        ctx.contains('Mudança de medicação') ||
        (palavras?.hasMatch(obs) ?? false);
  }
  for (var i = 0; i + 1 < dias.length; i++) {
    if (dias[i].dor != null && dias[i + 1].dor != null) {
      dias[i].desvioSeguinte = dias[i + 1].desvio;
    }
  }
  return dias;
}

double? media(List<double> x) =>
    x.isEmpty ? null : x.reduce((a, b) => a + b) / x.length;

/// Desvio padrão amostral (DESVPAD / STDEV).
double? dp(List<double> x) {
  final v = variancia(x);
  return v == null ? null : math.sqrt(v);
}

double? variancia(List<double> x) {
  if (x.length < 2) return null;
  final m = media(x)!;
  return x.map((v) => (v - m) * (v - m)).reduce((a, b) => a + b) /
      (x.length - 1);
}

double? correlacao(List<double> a, List<double> b) {
  if (a.length < 3) return null;
  final ma = media(a)!, mb = media(b)!;
  var sab = 0.0, saa = 0.0, sbb = 0.0;
  for (var i = 0; i < a.length; i++) {
    sab += (a[i] - ma) * (b[i] - mb);
    saa += (a[i] - ma) * (a[i] - ma);
    sbb += (b[i] - mb) * (b[i] - mb);
  }
  return saa == 0 || sbb == 0 ? null : sab / math.sqrt(saa * sbb);
}

class Efeito {
  Efeito(
    this.nome,
    this.dias,
    this.mesmoDia,
    this.icMesmoDia,
    this.diaSeguinte,
    this.icDiaSeguinte,
    this.diasSo,
    this.efeitoSo,
  );
  final String nome;
  final int dias;
  final double? mesmoDia, diaSeguinte, efeitoSo;
  final (double, double)? icMesmoDia, icDiaSeguinte;
  final int diasSo;
}

class LinhaPorQuantidade {
  LinhaPorQuantidade(
    this.quantidade,
    this.dias,
    this.mediaDor,
    this.desvioMedio,
  );
  final int quantidade, dias;
  final double? mediaDor, desvioMedio;
}

class AnaliseMarcadores {
  AnaliseMarcadores(
    this.porQuantidade,
    this.efeitos,
    this.autocorrelacao,
    this.fator,
  );
  final List<LinhaPorQuantidade> porQuantidade;
  final List<Efeito> efeitos;
  final double? autocorrelacao;
  final double fator;
}

/// As contas da aba Marcadores.
AnaliseMarcadores analisarMarcadores(List<Dia> dias) {
  final com = dias.where((d) => d.dor != null).toList();
  final pares = com.where((d) => d.desvioSeguinte != null).toList();
  final r = correlacao(
    [for (final d in pares) d.desvio!],
    [for (final d in pares) d.desvioSeguinte!],
  );
  final rr = math.max(0.0, r ?? 0);
  final fator = math.sqrt((1 + rr) / (1 - rr));

  final porQtd = [
    for (var q = 0; q <= 3; q++)
      () {
        final g = com.where((d) => d.marcadores == q).toList();
        return LinhaPorQuantidade(
          q,
          g.length,
          media([for (final d in g) d.dor!.toDouble()]),
          media([for (final d in g) d.desvio!]),
        );
      }(),
  ]..removeWhere((l) => l.quantidade == 3 && l.dias == 0);

  (double?, (double, double)?) efeito(
    bool Function(Dia) tem,
    double? Function(Dia) valor,
  ) {
    final a = [for (final d in com.where(tem)) valor(d)]
        .whereType<double>()
        .toList();
    final b = [for (final d in com.where((d) => !tem(d))) valor(d)]
        .whereType<double>()
        .toList();
    final ma = media(a), mb = media(b);
    if (ma == null || mb == null) return (null, null);
    final e = ma - mb;
    final va = variancia(a), vb = variancia(b);
    if (va == null || vb == null) return (e, null);
    final se = math.sqrt(va / a.length + vb / b.length) * fator;
    return (e, (e - 1.96 * se, e + 1.96 * se));
  }

  Efeito calc(String nome, bool Function(Dia) tem) {
    final (mesmo, icMesmo) = efeito(tem, (d) => d.desvio);
    final (seguinte, icSeguinte) = efeito(tem, (d) => d.desvioSeguinte);
    final so = com.where((d) => tem(d) && d.marcadores == 1).toList();
    final nenhum = media([
      for (final d in com.where((d) => d.marcadores == 0)) d.desvio!,
    ]);
    final ms = media([for (final d in so) d.desvio!]);
    return Efeito(
      nome,
      com.where(tem).length,
      mesmo,
      icMesmo,
      seguinte,
      icSeguinte,
      so.length,
      ms == null || nenhum == null ? null : ms - nenhum,
    );
  }

  return AnaliseMarcadores(
    porQtd,
    [
      calc('Sono inadequado', (d) => d.sono),
      calc('Muito tempo em pé', (d) => d.emPe),
      calc('Estresse alto', (d) => d.estresse),
    ],
    r,
    fator,
  );
}
