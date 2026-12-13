/// Endereço e chave pública do Supabase, passados na hora de gerar o app:
/// `--dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...`.
///
/// Os valores reais ficam nos segredos do GitHub, nunca no repositório.
/// A chave publicável (publishable key) pode ir no app; quem protege os dados são as regras de
/// acesso do banco (veja supabase/migrations).
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabasePublishableKey = String.fromEnvironment(
  'SUPABASE_PUBLISHABLE_KEY',
);

bool get configurado =>
    supabaseUrl.isNotEmpty && supabasePublishableKey.isNotEmpty;
