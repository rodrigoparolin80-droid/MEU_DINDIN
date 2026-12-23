import 'dart:math';
import 'package:flutter/foundation.dart';
import '../models/categoria.dart';
import '../../config/supabase_config.dart';
import '../../grupos/services/grupo_service.dart';
import '../../shared/erro_app.dart';
import '../../shared/utils/texto.dart';

class CategoriaService {
  static final instance = CategoriaService._internal();

  factory CategoriaService() => instance;

  CategoriaService._internal();

  static const _tabela = 'categorias';

  /// Grupo ativo, ou null se ainda não carregou (aí os semeadores não fazem nada).
  String? get _grupoId => GrupoService().grupoAtivoId.value;

  /// Gera um novo ID pra uma categoria criada pelo usuário (as categorias
  /// padrão usam um slug fixo como ID; as criadas manualmente usam um ID
  /// aleatório gerado aqui).
  String gerarId() {
    const alfabeto = 'abcdefghijklmnopqrstuvwxyz0123456789';
    final sorteio = Random.secure();
    final sufixo = List.generate(
      16,
      (_) => alfabeto[sorteio.nextInt(alfabeto.length)],
    ).join();
    return 'c_$sufixo';
  }

  Map<String, dynamic> _linha(Categoria c, String grupoId) => {
        ...c.toMap(),
        'id': c.id,
        'grupo_id': grupoId,
      };

  /// Garante que uma categoria específica exista, sem sobrescrever se já
  /// existir. Usado por outras features (ex: Caixinhas) pra criar sob demanda
  /// uma categoria auxiliar pra quem já tinha conta antes dela existir.
  /// (As funções SQL de caixinha também fazem isso sozinhas.)
  Future<void> garantirCategoria(Categoria categoria) async {
    final grupoId = _grupoId;
    if (grupoId == null) return;

    try {
      await supabase.from(_tabela).upsert(
            _linha(categoria, grupoId),
            onConflict: 'grupo_id,id',
            ignoreDuplicates: true,
          );
    } catch (e) {
      throw erroDe('Erro ao garantir categoria', e);
    }
  }

  /// Cria as categorias padrão que ainda não existem (nunca sobrescreve as que
  /// o usuário já personalizou) no grupo ativo. O banco também faz isso para
  /// todo grupo novo, então aqui é só uma segunda garantia.
  Future<void> _semear(List<Categoria> lista, String rotulo) async {
    final grupoId = _grupoId;
    if (grupoId == null) return;

    try {
      await supabase.from(_tabela).upsert(
            [for (final c in lista) _linha(c, grupoId)],
            onConflict: 'grupo_id,id',
            ignoreDuplicates: true,
          );
    } catch (e) {
      debugPrint('Erro ao criar categorias de $rotulo: $e');
    }
  }

  Future<void> criarCategoriasReceitaPadrao() =>
      _semear(categoriasReceitaPadrao, 'receita');

  Future<void> criarCategoriasDespesaPadrao() =>
      _semear(categoriasDespesaPadrao, 'despesa');

  List<Categoria> _lerLista(List<Map<String, dynamic>> linhas) =>
      linhas.map(Categoria.fromMap).toList();

  /// Categorias do grupo ativo, já ordenadas. O stream aceita um filtro só
  /// no servidor (o grupo); o tipo, quando pedido, é separado aqui no app.
  Stream<List<Categoria>> _stream([TipoCategoria? tipo]) => supabase
      .from(_tabela)
      .stream(primaryKey: ['grupo_id', 'id'])
      .eq('grupo_id', GrupoService().idAtivo)
      .order('ordem', ascending: true)
      .map((linhas) => _lerLista(linhas)
          .where((c) => tipo == null || c.tipo == tipo)
          .toList());

  /// Stream de categorias de receita
  Stream<List<Categoria>> categoriasReceitaStream() =>
      _stream(TipoCategoria.receita);

  /// Stream de categorias de despesa
  Stream<List<Categoria>> categoriasDespesaStream() =>
      _stream(TipoCategoria.despesa);

  /// Stream de todas as categorias
  Stream<List<Categoria>> todasCategoriasStream() => _stream();

  /// Obter categoria por ID
  Future<Categoria?> obterCategoria(String categoriaId) async {
    try {
      final linha = await supabase
          .from(_tabela)
          .select()
          .eq('grupo_id', GrupoService().idAtivo)
          .eq('id', categoriaId)
          .maybeSingle();
      return linha == null ? null : Categoria.fromMap(linha);
    } catch (e) {
      debugPrint('Erro ao obter categoria: $e');
      return null;
    }
  }

  /// Categorias do grupo ativo com o mesmo tipo e o mesmo nome de [categoria]
  /// (sem contar ela própria, na edição).
  Future<List<Categoria>> repetidas(Categoria categoria) async {
    try {
      final linhas = await supabase
          .from(_tabela)
          .select()
          .eq('grupo_id', GrupoService().idAtivo)
          .eq('tipo', categoria.tipo.name);

      return _lerLista(linhas)
          .where((c) =>
              c.id != categoria.id && mesmoTexto(c.nome, categoria.nome))
          .toList();
    } catch (e) {
      throw erroDe('Erro ao conferir se a categoria já existe', e);
    }
  }

  /// Criar nova categoria
  Future<void> criarCategoria(Categoria categoria) async {
    try {
      await supabase.from(_tabela).insert({
        ...categoria.toMap(),
        'id': categoria.id,
        'grupo_id': GrupoService().idAtivo,
      });
    } catch (e) {
      throw erroDe('Erro ao criar categoria', e);
    }
  }

  /// Atualizar categoria
  Future<void> atualizarCategoria(Categoria categoria) async {
    try {
      await supabase
          .from(_tabela)
          .update(categoria.toMap())
          .eq('grupo_id', GrupoService().idAtivo)
          .eq('id', categoria.id);
    } catch (e) {
      throw erroDe('Erro ao atualizar categoria', e);
    }
  }

  /// Deletar categoria
  Future<void> deletarCategoria(String categoriaId) async {
    try {
      // O id é um slug repetido em todo grupo ('alimentacao'): sem o filtro
      // de grupo apagaria a categoria de TODOS os grupos do usuário.
      await supabase
          .from(_tabela)
          .delete()
          .eq('grupo_id', GrupoService().idAtivo)
          .eq('id', categoriaId);
    } catch (e) {
      throw erroDe('Erro ao deletar categoria', e);
    }
  }
}
