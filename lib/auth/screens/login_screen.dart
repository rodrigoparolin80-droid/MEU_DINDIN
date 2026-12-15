import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../validadores.dart';
import '../../financeiro/services/categoria_service.dart';
import 'criar_conta_screen.dart';
import 'recuperar_senha_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _authService = AuthService();
  final _categoriaService = CategoriaService();

  final _emailController = TextEditingController();
  final _senhaController = TextEditingController();

  bool _carregando = false;
  bool _ocultarSenha = true;

  @override
  void dispose() {
    _emailController.dispose();
    _senhaController.dispose();
    super.dispose();
  }

  void _mostrarErro(Object e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$e')),
    );
  }

  Future<void> _entrarComEmail() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _carregando = true);
    try {
      await _authService.loginComEmail(
        email: _emailController.text,
        senha: _senhaController.text,
      );
      // O RootPage troca esta tela pelo app quando o login conclui (main.dart)
    } catch (e) {
      _mostrarErro(e);
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  Future<void> _entrarComoVisitante() async {
    setState(() => _carregando = true);
    try {
      await _authService.loginAnonimo();
      // Segunda garantia das categorias padrão (o banco já cria pelo trigger)
      await _categoriaService.criarCategoriasReceitaPadrao();
      await _categoriaService.criarCategoriasDespesaPadrao();
    } catch (e) {
      _mostrarErro(e);
    } finally {
      if (mounted) setState(() => _carregando = false);
    }
  }

  void _abrir(Widget tela) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => tela));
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
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.attach_money, size: 72, color: Colors.white),
                  const SizedBox(height: 12),
                  const Text(
                    'MEU DINDIN',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Controle seu dinheiro de forma simples',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 16),
                  ),
                  const SizedBox(height: 32),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextFormField(
                              controller: _emailController,
                              enabled: !_carregando,
                              keyboardType: TextInputType.emailAddress,
                              autofillHints: const [AutofillHints.email],
                              decoration: const InputDecoration(
                                labelText: 'E-mail',
                                border: OutlineInputBorder(),
                              ),
                              validator: validarEmail,
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _senhaController,
                              enabled: !_carregando,
                              obscureText: _ocultarSenha,
                              autofillHints: const [AutofillHints.password],
                              onFieldSubmitted: (_) => _entrarComEmail(),
                              decoration: InputDecoration(
                                labelText: 'Senha',
                                border: const OutlineInputBorder(),
                                suffixIcon: IconButton(
                                  icon: Icon(_ocultarSenha
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined),
                                  tooltip: _ocultarSenha
                                      ? 'Mostrar senha'
                                      : 'Ocultar senha',
                                  onPressed: () => setState(
                                      () => _ocultarSenha = !_ocultarSenha),
                                ),
                              ),
                              validator: (v) => (v == null || v.isEmpty)
                                  ? 'Informe a senha'
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            FilledButton(
                              onPressed: _carregando ? null : _entrarComEmail,
                              child: _carregando
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Text('ENTRAR'),
                            ),
                            Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              children: [
                                TextButton(
                                  onPressed: _carregando
                                      ? null
                                      : () => _abrir(
                                            RecuperarSenhaScreen(
                                              emailInicial:
                                                  _emailController.text,
                                            ),
                                          ),
                                  child: const Text('Esqueci a senha'),
                                ),
                                TextButton(
                                  onPressed: _carregando
                                      ? null
                                      : () => _abrir(const CriarContaScreen()),
                                  child: const Text('Criar conta'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: _carregando ? null : _entrarComoVisitante,
                    icon: const Icon(Icons.person_outline),
                    label: const Text('ENTRAR COMO VISITANTE'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white70),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 14,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Visitante: os dados ficam só neste aparelho. '
                    'Você pode criar uma conta depois sem perder nada.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 32),
                  const Text(
                    '🇧🇷 100% Gratuito • 100% Open Source',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
