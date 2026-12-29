import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../dados/compartilhamento.dart';

/// Ajustes > Links para médico e fisio.
class TelaLinks extends StatefulWidget {
  const TelaLinks({super.key, this.links});

  /// Nulo = os links do usuário no Supabase.
  final Links? links;

  @override
  State<TelaLinks> createState() => _TelaLinksState();
}

class _TelaLinksState extends State<TelaLinks> {
  late final Links _banco =
      widget.links ?? LinksSupabase(Supabase.instance.client);
  List<LinkCompartilhado>? _links;
  bool _falhou = false;

  @override
  void initState() {
    super.initState();
    _recarregar();
  }

  Future<void> _recarregar() async {
    try {
      final l = await _banco.listar();
      if (mounted) {
        setState(() {
          _links = l;
          _falhou = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _falhou = true);
    }
  }

  void _avisar(String texto) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));

  /// Executa uma mudança no banco e atualiza a lista.
  Future<void> _fazer(Future<void> Function() acao, [String? sucesso]) async {
    try {
      await acao();
      if (mounted && sucesso != null) _avisar(sucesso);
    } catch (e) {
      if (mounted) _avisar('Não consegui salvar: $e');
    }
    await _recarregar();
  }

  Future<void> _novo() async {
    final r = await showDialog<_NovoLink>(
      context: context,
      builder: (_) => const _DialogoLink(),
    );
    if (r == null) return;
    await _fazer(
      () => _banco.criar(r.nome, r.senha, mostrarObs: r.obs),
      'Link criado. Toque em copiar para enviar.',
    );
  }

  Future<void> _trocarSenha(LinkCompartilhado l) async {
    final r = await showDialog<_NovoLink>(
      context: context,
      builder: (_) => _DialogoLink(link: l),
    );
    if (r == null) return;
    await _fazer(() => _banco.trocarSenha(l.id, r.senha), 'Senha trocada.');
  }

  Future<void> _excluir(LinkCompartilhado l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Excluir o link de ${l.nome}?'),
        content: const Text(
          'O endereço deixa de funcionar para sempre. Para cortar o acesso '
          'por um tempo, use a chave de ligar e desligar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (ok == true) await _fazer(() => _banco.excluir(l.id), 'Link excluído.');
  }

  Future<void> _copiar(LinkCompartilhado l) async {
    await Clipboard.setData(ClipboardData(text: l.endereco));
    if (mounted) _avisar('Endereço copiado. Envie a senha separadamente.');
  }

  @override
  Widget build(BuildContext context) {
    final links = _links;
    return Scaffold(
      appBar: AppBar(title: const Text('Links para médico e fisio')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _novo,
        icon: const Icon(Icons.add_link),
        label: const Text('Novo link'),
      ),
      body: links == null
          ? Center(
              child: _falhou
                  ? const Text('Não consegui carregar os links. Tente de novo.')
                  : const CircularProgressIndicator(),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
                  children: [
                    const Padding(
                      padding: EdgeInsets.all(8),
                      child: Text(
                        'Cada link abre o dashboard no navegador, só para '
                        'leitura e com senha. Crie um por pessoa.',
                      ),
                    ),
                    if (links.isEmpty)
                      const ListTile(title: Text('Nenhum link criado ainda.')),
                    for (final l in links) _cartao(l),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _cartao(LinkCompartilhado l) => Card(
    key: ValueKey(l.id),
    margin: const EdgeInsets.only(bottom: 12),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        children: [
          SwitchListTile(
            title: Text(l.nome),
            subtitle: Text(
              '${l.ativo ? 'Ligado' : 'Desligado'} · último acesso: '
              '${_data(l.ultimoAcesso)}',
            ),
            value: l.ativo,
            onChanged: (v) => _fazer(() => _banco.ligar(l.id, v)),
          ),
          ListTile(
            title: Text(
              l.endereco,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            trailing: IconButton(
              tooltip: 'Copiar endereço',
              icon: const Icon(Icons.copy),
              onPressed: () => _copiar(l),
            ),
          ),
          CheckboxListTile(
            title: const Text('Incluir as observações escritas'),
            value: l.mostrarObs,
            onChanged: (v) => _fazer(() => _banco.definirObs(l.id, v == true)),
          ),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                icon: const Icon(Icons.key),
                label: const Text('Trocar senha'),
                onPressed: () => _trocarSenha(l),
              ),
              TextButton.icon(
                icon: const Icon(Icons.delete_outline),
                label: const Text('Excluir'),
                onPressed: () => _excluir(l),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

String _data(DateTime? d) {
  if (d == null) return 'nunca';
  String dois(int n) => n.toString().padLeft(2, '0');
  return '${dois(d.day)}/${dois(d.month)}/${d.year} ${dois(d.hour)}:${dois(d.minute)}';
}

typedef _NovoLink = ({String nome, String senha, bool obs});

/// Cria um link ou, quando recebe um [link], troca só a senha dele.
class _DialogoLink extends StatefulWidget {
  const _DialogoLink({this.link});
  final LinkCompartilhado? link;

  @override
  State<_DialogoLink> createState() => _DialogoLinkState();
}

class _DialogoLinkState extends State<_DialogoLink> {
  final _form = GlobalKey<FormState>();
  final _nome = TextEditingController();
  final _senha = TextEditingController();
  bool _obs = false;

  @override
  void dispose() {
    _nome.dispose();
    _senha.dispose();
    super.dispose();
  }

  void _salvar() {
    if (!_form.currentState!.validate()) return;
    Navigator.pop(context, (
      nome: _nome.text.trim(),
      senha: _senha.text,
      obs: _obs,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final link = widget.link;
    return AlertDialog(
      scrollable: true,
      title: Text(link == null ? 'Novo link' : 'Nova senha para ${link.nome}'),
      content: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (link == null) ...[
              TextFormField(
                controller: _nome,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Para quem? (ex.: Fisio)',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    v!.trim().isEmpty ? 'Dê um nome ao link.' : null,
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _senha,
              autofocus: link != null,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(
                labelText: 'Senha',
                helperText:
                    'Anote: depois de salva, ela não aparece de novo, '
                    'mas pode ser trocada.',
                helperMaxLines: 3,
                border: OutlineInputBorder(),
              ),
              validator: (v) => v!.length < tamanhoMinimoSenha
                  ? 'Use pelo menos $tamanhoMinimoSenha caracteres.'
                  : null,
            ),
            if (link == null)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _obs,
                onChanged: (v) => setState(() => _obs = v ?? false),
                title: const Text('Incluir as observações escritas'),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _salvar,
          child: Text(link == null ? 'Criar' : 'Salvar'),
        ),
      ],
    );
  }
}
