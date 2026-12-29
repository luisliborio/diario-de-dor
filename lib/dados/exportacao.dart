import '../campos.dart';
import 'registro.dart';

/// Monta um CSV com todos os dias preenchidos, nas mesmas colunas da aba
/// "Registros Diários" da planilha. Usa ponto e vírgula porque é o separador
/// que o Excel em português espera. O arquivo também pode ser aberto no Google
/// Sheets e importado de volta pelo próprio app.
String exportarCsv(Iterable<Registro> registros, {bool comObs = true}) {
  final colunas = [
    for (final c in campos)
      if (c.colunaPlanilha != null && (comObs || c.id != 'obs')) c,
  ];
  final linhas = <List<String>>[
    ['Data', for (final c in colunas) c.colunaPlanilha!],
  ];
  final dias = registros.where((r) => r.temDado).toList()
    ..sort((a, b) => a.data.compareTo(b.data));
  for (final r in dias) {
    linhas.add([_data(r.data), for (final c in colunas) _texto(c, r[c.id])]);
  }
  return linhas.map((l) => l.map(_celula).join(';')).join('\r\n');
}

String _data(String chave) {
  final d = diaDaChave(chave);
  String dois(int n) => n.toString().padLeft(2, '0');
  return '${dois(d.day)}/${dois(d.month)}/${d.year}';
}

String _texto(Campo c, Object? v) => switch (c.tipo) {
  TipoCampo.marcador => v == true ? 'TRUE' : 'FALSE',
  TipoCampo.multipla => v is List ? v.join('; ') : '',
  _ => v?.toString() ?? '',
};

String _celula(String s) =>
    RegExp(r'[";\r\n]').hasMatch(s) ? '"${s.replaceAll('"', '""')}"' : s;

/// Nome do arquivo com a data de hoje, ex.: diario-de-dor-2026-12-14.csv
String nomeDoArquivo(DateTime hoje) => 'diario-de-dor-${chaveDoDia(hoje)}.csv';
