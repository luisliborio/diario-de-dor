import 'dart:math' as math;

import 'package:csv/csv.dart';

import '../campos.dart';
import 'registro.dart';

/// Resultado da leitura do CSV da planilha, antes de gravar.
class LeituraPlanilha {
  LeituraPlanilha(this.registros, this.problemas, this.vazias);

  final List<Registro> registros;

  /// Linhas que não puderam ser lidas, com o motivo.
  final List<String> problemas;

  /// Linhas com data mas sem nenhum dado (dias futuros já preparados na planilha).
  final int vazias;
}

/// Lê o CSV da aba "Registros Diários" baixado do Google Sheets.
///
/// Acha a linha de cabeçalho pela coluna "Máxima do dia" e liga cada coluna ao
/// campo do catálogo pelo nome. A primeira coluna é a data (dd/mm/aaaa).
LeituraPlanilha lerPlanilha(String texto) {
  final linhas = csv.decode(texto.replaceFirst('﻿', ''));
  final iCab = linhas.indexWhere(
    (l) => l.any((c) => c.toString().trim() == 'Máxima do dia'),
  );
  if (iCab < 0) {
    return LeituraPlanilha([], [
      'Não achei a coluna "Máxima do dia". Baixe a aba Registros Diários como CSV.',
    ], 0);
  }
  final cab = [for (final c in linhas[iCab]) c.toString().trim()];
  final colunas = <Campo, int>{
    for (final c in campos)
      if (c.colunaPlanilha != null && cab.contains(c.colunaPlanilha))
        c: cab.indexOf(c.colunaPlanilha!),
  };

  final registros = <String, Registro>{};
  final problemas = <String>[];
  var vazias = 0;
  for (var i = iCab + 1; i < linhas.length; i++) {
    final l = [for (final c in linhas[i]) c.toString().trim()];
    if (l.isEmpty || l.first.isEmpty) continue;
    final n = i + 1; // número da linha como aparece na planilha
    final data = _data(l.first);
    if (data == null) {
      problemas.add('Linha $n: data "${l.first}" não reconhecida.');
      continue;
    }
    final valores = <String, Object?>{};
    var erro = false;
    for (final MapEntry(key: c, value: col) in colunas.entries) {
      final bruto = col < l.length ? l[col] : '';
      try {
        valores[c.id] = _valor(c, bruto);
      } on FormatException catch (e) {
        problemas.add('Linha $n (${l.first}): ${c.rotulo} ${e.message}.');
        erro = true;
      }
    }
    if (erro) continue;
    final r = Registro(data: data, valores: valores, origem: 'importacao');
    if (!_temDado(r)) {
      vazias++;
      continue;
    }
    if (registros.containsKey(data)) {
      problemas.add('Linha $n: data ${l.first} repetida; ficou a última.');
    }
    registros[data] = r;
  }
  final lista = registros.values.toList()
    ..sort((a, b) => a.data.compareTo(b.data));
  return LeituraPlanilha(lista, problemas, vazias);
}

String? _data(String s) {
  final m = RegExp(r'^(\d{1,2})/(\d{1,2})/(\d{4})$').firstMatch(s);
  if (m == null) return null;
  final d = DateTime(int.parse(m[3]!), int.parse(m[2]!), int.parse(m[1]!));
  if (d.day != int.parse(m[1]!)) return null; // ex.: 31/02
  return chaveDoDia(d);
}

Object? _valor(Campo c, String s) {
  switch (c.tipo) {
    case TipoCampo.escala:
    case TipoCampo.escalaOpcional:
      if (s.isEmpty) return null;
      final v = int.tryParse(s);
      if (v == null || v < 0 || v > 10) {
        throw FormatException('"$s" não é um número de 0 a 10');
      }
      return v;
    case TipoCampo.numero:
      if (s.isEmpty) return 0;
      final v = num.tryParse(s.replaceAll(',', '.'));
      if (v == null || v < 0) throw FormatException('"$s" não é um número');
      return v.round();
    case TipoCampo.marcador:
      final t = s.toUpperCase();
      if (t == 'TRUE' || t == 'VERDADEIRO') return true;
      if (t.isEmpty || t == 'FALSE' || t == 'FALSO') return false;
      throw FormatException('"$s" não é verdadeiro/falso');
    case TipoCampo.multipla:
      return [
        for (final p in s.split(RegExp(r'[;|]')))
          if (p.trim().isNotEmpty) p.trim(),
      ];
    case TipoCampo.texto:
      return s;
  }
}

bool _temDado(Registro r) => campos.any((c) {
  final v = r[c.id];
  return !(v == c.padrao || (v is List && v.isEmpty) || v == '');
});

/// Uma linha da tabela mensal, com as mesmas contas da aba Mensal da planilha.
class ResumoMes {
  ResumoMes(
    this.mes,
    this.dias,
    this.media,
    this.dp,
    this.minimo,
    this.maximo,
    this.dorTreino,
    this.treinos,
    this.pctSono,
    this.pctEmPe,
    this.pctEstresse,
  );

  /// aaaa-mm
  final String mes;
  final int dias;
  final double media;
  final double? dp;
  final int minimo, maximo;
  final double? dorTreino;
  final int treinos;
  final double pctSono, pctEmPe, pctEstresse;
}

List<ResumoMes> resumoMensal(Iterable<Registro> registros) {
  final porMes = <String, List<Registro>>{};
  for (final r in registros.where((r) => r.registrado)) {
    porMes.putIfAbsent(r.data.substring(0, 7), () => []).add(r);
  }
  final meses = porMes.keys.toList()..sort();
  return [
    for (final m in meses)
      () {
        final rs = porMes[m]!;
        final dor = [for (final r in rs) (r['dor_maxima'] as int).toDouble()];
        final treino = [
          for (final r in rs)
            if (r['dor_treino'] != null) (r['dor_treino'] as int).toDouble(),
        ];
        double pct(String id) =>
            rs.where((r) => r[id] == true).length / rs.length;
        return ResumoMes(
          m,
          rs.length,
          _media(dor),
          _dp(dor),
          dor.reduce(math.min).toInt(),
          dor.reduce(math.max).toInt(),
          treino.isEmpty ? null : _media(treino),
          treino.length,
          pct('sono_inadequado'),
          pct('muito_tempo_em_pe'),
          pct('estresse_alto'),
        );
      }(),
  ];
}

double _media(List<double> x) => x.reduce((a, b) => a + b) / x.length;

/// Desvio padrão amostral, como a função DESVPAD (STDEV) da planilha.
double? _dp(List<double> x) {
  if (x.length < 2) return null;
  final m = _media(x);
  return math.sqrt(
    x.map((v) => (v - m) * (v - m)).reduce((a, b) => a + b) / (x.length - 1),
  );
}
