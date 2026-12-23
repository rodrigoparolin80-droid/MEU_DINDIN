import '../models/lancamento_fixo.dart';
import '../../financeiro/models/lancamento.dart';
import '../../config/supabase_config.dart';
import '../../grupos/services/grupo_service.dart';
import '../../shared/erro_app.dart';
import '../../shared/utils/banco.dart';
import '../../shared/utils/texto.dart';

class LancamentoFixoService {
  static final instance = LancamentoFixoService._internal();

  factory LancamentoFixoService() => instance;

  LancamentoFixoService._internal();

  static const _tabela = 'lancamentos_fixos';

  Stream<List<LancamentoFixo>> _streamPorTipo(TipoLancamento tipo) {
    // Um filtro só no servidor (o grupo); o tipo é separado aqui no app.
    return supabase
        .from(_tabela)
        .stream(primaryKey: ['id'])
        .eq('grupo_id', GrupoService().idAtivo)
        .order('dia_do_mes', ascending: true)
        .map((linhas) => linhas
            .map(LancamentoFixo.fromMap)
            .where((f) => f.tipo == tipo)
            .toList());
  }

  /// Stream das despesas fixas cadastradas, ordenadas pelo dia do mês
  Stream<List<LancamentoFixo>> despesasFixasStream() =>
      _streamPorTipo(TipoLancamento.despesa);

  /// Stream das receitas fixas cadastradas, ordenadas pelo dia do mês
  Stream<List<LancamentoFixo>> receitasFixasStream() =>
      _streamPorTipo(TipoLancamento.receita);

  /// Cadastros fixos do grupo ativo com o mesmo tipo e o mesmo nome de
  /// [lancamentoFixo] (sem contar ele próprio, na edição).
  Future<List<LancamentoFixo>> repetidos(LancamentoFixo lancamentoFixo) async {
    try {
      final linhas = await supabase
          .from(_tabela)
          .select()
          .eq('grupo_id', GrupoService().idAtivo)
          .eq('tipo', lancamentoFixo.tipo.name);

      return linhas
          .map(LancamentoFixo.fromMap)
          .where((f) =>
              f.id != lancamentoFixo.id &&
              mesmoTexto(f.nome, lancamentoFixo.nome))
          .toList();
    } catch (e) {
      throw erroDe('Erro ao conferir se já está cadastrado', e);
    }
  }

  /// Criar novo cadastro fixo. Devolve o id criado.
  Future<String> criar(LancamentoFixo lancamentoFixo) async {
    try {
      final linha = await supabase.from(_tabela).insert({
        ...lancamentoFixo.toMap(),
        'grupo_id': GrupoService().idAtivo,
      }).select('id').single();
      return linha['id'] as String;
    } catch (e) {
      throw erroDe('Erro ao criar cadastro fixo', e);
    }
  }

  /// Atualizar cadastro fixo
  Future<void> atualizar(String id, LancamentoFixo lancamentoFixo) async {
    try {
      await supabase.from(_tabela).update(lancamentoFixo.toMap()).eq('id', id);
    } catch (e) {
      throw erroDe('Erro ao atualizar cadastro fixo', e);
    }
  }

  /// Quantos lançamentos recentes entram na média das contas variáveis.
  static const _lancamentosNaMedia = 3;

  /// Média dos últimos [_lancamentosNaMedia] lançamentos de cada cadastro
  /// fixo (chave = id do cadastro). Só considera lançamentos vinculados
  /// (`fixo_id`); cadastros sem nenhum lançamento ficam fora do mapa.
  Future<Map<String, double>> mediasPorFixo() async {
    try {
      final linhas = await supabase
          .from('lancamentos')
          .select('fixo_id, valor, data')
          .eq('grupo_id', GrupoService().idAtivo)
          .not('fixo_id', 'is', null)
          .order('data', ascending: false)
          .limit(300);

      final recentes = <String, List<double>>{};
      for (final linha in linhas) {
        final lista = recentes.putIfAbsent(linha['fixo_id'] as String, () => []);
        if (lista.length < _lancamentosNaMedia) {
          lista.add(lerNumero(linha['valor']).abs());
        }
      }

      return {
        for (final e in recentes.entries)
          e.key: e.value.reduce((a, b) => a + b) / e.value.length,
      };
    } catch (e) {
      throw erroDe('Erro ao calcular a média das contas variáveis', e);
    }
  }

  /// Valor sugerido pra lançar este mês: a média dos últimos lançamentos se a
  /// conta é variável e já tem histórico; senão o valor de referência.
  Future<double> estimativa(LancamentoFixo fixo) async {
    if (!fixo.valorVariavel) return fixo.valor;
    try {
      final medias = await mediasPorFixo();
      return medias[fixo.id] ?? fixo.valor;
    } catch (_) {
      return fixo.valor; // sem a média, cai no valor de referência
    }
  }

  /// Atualiza só o valor de referência (usado pelo "Lançar este mês", pra
  /// manter a estimativa em dia em contas de valor variável).
  Future<void> atualizarValorReferencia(String id, double valor) async {
    try {
      await supabase
          .from(_tabela)
          .update({'valor': valor.abs()}).eq('id', id);
    } catch (e) {
      throw erroDe('Erro ao atualizar valor de referência', e);
    }
  }

  /// Deletar cadastro fixo
  Future<void> deletar(String id) async {
    try {
      await supabase.from(_tabela).delete().eq('id', id);
    } catch (e) {
      throw erroDe('Erro ao deletar cadastro fixo', e);
    }
  }
}
