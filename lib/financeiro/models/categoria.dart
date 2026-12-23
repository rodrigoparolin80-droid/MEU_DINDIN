enum TipoCategoria { receita, despesa }

class Categoria {
  final String id;
  final String nome;
  final TipoCategoria tipo;
  final String cor; // hex: '#FF5733'
  final String icone; // emoji: '🍕'
  final int ordem; // pra ordenar na UI

  Categoria({
    required this.id,
    required this.nome,
    required this.tipo,
    required this.cor,
    required this.icone,
    required this.ordem,
  });

  /// Lê uma linha da tabela `categorias` (o `id` é texto: slug fixo nas
  /// padrão, id gerado por `CategoriaService.gerarId()` nas do usuário).
  factory Categoria.fromMap(Map<String, dynamic> m) {
    return Categoria(
      id: m['id'] as String,
      nome: m['nome'] as String? ?? '',
      tipo: TipoCategoria.values.firstWhere(
        (e) => e.name == (m['tipo'] ?? 'despesa'),
        orElse: () => TipoCategoria.despesa,
      ),
      cor: m['cor'] as String? ?? '#1F77E5',
      icone: m['icone'] as String? ?? '📊',
      ordem: (m['ordem'] as num?)?.toInt() ?? 0,
    );
  }

  /// Colunas para insert/update. O `id` e o `user_id` NÃO vão aqui: o service
  /// manda o `id` junto no insert e o banco preenche o `user_id`.
  Map<String, dynamic> toMap() => {
    'nome': nome,
    'tipo': tipo.name,
    'cor': cor,
    'icone': icone,
    'ordem': ordem,
  };

  /// Cria uma cópia com campos alterados
  Categoria copyWith({
    String? nome,
    String? cor,
    String? icone,
    int? ordem,
  }) {
    return Categoria(
      id: id,
      nome: nome ?? this.nome,
      tipo: tipo,
      cor: cor ?? this.cor,
      icone: icone ?? this.icone,
      ordem: ordem ?? this.ordem,
    );
  }
}

/// Ordem de uma categoria criada pelo usuário: depois das padrão (até 99) e na
/// sequência em que foram criadas. Vai em segundos porque a coluna `ordem` é
/// `integer`, e em milissegundos o número não cabe (o banco recusa o insert).
int ordemParaNovaCategoria(DateTime agora) =>
    agora.millisecondsSinceEpoch ~/ 1000;

/// Categorias padrão para pré-popular
final categoriasReceitaPadrao = [
  Categoria(
    id: 'salario',
    nome: 'Salário',
    tipo: TipoCategoria.receita,
    cor: '#22C55E',
    icone: '💰',
    ordem: 1,
  ),
  Categoria(
    id: 'freelance',
    nome: 'Freelance',
    tipo: TipoCategoria.receita,
    cor: '#3B82F6',
    icone: '💻',
    ordem: 2,
  ),
  Categoria(
    id: 'bonus',
    nome: 'Bônus/Prêmio',
    tipo: TipoCategoria.receita,
    cor: '#F59E0B',
    icone: '🎁',
    ordem: 3,
  ),
  Categoria(
    id: 'outro_receita',
    nome: 'Outro',
    tipo: TipoCategoria.receita,
    cor: '#8B5CF6',
    icone: '➕',
    ordem: 99,
  ),
  categoriaResgateCaixinha,
];

final categoriasDespesaPadrao = [
  Categoria(
    id: 'alimentacao',
    nome: 'Alimentação',
    tipo: TipoCategoria.despesa,
    cor: '#F97316',
    icone: '🍕',
    ordem: 1,
  ),
  Categoria(
    id: 'transporte',
    nome: 'Transporte',
    tipo: TipoCategoria.despesa,
    cor: '#EF4444',
    icone: '🚗',
    ordem: 2,
  ),
  Categoria(
    id: 'habitacao',
    nome: 'Habitação',
    tipo: TipoCategoria.despesa,
    cor: '#EC4899',
    icone: '🏠',
    ordem: 3,
  ),
  Categoria(
    id: 'saude',
    nome: 'Saúde',
    tipo: TipoCategoria.despesa,
    cor: '#06B6D4',
    icone: '⚕️',
    ordem: 4,
  ),
  Categoria(
    id: 'educacao',
    nome: 'Educação',
    tipo: TipoCategoria.despesa,
    cor: '#3B82F6',
    icone: '📚',
    ordem: 5,
  ),
  Categoria(
    id: 'lazer',
    nome: 'Lazer',
    tipo: TipoCategoria.despesa,
    cor: '#A855F7',
    icone: '🎮',
    ordem: 6,
  ),
  Categoria(
    id: 'servicos',
    nome: 'Serviços',
    tipo: TipoCategoria.despesa,
    cor: '#14B8A6',
    icone: '🔧',
    ordem: 7,
  ),
  Categoria(
    id: 'compras',
    nome: 'Compras',
    tipo: TipoCategoria.despesa,
    cor: '#06B6D4',
    icone: '🛍️',
    ordem: 8,
  ),
  Categoria(
    id: 'outro_despesa',
    nome: 'Outro',
    tipo: TipoCategoria.despesa,
    cor: '#6B7280',
    icone: '➖',
    ordem: 99,
  ),
  categoriaAporteCaixinha,
];

/// Categorias auxiliares usadas pelas Caixinhas (aportar/resgatar), criadas
/// sob demanda por `CategoriaService.garantirCategoria` pra quem já tinha
/// conta antes dessa categoria existir (além de já nascerem no cadastro
/// padrão acima, pra contas novas).
final categoriaAporteCaixinha = Categoria(
  id: 'aporte_caixinha',
  nome: 'Caixinhas',
  tipo: TipoCategoria.despesa,
  cor: '#0EA5E9',
  icone: '🐷',
  ordem: 50,
);

final categoriaResgateCaixinha = Categoria(
  id: 'resgate_caixinha',
  nome: 'Resgate de caixinha',
  tipo: TipoCategoria.receita,
  cor: '#0EA5E9',
  icone: '🐷',
  ordem: 50,
);
