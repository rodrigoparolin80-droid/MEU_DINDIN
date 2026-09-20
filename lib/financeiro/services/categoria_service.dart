import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/categoria.dart';
import '../../auth/services/auth_service.dart';

class CategoriaService {
  static final instance = CategoriaService._internal();

  factory CategoriaService() => instance;

  CategoriaService._internal();

  final _db = FirebaseFirestore.instance;
  final _auth = AuthService();

  String get _userId => _auth.usuarioId ?? '';

  /// Cria as categorias padrão quando o usuário faz login pela primeira vez
  Future<void> criarCategoriasReceitaPadrao() async {
    final userId = _userId;
    if (userId.isEmpty) return;

    try {
      for (var cat in categoriasReceitaPadrao) {
        await _db
            .collection('users')
            .doc(userId)
            .collection('categorias')
            .doc(cat.id)
            .set(cat.toMap(), SetOptions(merge: true));
      }
    } catch (e) {
      print('Erro ao criar categorias de receita: $e');
    }
  }

  /// Cria as categorias padrão quando o usuário faz login pela primeira vez
  Future<void> criarCategoriasDespesaPadrao() async {
    final userId = _userId;
    if (userId.isEmpty) return;

    try {
      for (var cat in categoriasDespesaPadrao) {
        await _db
            .collection('users')
            .doc(userId)
            .collection('categorias')
            .doc(cat.id)
            .set(cat.toMap(), SetOptions(merge: true));
      }
    } catch (e) {
      print('Erro ao criar categorias de despesa: $e');
    }
  }

  /// Stream de categorias de receita
  Stream<List<Categoria>> categoriasReceitaStream() {
    return _db
        .collection('users')
        .doc(_userId)
        .collection('categorias')
        .where('tipo', isEqualTo: 'receita')
        .orderBy('ordem')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => Categoria.fromFirestore(doc))
            .toList());
  }

  /// Stream de categorias de despesa
  Stream<List<Categoria>> categoriasDespesaStream() {
    return _db
        .collection('users')
        .doc(_userId)
        .collection('categorias')
        .where('tipo', isEqualTo: 'despesa')
        .orderBy('ordem')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => Categoria.fromFirestore(doc))
            .toList());
  }

  /// Stream de todas as categorias
  Stream<List<Categoria>> todasCategoriasStream() {
    return _db
        .collection('users')
        .doc(_userId)
        .collection('categorias')
        .orderBy('ordem')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => Categoria.fromFirestore(doc))
            .toList());
  }

  /// Obter categoria por ID
  Future<Categoria?> obterCategoria(String categoriaId) async {
    try {
      final doc = await _db
          .collection('users')
          .doc(_userId)
          .collection('categorias')
          .doc(categoriaId)
          .get();

      if (doc.exists) {
        return Categoria.fromFirestore(doc);
      }
      return null;
    } catch (e) {
      print('Erro ao obter categoria: $e');
      return null;
    }
  }

  /// Criar nova categoria
  Future<void> criarCategoria(Categoria categoria) async {
    try {
      await _db
          .collection('users')
          .doc(_userId)
          .collection('categorias')
          .doc(categoria.id)
          .set(categoria.toMap());
    } catch (e) {
      throw Exception('Erro ao criar categoria: $e');
    }
  }

  /// Atualizar categoria
  Future<void> atualizarCategoria(Categoria categoria) async {
    try {
      await _db
          .collection('users')
          .doc(_userId)
          .collection('categorias')
          .doc(categoria.id)
          .update(categoria.toMap());
    } catch (e) {
      throw Exception('Erro ao atualizar categoria: $e');
    }
  }

  /// Deletar categoria
  Future<void> deletarCategoria(String categoriaId) async {
    try {
      await _db
          .collection('users')
          .doc(_userId)
          .collection('categorias')
          .doc(categoriaId)
          .delete();
    } catch (e) {
      throw Exception('Erro ao deletar categoria: $e');
    }
  }
}
