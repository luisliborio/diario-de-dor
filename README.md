# Diário de Dor

App para registrar a dor do dia em poucos segundos e acompanhar a evolução num dashboard. Substitui uma planilha do Google.

- **App Android** para o registro diário, que funciona sem internet e sincroniza depois.
- **Dashboard no navegador**, com acesso só leitura por link com senha para médico e fisioterapeuta, que pode ser ligado e desligado a qualquer momento.

Feito com [Flutter](https://flutter.dev) e [Supabase](https://supabase.com).

## Privacidade

O código é público, mas os dados não. Nenhum registro de saúde, senha ou chave secreta fica neste repositório. Os dados ficam só no banco, protegidos por regras que deixam cada pessoa ver apenas o que é seu (veja `supabase/migrations`).

## Estrutura

| Pasta | O que tem |
| --- | --- |
| `lib/` | Código do app e do dashboard |
| `lib/campos.dart` | Lista única dos campos do registro diário |
| `supabase/migrations/` | Tabelas e regras de acesso do banco |
| `.github/workflows/` | Testes automáticos, geração do APK e publicação do site |

## Configuração (uma vez)

1. **Banco:** no painel do Supabase, abra *SQL Editor*, cole o conteúdo de cada arquivo de `supabase/migrations/` em ordem e clique em *Run*.
2. **Usuário:** em *Authentication > Users*, clique em *Add user > Create new user*, informe e-mail e senha e marque *Auto Confirm User*.
3. **Fechar cadastros:** em *Authentication > Sign In / Providers*, desligue *Allow new users to sign up*.
4. **Segredos do GitHub:** em *Settings > Secrets and variables > Actions*, crie `SUPABASE_URL` e `SUPABASE_PUBLISHABLE_KEY` (no Supabase: *Project Settings > API Keys* e *Data API*).
5. **Site:** em *Settings > Pages*, escolha *Source: GitHub Actions*.
6. **Assinatura do APK:** crie os segredos `ANDROID_KEYSTORE_BASE64` (o arquivo .jks em base64) e `ANDROID_KEYSTORE_PASSWORD`. Guarde o .jks num lugar seguro fora do repositório: sem ele, não dá para atualizar o app instalado.

A cada mudança na branch `main`, o GitHub gera o APK (aba *Actions*) e publica o site. Quando a versão em `pubspec.yaml` muda (por exemplo, `0.2.0+2`), o GitHub cria uma versão na página *Releases*, com o APK para instalar.

## Desenvolvimento

```sh
flutter pub get
flutter test
flutter run -d chrome --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...
```
