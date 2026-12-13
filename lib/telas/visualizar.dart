import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../dados/compartilhamento.dart';
import 'dashboard.dart';

/// Página aberta pelo link do médico ou do fisio: só leitura, sem login.
class TelaVisualizar extends StatefulWidget {
  const TelaVisualizar({super.key, required this.token});
  final String token;

  @override
  State<TelaVisualizar> createState() => _TelaVisualizarState();
}

class _TelaVisualizarState extends State<TelaVisualizar> {
  late Future<DadosCompartilhados?> _dados = _ler();

  Future<DadosCompartilhados?> _ler() =>
      lerCompartilhado(Supabase.instance.client, widget.token);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Diário de Dor'),
        actions: [
          IconButton(
            tooltip: 'Atualizar',
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(() => _dados = _ler()),
          ),
        ],
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(22),
          child: Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Text(
              'Visualização somente leitura, compartilhada pelo paciente.',
              style: TextStyle(fontSize: 12),
            ),
          ),
        ),
      ),
      body: FutureBuilder<DadosCompartilhados?>(
        future: _dados,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.hasError) {
            return const _Aviso(
              'Não consegui carregar os dados. Verifique a conexão e tente atualizar.',
            );
          }
          final d = s.data;
          if (d == null) {
            return const _Aviso(
              'Este link não é válido ou foi desativado pelo paciente.',
            );
          }
          return Dashboard(registros: d.registros, parametros: d.parametros);
        },
      ),
    );
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(texto, textAlign: TextAlign.center),
    ),
  );
}
