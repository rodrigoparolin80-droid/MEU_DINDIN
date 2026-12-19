import 'package:flutter/material.dart';
import '../services/grupo_service.dart';
import '../../shared/utils/upper_case_text_formatter.dart';
import 'grupo_detalhe_screen.dart';

/// Lista dos grupos do usuário, com atalhos pra criar um novo ou entrar
/// em uma com código de convite.
class GruposScreen extends StatelessWidget {
  const GruposScreen({super.key});

  Future<void> _criar(BuildContext context) async {
    final nome = await _pedirTexto(
      context,
      titulo: 'Novo grupo',
      rotulo: 'Nome (ex.: Casa, Viagem, Trabalho)',
      acao: 'Criar',
    );
    if (nome == null || !context.mounted) return;

    try {
      await GrupoService().criar(nome);
      if (!context.mounted) return;
      _aviso(context, 'Grupo criado. Agora você está nele.');
    } catch (e) {
      if (context.mounted) _aviso(context, '$e');
    }
  }

  Future<void> _entrar(BuildContext context) async {
    final codigo = await _pedirTexto(
      context,
      titulo: 'Entrar num grupo',
      rotulo: 'Código de convite',
      dica: 'Peça o código a quem administra o grupo.',
      acao: 'Entrar',
      maiusculas: true,
    );
    if (codigo == null || !context.mounted) return;

    try {
      await GrupoService().entrar(codigo);
      if (!context.mounted) return;
      _aviso(context, 'Pronto! Você entrou no grupo.');
    } catch (e) {
      if (context.mounted) _aviso(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final service = GrupoService();

    return Scaffold(
      appBar: AppBar(title: const Text('Grupos')),
      body: ListenableBuilder(
        listenable: Listenable.merge([service.grupos, service.grupoAtivoId]),
        builder: (context, _) {
          final ativo = service.grupoAtivoId.value;

          return ListView(
            padding: const EdgeInsets.symmetric(vertical: 8),
            children: [
              for (final g in service.grupos.value)
                ListTile(
                  leading: Icon(
                      g.pessoal ? Icons.person_outline : Icons.groups_outlined),
                  title: Text(g.nome),
                  subtitle: Text(
                    '${g.ehAdministrador ? 'Administrador' : 'Membro'} · '
                    '${g.qtdMembros == 1 ? '1 pessoa' : '${g.qtdMembros} pessoas'}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (g.ehAdministrador)
                        IconButton(
                          icon: const Icon(Icons.edit_outlined),
                          tooltip: 'Renomear',
                          onPressed: () => renomearGrupo(context, g.id, g.nome),
                        ),
                      if (g.id == ativo)
                        const Chip(
                          label: Text('Em uso'),
                          visualDensity: VisualDensity.compact,
                        )
                      else
                        TextButton(
                          onPressed: () => service.selecionar(g.id),
                          child: const Text('Usar'),
                        ),
                    ],
                  ),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => GrupoDetalheScreen(grupoId: g.id),
                    ),
                  ),
                ),
              const Divider(height: 32),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _criar(context),
                      icon: const Icon(Icons.add),
                      label: const Text('Criar grupo'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _entrar(context),
                      icon: const Icon(Icons.vpn_key_outlined),
                      label: const Text('Entrar com código'),
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Text(
                  'Cada grupo tem os próprios lançamentos, categorias e '
                  'caixinhas. Quem está no grupo vê e edita tudo dele. '
                  'Você pode ter um controle só seu e participar de outras '
                  'grupos ao mesmo tempo.',
                  style: TextStyle(color: Colors.black54),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

void _aviso(BuildContext context, String texto) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
}

/// Diálogo com um campo de texto. Devolve o texto digitado, ou null se cancelou.
Future<String?> _pedirTexto(
  BuildContext context, {
  required String titulo,
  required String rotulo,
  required String acao,
  String? dica,
  bool maiusculas = false,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _DialogoTexto(
      titulo: titulo,
      rotulo: rotulo,
      acao: acao,
      dica: dica,
      maiusculas: maiusculas,
    ),
  );
}

class _DialogoTexto extends StatefulWidget {
  final String titulo;
  final String rotulo;
  final String acao;
  final String? dica;
  final bool maiusculas;

  const _DialogoTexto({
    required this.titulo,
    required this.rotulo,
    required this.acao,
    this.dica,
    this.maiusculas = false,
  });

  @override
  State<_DialogoTexto> createState() => _DialogoTextoState();
}

class _DialogoTextoState extends State<_DialogoTexto> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirmar() {
    final texto = _controller.text.trim();
    if (texto.isEmpty) return;
    Navigator.of(context).pop(texto);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.titulo),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.dica != null) ...[
            Text(widget.dica!),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _controller,
            autofocus: true,
            maxLength: widget.maiusculas ? 8 : 60,
            textCapitalization: widget.maiusculas
                ? TextCapitalization.characters
                : TextCapitalization.words,
            inputFormatters:
                widget.maiusculas ? [UpperCaseTextFormatter()] : null,
            decoration: InputDecoration(
              labelText: widget.rotulo,
              border: const OutlineInputBorder(),
            ),
            onSubmitted: (_) => _confirmar(),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _confirmar, child: Text(widget.acao)),
      ],
    );
  }
}

/// Pede o novo nome e renomeia (só administrador). Usado pela lista e pela
/// tela do grupo. Mostra o resultado numa mensagem.
Future<void> renomearGrupo(
    BuildContext context, String grupoId, String nomeAtual) async {
  final nome = await pedirNomeDoGrupo(context, nomeAtual);
  if (nome == null || nome == nomeAtual || !context.mounted) return;

  try {
    await GrupoService().renomear(grupoId, nome);
    if (context.mounted) _aviso(context, 'Nome alterado.');
  } catch (e) {
    if (context.mounted) _aviso(context, '$e');
  }
}

/// Diálogo do novo nome do grupo.
Future<String?> pedirNomeDoGrupo(BuildContext context, String atual) {
  return showDialog<String>(
    context: context,
    builder: (_) => _DialogoNome(atual: atual),
  );
}

class _DialogoNome extends StatefulWidget {
  final String atual;
  const _DialogoNome({required this.atual});

  @override
  State<_DialogoNome> createState() => _DialogoNomeState();
}

class _DialogoNomeState extends State<_DialogoNome> {
  late final _controller = TextEditingController(text: widget.atual);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Renomear grupo'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        maxLength: 60,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(
          labelText: 'Nome',
          border: OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            final texto = _controller.text.trim();
            if (texto.isNotEmpty) Navigator.of(context).pop(texto);
          },
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}
