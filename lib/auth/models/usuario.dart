import 'package:cloud_firestore/cloud_firestore.dart';

class Usuario {
  final String id; // UID do Firebase Auth
  final String nome;
  final String email;
  final String? foto; // base64 ou URL
  final String temaPadrao; // 'claro' ou 'escuro'
  final String moedaPadrao; // 'BRL'
  final DateTime criadoEm;

  Usuario({
    required this.id,
    required this.nome,
    required this.email,
    this.foto,
    this.temaPadrao = 'claro',
    this.moedaPadrao = 'BRL',
    required this.criadoEm,
  });

  factory Usuario.novo({
    required String id,
    required String nome,
    required String email,
  }) {
    return Usuario(
      id: id,
      nome: nome,
      email: email,
      temaPadrao: 'claro',
      moedaPadrao: 'BRL',
      criadoEm: DateTime.now(),
    );
  }

  factory Usuario.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return Usuario(
      id: doc.id,
      nome: data['nome'] ?? '',
      email: data['email'] ?? '',
      foto: data['foto'],
      temaPadrao: data['temaPadrao'] ?? 'claro',
      moedaPadrao: data['moedaPadrao'] ?? 'BRL',
      criadoEm: (data['criadoEm'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
    'nome': nome,
    'email': email,
    'foto': foto,
    'temaPadrao': temaPadrao,
    'moedaPadrao': moedaPadrao,
    'criadoEm': Timestamp.fromDate(criadoEm),
  };

  Usuario copyWith({
    String? nome,
    String? email,
    String? foto,
    String? temaPadrao,
    String? moedaPadrao,
  }) {
    return Usuario(
      id: id,
      nome: nome ?? this.nome,
      email: email ?? this.email,
      foto: foto ?? this.foto,
      temaPadrao: temaPadrao ?? this.temaPadrao,
      moedaPadrao: moedaPadrao ?? this.moedaPadrao,
      criadoEm: criadoEm,
    );
  }
}
