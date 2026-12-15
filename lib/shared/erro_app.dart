import 'package:supabase_flutter/supabase_flutter.dart';

/// Erro com mensagem já pronta para mostrar ao usuário (sem o prefixo "Exception:").
class ErroApp implements Exception {
  final String mensagem;
  const ErroApp(this.mensagem);

  @override
  String toString() => mensagem;
}

/// Monta um [ErroApp] a partir de qualquer erro, usando a mensagem do
/// Postgres quando for um erro do Supabase. Ex.: erroDe('Erro ao criar', e).
ErroApp erroDe(String contexto, Object erro) {
  if (erro is ErroApp) return erro;
  final detalhe = erro is PostgrestException ? erro.message : erro.toString();
  return ErroApp('$contexto: $detalhe');
}
