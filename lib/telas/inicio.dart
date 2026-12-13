import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Tela provisória da etapa 2: confirma login e conexão com o banco.
/// A tela de registro diário entra na etapa 3.
class TelaInicio extends StatefulWidget {
  const TelaInicio({super.key});

  @override
  State<TelaInicio> createState() => _TelaInicioState();
}

class _TelaInicioState extends State<TelaInicio> {
  late final Future<int> _total = Supabase.instance.client
      .from('registros')
      .count(CountOption.exact);

  @override
  Widget build(BuildContext context) {
    final email = Supabase.instance.client.auth.currentUser?.email ?? '';
    return Scaffold(
      appBar: AppBar(
        title: const Text('Diário de Dor'),
        actions: [
          IconButton(
            tooltip: 'Sair',
            icon: const Icon(Icons.logout),
            onPressed: () => Supabase.instance.client.auth.signOut(),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: FutureBuilder<int>(
            future: _total,
            builder: (context, s) {
              final linhas = <String>['Conectado como $email.'];
              if (s.hasError) {
                linhas.add('Não consegui ler o banco: ${s.error}');
              } else if (s.hasData) {
                linhas.add('Registros no banco: ${s.data}.');
              } else {
                linhas.add('Conferindo o banco…');
              }
              return Text(linhas.join('\n'), textAlign: TextAlign.center);
            },
          ),
        ),
      ),
    );
  }
}
