import 'package:flutter/material.dart';
import '../screens/criar_conta_screen.dart';
import '../services/auth_service.dart';

enum _Escolha { cancelar, criarConta, sair }

/// Pede confirmação e sai da conta.
///
/// - Conta com e-mail: sair é seguro (os dados ficam na nuvem), só confirma.
/// - Visitante: sair apaga o acesso aos dados (o próximo login de visitante
///   é um usuário novo), então avisa e oferece criar a conta antes.
Future<void> sairDaConta(BuildContext context) async {
  final auth = AuthService();
  final visitante = auth.ehAnonimo;

  final escolha = await showDialog<_Escolha>(
    context: context,
    builder: (context) {
      if (visitante) {
        return AlertDialog(
          icon: const Icon(Icons.warning_amber_rounded, color: Colors.orange),
          title: const Text('Sair do modo visitante?'),
          content: const Text(
            'Seus lançamentos, categorias e caixinhas existem só neste '
            'aparelho e serão PERDIDOS se você sair. Para guardá-los, crie '
            'uma conta antes (você não perde nada).',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(_Escolha.cancelar),
              child: const Text('Cancelar'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(_Escolha.sair),
              child: const Text(
                'Sair e perder os dados',
                style: TextStyle(color: Colors.red),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(_Escolha.criarConta),
              child: const Text('Criar conta'),
            ),
          ],
        );
      }

      final email = auth.emailAtual;
      return AlertDialog(
        title: const Text('Sair da conta?'),
        content: Text(
          'Seus dados continuam salvos. Para voltar, entre com '
          '${email ?? 'seu e-mail'} e a sua senha.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(_Escolha.cancelar),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(_Escolha.sair),
            child: const Text('Sair'),
          ),
        ],
      );
    },
  );

  if (!context.mounted) return;

  switch (escolha) {
    case _Escolha.criarConta:
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => const CriarContaScreen(vincular: true),
        ),
      );
    case _Escolha.sair:
      try {
        await auth.logout();
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('$e')),
          );
        }
      }
    case _Escolha.cancelar:
    case null:
      break;
  }
}
