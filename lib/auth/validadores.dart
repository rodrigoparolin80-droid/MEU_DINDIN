// Validadores dos campos de e-mail/senha, usados nas telas de login,
// criar conta e recuperar senha.

/// Tamanho mínimo da senha (o padrão do Supabase também é 6).
const tamanhoMinimoSenha = 6;

String? validarEmail(String? valor) {
  final email = valor?.trim() ?? '';
  if (email.isEmpty) return 'Informe o e-mail';
  // Verificação simples de formato; quem decide de verdade é o servidor.
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
    return 'E-mail inválido';
  }
  return null;
}

String? validarNovaSenha(String? valor) {
  final senha = valor ?? '';
  if (senha.isEmpty) return 'Informe a senha';
  if (senha.length < tamanhoMinimoSenha) {
    return 'Use pelo menos $tamanhoMinimoSenha caracteres';
  }
  return null;
}
