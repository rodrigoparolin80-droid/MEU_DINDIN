import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  static final instance = AuthService._internal();

  factory AuthService() => instance;

  AuthService._internal();

  final _auth = FirebaseAuth.instance;

  // Stream de autenticação (reativo)
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Usuário atual
  User? get usuarioAtual => _auth.currentUser;

  // UID do usuário (ou null se não autenticado)
  String? get usuarioId => _auth.currentUser?.uid;

  // Login anônimo (pra testar rápido)
  Future<UserCredential> loginAnonimo() async {
    try {
      return await _auth.signInAnonymously();
    } catch (e) {
      throw Exception('Erro ao fazer login anônimo: $e');
    }
  }

  // Login com email/senha
  Future<UserCredential> loginComEmail({
    required String email,
    required String senha,
  }) async {
    try {
      return await _auth.signInWithEmailAndPassword(
        email: email,
        password: senha,
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found') {
        throw Exception('Usuário não encontrado');
      } else if (e.code == 'wrong-password') {
        throw Exception('Senha incorreta');
      } else {
        throw Exception('Erro ao fazer login: ${e.message}');
      }
    } catch (e) {
      throw Exception('Erro inesperado: $e');
    }
  }

  // Criar conta com email/senha
  Future<UserCredential> criarConta({
    required String email,
    required String senha,
  }) async {
    try {
      return await _auth.createUserWithEmailAndPassword(
        email: email,
        password: senha,
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'weak-password') {
        throw Exception('Senha muito fraca');
      } else if (e.code == 'email-already-in-use') {
        throw Exception('Email já cadastrado');
      } else {
        throw Exception('Erro ao criar conta: ${e.message}');
      }
    } catch (e) {
      throw Exception('Erro inesperado: $e');
    }
  }

  // Logout
  Future<void> logout() async {
    try {
      await _auth.signOut();
    } catch (e) {
      throw Exception('Erro ao fazer logout: $e');
    }
  }

  // Verifica se tá autenticado
  bool get estaAutenticado => _auth.currentUser != null;
}
