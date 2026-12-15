import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../validadores.dart';

/// Criar conta com e-mail e senha.
///
/// Com [vincular] = true (visitante já logado) a conta é criada em cima do
/// usuário atual, então todos os dados do visitante são mantidos. Sem ele, é
/// o cadastro normal, aberto a partir da tela de login.
class CriarContaScreen extends StatefulWidget {
  final bool vincular;

  const CriarContaScreen({super.key, this.vincular = false});

  @override
  State<CriarContaScreen> createState() => _CriarContaScreenState();
}

class _CriarContaScreenState extends State<CriarContaScreen> {
  final _formKey = GlobalKey<FormState>();
  final _authService = AuthService();

  final _emailController = TextEditingController();
  final _senhaController = TextEditingController();
  final _confirmarController = TextEditingController();

  bool _salvando = false;
  bool _ocultarSenha = true;

  /// O Supabase mandou um e-mail de confirmação e a conta ainda não vale.
  bool _aguardandoConfirmacao = false;

  @override
  void dispose() {
    _emailController.dispose();
    _senhaController.dispose();
    _confirmarController.dispose();
    super.dispose();
  }

  void _avisar(String mensagem) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(mensagem)),
    );
  }

  Future<void> _criar() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _salvando = true);
    try {
      final pronta = widget.vincular
          ? await _authService.vincularEmail(
              email: _emailController.text,
              senha: _senhaController.text,
            )
          : await _authService.criarConta(
              email: _emailController.text,
              senha: _senhaController.text,
            );

      if (!mounted) return;

      if (pronta) {
        _concluir('Conta criada!');
      } else {
        setState(() => _aguardandoConfirmacao = true);
      }
    } catch (e) {
      _avisar('$e');
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  /// Fecha esta tela (e qualquer outra por cima do início) quando a conta
  /// ficou pronta.
  void _concluir(String mensagem) {
    final mensageiro = ScaffoldMessenger.of(context);
    Navigator.of(context).popUntil((rota) => rota.isFirst);
    mensageiro.showSnackBar(SnackBar(content: Text(mensagem)));
  }

  Future<void> _jaConfirmei() async {
    setState(() => _salvando = true);
    try {
      final confirmou = await _authService.confirmouConta();
      if (!mounted) return;
      if (confirmou) {
        _concluir('Conta confirmada! Seus dados foram mantidos.');
      } else {
        _avisar('Ainda não apareceu a confirmação. Clique no link do '
            'e-mail e tente de novo.');
      }
    } catch (e) {
      _avisar('$e');
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Criar conta')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: _aguardandoConfirmacao ? _confirmacao() : _formulario(),
          ),
        ),
      ),
    );
  }

  Widget _formulario() {
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.vincular
                ? 'Crie uma conta para guardar seus dados na nuvem e acessar '
                    'de qualquer aparelho. Tudo o que você já lançou é mantido.'
                : 'Crie sua conta com e-mail e senha.',
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _emailController,
            enabled: !_salvando,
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
            enabled: !_salvando,
            obscureText: _ocultarSenha,
            autofillHints: const [AutofillHints.newPassword],
            decoration: InputDecoration(
              labelText: 'Senha',
              helperText: 'Pelo menos $tamanhoMinimoSenha caracteres',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(_ocultarSenha
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined),
                tooltip: _ocultarSenha ? 'Mostrar senha' : 'Ocultar senha',
                onPressed: () =>
                    setState(() => _ocultarSenha = !_ocultarSenha),
              ),
            ),
            validator: validarNovaSenha,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _confirmarController,
            enabled: !_salvando,
            obscureText: _ocultarSenha,
            onFieldSubmitted: (_) => _criar(),
            decoration: const InputDecoration(
              labelText: 'Confirmar senha',
              border: OutlineInputBorder(),
            ),
            validator: (v) =>
                v != _senhaController.text ? 'As senhas não conferem' : null,
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _salvando ? null : _criar,
            child: _salvando
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Criar conta'),
          ),
        ],
      ),
    );
  }

  Widget _confirmacao() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Icon(Icons.mark_email_unread_outlined, size: 64),
        const SizedBox(height: 16),
        Text(
          'Confirme seu e-mail',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        Text(
          'Enviamos um link para ${_emailController.text.trim()}. '
          '${widget.vincular ? 'Até você confirmar, continua como visitante '
              '(seus dados estão seguros). Depois de clicar no link, toque em '
              '"Já confirmei".' : 'Depois de clicar no link, volte e entre '
              'com seu e-mail e senha.'}',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 24),
        if (widget.vincular)
          FilledButton(
            onPressed: _salvando ? null : _jaConfirmei,
            child: _salvando
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Já confirmei'),
          )
        else
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Voltar para o login'),
          ),
        if (widget.vincular)
          TextButton(
            onPressed: _salvando ? null : () => Navigator.of(context).pop(),
            child: const Text('Fechar (confirmo depois)'),
          ),
      ],
    );
  }
}
