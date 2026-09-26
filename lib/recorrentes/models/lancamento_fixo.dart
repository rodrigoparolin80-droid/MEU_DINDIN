import 'package:cloud_firestore/cloud_firestore.dart';
import '../../financeiro/models/lancamento.dart';

/// Receita ou despesa fixa/recorrente do mês (salário, aluguel, internet,
/// assinaturas...). Diferente de um [Lancamento], não representa um
/// pagamento/recebimento em si — é o cadastro (modelo) que lembra o
/// usuário do valor de referência e do dia do mês em que ela ocorre.
///
/// Contas de valor variável (energia, água...) também podem ser
/// cadastradas aqui: o [valor] é só uma referência/estimativa, que se
/// atualiza sozinha pro último valor lançado (veja "Lançar este mês" em
/// LancamentoFormScreen).
class LancamentoFixo {
  final String id;
  final String nome;
  final String categoriaId;
  final double valor;
  final TipoLancamento tipo;
  final int diaDoMes; // dia do mês em que ocorre (1-31)
  final DateTime criadoEm;

  LancamentoFixo({
    required this.id,
    required this.nome,
    required this.categoriaId,
    required this.valor,
    required this.tipo,
    required this.diaDoMes,
    required this.criadoEm,
  });

  /// Cria um novo cadastro sem ID (pra inserir no Firestore)
  factory LancamentoFixo.novo({
    required String nome,
    required String categoriaId,
    required double valor,
    required TipoLancamento tipo,
    required int diaDoMes,
  }) {
    return LancamentoFixo(
      id: '', // será preenchido pelo Firestore
      nome: nome,
      categoriaId: categoriaId,
      valor: valor.abs(),
      tipo: tipo,
      diaDoMes: diaDoMes,
      criadoEm: DateTime.now(),
    );
  }

  factory LancamentoFixo.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return LancamentoFixo(
      id: doc.id,
      nome: data['nome'] ?? '',
      categoriaId: data['categoriaId'] ?? '',
      valor: (data['valor'] as num).toDouble().abs(),
      tipo: TipoLancamento.values.firstWhere(
        (e) => e.name == (data['tipo'] ?? 'despesa'),
        orElse: () => TipoLancamento.despesa,
      ),
      diaDoMes: data['diaDoMes'] ?? 1,
      criadoEm: (data['criadoEm'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
    'nome': nome,
    'categoriaId': categoriaId,
    'valor': valor,
    'tipo': tipo.name,
    'diaDoMes': diaDoMes,
    'criadoEm': Timestamp.fromDate(criadoEm),
  };

  /// Cria uma cópia com campos alterados
  LancamentoFixo copyWith({
    String? nome,
    String? categoriaId,
    double? valor,
    TipoLancamento? tipo,
    int? diaDoMes,
  }) {
    return LancamentoFixo(
      id: id,
      nome: nome ?? this.nome,
      categoriaId: categoriaId ?? this.categoriaId,
      valor: valor ?? this.valor,
      tipo: tipo ?? this.tipo,
      diaDoMes: diaDoMes ?? this.diaDoMes,
      criadoEm: criadoEm,
    );
  }
}
