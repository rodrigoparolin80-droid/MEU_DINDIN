import '../../financeiro/models/lancamento.dart';
import '../../shared/utils/banco.dart';

/// Receita ou despesa fixa/recorrente do mês (salário, aluguel, internet,
/// assinaturas...). Diferente de um [Lancamento], não representa um
/// pagamento/recebimento em si — é o cadastro (modelo) que lembra o
/// usuário do valor de referência e do dia do mês em que ela ocorre.
///
/// Contas de valor variável (energia, água...) também podem ser
/// cadastradas aqui: o [valor] é só uma referência/estimativa, que se
/// atualiza sozinha pro último valor lançado (veja "Lançar este mês" em
/// LancamentoFormScreen).
///
/// Quando [valorVariavel] é true (energia, água...), o valor mostrado é uma
/// estimativa: a média dos últimos lançamentos feitos a partir deste cadastro.
class LancamentoFixo {
  final String id;
  final String nome;
  final String categoriaId;
  final double valor;
  final TipoLancamento tipo;
  final int diaDoMes; // dia do mês em que ocorre (1-31)
  final DateTime criadoEm;
  final bool valorVariavel;

  LancamentoFixo({
    required this.id,
    required this.nome,
    required this.categoriaId,
    required this.valor,
    required this.tipo,
    required this.diaDoMes,
    required this.criadoEm,
    this.valorVariavel = false,
  });

  /// Cria um novo cadastro sem ID (pra inserir no banco)
  factory LancamentoFixo.novo({
    required String nome,
    required String categoriaId,
    required double valor,
    required TipoLancamento tipo,
    required int diaDoMes,
    bool valorVariavel = false,
  }) {
    return LancamentoFixo(
      id: '', // será preenchido pelo banco (uuid)
      nome: nome,
      categoriaId: categoriaId,
      valor: valor.abs(),
      tipo: tipo,
      diaDoMes: diaDoMes,
      criadoEm: DateTime.now(),
      valorVariavel: valorVariavel,
    );
  }

  /// Lê uma linha da tabela `lancamentos_fixos` (colunas em snake_case).
  factory LancamentoFixo.fromMap(Map<String, dynamic> m) {
    return LancamentoFixo(
      id: m['id'] as String,
      nome: m['nome'] as String? ?? '',
      categoriaId: m['categoria_id'] as String? ?? '',
      valor: lerNumero(m['valor']).abs(),
      tipo: TipoLancamento.values.firstWhere(
        (e) => e.name == (m['tipo'] ?? 'despesa'),
        orElse: () => TipoLancamento.despesa,
      ),
      diaDoMes: (m['dia_do_mes'] as num?)?.toInt() ?? 1,
      criadoEm: lerData(m['criado_em']),
      valorVariavel: m['valor_variavel'] as bool? ?? false,
    );
  }

  /// Colunas para insert/update. `id` e `user_id` são do banco.
  Map<String, dynamic> toMap() => {
    'nome': nome,
    'categoria_id': categoriaId,
    'valor': valor,
    'tipo': tipo.name,
    'dia_do_mes': diaDoMes,
    'criado_em': instanteParaBanco(criadoEm),
    'valor_variavel': valorVariavel,
  };

  /// Cria uma cópia com campos alterados
  LancamentoFixo copyWith({
    String? nome,
    String? categoriaId,
    double? valor,
    TipoLancamento? tipo,
    int? diaDoMes,
    bool? valorVariavel,
  }) {
    return LancamentoFixo(
      id: id,
      nome: nome ?? this.nome,
      categoriaId: categoriaId ?? this.categoriaId,
      valor: valor ?? this.valor,
      tipo: tipo ?? this.tipo,
      diaDoMes: diaDoMes ?? this.diaDoMes,
      criadoEm: criadoEm,
      valorVariavel: valorVariavel ?? this.valorVariavel,
    );
  }
}
