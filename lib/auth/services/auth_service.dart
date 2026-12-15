import 'package:supabase_flutter/supabase_flutter.dart';
import '../../config/supabase_config.dart';
import '../../shared/erro_app.dart';

class AuthService {
  static final instance = AuthService._internal();

  factory AuthService() => instance;

  AuthService._internal();

  GoTrueClient get _auth => supabase.auth;

  // Stream de autenticação (reativo). Emite o usuário atual na hora e depois
  // a cada login/logout/atualização (null = deslogado), como o do Firebase fazia.
  Stream<User?> get authStateChanges async* {
    yield _auth.currentUser;
    await for (final evento in _auth.onAuthStateChange) {
      yield evento.session?.user;
    }
  }

  // Usuário atual
  User? get usuarioAtual => _auth.currentUser;

  // UID do usuário (ou null se não autenticado)
  String? get usuarioId => _auth.currentUser?.id;

  // E-mail da conta (null para visitante)
  String? get emailAtual => _auth.currentUser?.email;

  // Visitante: entrou sem e-mail, então os dados só existem neste aparelho
  bool get ehAnonimo => _auth.currentUser?.isAnonymous ?? false;

  // Login anônimo (visitante). Perde os dados se sair ou trocar de aparelho.
  Future<void> loginAnonimo() async {
    try {
      await _auth.signInAnonymously();
    } on AuthException catch (e) {
      throw ErroApp(_traduzir(e, 'Erro ao fazer login anônimo'));
    } catch (e) {
      throw erroDe('Erro ao fazer login anônimo', e);
    }
  }

  // Login com email/senha
  Future<void> loginComEmail({
    required String email,
    required String senha,
  }) async {
    try {
      await _auth.signInWithPassword(email: email.trim(), password: senha);
    } on AuthException catch (e) {
      throw ErroApp(_traduzir(e, 'Erro ao fazer login'));
    } catch (e) {
      throw erroDe('Erro inesperado', e);
    }
  }

  // Criar conta com email/senha. Retorna true se já entrou; false se o
  // Supabase exige confirmar o email antes (padrão do projeto).
  Future<bool> criarConta({
    required String email,
    required String senha,
  }) async {
    try {
      final resposta =
          await _auth.signUp(email: email.trim(), password: senha);
      return resposta.session != null;
    } on AuthException catch (e) {
      throw ErroApp(_traduzir(e, 'Erro ao criar conta'));
    } catch (e) {
      throw erroDe('Erro inesperado', e);
    }
  }

  // Transforma o visitante atual numa conta com e-mail/senha, mantendo o
  // mesmo usuário (e portanto todos os dados). Retorna true se a conta já
  // está pronta; false se o Supabase pediu confirmação por e-mail — nesse
  // caso o usuário segue como visitante (com os dados) até clicar no link.
  Future<bool> vincularEmail({
    required String email,
    required String senha,
  }) async {
    try {
      final resposta = await _auth.updateUser(
        UserAttributes(email: email.trim(), password: senha),
      );
      return resposta.user?.isAnonymous == false;
    } on AuthException catch (e) {
      throw ErroApp(_traduzir(e, 'Erro ao criar a conta'));
    } catch (e) {
      throw erroDe('Erro ao criar a conta', e);
    }
  }

  // Busca de novo o usuário no servidor (ex.: depois de confirmar o e-mail
  // pelo link). Retorna true se ele já deixou de ser visitante.
  Future<bool> confirmouConta() async {
    try {
      await _auth.refreshSession();
      return !ehAnonimo;
    } on AuthException catch (e) {
      throw ErroApp(_traduzir(e, 'Erro ao verificar a conta'));
    } catch (e) {
      throw erroDe('Erro ao verificar a conta', e);
    }
  }

  // Recuperar senha, passo 1: o Supabase manda um e-mail. Pra funcionar sem
  // link (o app não trata links), o modelo "Reset Password" do e-mail precisa
  // conter o código de 6 dígitos: {{ .Token }}.
  Future<void> enviarCodigoRecuperacao(String email) async {
    try {
      await _auth.resetPasswordForEmail(email.trim());
    } on AuthException catch (e) {
      throw ErroApp(_traduzir(e, 'Erro ao enviar o e-mail de recuperação'));
    } catch (e) {
      throw erroDe('Erro ao enviar o e-mail de recuperação', e);
    }
  }

  // Recuperar senha, passo 2: confere o código do e-mail e grava a nova
  // senha. Termina com o usuário logado.
  Future<void> redefinirSenhaComCodigo({
    required String email,
    required String codigo,
    required String novaSenha,
  }) async {
    try {
      await _auth.verifyOTP(
        email: email.trim(),
        token: codigo.trim(),
        type: OtpType.recovery,
      );
      await _auth.updateUser(UserAttributes(password: novaSenha));
    } on AuthException catch (e) {
      throw ErroApp(_traduzir(e, 'Erro ao redefinir a senha'));
    } catch (e) {
      throw erroDe('Erro ao redefinir a senha', e);
    }
  }

  // Logout
  Future<void> logout() async {
    try {
      await _auth.signOut();
    } catch (e) {
      throw erroDe('Erro ao fazer logout', e);
    }
  }

  // Verifica se tá autenticado
  bool get estaAutenticado => _auth.currentUser != null;

  String _traduzir(AuthException e, String padrao) {
    switch (e.code) {
      case 'invalid_credentials':
        return 'Email ou senha incorretos';
      case 'email_not_confirmed':
        return 'Confirme o email antes de entrar';
      case 'weak_password':
        return 'Senha muito fraca (use pelo menos 6 caracteres)';
      case 'same_password':
        return 'A nova senha precisa ser diferente da atual';
      case 'user_already_exists':
      case 'email_exists':
        return 'Este email já tem conta. Entre com ele (os dados do '
            'visitante não são levados para uma conta que já existe).';
      case 'email_address_invalid':
        return 'Email inválido';
      case 'otp_expired':
        return 'Código inválido ou vencido. Peça um novo.';
      case 'over_email_send_rate_limit':
      case 'over_request_rate_limit':
        return 'Muitas tentativas. Espere um pouco e tente de novo.';
      case 'signup_disabled':
      case 'email_provider_disabled':
        return 'O cadastro por email está desligado no Supabase';
      case 'anonymous_provider_disabled':
        return 'O login de visitante está desligado no Supabase '
            '(Authentication > Sign In / Providers > Allow anonymous sign-ins)';
      default:
        if (e is AuthRetryableFetchException) {
          return 'Sem conexão com o servidor. Verifique a internet.';
        }
        return '$padrao: ${e.message}';
    }
  }
}
