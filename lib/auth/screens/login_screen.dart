import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../../financeiro/services/categoria_service.dart';

class LoginScreen extends StatefulWidget {
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _authService = AuthService();
  final _categoriaService = CategoriaService();
  bool _carregando = false;

  void _loginAnonimo() async {
    setState(() => _carregando = true);

    try {
      await _authService.loginAnonimo();
      // Cria as categorias padrão
      await _categoriaService.criarCategoriasReceitaPadrao();
      await _categoriaService.criarCategoriasDespesaPadrao();

      // Navigator automático vai pra dashboard (veja main.dart)
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e')),
        );
      }
    } finally {
      // Ao logar com sucesso o RootPage já trocou esta tela pelo dashboard
      if (mounted) setState(() => _carregando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.blueAccent, Colors.blue[700]!],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.attach_money,
                size: 80,
                color: Colors.white,
              ),
              SizedBox(height: 24),
              Text(
                'MEU DINDIN',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 8),
              Text(
                'Controle seu dinheiro de forma simples',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 16,
                ),
              ),
              SizedBox(height: 48),
              ElevatedButton.icon(
                onPressed: _carregando ? null : _loginAnonimo,
                icon: Icon(Icons.login),
                label: Text('COMEÇAR AGORA'),
                style: ElevatedButton.styleFrom(
                  padding: EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                  backgroundColor: Colors.white,
                  foregroundColor: Colors.blueAccent,
                  disabledBackgroundColor: Colors.grey,
                ),
              ),
              if (_carregando)
                Padding(
                  padding: EdgeInsets.only(top: 24),
                  child: CircularProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
              SizedBox(height: 48),
              Text(
                '🇧🇷 100% Gratuito • 100% Open Source',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
