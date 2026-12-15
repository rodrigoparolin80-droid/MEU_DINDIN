import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../validadores.dart';

/// Recuperar senha em dois passos, sem depender de link: (1) o usuário
/// informa o e-mail e recebe um código de 6 dígitos; (2) digita o código e
/// a nova senha. Exige que o modelo de e-mail "Reset Password" do Supabase
/// inclua o código ({{ .Token }}).
class RecuperarSenhaScreen extends StatefulWidget {
  final String emailInicial;

  const RecuperarSenhaScreen({super.key, this.emailInicial = ''});

  @override
  State<RecuperarSenhaScreen> createState() => _RecuperarSenhaScreenState();
}

class _RecuperarSenhaScreenState extends State<RecuperarSenhaScreen> {
  final _formKey = GlobalKey<FormState>();
  final _authService = AuthService();

  late final _emailController =
      TextEditingController(text: widget.emailInicial.trim());
  final _codigoController = TextEditingController();
  final _senhaController = TextEditingController();

  bool _codigoEnviado = false;
  bool _salvando = false;
  bool _ocultarSenha = true;

  @override
  void dispose() {
    _emailController.dispose();
    _codigoController.dispose();
    _senhaController.dispose();
    super.dispose();
  }

  void _avisar(String mensagem) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensagem)),
    );
  }

  Future<void> _enviarCodigo() async {
    if (validarEmail(_emailController.text) != null) {
      _formKey.currentState!.validate();
      return;
    }

    setState(() => _salvando = true);
    try {
      await _authService.enviarCodigoRecuperacao(_emailController.text);
      if (!mounted) return;
      setState(() => _codigoEnviado = true);
      _avisar('Se esse e-mail tiver conta, o código chega em instantes.');
    } catch (e) {
      _avisar('$e');
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  Future<void> _redefinir() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _salvando = true);
    try {
      await _authService.redefinirSenhaComCodigo(
        email: _emailController.text,
        codigo: _codigoController.text,
        novaSenha: _senhaController.text,
      );
      if (!mounted) return;
      // O código também já deixa o usuário logado; o RootPage troca a tela.
      final mensageiro = ScaffoldMessenger.of(context);
      Navigator.of(context).popUntil((rota) => rota.isFirst);
      mensageiro.showSnackBar(
        const SnackBar(content: Text('Senha alterada!')),
      );
    } catch (e) {
      _avisar('$e');
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Recuperar senha')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _codigoEnviado
                        ? 'Digite o código de 6 dígitos que enviamos por '
                            'e-mail e escolha a nova senha.'
                        : 'Informe o e-mail da sua conta. Vamos enviar um '
                            'código para você criar uma nova senha.',
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _emailController,
                    enabled: !_salvando && !_codigoEnviado,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'E-mail',
                      border: OutlineInputBorder(),
                    ),
                    validator: validarEmail,
                  ),
                  if (!_codigoEnviado) ...[
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _salvando ? null : _enviarCodigo,
                      child: _salvando
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Enviar código'),
                    ),
                  ] else ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _codigoController,
                      enabled: !_salvando,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Código do e-mail',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) => (v == null || v.trim().length < 6)
                          ? 'Informe o código'
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _senhaController,
                      enabled: !_salvando,
                      obscureText: _ocultarSenha,
                      onFieldSubmitted: (_) => _redefinir(),
                      decoration: InputDecoration(
                        labelText: 'Nova senha',
                        helperText: 'Pelo menos $tamanhoMinimoSenha caracteres',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(_ocultarSenha
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined),
                          tooltip:
                              _ocultarSenha ? 'Mostrar senha' : 'Ocultar senha',
                          onPressed: () =>
                              setState(() => _ocultarSenha = !_ocultarSenha),
                        ),
                      ),
                      validator: validarNovaSenha,
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _salvando ? null : _redefinir,
                      child: _salvando
                          ? const SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Salvar nova senha'),
                    ),
                    TextButton(
                      onPressed: _salvando ? null : _enviarCodigo,
                      child: const Text('Enviar o código de novo'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
