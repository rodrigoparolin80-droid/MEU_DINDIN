import 'package:cloud_firestore/cloud_firestore.dart';

enum TipoMeta { viagem, emergencia, economia, custom }

class Meta {
  final String id;
  final String nome;
  final TipoMeta tipo;
  final double valorAlvo;
  final double saldoAtual;
  final DateTime dataInicio;
  final DateTime dataPrazo;
  final String descricao;
  final String icone; // emoji

  Meta({
    required this.id,
    required this.nome,
    required this.tipo,
    required this.valorAlvo,
    required this.saldoAtual,
    required this.dataInicio,
    required this.dataPrazo,
    required this.descricao,
    required this.icone,
  });

  factory Meta.novo({
    required String nome,
    required TipoMeta tipo,
    required double valorAlvo,
    required DateTime dataPrazo,
    String descricao = '',
    String icone = '🎯',
  }) {
    return Meta(
      id: '', // será preenchido pelo Firestore
      nome: nome,
      tipo: tipo,
      valorAlvo: valorAlvo,
      saldoAtual: 0,
      dataInicio: DateTime.now(),
      dataPrazo: dataPrazo,
      descricao: descricao,
      icone: icone,
    );
  }

  factory Meta.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Meta(
      id: doc.id,
      nome: data['nome'] ?? '',
      tipo: TipoMeta.values.firstWhere(
        (e) => e.name == (data['tipo'] ?? 'custom'),
        orElse: () => TipoMeta.custom,
      ),
      valorAlvo: (data['valorAlvo'] as num).toDouble(),
      saldoAtual: (data['saldoAtual'] as num).toDouble(),
      dataInicio: (data['dataInicio'] as Timestamp).toDate(),
      dataPrazo: (data['dataPrazo'] as Timestamp).toDate(),
      descricao: data['descricao'] ?? '',
      icone: data['icone'] ?? '🎯',
    );
  }

  Map<String, dynamic> toMap() => {
    'nome': nome,
    'tipo': tipo.name,
    'valorAlvo': valorAlvo,
    'saldoAtual': saldoAtual,
    'dataInicio': Timestamp.fromDate(dataInicio),
    'dataPrazo': Timestamp.fromDate(dataPrazo),
    'descricao': descricao,
    'icone': icone,
  };

  /// Percentual atingido (0.0 a 1.0)
  double get percentualAtingido {
    if (valorAlvo <= 0) return 0;
    return (saldoAtual / valorAlvo).clamp(0, 1);
  }

  /// Dias restantes até a meta
  int get diasRestantes {
    return dataPrazo.difference(DateTime.now()).inDays;
  }

  /// Se a meta já foi atingida
  bool get atingida => saldoAtual >= valorAlvo;

  /// Se a meta venceu
  bool get vencida => DateTime.now().isAfter(dataPrazo);
}
