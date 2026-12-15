import 'dart:math';
import 'package:flutter/foundation.dart';
import '../models/categoria.dart';
import '../../auth/services/auth_service.dart';
import '../../config/supabase_config.dart';
import '../../shared/erro_app.dart';

class CategoriaService {
  static final instance = CategoriaService._internal();

  factory CategoriaService() => instance;

  CategoriaService._internal();

  final _auth = AuthService();

  static const _tabela = 'categorias';

  String get _userId => _auth.usuarioId ?? '';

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

  Map<String, dynamic> _linha(Categoria c, String userId) => {
        ...c.toMap(),
        'id': c.id,
        'user_id': userId,
      };

  /// Garante que uma categoria específica exista, sem sobrescrever se já
  /// existir. Usado por outras features (ex: Caixinhas) pra criar sob demanda
  /// uma categoria auxiliar pra quem já tinha conta antes dela existir.
  /// (As funções SQL de caixinha também fazem isso sozinhas.)
  Future<void> garantirCategoria(Categoria categoria) async {
    final userId = _userId;
    if (userId.isEmpty) return;

    try {
      await supabase.from(_tabela).upsert(
            _linha(categoria, userId),
            onConflict: 'user_id,id',
            ignoreDuplicates: true,
          );
    } catch (e) {
      throw erroDe('Erro ao garantir categoria', e);
    }
  }

  /// Cria as categorias padrão que ainda não existem (nunca sobrescreve as que
  /// o usuário já personalizou). O banco também faz isso para todo usuário
  /// novo, então aqui é só uma segunda garantia.
  Future<void> _semear(List<Categoria> lista, String rotulo) async {
    final userId = _userId;
    if (userId.isEmpty) return;

    try {
      await supabase.from(_tabela).upsert(
            [for (final c in lista) _linha(c, userId)],
            onConflict: 'user_id,id',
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

  /// Stream de categorias de receita
  Stream<List<Categoria>> categoriasReceitaStream() => supabase
      .from(_tabela)
      .stream(primaryKey: ['user_id', 'id'])
      .eq('tipo', 'receita')
      .order('ordem', ascending: true)
      .map(_lerLista);

  /// Stream de categorias de despesa
  Stream<List<Categoria>> categoriasDespesaStream() => supabase
      .from(_tabela)
      .stream(primaryKey: ['user_id', 'id'])
      .eq('tipo', 'despesa')
      .order('ordem', ascending: true)
      .map(_lerLista);

  /// Stream de todas as categorias
  Stream<List<Categoria>> todasCategoriasStream() => supabase
      .from(_tabela)
      .stream(primaryKey: ['user_id', 'id'])
      .order('ordem', ascending: true)
      .map(_lerLista);

  /// Obter categoria por ID
  Future<Categoria?> obterCategoria(String categoriaId) async {
    try {
      final linha =
          await supabase.from(_tabela).select().eq('id', categoriaId).maybeSingle();
      return linha == null ? null : Categoria.fromMap(linha);
    } catch (e) {
      debugPrint('Erro ao obter categoria: $e');
      return null;
    }
  }

  /// Criar nova categoria
  Future<void> criarCategoria(Categoria categoria) async {
    try {
      await supabase.from(_tabela).insert({
        ...categoria.toMap(),
        'id': categoria.id,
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
          .eq('id', categoria.id);
    } catch (e) {
      throw erroDe('Erro ao atualizar categoria', e);
    }
  }

  /// Deletar categoria
  Future<void> deletarCategoria(String categoriaId) async {
    try {
      await supabase.from(_tabela).delete().eq('id', categoriaId);
    } catch (e) {
      throw erroDe('Erro ao deletar categoria', e);
    }
  }
}
