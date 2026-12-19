import '../../shared/utils/banco.dart';

enum PapelGrupo { administrador, membro }

PapelGrupo _lerPapel(Object? valor) => PapelGrupo.values.firstWhere(
      (p) => p.name == valor,
      orElse: () => PapelGrupo.membro,
    );

/// Um grupo (família) do qual o usuário participa. Os dados do app
/// (lançamentos, categorias, caixinhas...) pertencem ao grupo.
class Grupo {
  final String id;
  final String nome;

  /// Grupo criado automaticamente para a pessoa ("Meu controle").
  final bool pessoal;

  /// Papel do usuário logado neste grupo.
  final PapelGrupo papel;
  final int qtdMembros;

  const Grupo({
    required this.id,
    required this.nome,
    required this.pessoal,
    required this.papel,
    required this.qtdMembros,
  });

  bool get ehAdministrador => papel == PapelGrupo.administrador;

  /// Lê uma linha da função `meus_grupos()`.
  factory Grupo.fromMap(Map<String, dynamic> m) {
    return Grupo(
      id: m['id'] as String,
      nome: m['nome'] as String? ?? '',
      pessoal: m['pessoal'] as bool? ?? false,
      papel: _lerPapel(m['papel']),
      qtdMembros: (m['qtd_membros'] as num?)?.toInt() ?? 1,
    );
  }
}

/// Uma pessoa dentro de um grupo (linha de `membros_do_grupo()`).
class MembroGrupo {
  final String userId;

  /// null para visitantes (conta sem e-mail).
  final String? email;
  final PapelGrupo papel;
  final DateTime entrouEm;

  const MembroGrupo({
    required this.userId,
    required this.email,
    required this.papel,
    required this.entrouEm,
  });

  bool get ehAdministrador => papel == PapelGrupo.administrador;

  factory MembroGrupo.fromMap(Map<String, dynamic> m) {
    return MembroGrupo(
      userId: m['user_id'] as String,
      email: m['email'] as String?,
      papel: _lerPapel(m['papel']),
      entrouEm: lerData(m['entrou_em']),
    );
  }
}

/// Código de convite de um grupo (só o administrador enxerga).
class CodigoConvite {
  final String codigo;
  final DateTime expiraEm;

  const CodigoConvite({required this.codigo, required this.expiraEm});

  factory CodigoConvite.fromMap(Map<String, dynamic> m) {
    return CodigoConvite(
      codigo: m['codigo'] as String,
      expiraEm: lerData(m['expira_em']),
    );
  }
}
