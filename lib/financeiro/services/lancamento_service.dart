import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/lancamento.dart';
import '../../auth/services/auth_service.dart';

class LancamentoService {
  static final instance = LancamentoService._internal();

  factory LancamentoService() => instance;

  LancamentoService._internal();

  final _db = FirebaseFirestore.instance;
  final _auth = AuthService();

  String get _userId => _auth.usuarioId ?? '';

  /// Stream de lançamentos do mês (YYYY-MM)
  Stream<List<Lancamento>> lancamentosDoMesStream(String mes) {
    final partes = mes.split('-');
    final ano = int.parse(partes[0]);
    final mes_int = int.parse(partes[1]);

    final dataInicio = DateTime(ano, mes_int, 1);
    final dataFim = DateTime(ano, mes_int + 1, 1);

    return _db
        .collection('users')
        .doc(_userId)
        .collection('lancamentos')
        .where('data', isGreaterThanOrEqualTo: Timestamp.fromDate(dataInicio))
        .where('data', isLessThan: Timestamp.fromDate(dataFim))
        .orderBy('data', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => Lancamento.fromFirestore(doc))
            .toList());
  }

  /// Stream de todos os lançamentos (últimos N dias)
  Stream<List<Lancamento>> ultimosLancamentosStream({int dias = 30}) {
    final dataPasta = DateTime.now().subtract(Duration(days: dias));

    return _db
        .collection('users')
        .doc(_userId)
        .collection('lancamentos')
        .where('data', isGreaterThanOrEqualTo: Timestamp.fromDate(dataPasta))
        .orderBy('data', descending: true)
        .limit(50)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => Lancamento.fromFirestore(doc))
            .toList());
  }

  /// Stream de lançamentos filtrados por categoria
  Stream<List<Lancamento>> lancamentosPorCategoriaStream(
    String categoriaId, {
    String? mes,
  }) {
    var query = _db
        .collection('users')
        .doc(_userId)
        .collection('lancamentos')
        .where('categoriaId', isEqualTo: categoriaId);

    if (mes != null) {
      final partes = mes.split('-');
      final ano = int.parse(partes[0]);
      final mes_int = int.parse(partes[1]);

      final dataInicio = DateTime(ano, mes_int, 1);
      final dataFim = DateTime(ano, mes_int + 1, 1);

      query = query
          .where('data', isGreaterThanOrEqualTo: Timestamp.fromDate(dataInicio))
          .where('data', isLessThan: Timestamp.fromDate(dataFim));
    }

    return query
        .orderBy('data', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => Lancamento.fromFirestore(doc))
            .toList());
  }

  /// Criar novo lançamento
  Future<void> criar(Lancamento lancamento) async {
    try {
      await _db
          .collection('users')
          .doc(_userId)
          .collection('lancamentos')
          .add(lancamento.toMap());
    } catch (e) {
      throw Exception('Erro ao criar lançamento: $e');
    }
  }

  /// Atualizar lançamento
  Future<void> atualizar(String id, Lancamento lancamento) async {
    try {
      await _db
          .collection('users')
          .doc(_userId)
          .collection('lancamentos')
          .doc(id)
          .update(lancamento.toMap());
    } catch (e) {
      throw Exception('Erro ao atualizar lançamento: $e');
    }
  }

  /// Deletar lançamento
  Future<void> deletar(String id) async {
    try {
      await _db
          .collection('users')
          .doc(_userId)
          .collection('lancamentos')
          .doc(id)
          .delete();
    } catch (e) {
      throw Exception('Erro ao deletar lançamento: $e');
    }
  }

  /// Calcular saldo total do mês
  Future<Map<String, double>> calcularSaldoMes(String mes) async {
    try {
      final lancamentos = await lancamentosDoMesStream(mes).first;

      double receitas = 0;
      double despesas = 0;

      for (var l in lancamentos) {
        if (l.tipo == TipoLancamento.receita) {
          receitas += l.valor;
        } else {
          despesas += l.valor;
        }
      }

      return {
        'receitas': receitas,
        'despesas': despesas,
        'saldo': receitas - despesas,
      };
    } catch (e) {
      throw Exception('Erro ao calcular saldo: $e');
    }
  }

  /// Calcular totais por categoria
  Future<Map<String, double>> calcularPorCategoria(String mes) async {
    try {
      final lancamentos = await lancamentosDoMesStream(mes).first;

      final resultado = <String, double>{};

      for (var l in lancamentos) {
        final chave = l.categoriaId;
        resultado[chave] = (resultado[chave] ?? 0) + l.valor;
      }

      return resultado;
    } catch (e) {
      throw Exception('Erro ao calcular por categoria: $e');
    }
  }
}
