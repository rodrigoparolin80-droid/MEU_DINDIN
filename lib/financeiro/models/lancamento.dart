import 'package:cloud_firestore/cloud_firestore.dart';

enum TipoLancamento { receita, despesa }

class Lancamento {
  final String id;
  final DateTime data;
  final String categoriaId;
  final double valor;
  final TipoLancamento tipo;
  final String descricao;
  final List<String> tags;
  final DateTime criadoEm;

  /// Preenchido só nos lançamentos gerados por aporte/resgate de uma
  /// caixinha (veja CaixinhaService). Permite ao Painel mostrar o nome
  /// *atual* da caixinha, mesmo que ela tenha sido renomeada depois —
  /// [descricao] fica congelado com o texto de quando o lançamento foi
  /// criado, mas isso aqui aponta pro registro vivo.
  final String? caixinhaId;

  Lancamento({
    required this.id,
    required this.data,
    required this.categoriaId,
    required this.valor,
    required this.tipo,
    required this.descricao,
    this.tags = const [],
    required this.criadoEm,
    this.caixinhaId,
  });

  /// Cria um novo lançamento sem ID (pra inserir no Firestore)
  factory Lancamento.novo({
    required DateTime data,
    required String categoriaId,
    required double valor,
    required TipoLancamento tipo,
    required String descricao,
    List<String> tags = const [],
    String? caixinhaId,
  }) {
    final agora = DateTime.now();
    return Lancamento(
      id: '', // será preenchido pelo Firestore
      data: data,
      categoriaId: categoriaId,
      valor: valor.abs(), // sempre positivo
      tipo: tipo,
      descricao: descricao,
      tags: tags,
      criadoEm: agora,
      caixinhaId: caixinhaId,
    );
  }

  factory Lancamento.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Lancamento(
      id: doc.id,
      data: (data['data'] as Timestamp).toDate(),
      categoriaId: data['categoriaId'] ?? '',
      valor: (data['valor'] as num).toDouble().abs(),
      tipo: TipoLancamento.values.firstWhere(
        (e) => e.name == (data['tipo'] ?? 'despesa'),
        orElse: () => TipoLancamento.despesa,
      ),
      descricao: data['descricao'] ?? '',
      tags: List<String>.from(data['tags'] ?? []),
      criadoEm: (data['criadoEm'] as Timestamp).toDate(),
      caixinhaId: data['caixinhaId'],
    );
  }

  Map<String, dynamic> toMap() => {
    'data': Timestamp.fromDate(data),
    'categoriaId': categoriaId,
    'valor': valor,
    'tipo': tipo.name,
    'descricao': descricao,
    'tags': tags,
    'criadoEm': Timestamp.fromDate(criadoEm),
    'caixinhaId': caixinhaId,
  };

  /// Cria uma cópia com campos alterados
  Lancamento copyWith({
    String? id,
    DateTime? data,
    String? categoriaId,
    double? valor,
    TipoLancamento? tipo,
    String? descricao,
    List<String>? tags,
    DateTime? criadoEm,
    String? caixinhaId,
  }) {
    return Lancamento(
      id: id ?? this.id,
      data: data ?? this.data,
      categoriaId: categoriaId ?? this.categoriaId,
      valor: valor ?? this.valor,
      tipo: tipo ?? this.tipo,
      descricao: descricao ?? this.descricao,
      tags: tags ?? this.tags,
      criadoEm: criadoEm ?? this.criadoEm,
      caixinhaId: caixinhaId ?? this.caixinhaId,
    );
  }
}
