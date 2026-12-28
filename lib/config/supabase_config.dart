import 'package:supabase_flutter/supabase_flutter.dart';

/// Dados do projeto Supabase.
///
/// Os valores NÃO ficam no código: vêm do arquivo `supabase.json`, na raiz do
/// projeto, que não vai para o GitHub (está no .gitignore). Para criar, copie
/// `supabase.exemplo.json` com o nome `supabase.json` e preencha:
/// - SUPABASE_URL: "Project URL"  (https://xxxx.supabase.co)
/// - SUPABASE_CHAVE_PUBLICA: "publishable key" (sb_publishable_...) ou a
///   "anon public"
///
/// Onde pegar: Supabase > Project Settings > API (ou o botão "Connect").
/// Rodar e gerar o app sempre com `--dart-define-from-file=supabase.json`; no
/// VS Code, o .vscode/launch.json já faz isso. Sem ele, o app abre na tela
/// que avisa que falta configurar.
///
/// A chave pública fica dentro do app gerado, e tudo bem: quem protege os
/// dados é o RLS do banco. NUNCA use a "service_role" / "secret key".
class SupabaseConfig {
  static const String url = String.fromEnvironment('SUPABASE_URL');
  static const String chavePublica =
      String.fromEnvironment('SUPABASE_CHAVE_PUBLICA');

  static bool get estaPendente =>
      _faltaPreencher(url) || _faltaPreencher(chavePublica);

  static bool _faltaPreencher(String valor) =>
      valor.isEmpty || valor.startsWith('COLE_AQUI');
}

/// Atalho para o cliente do Supabase (só use depois do Supabase.initialize).
SupabaseClient get supabase => Supabase.instance.client;
