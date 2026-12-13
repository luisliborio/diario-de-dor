import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config.dart';
import 'dados/compartilhamento.dart';
import 'tema.dart';
import 'telas/casca.dart';
import 'telas/login.dart';
import 'telas/visualizar.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (configurado) {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabasePublishableKey,
    );
  }
  runApp(const DiarioApp());
}

class DiarioApp extends StatelessWidget {
  const DiarioApp({super.key});

  Widget _inicio() {
    if (!configurado) return const ConfigFaltando();
    final token = tokenDoEndereco(Uri.base);
    if (token != null) return TelaVisualizar(token: token);
    return const PortaDeEntrada();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Diário de Dor',
      debugShowCheckedModeBanner: false,
      theme: tema(Brightness.light),
      darkTheme: tema(Brightness.dark),
      // O endereço do link (#v=...) não é uma rota do app: sempre começa pela
      // tela inicial e decide abaixo o que mostrar.
      onGenerateRoute: (_) =>
          MaterialPageRoute<void>(builder: (_) => _inicio()),
      onGenerateInitialRoutes: (_) => [
        MaterialPageRoute<void>(builder: (_) => _inicio()),
      ],
    );
  }
}

/// Mostra o login ou o app, conforme a sessão.
class PortaDeEntrada extends StatelessWidget {
  const PortaDeEntrada({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, _) => auth.currentSession == null
          ? const TelaLogin()
          : Casca(key: ValueKey(auth.currentUser?.id)),
    );
  }
}

class ConfigFaltando extends StatelessWidget {
  const ConfigFaltando({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Este app foi gerado sem o endereço do banco. '
            'Gere de novo com SUPABASE_URL e SUPABASE_PUBLISHABLE_KEY.',
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}
