import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/lancamento_fixo.dart';
import '../../financeiro/models/lancamento.dart';
import '../../auth/services/auth_service.dart';

class LancamentoFixoService {
  static final instance = LancamentoFixoService._internal();

  factory LancamentoFixoService() => instance;

  LancamentoFixoService._internal();

  final _db = FirebaseFirestore.instance;
  final _auth = AuthService();

  String get _userId => _auth.usuarioId ?? '';

  CollectionReference<Map<String, dynamic>> get _colecao => _db
      .collection('users')
      .doc(_userId)
      .collection('lancamentosFixos');

  /// Stream das despesas fixas cadastradas, ordenadas pelo dia do mês
  Stream<List<LancamentoFixo>> despesasFixasStream() {
    return _colecao
        .where('tipo', isEqualTo: TipoLancamento.despesa.name)
        .orderBy('diaDoMes')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => LancamentoFixo.fromFirestore(doc))
            .toList());
  }

  /// Stream das receitas fixas cadastradas, ordenadas pelo dia do mês
  Stream<List<LancamentoFixo>> receitasFixasStream() {
    return _colecao
        .where('tipo', isEqualTo: TipoLancamento.receita.name)
        .orderBy('diaDoMes')
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => LancamentoFixo.fromFirestore(doc))
            .toList());
  }

  /// Criar novo cadastro fixo
  Future<void> criar(LancamentoFixo lancamentoFixo) async {
    try {
      await _colecao.add(lancamentoFixo.toMap());
    } catch (e) {
      throw Exception('Erro ao criar cadastro fixo: $e');
    }
  }

  /// Atualizar cadastro fixo
  Future<void> atualizar(String id, LancamentoFixo lancamentoFixo) async {
    try {
      await _colecao.doc(id).update(lancamentoFixo.toMap());
    } catch (e) {
      throw Exception('Erro ao atualizar cadastro fixo: $e');
    }
  }

  /// Atualiza só o valor de referência (usado pelo "Lançar este mês", pra
  /// manter a estimativa em dia em contas de valor variável).
  Future<void> atualizarValorReferencia(String id, double valor) async {
    try {
      await _colecao.doc(id).update({'valor': valor.abs()});
    } catch (e) {
      throw Exception('Erro ao atualizar valor de referência: $e');
    }
  }

  /// Deletar cadastro fixo
  Future<void> deletar(String id) async {
    try {
      await _colecao.doc(id).delete();
    } catch (e) {
      throw Exception('Erro ao deletar cadastro fixo: $e');
    }
  }
}
