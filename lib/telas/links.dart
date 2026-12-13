import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../dados/compartilhamento.dart';

/// Ajustes > Links para médico e fisio.
class TelaLinks extends StatefulWidget {
  const TelaLinks({super.key});

  @override
  State<TelaLinks> createState() => _TelaLinksState();
}

class _TelaLinksState extends State<TelaLinks> {
  final _comp = Compartilhamento(Supabase.instance.client);
  late Future<List<LinkCompartilhado>> _links = _comp.listar();

  void _recarregar() => setState(() => _links = _comp.listar());

  String _data(DateTime? d) => d == null
      ? 'nunca'
      : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} '
            '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  Future<void> _novo() async {
    final nome = TextEditingController();
    var obs = false;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, set) => AlertDialog(
          title: const Text('Novo link'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nome,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Para quem? (ex.: Fisio)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: obs,
                onChanged: (v) => set(() => obs = v ?? false),
                title: const Text('Incluir as observações escritas'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Criar'),
            ),
          ],
        ),
      ),
    );
    final texto = nome.text.trim();
    nome.dispose();
    if (ok != true || texto.isEmpty) return;
    try {
      final link = await _comp.criar(texto, mostrarObs: obs);
      if (!mounted) return;
      _recarregar();
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Link para $texto'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Copie e envie agora. Por segurança, este endereço não pode ser mostrado de novo; '
                'se perder, crie outro e revogue este.',
              ),
              const SizedBox(height: 12),
              SelectableText(link, style: const TextStyle(fontSize: 13)),
            ],
          ),
          actions: [
            FilledButton.icon(
              icon: const Icon(Icons.copy),
              label: const Text('Copiar e fechar'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: link));
                if (context.mounted) Navigator.pop(context);
              },
            ),
          ],
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não consegui criar o link: $e')),
        );
      }
    }
  }

  Future<void> _revogar(LinkCompartilhado l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Desativar o link de ${l.nome}?'),
        content: const Text(
          'Quem tiver o endereço deixa de ver seus dados na hora. Não dá para reativar; '
          'se precisar, crie um link novo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Desativar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _comp.revogar(l.id);
    _recarregar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Links para médico e fisio')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _novo,
        icon: const Icon(Icons.add_link),
        label: const Text('Novo link'),
      ),
      body: FutureBuilder<List<LinkCompartilhado>>(
        future: _links,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (s.hasError) {
            return const Center(
              child: Text('Sem conexão. Os links precisam de internet.'),
            );
          }
          final links = s.data!;
          return ListView(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 96),
            children: [
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text(
                  'Cada link abre o dashboard no navegador, só para leitura e sem login. '
                  'Crie um por pessoa para poder desativar só aquele.',
                ),
              ),
              if (links.isEmpty)
                const ListTile(title: Text('Nenhum link criado ainda.')),
              for (final l in links)
                ListTile(
                  leading: Icon(l.ativo ? Icons.link : Icons.link_off),
                  title: Text(l.nome),
                  subtitle: Text(
                    l.ativo
                        ? 'Último acesso: ${_data(l.ultimoAcesso)}${l.mostrarObs ? ' · com observações' : ''}'
                        : 'Desativado em ${_data(l.revogadoEm)}',
                  ),
                  trailing: l.ativo
                      ? TextButton(
                          onPressed: () => _revogar(l),
                          child: const Text('Desativar'),
                        )
                      : null,
                ),
            ],
          );
        },
      ),
    );
  }
}
