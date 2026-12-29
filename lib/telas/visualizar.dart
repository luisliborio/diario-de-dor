import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../dados/compartilhamento.dart';
import 'dashboard.dart';

/// Página aberta pelo link do médico ou do fisio: pede a senha do link e
/// mostra o dashboard, só para leitura.
class TelaVisualizar extends StatefulWidget {
  const TelaVisualizar({super.key, required this.token, this.ler});
  final String token;

  /// Como buscar os dados com a senha. Nulo = no Supabase.
  final Future<RespostaLink> Function(String senha)? ler;

  @override
  State<TelaVisualizar> createState() => _TelaVisualizarState();
}

class _TelaVisualizarState extends State<TelaVisualizar> {
  final _senha = TextEditingController();
  RespostaLink? _dados;
  String? _erro;
  bool _lendo = false;

  @override
  void dispose() {
    _senha.dispose();
    super.dispose();
  }

  Future<void> _abrir() async {
    if (_lendo) return;
    if (_senha.text.isEmpty) {
      setState(() => _erro = 'Digite a senha.');
      return;
    }
    setState(() {
      _lendo = true;
      _erro = null;
    });
    RespostaLink? r;
    String? erro;
    try {
      r =
          await (widget.ler?.call(_senha.text) ??
              lerCompartilhado(
                Supabase.instance.client,
                widget.token,
                _senha.text,
              ));
      erro = switch (r.estado) {
        EstadoLink.ok => null,
        EstadoLink.senha => 'Senha incorreta.',
        EstadoLink.bloqueado =>
          'Muitas senhas erradas. Tente de novo em 15 minutos.',
        EstadoLink.invalido => 'Este link não existe ou foi desligado.',
      };
    } catch (_) {
      erro = 'Não consegui carregar os dados. Verifique a conexão e tente de novo.';
    }
    if (!mounted) return;
    setState(() {
      _lendo = false;
      _erro = erro;
      if (r?.estado == EstadoLink.ok) {
        _dados = r;
      } else if (r != null) {
        // Link desligado ou senha trocada: volta para a tela de senha.
        _dados = null;
      }
    });
    if (erro != null && _dados != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(erro)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _dados;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Diário de Dor'),
        actions: [
          if (d != null)
            IconButton(
              tooltip: 'Atualizar',
              icon: const Icon(Icons.refresh),
              onPressed: _lendo ? null : _abrir,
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
      body: d == null
          ? _pedirSenha(context)
          : Dashboard(
              registros: d.registros,
              parametros: d.parametros,
              mostrarObs: d.mostrarObs,
            ),
    );
  }

  Widget _pedirSenha(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.all(24),
        children: [
          const Text('Digite a senha que você recebeu para ver o diário.'),
          const SizedBox(height: 16),
          TextField(
            controller: _senha,
            autofocus: true,
            obscureText: true,
            onSubmitted: (_) => _abrir(),
            decoration: InputDecoration(
              labelText: 'Senha do link',
              border: const OutlineInputBorder(),
              errorText: _erro,
              errorMaxLines: 3,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _lendo ? null : _abrir,
            child: Text(_lendo ? 'Abrindo…' : 'Abrir'),
          ),
        ],
      ),
    ),
  );
}
