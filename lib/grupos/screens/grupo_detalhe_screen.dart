import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/grupo.dart';
import '../services/grupo_service.dart';
import '../../auth/services/auth_service.dart';
import 'grupos_screen.dart' show renomearFamilia;

/// Uma família: nome, convite (só administrador), membros e saída.
class GrupoDetalheScreen extends StatefulWidget {
  final String grupoId;

  const GrupoDetalheScreen({super.key, required this.grupoId});

  @override
  State<GrupoDetalheScreen> createState() => _GrupoDetalheScreenState();
}

class _GrupoDetalheScreenState extends State<GrupoDetalheScreen> {
  final _service = GrupoService();

  late Future<List<MembroGrupo>> _membros = _service.membros(widget.grupoId);
  CodigoConvite? _convite;
  bool _ocupado = false;

  Grupo? get _grupo {
    for (final g in _service.grupos.value) {
      if (g.id == widget.grupoId) return g;
    }
    return null;
  }

  void _aviso(String texto) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(texto)));
  }

  /// Roda uma ação do banco, mostrando o erro (se houver). Devolve se deu certo.
  Future<bool> _executar(Future<void> Function() acao) async {
    setState(() => _ocupado = true);
    try {
      await acao();
      return true;
    } catch (e) {
      _aviso('$e');
      return false;
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  void _recarregarMembros() {
    setState(() => _membros = _service.membros(widget.grupoId));
  }

  Future<bool> _confirmar({
    required String titulo,
    required String texto,
    required String acao,
    bool perigo = false,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: perigo
                ? FilledButton.styleFrom(backgroundColor: Colors.red)
                : null,
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(acao),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _mostrarCodigo({bool renovar = false}) async {
    if (renovar) {
      final ok = await _confirmar(
        titulo: 'Gerar um novo código?',
        texto: 'O código atual deixa de funcionar. Quem já entrou continua '
            'na família.',
        acao: 'Gerar novo',
      );
      if (!ok) return;
    }

    CodigoConvite? novo;
    final ok = await _executar(() async {
      novo = await _service.codigoConvite(widget.grupoId, renovar: renovar);
    });
    if (ok && mounted) setState(() => _convite = novo);
  }

  Future<void> _fecharConvite() async {
    final ok = await _executar(() => _service.fecharConvite(widget.grupoId));
    if (ok && mounted) setState(() => _convite = null);
  }

  Future<void> _copiar(String codigo) async {
    await Clipboard.setData(ClipboardData(text: codigo));
    _aviso('Código copiado');
  }

  Future<void> _mudarPapel(MembroGrupo m, PapelGrupo papel) async {
    final ok = await _executar(
        () => _service.definirPapel(widget.grupoId, m.userId, papel));
    if (ok) _recarregarMembros();
  }

  Future<void> _remover(MembroGrupo m) async {
    final confirmou = await _confirmar(
      titulo: 'Remover da família?',
      texto: '${m.email ?? 'Esta pessoa'} deixa de ver e editar os dados '
          'desta família. O que ela lançou continua aqui.',
      acao: 'Remover',
      perigo: true,
    );
    if (!confirmou) return;
    final ok =
        await _executar(() => _service.removerMembro(widget.grupoId, m.userId));
    if (ok) _recarregarMembros();
  }

  Future<void> _sair(Grupo grupo, int qtdMembros) async {
    final sozinho = qtdMembros <= 1;
    final confirmou = await _confirmar(
      titulo: sozinho ? 'Sair e apagar a família?' : 'Sair da família?',
      texto: sozinho
          ? 'Você é a única pessoa aqui. Ao sair, "${grupo.nome}" e TODOS os '
              'lançamentos, categorias e caixinhas dela serão apagados.'
          : 'Você deixa de ver os dados de "${grupo.nome}". Os outros '
              'membros continuam com tudo.',
      acao: sozinho ? 'Sair e apagar' : 'Sair',
      perigo: true,
    );
    if (!confirmou) return;

    final ok = await _executar(() => _service.sair(grupo.id));
    if (ok && mounted) Navigator.of(context).pop();
  }

  Future<void> _excluir(Grupo grupo) async {
    final confirmou = await _confirmar(
      titulo: 'Apagar a família?',
      texto: '"${grupo.nome}" e TODOS os lançamentos, categorias e caixinhas '
          'dela serão apagados para todos os membros. Não dá para desfazer.',
      acao: 'Apagar tudo',
      perigo: true,
    );
    if (!confirmou) return;

    final ok = await _executar(() => _service.excluir(grupo.id));
    if (ok && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _service.grupos,
      builder: (context, _) {
        final grupo = _grupo;
        if (grupo == null) {
          // Saiu/apagou: a lista já não tem mais este grupo.
          return Scaffold(
            appBar: AppBar(title: const Text('Família')),
            body: const Center(child: Text('Esta família não existe mais.')),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: Text(grupo.nome),
            actions: [
              if (grupo.ehAdministrador)
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: 'Renomear',
                  onPressed:
                      _ocupado ? null : () => renomearFamilia(context, grupo.id, grupo.nome),
                ),
            ],
          ),
          body: AbsorbPointer(
            absorbing: _ocupado,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (grupo.ehAdministrador)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton.icon(
                        onPressed: () =>
                            renomearFamilia(context, grupo.id, grupo.nome),
                        icon: const Icon(Icons.edit_outlined),
                        label: Text(grupo.pessoal
                            ? 'Renomear (conta principal)'
                            : 'Renomear família'),
                      ),
                    ),
                  ),
                if (grupo.ehAdministrador) _secaoConvite(),
                if (!grupo.ehAdministrador)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Para convidar alguém, peça o código a quem administra '
                      'a família.',
                      style: TextStyle(color: Colors.black54),
                    ),
                  ),
                const SizedBox(height: 8),
                const Text('Membros',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                _secaoMembros(grupo),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _secaoConvite() {
    final convite = _convite;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Convidar pessoas',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            const Text(
              'Passe o código a quem vai entrar. Quem entra vê e edita tudo '
              'desta família. O código vale por 7 dias.',
              style: TextStyle(color: Colors.black54),
            ),
            const SizedBox(height: 12),
            if (convite == null)
              OutlinedButton.icon(
                onPressed: _mostrarCodigo,
                icon: const Icon(Icons.vpn_key_outlined),
                label: const Text('Mostrar código de convite'),
              )
            else ...[
              Row(
                children: [
                  SelectableText(
                    convite.codigo,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 4,
                      fontFamily: 'monospace',
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.copy),
                    tooltip: 'Copiar',
                    onPressed: () => _copiar(convite.codigo),
                  ),
                ],
              ),
              Text(
                'Vale até ${_formatarData(convite.expiraEm)}',
                style: const TextStyle(color: Colors.black54),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  TextButton(
                    onPressed: () => _mostrarCodigo(renovar: true),
                    child: const Text('Gerar novo código'),
                  ),
                  TextButton(
                    onPressed: _fecharConvite,
                    child: const Text('Fechar convite'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _secaoMembros(Grupo grupo) {
    return FutureBuilder<List<MembroGrupo>>(
      future: _membros,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              children: [
                Text('${snapshot.error}'),
                TextButton(
                  onPressed: _recarregarMembros,
                  child: const Text('Tentar de novo'),
                ),
              ],
            ),
          );
        }

        final membros = snapshot.data ?? const [];
        final eu = AuthService().usuarioId;

        return Column(
          children: [
            for (final m in membros)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                  child: Text(_inicial(m.email)),
                ),
                title: Text(
                  '${m.email ?? 'Visitante (sem e-mail)'}'
                  '${m.userId == eu ? ' (você)' : ''}',
                ),
                subtitle: Text(m.ehAdministrador ? 'Administrador' : 'Membro'),
                trailing: grupo.ehAdministrador && m.userId != eu
                    ? PopupMenuButton<String>(
                        onSelected: (acao) {
                          switch (acao) {
                            case 'admin':
                              _mudarPapel(m, PapelGrupo.administrador);
                            case 'membro':
                              _mudarPapel(m, PapelGrupo.membro);
                            case 'remover':
                              _remover(m);
                          }
                        },
                        itemBuilder: (_) => [
                          if (!m.ehAdministrador)
                            const PopupMenuItem(
                              value: 'admin',
                              child: Text('Tornar administrador'),
                            ),
                          if (m.ehAdministrador)
                            const PopupMenuItem(
                              value: 'membro',
                              child: Text('Tornar membro'),
                            ),
                          const PopupMenuItem(
                            value: 'remover',
                            child: Text(
                              'Remover da família',
                              style: TextStyle(color: Colors.red),
                            ),
                          ),
                        ],
                      )
                    : null,
              ),
            const Divider(height: 32),
            Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _sair(grupo, membros.length),
                    icon: const Icon(Icons.logout),
                    label: const Text('Sair da família'),
                  ),
                  if (grupo.ehAdministrador)
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red),
                      onPressed: () => _excluir(grupo),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Apagar família'),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

String _inicial(String? email) =>
    (email == null || email.isEmpty) ? '?' : email[0].toUpperCase();

String _formatarData(DateTime d) {
  String dois(int n) => n.toString().padLeft(2, '0');
  return '${dois(d.day)}/${dois(d.month)}/${d.year} ${dois(d.hour)}:${dois(d.minute)}';
}
