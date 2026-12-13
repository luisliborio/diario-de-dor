import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../dados/diario.dart';
import '../dados/importacao.dart';
import '../dados/registro.dart';

/// Importa o histórico a partir do CSV da aba Registros Diários.
class TelaImportar extends StatefulWidget {
  const TelaImportar({super.key, required this.diario});
  final Diario diario;

  @override
  State<TelaImportar> createState() => _TelaImportarState();
}

class _TelaImportarState extends State<TelaImportar> {
  LeituraPlanilha? _leitura;
  String? _arquivo;
  bool _gravando = false;
  int? _gravados;

  Future<void> _escolher() async {
    final f = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['csv'],
    );
    if (f == null) return;
    final texto = utf8.decode(await f.readAsBytes(), allowMalformed: true);
    setState(() {
      _arquivo = f.name;
      _leitura = lerPlanilha(texto);
      _gravados = null;
    });
  }

  Future<void> _importar() async {
    setState(() => _gravando = true);
    final n = await widget.diario.importar(_leitura!.registros);
    if (mounted) {
      setState(() {
        _gravando = false;
        _gravados = n;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final l = _leitura;
    return Scaffold(
      appBar: AppBar(title: const Text('Importar da planilha')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_gravados == null) ...[
            const Text(
              '1. Na planilha, abra a aba Registros Diários.\n'
              '2. Arquivo > Fazer download > Valores separados por vírgula (.csv).\n'
              '3. Escolha aqui o arquivo baixado. Nada é gravado antes de você confirmar.',
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _gravando ? null : _escolher,
              icon: const Icon(Icons.upload_file),
              label: Text(_arquivo ?? 'Escolher arquivo CSV'),
            ),
          ],
          if (l != null && _gravados == null) ...[
            const SizedBox(height: 24),
            Text('Prévia', style: t.titleLarge),
            const SizedBox(height: 8),
            if (l.registros.isNotEmpty)
              Text(
                '${l.registros.length} dias, de ${_br(l.registros.first.data)} '
                'a ${_br(l.registros.last.data)}.',
              ),
            if (l.vazias > 0)
              Text(
                '${l.vazias} linhas sem dados (dias futuros) serão ignoradas.',
              ),
            if (widget.diario.jaNoApp(l.registros) > 0)
              Text(
                '${widget.diario.jaNoApp(l.registros)} dias já registrados no app '
                'serão mantidos como estão.',
              ),
            if (l.problemas.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                '${l.problemas.length} linhas com problema, que não serão importadas:',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              for (final p in l.problemas.take(20)) Text('• $p'),
              if (l.problemas.length > 20)
                Text('… e mais ${l.problemas.length - 20}.'),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _gravando || l.registros.isEmpty ? null : _importar,
              child: Text(
                _gravando
                    ? 'Importando…'
                    : 'Importar ${l.registros.length} dias',
              ),
            ),
          ],
          if (_gravados != null) ...[
            Text('$_gravados dias importados.', style: t.titleLarge),
            const SizedBox(height: 8),
            const Text(
              'Confira a tabela abaixo com a aba Mensal da planilha. '
              'As contas são as mesmas, então os números devem bater.',
            ),
            const SizedBox(height: 16),
            TabelaMensal(registros: widget.diario.dias.values),
          ],
        ],
      ),
    );
  }
}

String _br(String chave) {
  final d = diaDaChave(chave);
  return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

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

/// A tabela da aba Mensal, calculada a partir dos registros do app.
class TabelaMensal extends StatelessWidget {
  const TabelaMensal({super.key, required this.registros});
  final Iterable<Registro> registros;

  @override
  Widget build(BuildContext context) {
    final linhas = resumoMensal(registros);
    String n1(double? v) => v == null ? '–' : v.toStringAsFixed(1);
    String pct(double v) => '${(v * 100).round()}%';
    String mes(String m) =>
        '${_mesesCurtos[int.parse(m.substring(5)) - 1]}/${m.substring(2, 4)}';
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columnSpacing: 18,
        headingRowHeight: 48,
        columns: const [
          DataColumn(label: Text('Mês')),
          DataColumn(label: Text('Dias'), numeric: true),
          DataColumn(label: Text('Média'), numeric: true),
          DataColumn(label: Text('DP'), numeric: true),
          DataColumn(label: Text('Mín'), numeric: true),
          DataColumn(label: Text('Máx'), numeric: true),
          DataColumn(label: Text('Dor após\ntreino'), numeric: true),
          DataColumn(label: Text('Treinos'), numeric: true),
          DataColumn(label: Text('% Sono'), numeric: true),
          DataColumn(label: Text('% Em pé'), numeric: true),
          DataColumn(label: Text('% Estresse'), numeric: true),
        ],
        rows: [
          for (final r in linhas)
            DataRow(
              cells: [
                DataCell(Text(mes(r.mes))),
                DataCell(Text('${r.dias}')),
                DataCell(Text(n1(r.media))),
                DataCell(Text(n1(r.dp))),
                DataCell(Text('${r.minimo}')),
                DataCell(Text('${r.maximo}')),
                DataCell(Text(n1(r.dorTreino))),
                DataCell(Text('${r.treinos}')),
                DataCell(Text(pct(r.pctSono))),
                DataCell(Text(pct(r.pctEmPe))),
                DataCell(Text(pct(r.pctEstresse))),
              ],
            ),
        ],
      ),
    );
  }
}
