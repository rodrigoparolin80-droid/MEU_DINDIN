import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../screens/criar_conta_screen.dart';
import '../services/auth_service.dart';

/// Envolve o conteúdo do app e, enquanto o usuário for visitante, mostra no
/// topo uma faixa discreta avisando que os dados só existem neste aparelho,
/// com atalho pra criar a conta (que mantém os dados). Pode ser dispensada
/// até o próximo início do app.
class AvisoVisitante extends StatefulWidget {
  final Widget child;

  const AvisoVisitante({super.key, required this.child});

  @override
  State<AvisoVisitante> createState() => _AvisoVisitanteState();
}

class _AvisoVisitanteState extends State<AvisoVisitante> {
  final _authService = AuthService();

  // Guardado aqui pra não reabrir a assinatura a cada rebuild.
  late final Stream<User?> _usuario = _authService.authStateChanges;

  bool _dispensado = false;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _usuario,
      initialData: _authService.usuarioAtual,
      builder: (context, snapshot) {
        final mostrar = !_dispensado && (snapshot.data?.isAnonymous ?? false);

        if (!mostrar) return widget.child;

        final esquema = Theme.of(context).colorScheme;

        return Column(
          children: [
            Material(
              color: esquema.tertiaryContainer,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 2,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        size: 18,
                        color: esquema.onTertiaryContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Modo visitante: seus dados só existem neste '
                          'aparelho.',
                          style: TextStyle(
                            fontSize: 13,
                            color: esquema.onTertiaryContainer,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                const CriarContaScreen(vincular: true),
                          ),
                        ),
                        child: const Text('Criar conta'),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        tooltip: 'Dispensar aviso',
                        color: esquema.onTertiaryContainer,
                        onPressed: () => setState(() => _dispensado = true),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Expanded(
              // A faixa já cobriu a área do topo (barra de status), então o
              // conteúdo não precisa descontar de novo.
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                child: widget.child,
              ),
            ),
          ],
        );
      },
    );
  }
}
