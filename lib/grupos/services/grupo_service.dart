import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/grupo.dart';
import '../../auth/services/auth_service.dart';
import '../../config/supabase_config.dart';
import '../../shared/erro_app.dart';

/// Grupos (famílias) do usuário e o grupo ATIVO: o que a tela mostra e onde
/// os lançamentos novos são gravados. Os outros services leem [idAtivo].
///
/// O usuário pode estar em vários grupos, mas só um fica ativo por vez; a
/// escolha é lembrada neste aparelho. Criar grupo, entrar por código, sair e
/// gerir membros passam por funções do banco (veja supabase/schema.sql), que
/// conferem quem está chamando.
class GrupoService {
  static final instance = GrupoService._internal();

  factory GrupoService() => instance;

  GrupoService._internal();

  /// Grupos do usuário (o pessoal primeiro).
  final grupos = ValueNotifier<List<Grupo>>(const []);

  /// Id do grupo ativo; null enquanto não carregou.
  final grupoAtivoId = ValueNotifier<String?>(null);

  String? _usuarioCarregado;

  Grupo? get grupoAtivo {
    final id = grupoAtivoId.value;
    for (final g in grupos.value) {
      if (g.id == id) return g;
    }
    return null;
  }

  /// Id do grupo ativo. Os services chamam isto ao abrir streams e gravar;
  /// o AppShell só mostra as telas depois de [carregar], então não é null ali.
  String get idAtivo {
    final id = grupoAtivoId.value;
    if (id == null) throw const ErroApp('Nenhuma família selecionada');
    return id;
  }

  static String _chavePreferencia(String usuario) => 'grupo_ativo_$usuario';

  /// Esquece tudo (troca de usuário / saída da conta).
  void limpar() {
    _usuarioCarregado = null;
    grupos.value = const [];
    grupoAtivoId.value = null;
  }

  /// Carrega os grupos do usuário logado e escolhe o ativo (o último usado
  /// neste aparelho, senão o primeiro). Cria o grupo pessoal se a pessoa não
  /// tiver nenhum.
  Future<void> carregar() async {
    final usuario = AuthService().usuarioId;
    if (usuario == null) {
      limpar();
      return;
    }
    if (_usuarioCarregado != usuario) limpar();

    String? salvo;
    try {
      final prefs = await SharedPreferences.getInstance();
      salvo = prefs.getString(_chavePreferencia(usuario));
    } catch (e) {
      debugPrint('Sem acesso às preferências: $e');
    }

    await _recarregar(preferido: salvo);
    _usuarioCarregado = usuario;
  }

  /// Relê a lista no banco e mantém/escolhe o grupo ativo: [preferido] se
  /// existir, senão o que já estava ativo, senão o primeiro da lista.
  Future<void> _recarregar({String? preferido}) async {
    try {
      var lista = await _listar();
      if (lista.isEmpty) {
        await supabase.rpc('garantir_grupo_pessoal');
        lista = await _listar();
      }

      bool existe(String? id) => id != null && lista.any((g) => g.id == id);
      final escolhido = existe(preferido)
          ? preferido!
          : existe(grupoAtivoId.value)
              ? grupoAtivoId.value!
              : lista.first.id;

      grupos.value = lista;
      grupoAtivoId.value = escolhido;
      await _lembrar(escolhido);
    } catch (e) {
      throw erroDe('Erro ao carregar as famílias', e);
    }
  }

  Future<List<Grupo>> _listar() async {
    final linhas = await supabase.rpc('meus_grupos') as List;
    return [
      for (final l in linhas) Grupo.fromMap(Map<String, dynamic>.from(l as Map)),
    ];
  }

  Future<void> _lembrar(String grupoId) async {
    final usuario = AuthService().usuarioId;
    if (usuario == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_chavePreferencia(usuario), grupoId);
    } catch (e) {
      debugPrint('Não foi possível lembrar a família ativa: $e');
    }
  }

  /// Passa a mostrar/gravar neste grupo.
  Future<void> selecionar(String grupoId) async {
    if (!grupos.value.any((g) => g.id == grupoId)) return;
    grupoAtivoId.value = grupoId;
    await _lembrar(grupoId);
  }

  /// Atualiza a lista (nomes, papéis, quantidade de membros) sem trocar o grupo.
  Future<void> atualizar() => _recarregar();

  /// Cria uma família nova (você vira administrador) e passa a usá-la.
  Future<String> criar(String nome) async {
    try {
      final id = await supabase.rpc('criar_grupo', params: {'p_nome': nome});
      await _recarregar(preferido: id as String);
      return id;
    } catch (e) {
      throw erroDe('Erro ao criar a família', e);
    }
  }

  /// Entra numa família com o código de convite e passa a usá-la.
  Future<String> entrar(String codigo) async {
    final String? id;
    try {
      id = await supabase.rpc('entrar_no_grupo', params: {'p_codigo': codigo})
          as String?;
    } catch (e) {
      throw erroDe('Erro ao entrar na família', e);
    }
    if (id == null) {
      throw const ErroApp('Código inválido ou vencido. Peça um novo a quem '
          'administra a família.');
    }
    await _recarregar(preferido: id);
    return id;
  }

  Future<List<MembroGrupo>> membros(String grupoId) async {
    try {
      final linhas = await supabase
          .rpc('membros_do_grupo', params: {'p_grupo': grupoId}) as List;
      return [
        for (final l in linhas)
          MembroGrupo.fromMap(Map<String, dynamic>.from(l as Map)),
      ];
    } catch (e) {
      throw erroDe('Erro ao listar os membros', e);
    }
  }

  /// Código de convite (só administrador). Gera um se não há ou se venceu;
  /// com [renovar] gera outro de qualquer jeito.
  Future<CodigoConvite> codigoConvite(String grupoId,
      {bool renovar = false}) async {
    try {
      final linhas = await supabase.rpc('obter_codigo_convite',
          params: {'p_grupo': grupoId, 'p_renovar': renovar}) as List;
      return CodigoConvite.fromMap(
          Map<String, dynamic>.from(linhas.first as Map));
    } catch (e) {
      throw erroDe('Erro ao obter o código de convite', e);
    }
  }

  Future<void> fecharConvite(String grupoId) async {
    try {
      await supabase
          .rpc('desativar_codigo_convite', params: {'p_grupo': grupoId});
    } catch (e) {
      throw erroDe('Erro ao fechar o convite', e);
    }
  }

  Future<void> renomear(String grupoId, String nome) async {
    final novo = nome.trim();
    if (novo.isEmpty) throw const ErroApp('Dê um nome para a família');
    try {
      final alteradas = await supabase
          .from('grupos')
          .update({'nome': novo})
          .eq('id', grupoId)
          .select('id');
      if (alteradas.isEmpty) {
        throw const ErroApp('Só quem administra a família pode renomear');
      }
      await _recarregar();
    } catch (e) {
      throw erroDe('Erro ao renomear a família', e);
    }
  }

  /// Sai da família. Se era a única pessoa, a família e os dados dela somem.
  Future<void> sair(String grupoId) async {
    try {
      await supabase.rpc('sair_do_grupo', params: {'p_grupo': grupoId});
      await _recarregar();
    } catch (e) {
      throw erroDe('Erro ao sair da família', e);
    }
  }

  /// Apaga a família e TODOS os dados dela (só administrador).
  Future<void> excluir(String grupoId) async {
    try {
      final apagadas = await supabase
          .from('grupos')
          .delete()
          .eq('id', grupoId)
          .select('id');
      if (apagadas.isEmpty) {
        throw const ErroApp('Só quem administra a família pode apagá-la');
      }
      await _recarregar();
    } catch (e) {
      throw erroDe('Erro ao apagar a família', e);
    }
  }

  Future<void> removerMembro(String grupoId, String usuarioId) async {
    try {
      await supabase.rpc('remover_membro',
          params: {'p_grupo': grupoId, 'p_user': usuarioId});
      await _recarregar();
    } catch (e) {
      throw erroDe('Erro ao remover o membro', e);
    }
  }

  Future<void> definirPapel(
      String grupoId, String usuarioId, PapelGrupo papel) async {
    try {
      await supabase.rpc('definir_papel', params: {
        'p_grupo': grupoId,
        'p_user': usuarioId,
        'p_papel': papel.name,
      });
      await _recarregar();
    } catch (e) {
      throw erroDe('Erro ao mudar o papel', e);
    }
  }
}
