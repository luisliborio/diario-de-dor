import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../dados/diario.dart';
import '../dados/exportacao.dart';
import '../lembrete.dart';

/// Liga, desliga e muda o horário do lembrete diário.
class AjusteLembrete extends StatefulWidget {
  const AjusteLembrete({super.key});

  @override
  State<AjusteLembrete> createState() => _AjusteLembreteState();
}

class _AjusteLembreteState extends State<AjusteLembrete> {
  ConfigLembrete? _config;

  @override
  void initState() {
    super.initState();
    Lembrete.ler().then((c) {
      if (mounted) setState(() => _config = c);
    });
  }

  Future<void> _ligar(int minutos) async {
    final ok = await Lembrete.ligar(minutos);
    final c = await Lembrete.ler();
    if (!mounted) return;
    setState(() => _config = c);
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'O Android não deixou o app mostrar notificações. Libere em '
            'Configurações > Apps > Diário de Dor > Notificações.',
          ),
        ),
      );
    }
  }

  Future<void> _desligar() async {
    await Lembrete.desligar();
    final c = await Lembrete.ler();
    if (mounted) setState(() => _config = c);
  }

  Future<void> _escolherHorario() async {
    final c = _config!;
    final h = await showTimePicker(
      context: context,
      helpText: 'Horário do lembrete',
      initialTime: TimeOfDay(hour: c.minutos ~/ 60, minute: c.minutos % 60),
    );
    if (h != null) await _ligar(h.hour * 60 + h.minute);
  }

  @override
  Widget build(BuildContext context) {
    if (!Lembrete.disponivel) {
      return const ListTile(
        leading: Icon(Icons.notifications_none),
        title: Text('Lembrete diário'),
        subtitle: Text('Configure no app do celular.'),
      );
    }
    final c = _config;
    if (c == null) return const SizedBox.shrink();
    return Column(
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.notifications_outlined),
          title: const Text('Lembrete diário'),
          subtitle: Text(
            c.ligado
                ? 'Todo dia às ${c.horario}, só se o dia ainda não foi registrado'
                : 'Desligado',
          ),
          value: c.ligado,
          onChanged: (v) => v ? _ligar(c.minutos) : _desligar(),
        ),
        ListTile(
          leading: const SizedBox(width: 24),
          title: const Text('Horário do lembrete'),
          subtitle: Text(c.horario),
          trailing: const Icon(Icons.schedule),
          onTap: _escolherHorario,
        ),
      ],
    );
  }
}

/// Salva todos os dias registrados num arquivo CSV.
class AjusteExportar extends StatelessWidget {
  const AjusteExportar({super.key, required this.diario});
  final Diario diario;

  Future<void> _exportar(BuildContext context) async {
    final mensagens = ScaffoldMessenger.of(context);
    final texto = exportarCsv(diario.dias.values);
    // A marca BOM no começo faz o Excel reconhecer os acentos.
    final bytes = Uint8List.fromList(utf8.encode('﻿$texto'));
    try {
      final salvo = await FilePicker.saveFile(
        fileName: nomeDoArquivo(DateTime.now()),
        bytes: bytes,
        mimeType: 'text/csv',
        dialogTitle: 'Salvar registros',
      );
      if (salvo != null) {
        mensagens.showSnackBar(const SnackBar(content: Text('Arquivo salvo.')));
      }
    } catch (e) {
      mensagens.showSnackBar(
        SnackBar(content: Text('Não consegui salvar o arquivo: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = diario.dias.values.where((r) => r.registrado).length;
    return ListTile(
      leading: const Icon(Icons.download_outlined),
      title: const Text('Exportar registros (CSV)'),
      subtitle: Text(
        '$total dias, nas mesmas colunas da planilha. Abre no Excel e no '
        'Google Sheets.',
      ),
      onTap: total == 0 ? null : () => _exportar(context),
    );
  }
}
