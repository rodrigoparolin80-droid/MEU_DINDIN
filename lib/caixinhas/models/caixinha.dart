import 'package:cloud_firestore/cloud_firestore.dart';

enum TipoCaixinha { viagem, emergencia, economia, custom }

/// Caixinha de reserva/poupança (viagem, emergência, casa própria...).
/// O [saldoAtual] só muda por aporte/resgate (veja CaixinhaService), nunca
/// é editado diretamente pelo formulário de cadastro.
class Caixinha {
  final String id;
  final String nome;
  final TipoCaixinha tipo;
  final double? valorAlvo; // opcional: nem toda caixinha tem um teto
  final double saldoAtual;
  final DateTime? dataPrazo; // opcional
  final String icone; // emoji
  final DateTime criadoEm;

  Caixinha({
    required this.id,
    required this.nome,
    required this.tipo,
    this.valorAlvo,
    required this.saldoAtual,
    this.dataPrazo,
    required this.icone,
    required this.criadoEm,
  });

  /// Cria uma nova caixinha sem ID e com saldo zerado (pra inserir no
  /// Firestore)
  factory Caixinha.novo({
    required String nome,
    required TipoCaixinha tipo,
    double? valorAlvo,
    DateTime? dataPrazo,
    String icone = '🎯',
  }) {
    return Caixinha(
      id: '', // será preenchido pelo Firestore
      nome: nome,
      tipo: tipo,
      valorAlvo: valorAlvo,
      saldoAtual: 0,
      dataPrazo: dataPrazo,
      icone: icone,
      criadoEm: DateTime.now(),
    );
  }

  factory Caixinha.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Caixinha(
      id: doc.id,
      nome: data['nome'] ?? '',
      tipo: TipoCaixinha.values.firstWhere(
        (e) => e.name == (data['tipo'] ?? 'custom'),
        orElse: () => TipoCaixinha.custom,
      ),
      valorAlvo: (data['valorAlvo'] as num?)?.toDouble(),
      saldoAtual: (data['saldoAtual'] as num?)?.toDouble() ?? 0,
      dataPrazo: (data['dataPrazo'] as Timestamp?)?.toDate(),
      icone: data['icone'] ?? '🎯',
      criadoEm: (data['criadoEm'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
    'nome': nome,
    'tipo': tipo.name,
    'valorAlvo': valorAlvo,
    'saldoAtual': saldoAtual,
    'dataPrazo': dataPrazo != null ? Timestamp.fromDate(dataPrazo!) : null,
    'icone': icone,
    'criadoEm': Timestamp.fromDate(criadoEm),
  };

  /// Cria uma cópia com campos alterados. Não serve pra *limpar* um campo
  /// opcional (valorAlvo/dataPrazo) de volta pra null — pra isso, monte um
  /// Caixinha novo direto (veja CaixinhaFormScreen).
  Caixinha copyWith({
    String? nome,
    TipoCaixinha? tipo,
    double? valorAlvo,
    double? saldoAtual,
    DateTime? dataPrazo,
    String? icone,
  }) {
    return Caixinha(
      id: id,
      nome: nome ?? this.nome,
      tipo: tipo ?? this.tipo,
      valorAlvo: valorAlvo ?? this.valorAlvo,
      saldoAtual: saldoAtual ?? this.saldoAtual,
      dataPrazo: dataPrazo ?? this.dataPrazo,
      icone: icone ?? this.icone,
      criadoEm: criadoEm,
    );
  }

  /// Percentual atingido (0.0 a 1.0), ou null se não tem valor-alvo
  double? get percentualAtingido {
    final alvo = valorAlvo;
    if (alvo == null || alvo <= 0) return null;
    return (saldoAtual / alvo).clamp(0, 1);
  }

  /// Dias restantes até o prazo, ou null se não tem prazo
  int? get diasRestantes {
    final prazo = dataPrazo;
    if (prazo == null) return null;
    return prazo.difference(DateTime.now()).inDays;
  }

  /// Se já atingiu o valor-alvo (sempre false quando não há valor-alvo)
  bool get atingida => valorAlvo != null && saldoAtual >= valorAlvo!;
}
