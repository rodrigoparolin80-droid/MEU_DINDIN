import '../../shared/utils/banco.dart';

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

  /// Preenchido quando o lançamento nasceu de uma receita/despesa fixa
  /// ("Lançar este mês"). Permite saber se a conta do mês já foi lançada e
  /// calcular a média dos últimos meses das contas variáveis. Lançamentos
  /// antigos ficam sem vínculo (null).
  final String? fixoId;

  /// Grupo (grupo) dono do lançamento. Só leitura: o service grava o grupo
  /// ativo no insert. Serve pra filtrar no app, já que o stream do Supabase
  /// aceita um filtro só (usado pela data).
  final String? grupoId;

  /// Quem criou o lançamento (só leitura; o banco preenche). Null quando a
  /// conta da pessoa foi apagada.
  final String? usuarioId;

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
    this.fixoId,
    this.grupoId,
    this.usuarioId,
  });

  /// Cria um novo lançamento sem ID (pra inserir no banco)
  factory Lancamento.novo({
    required DateTime data,
    required String categoriaId,
    required double valor,
    required TipoLancamento tipo,
    required String descricao,
    List<String> tags = const [],
    String? caixinhaId,
    String? fixoId,
  }) {
    final agora = DateTime.now();
    return Lancamento(
      id: '', // será preenchido pelo banco (uuid)
      data: data,
      categoriaId: categoriaId,
      valor: valor.abs(), // sempre positivo
      tipo: tipo,
      descricao: descricao,
      tags: tags,
      criadoEm: agora,
      caixinhaId: caixinhaId,
      fixoId: fixoId,
    );
  }

  /// Lê uma linha da tabela `lancamentos` (colunas em snake_case).
  factory Lancamento.fromMap(Map<String, dynamic> m) {
    return Lancamento(
      id: m['id'] as String,
      data: lerData(m['data']),
      categoriaId: m['categoria_id'] as String? ?? '',
      valor: lerNumero(m['valor']).abs(),
      tipo: TipoLancamento.values.firstWhere(
        (e) => e.name == (m['tipo'] ?? 'despesa'),
        orElse: () => TipoLancamento.despesa,
      ),
      descricao: m['descricao'] as String? ?? '',
      tags: (m['tags'] as List?)?.map((e) => e.toString()).toList() ??
          const [],
      criadoEm: lerData(m['criado_em']),
      caixinhaId: m['caixinha_id'] as String?,
      fixoId: m['fixo_id'] as String?,
      grupoId: m['grupo_id'] as String?,
      usuarioId: m['user_id'] as String?,
    );
  }

  /// Colunas para insert/update. `id` e `user_id` são do banco; o `grupo_id`
  /// o service acrescenta no insert.
  Map<String, dynamic> toMap() => {
    'data': instanteParaBanco(data),
    'categoria_id': categoriaId,
    'valor': valor,
    'tipo': tipo.name,
    'descricao': descricao,
    'tags': tags,
    'criado_em': instanteParaBanco(criadoEm),
    'caixinha_id': caixinhaId,
    // Só vai no insert/update quando existe, assim lançamentos avulsos
    // continuam funcionando mesmo antes da migração do banco.
    if (fixoId != null) 'fixo_id': fixoId,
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
    String? fixoId,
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
      fixoId: fixoId ?? this.fixoId,
      grupoId: grupoId,
      usuarioId: usuarioId,
    );
  }
}
