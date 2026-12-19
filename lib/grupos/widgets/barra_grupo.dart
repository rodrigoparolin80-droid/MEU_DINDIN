import 'package:flutter/material.dart';
import '../models/grupo.dart';
import '../screens/grupos_screen.dart';
import '../services/grupo_service.dart';

/// Faixa fina no topo do app com a família ativa. Tocar abre a lista pra
/// trocar de família (ou criar/entrar/gerenciar).
class BarraGrupo extends StatelessWidget {
  const BarraGrupo({super.key});

  @override
  Widget build(BuildContext context) {
    final service = GrupoService();
    final esquema = Theme.of(context).colorScheme;

    return ListenableBuilder(
      listenable: Listenable.merge([service.grupos, service.grupoAtivoId]),
      builder: (context, _) {
        final grupo = service.grupoAtivo;
        if (grupo == null) return const SizedBox.shrink();

        return Material(
          color: esquema.surfaceContainer,
          child: SafeArea(
            bottom: false,
            child: InkWell(
              onTap: () => _abrirSeletor(context),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Row(
                  children: [
                    Icon(
                      grupo.pessoal ? Icons.person_outline : Icons.groups_outlined,
                      size: 18,
                      color: esquema.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        grupo.nome,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (grupo.qtdMembros > 1) ...[
                      const SizedBox(width: 6),
                      Text(
                        '· ${grupo.qtdMembros} pessoas',
                        style: TextStyle(
                          fontSize: 12,
                          color: esquema.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const Spacer(),
                    Icon(Icons.unfold_more,
                        size: 18, color: esquema.onSurfaceVariant),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  void _abrirSeletor(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => const _SeletorGrupo(),
    );
  }
}

class _SeletorGrupo extends StatelessWidget {
  const _SeletorGrupo();

  @override
  Widget build(BuildContext context) {
    final service = GrupoService();

    return SafeArea(
      child: ListenableBuilder(
        listenable: Listenable.merge([service.grupos, service.grupoAtivoId]),
        builder: (context, _) {
          final ativo = service.grupoAtivoId.value;

          return ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.7,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
                  child: Text(
                    'Qual família você quer ver?',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ),
                for (final g in service.grupos.value)
                  ListTile(
                    leading: Icon(
                        g.pessoal ? Icons.person_outline : Icons.groups_outlined),
                    title: Text(g.nome),
                    subtitle: Text(_descricao(g)),
                    trailing: g.id == ativo
                        ? Icon(Icons.check_circle,
                            color: Theme.of(context).colorScheme.primary)
                        : null,
                    selected: g.id == ativo,
                    onTap: () async {
                      await service.selecionar(g.id);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                  ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: const Text('Gerenciar famílias'),
                  subtitle: const Text('Criar, entrar com código, membros'),
                  onTap: () {
                    final navegador = Navigator.of(context);
                    navegador.pop();
                    navegador.push(
                      MaterialPageRoute(builder: (_) => const GruposScreen()),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

String _descricao(Grupo g) {
  final papel = g.ehAdministrador ? 'Administrador' : 'Membro';
  final pessoas = g.qtdMembros == 1 ? '1 pessoa' : '${g.qtdMembros} pessoas';
  return '$papel · $pessoas';
}
