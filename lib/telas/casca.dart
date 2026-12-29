import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../dados/diario.dart';
import '../dados/fabrica_io.dart'
    if (dart.library.js_interop) '../dados/fabrica_web.dart';
import '../dados/registro.dart';
import '../dados/remoto.dart';
import '../lembrete.dart';
import '../tema.dart';
import 'ajustes_extra.dart';
import 'dashboard.dart';
import 'importar.dart';
import 'links.dart';
import 'registro.dart';

/// Abre o diário do usuário logado e mostra as abas do app.
class Casca extends StatefulWidget {
  const Casca({super.key});

  @override
  State<Casca> createState() => _CascaState();
}

class _CascaState extends State<Casca> with WidgetsBindingObserver {
  Diario? _diario;
  late String _banco;
  int _aba = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _abrir();
  }

  Future<void> _abrir() async {
    final cliente = Supabase.instance.client;
    _banco = 'diario_${cliente.auth.currentUser!.id}.db';
    final db = await abrirBancoLocal(_banco);
    final diario = Diario(db, RemotoSupabase(cliente));
    await diario.carregar();
    if (!mounted) return;
    setState(() => _diario = diario);
    diario.addListener(_conferirLembrete);
    _conferirLembrete();
    diario.sincronizar();
  }

  String? _assinaturaLembrete;

  /// Refaz os lembretes quando muda algum dia registrado da janela agendada,
  /// para não avisar num dia que já foi preenchido.
  void _conferirLembrete() {
    final diario = _diario;
    if (diario == null) return;
    final hoje = DateTime.now();
    final registrados = <String>{
      for (var i = 0; i < diasAgendados; i++)
        if (diario.dias[chaveDoDia(
              DateTime(hoje.year, hoje.month, hoje.day + i),
            )]
            case final r? when r.registrado)
          r.data,
    };
    final assinatura =
        '${chaveDoDia(hoje)}|${(registrados.toList()..sort()).join(',')}';
    if (assinatura == _assinaturaLembrete) return;
    _assinaturaLembrete = assinatura;
    Lembrete.reprogramar(registrados);
  }

  /// Sai da conta. No navegador, apaga também a cópia local dos dados.
  Future<void> _sair() async {
    final diario = _diario!;
    final banco = _banco;
    final auth = Supabase.instance.client.auth;
    if (apagarAoSair) {
      await diario.sincronizar();
      if (!mounted) return;
      if (diario.pendentes > 0) {
        final sair = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Sair sem enviar tudo?'),
            content: Text(
              'Dias que ainda não foram enviados: ${diario.pendentes}. '
              'Ao sair, os dados deste navegador são apagados e essas '
              'mudanças se perdem. Verifique a conexão antes.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Ficar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Sair mesmo assim'),
              ),
            ],
          ),
        );
        if (sair != true) return;
      }
      await diario.apagarLocal();
      try {
        // Os dados já foram apagados; aqui some o arquivo vazio. Outra aba
        // aberta pode segurar o arquivo, e isso não deve impedir a saída.
        await apagarBancoLocal(banco).timeout(const Duration(seconds: 3));
      } catch (_) {}
    }
    await auth.signOut();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _diario?.sincronizar();
      _conferirLembrete();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _diario?.removeListener(_conferirLembrete);
    _diario?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final diario = _diario;
    if (diario == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final tela = switch (_aba) {
      0 => TelaRegistro(diario: diario),
      1 => ListenableBuilder(
        listenable: diario,
        builder: (context, _) => Dashboard(
          registros: diario.dias.values,
          parametros: diario.parametros,
        ),
      ),
      _ => _Ajustes(diario: diario, aoSair: _sair),
    };
    return MolduraDoApp(
      aba: _aba,
      aoMudar: (i) => setState(() => _aba = i),
      child: tela,
    );
  }
}

const _abas = [
  (Icons.edit_note, 'Registro'),
  (Icons.insights, 'Dashboard'),
  (Icons.settings_outlined, 'Ajustes'),
];

/// O menu em volta das telas: embaixo no celular, ao lado no computador.
class MolduraDoApp extends StatelessWidget {
  const MolduraDoApp({
    super.key,
    required this.aba,
    required this.aoMudar,
    required this.child,
  });
  final int aba;
  final ValueChanged<int> aoMudar;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.sizeOf(context).width < larguraComputador) {
      return Scaffold(
        body: SafeArea(bottom: false, child: child),
        bottomNavigationBar: NavigationBar(
          selectedIndex: aba,
          onDestinationSelected: aoMudar,
          destinations: [
            for (final (icone, nome) in _abas)
              NavigationDestination(icon: Icon(icone), label: nome),
          ],
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: Row(
          children: [
            NavigationRail(
              selectedIndex: aba,
              onDestinationSelected: aoMudar,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final (icone, nome) in _abas)
                  NavigationRailDestination(
                    icon: Icon(icone),
                    label: Text(nome),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class _Ajustes extends StatelessWidget {
  const _Ajustes({required this.diario, required this.aoSair});
  final Diario diario;
  final Future<void> Function() aoSair;

  @override
  Widget build(BuildContext context) {
    final email = Supabase.instance.client.auth.currentUser?.email ?? '';
    return ListenableBuilder(
      listenable: diario,
      builder: (context, _) {
        final total = diario.dias.values.where((r) => r.registrado).length;
        final pendentes = diario.pendentes;
        // Em telas largas, a lista fica centralizada.
        final sobra = MediaQuery.sizeOf(context).width - larguraComputador;
        return ListView(
          padding: EdgeInsets.symmetric(
            vertical: 8,
            horizontal: 8 + (sobra > 0 ? sobra / 2 : 0),
          ),
          children: [
            ListTile(title: const Text('Conta'), subtitle: Text(email)),
            ListTile(
              title: const Text('Dias registrados'),
              subtitle: Text(
                '$total no total · '
                '${pendentes == 0 ? 'tudo enviado' : '$pendentes aguardando envio'}',
              ),
              trailing: IconButton(
                tooltip: 'Sincronizar agora',
                icon: const Icon(Icons.sync),
                onPressed: diario.sincronizar,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.upload_file),
              title: const Text('Importar da planilha'),
              subtitle: const Text(
                'Traz o histórico a partir de um arquivo CSV',
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TelaImportar(diario: diario),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.table_chart_outlined),
              title: const Text('Resumo mensal'),
              subtitle: const Text(
                'Para conferir com a aba Mensal da planilha',
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => Scaffold(
                    appBar: AppBar(title: const Text('Resumo mensal')),
                    body: ListView(
                      padding: const EdgeInsets.all(16),
                      children: [TabelaMensal(registros: diario.dias.values)],
                    ),
                  ),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: const Text('Links para médico e fisio'),
              subtitle: const Text(
                'Criar, copiar, ligar, desligar e trocar a senha',
              ),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const TelaLinks()),
              ),
            ),
            const AjusteLembrete(),
            AjusteExportar(diario: diario),

            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Sair'),
              onTap: aoSair,
            ),
          ],
        );
      },
    );
  }
}
