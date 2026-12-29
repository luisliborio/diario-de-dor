import '../campos.dart';

/// Data no formato do banco (aaaa-mm-dd), sempre no fuso do aparelho.
String chaveDoDia(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime diaDaChave(String chave) {
  final p = chave.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

/// Um dia do diário. Os valores ficam num mapa indexado pelo id do campo do
/// catálogo, para que novos campos não exijam mudar esta classe.
class Registro {
  Registro({
    required this.data,
    Map<String, Object?>? valores,
    DateTime? atualizadoEm,
    this.origem = 'app',
    this.pendente = false,
  }) : valores = {for (final c in campos) c.id: c.padrao, ...?valores},
       atualizadoEm =
           atualizadoEm ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);

  /// aaaa-mm-dd
  final String data;
  final Map<String, Object?> valores;
  final DateTime atualizadoEm;
  final String origem;

  /// Alterado no aparelho e ainda não enviado ao banco.
  final bool pendente;

  bool get registrado => valores['dor_maxima'] != null;

  /// Algum campo foi preenchido, mesmo que falte a dor do dia.
  bool get temDado => campos.any((c) {
    final v = valores[c.id];
    return !(v == c.padrao || (v is List && v.isEmpty) || v == '');
  });

  Object? operator [](String campo) => valores[campo];

  Registro com(String campo, Object? valor, {DateTime? agora}) => Registro(
    data: data,
    valores: {...valores, campo: valor},
    atualizadoEm: (agora ?? DateTime.now()).toUtc(),
    origem: origem,
    pendente: true,
  );

  Registro enviado() => Registro(
    data: data,
    valores: valores,
    atualizadoEm: atualizadoEm,
    origem: origem,
  );

  /// Formato das colunas da tabela `registros`.
  Map<String, Object?> paraBanco() => {
    'data': data,
    ...valores,
    'origem': origem,
    'atualizado_em': atualizadoEm.toUtc().toIso8601String(),
  };

  factory Registro.doBanco(Map<String, dynamic> m) => Registro(
    data: m['data'] as String,
    valores: {
      for (final c in campos)
        if (m.containsKey(c.id)) c.id: _normalizar(c, m[c.id]),
    },
    atualizadoEm: DateTime.parse(m['atualizado_em'] as String).toUtc(),
    origem: (m['origem'] as String?) ?? 'app',
  );

  /// Formato guardado no aparelho.
  Map<String, Object?> paraLocal() => {...paraBanco(), 'pendente': pendente};

  factory Registro.doLocal(Map<String, Object?> m) {
    final r = Registro.doBanco(Map<String, dynamic>.from(m));
    return Registro(
      data: r.data,
      valores: r.valores,
      atualizadoEm: r.atualizadoEm,
      origem: r.origem,
      pendente: m['pendente'] == true,
    );
  }

  static Object? _normalizar(Campo c, Object? v) => switch (c.tipo) {
    TipoCampo.multipla =>
      v == null ? const <String>[] : List<String>.from(v as List),
    TipoCampo.escala || TipoCampo.escalaOpcional => (v as num?)?.toInt(),
    TipoCampo.numero => (v as num?)?.toInt() ?? 0,
    TipoCampo.marcador => v == true,
    TipoCampo.texto => (v as String?) ?? '',
  };
}
