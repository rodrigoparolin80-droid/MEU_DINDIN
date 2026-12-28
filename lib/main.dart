import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'config/supabase_config.dart';
import 'auth/services/auth_service.dart';
import 'auth/screens/login_screen.dart';
import 'app/app_shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Enquanto URL/chave do Supabase não forem preenchidas, mostra um aviso.
  if (SupabaseConfig.estaPendente) {
    runApp(const ConfigPendenteApp());
    return;
  }

  await Supabase.initialize(
    url: SupabaseConfig.url,
    publishableKey: SupabaseConfig.chavePublica,
  );

  await _renovarSessaoSeExpirada();

  runApp(const MeuDindinApp());
}

/// A sessão salva no aparelho pode estar com o token de acesso vencido
/// (app fechado por horas). Se um stream do Realtime abrir assim, ele falha
/// com "InvalidJWTToken" e as telas ficam vazias. Então renova aqui, antes
/// de qualquer tela abrir.
///
/// - Sem internet: mantém a sessão (a conta é válida; só não deu pra renovar
///   agora). Deslogar aqui faria um usuário com conta perder o acesso só
///   por abrir o app offline.
/// - Servidor recusou (refresh token inválido/revogado): sai da conta e o
///   app cai na tela de login.
Future<void> _renovarSessaoSeExpirada() async {
  final sessao = supabase.auth.currentSession;
  if (sessao == null || !sessao.isExpired) return;

  try {
    await supabase.auth.refreshSession();
  } on AuthRetryableFetchException catch (e) {
    debugPrint('Sem conexão para renovar a sessão; mantendo a atual: $e');
  } on AuthException catch (e) {
    debugPrint('Sessão recusada pelo servidor, saindo da conta: $e');
    try {
      await supabase.auth.signOut(scope: SignOutScope.local);
    } catch (_) {}
  } catch (e) {
    debugPrint('Erro ao renovar a sessão; mantendo a atual: $e');
  }
}

class MeuDindinApp extends StatelessWidget {
  const MeuDindinApp({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Meu Dindin',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      debugShowCheckedModeBanner: false,
      home: const RootPage(),
    );
  }
}

class RootPage extends StatelessWidget {
  const RootPage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final authService = AuthService();

    return StreamBuilder(
      stream: authService.authStateChanges,
      builder: (context, snapshot) {
        // Se tá carregando
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        // Se tá autenticado → app
        if (snapshot.hasData && snapshot.data != null) {
          return AppShell();
        }

        // Se não → login
        return LoginScreen();
      },
    );
  }
}

/// Aparece quando URL/chave do Supabase ainda não foram preenchidas.
class ConfigPendenteApp extends StatelessWidget {
  const ConfigPendenteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Padding(
          padding: EdgeInsets.all(24),
          child: Center(
            child: Text(
              'Falta configurar o Supabase.\n\n'
              'Copie supabase.exemplo.json com o nome supabase.json, preencha '
              'a URL e a chave pública e rode de novo com '
              '--dart-define-from-file=supabase.json.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16),
            ),
          ),
        ),
      ),
    );
  }
}
