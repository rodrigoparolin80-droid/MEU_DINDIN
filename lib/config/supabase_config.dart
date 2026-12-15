import 'package:supabase_flutter/supabase_flutter.dart';

/// Dados do projeto Supabase.
///
/// Onde pegar: Supabase > Project Settings > API (ou o botão "Connect").
/// - url: "Project URL"  (https://xxxx.supabase.co)
/// - chavePublica: "publishable key" (sb_publishable_...) ou a "anon public"
///
/// A chave pública pode ficar no app: quem protege os dados é o RLS do banco.
/// NUNCA coloque aqui a "service_role" / "secret key".
class SupabaseConfig {
  static const String url = 'https://dzvstcnurbyhsgdrvgnt.supabase.co';
  static const String chavePublica =
      'sb_publishable_5RhyGHJgPWHKTx0yAXP6eg_mCEu58ZL';

  static bool get estaPendente =>
      url.startsWith('COLE_AQUI') || chavePublica.startsWith('COLE_AQUI');
}

/// Atalho para o cliente do Supabase (só use depois do Supabase.initialize).
SupabaseClient get supabase => Supabase.instance.client;
