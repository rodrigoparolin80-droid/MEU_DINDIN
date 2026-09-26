import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/caixinha.dart';
import '../../auth/services/auth_service.dart';
import '../../financeiro/models/categoria.dart';
import '../../financeiro/models/lancamento.dart';
import '../../financeiro/services/categoria_service.dart';

class CaixinhaService {
  static final instance = CaixinhaService._internal();

  factory CaixinhaService() => instance;

  CaixinhaService._internal();

  final _db = FirebaseFirestore.instance;
  final _auth = AuthService();
  final _categoriaService = CategoriaService();

  String get _userId => _auth.usuarioId ?? '';

  CollectionReference<Map<String, dynamic>> get _colecao =>
      _db.collection('users').doc(_userId).collection('caixinhas');

  /// Stream com as caixinhas cadastradas
  Stream<List<Caixinha>> caixinhasStream() {
    return _colecao
        .orderBy('criadoEm')
        .snapshots()
        .map((snapshot) =>
            snapshot.docs.map((doc) => Caixinha.fromFirestore(doc)).toList());
  }

  /// Stream de uma caixinha específica, pra tela de detalhe acompanhar o
  /// saldo em tempo real conforme aportes/resgates acontecem
  Stream<Caixinha?> caixinhaStream(String id) {
    return _colecao.doc(id).snapshots().map(
        (doc) => doc.exists ? Caixinha.fromFirestore(doc) : null);
  }

  /// Criar nova caixinha
  Future<void> criar(Caixinha caixinha) async {
    try {
      await _colecao.add(caixinha.toMap());
    } catch (e) {
      throw Exception('Erro ao criar caixinha: $e');
    }
  }

  /// Atualizar dados da caixinha (nome, tipo, valor-alvo, prazo, ícone)
  Future<void> atualizar(String id, Caixinha caixinha) async {
    try {
      await _colecao.doc(id).update(caixinha.toMap());
    } catch (e) {
      throw Exception('Erro ao atualizar caixinha: $e');
    }
  }

  /// Encerra (exclui) uma caixinha. Se ela ainda tinha saldo guardado, ele
  /// volta pro disponível como uma receita de encerramento — isso e a
  /// exclusão acontecem juntas, num único batch, pra o saldo nunca ficar
  /// "perdido" (já tinha sido descontado como despesa no aporte). O
  /// histórico de aportes/resgates anteriores não é apagado, só o
  /// cadastro da caixinha em si.
  Future<void> deletar(Caixinha caixinha) async {
    try {
      final batch = _db.batch();
      batch.delete(_colecao.doc(caixinha.id));

      if (caixinha.saldoAtual > 0) {
        await _categoriaService.garantirCategoria(categoriaResgateCaixinha);

        final lancamentoRef = _db
            .collection('users')
            .doc(_userId)
            .collection('lancamentos')
            .doc();
        batch.set(
          lancamentoRef,
          Lancamento.novo(
            data: DateTime.now(),
            categoriaId: categoriaResgateCaixinha.id,
            valor: caixinha.saldoAtual,
            tipo: TipoLancamento.receita,
            descricao: 'Encerramento: ${caixinha.nome}',
            caixinhaId: caixinha.id,
          ).toMap(),
        );
      }

      await batch.commit();
    } catch (e) {
      throw Exception('Erro ao deletar caixinha: $e');
    }
  }

  /// Aporta um valor na caixinha: soma no saldo dela e registra como uma
  /// despesa do mês (o dinheiro saiu do disponível pra ficar reservado).
  /// As duas escritas (caixinha + lançamento) acontecem num único batch.
  Future<void> aportar({
    required Caixinha caixinha,
    required double valor,
    String? descricao,
  }) async {
    try {
      await _categoriaService.garantirCategoria(categoriaAporteCaixinha);

      final batch = _db.batch();
      batch.update(_colecao.doc(caixinha.id), {
        'saldoAtual': FieldValue.increment(valor),
      });

      final lancamentoRef =
          _db.collection('users').doc(_userId).collection('lancamentos').doc();
      batch.set(
        lancamentoRef,
        Lancamento.novo(
          data: DateTime.now(),
          categoriaId: categoriaAporteCaixinha.id,
          valor: valor,
          tipo: TipoLancamento.despesa,
          descricao: (descricao?.trim().isNotEmpty ?? false)
              ? descricao!.trim()
              : 'Aporte: ${caixinha.nome}',
          caixinhaId: caixinha.id,
        ).toMap(),
      );

      await batch.commit();
    } catch (e) {
      throw Exception('Erro ao aportar: $e');
    }
  }

  /// Resgata um valor da caixinha: subtrai do saldo dela e registra como
  /// uma receita do mês (o dinheiro guardado volta a ficar disponível pra
  /// cobrir a despesa real, lançada separadamente).
  Future<void> resgatar({
    required Caixinha caixinha,
    required double valor,
    String? descricao,
  }) async {
    if (valor > caixinha.saldoAtual) {
      throw Exception('Saldo insuficiente na caixinha');
    }

    try {
      await _categoriaService.garantirCategoria(categoriaResgateCaixinha);

      final batch = _db.batch();
      batch.update(_colecao.doc(caixinha.id), {
        'saldoAtual': FieldValue.increment(-valor),
      });

      final lancamentoRef =
          _db.collection('users').doc(_userId).collection('lancamentos').doc();
      batch.set(
        lancamentoRef,
        Lancamento.novo(
          data: DateTime.now(),
          categoriaId: categoriaResgateCaixinha.id,
          valor: valor,
          tipo: TipoLancamento.receita,
          descricao: (descricao?.trim().isNotEmpty ?? false)
              ? descricao!.trim()
              : 'Resgate: ${caixinha.nome}',
          caixinhaId: caixinha.id,
        ).toMap(),
      );

      await batch.commit();
    } catch (e) {
      throw Exception('Erro ao resgatar: $e');
    }
  }
}
