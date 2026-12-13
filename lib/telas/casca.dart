import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../dados/diario.dart';
import '../dados/fabrica_io.dart'
    if (dart.library.js_interop) '../dados/fabrica_web.dart';
import '../dados/remoto.dart';
import 'importar.dart';
import 'registro.dart';

/// Abre o diário do usuário logado e mostra as abas do app.
class Casca extends StatefulWidget {
  const Casca({super.key});

  @override
  State<Casca> createState() => _CascaState();
}

class _CascaState extends State<Casca> with WidgetsBindingObserver {
  Diario? _diario;
  int _aba = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _abrir();
  }

  Future<void> _abrir() async {
    final cliente = Supabase.instance.client;
    final usuario = cliente.auth.currentUser!.id;
    final db = await abrirBancoLocal('diario_$usuario.db');
    final diario = Diario(db, RemotoSupabase(cliente));
    await diario.carregar();
    if (!mounted) return;
    setState(() => _diario = diario);
    diario.sincronizar();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _diario?.sincronizar();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _diario?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final diario = _diario;
    if (diario == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: switch (_aba) {
          0 => TelaRegistro(diario: diario),
          1 => const _EmBreve(
            titulo: 'Dashboard',
            texto: 'Os gráficos chegam numa próxima etapa.',
          ),
          _ => _Ajustes(diario: diario),
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _aba,
        onDestinationSelected: (i) => setState(() => _aba = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.edit_note), label: 'Registro'),
          NavigationDestination(icon: Icon(Icons.insights), label: 'Dashboard'),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            label: 'Ajustes',
          ),
        ],
      ),
    );
  }
}

class _EmBreve extends StatelessWidget {
  const _EmBreve({required this.titulo, required this.texto});
  final String titulo, texto;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(titulo, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(texto, textAlign: TextAlign.center),
        ],
      ),
    ),
  );
}

class _Ajustes extends StatelessWidget {
  const _Ajustes({required this.diario});
  final Diario diario;

  @override
  Widget build(BuildContext context) {
    final email = Supabase.instance.client.auth.currentUser?.email ?? '';
    return ListenableBuilder(
      listenable: diario,
      builder: (context, _) {
        final total = diario.dias.values.where((r) => r.registrado).length;
        final pendentes = diario.dias.values.where((r) => r.pendente).length;
        return ListView(
          padding: const EdgeInsets.all(8),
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
            const ListTile(
              title: Text('Lembrete, compartilhamento e exportação'),
              subtitle: Text('Chegam nas próximas etapas.'),
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Sair'),
              onTap: () => Supabase.instance.client.auth.signOut(),
            ),
          ],
        );
      },
    );
  }
}
