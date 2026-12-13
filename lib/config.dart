/// Endereço e chave pública do Supabase, passados na hora de gerar o app:
/// `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...`.
///
/// Os valores reais ficam nos segredos do GitHub, nunca no repositório.
/// A chave publicável (publishable key) pode ir no app; quem protege os dados são as regras de
/// acesso do banco (veja supabase/migrations).
const _urlInformada = String.fromEnvironment('SUPABASE_URL');

/// Só o endereço base (https://xxxx.supabase.co), mesmo que o segredo tenha
/// sido salvo com um caminho como /rest/v1/ ou uma barra no fim.
final supabaseUrl = _urlBase(_urlInformada);

String _urlBase(String url) {
  final u = Uri.tryParse(url.trim());
  return (u == null || !u.hasScheme || u.host.isEmpty) ? url.trim() : u.origin;
}

const supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
);

bool get configurado =>
    supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
