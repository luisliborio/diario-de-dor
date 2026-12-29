import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../dados/exportacao.dart';
import '../dados/registro.dart';

/// Pergunta onde salvar e grava o CSV com todos os dias preenchidos.
Future<void> salvarCsv(
  BuildContext context,
  Iterable<Registro> registros, {
  bool comObs = true,
}) async {
  final mensagens = ScaffoldMessenger.of(context);
  final texto = exportarCsv(registros, comObs: comObs);
  try {
    final salvo = await FilePicker.saveFile(
      fileName: nomeDoArquivo(DateTime.now()),
      // A marca BOM no começo faz o Excel reconhecer os acentos.
      bytes: utf8.encode('\uFEFF$texto'),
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
