import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/lancamento.dart';
import '../repetidos.dart';
import '../../config/supabase_config.dart';
import '../../grupos/services/grupo_service.dart';
import '../../shared/erro_app.dart';
import '../../shared/utils/banco.dart';

class LancamentoService {
  static final instance = LancamentoService._internal();

  factory LancamentoService() => instance;

  LancamentoService._internal();

  static const _tabela = 'lancamentos';

  /// '2026-11' vira o intervalo do 1º dia do mês (inclusive) até o 1º dia do
  /// mês seguinte (exclusivo), no horário local.
  ({DateTime inicio, DateTime fim}) _intervaloDoMes(String mes) {
    final partes = mes.split('-');
    final ano = int.parse(partes[0]);
    final numeroMes = int.parse(partes[1]);
    return (
      inicio: DateTime(ano, numeroMes, 1),
      fim: DateTime(ano, numeroMes + 1, 1),
    );
  }

  /// Stream de lançamentos do mês (YYYY-MM), mais recentes primeiro.
  ///
  /// O stream do Supabase aceita UM filtro só (e o RLS já limita aos grupos do
  /// usuário). Então filtramos "data >= início" no servidor e cortamos aqui no
  /// app o "< início do mês seguinte" e o grupo ativo.
  Stream<List<Lancamento>> lancamentosDoMesStream(String mes) {
    final intervalo = _intervaloDoMes(mes);
    final grupo = GrupoService().idAtivo;

    return supabase
        .from(_tabela)
        .stream(primaryKey: ['id'])
        .gte('data', instanteParaBanco(intervalo.inicio))
        .order('data', ascending: false)
        .map((linhas) => linhas
            .map(Lancamento.fromMap)
            .where((l) =>
                l.grupoId == grupo &&
                !l.data.isBefore(intervalo.inicio) &&
                l.data.isBefore(intervalo.fim))
            .toList());
  }

  /// Stream dos últimos lançamentos (últimos N dias). O limite de 50 vale
  /// antes do filtro de grupo, então com vários grupos pode vir menos.
  Stream<List<Lancamento>> ultimosLancamentosStream({int dias = 30}) {
    final dataPasta = DateTime.now().subtract(Duration(days: dias));
    final grupo = GrupoService().idAtivo;

    return supabase
        .from(_tabela)
        .stream(primaryKey: ['id'])
        .gte('data', instanteParaBanco(dataPasta))
        .order('data', ascending: false)
        .limit(50)
        .map((linhas) => linhas
            .map(Lancamento.fromMap)
            .where((l) => l.grupoId == grupo)
            .toList());
  }

  /// Stream de lançamentos filtrados por categoria (e, opcionalmente, por mês)
  Stream<List<Lancamento>> lancamentosPorCategoriaStream(
    String categoriaId, {
    String? mes,
  }) {
    final intervalo = mes == null ? null : _intervaloDoMes(mes);
    final grupo = GrupoService().idAtivo;

    return supabase
        .from(_tabela)
        .stream(primaryKey: ['id'])
        .eq('categoria_id', categoriaId)
        .order('data', ascending: false)
        .map((linhas) {
      var lista = linhas.map(Lancamento.fromMap).where((l) => l.grupoId == grupo);
      if (intervalo != null) {
        lista = lista.where((l) =>
            !l.data.isBefore(intervalo.inicio) &&
            l.data.isBefore(intervalo.fim));
      }
      return lista.toList();
    });
  }

  /// Lançamentos do grupo ativo que parecem ser o mesmo que [lancamento]
  /// (veja [ehRepetido]). Consulta o banco na hora, então enxerga também o que
  /// outra pessoa do grupo acabou de lançar.
  Future<List<Lancamento>> repetidos(
    Lancamento lancamento, {
    bool contaFixa = false,
  }) async {
    final data = lancamento.data;
    try {
      final linhas = await supabase
          .from(_tabela)
          .select()
          .eq('grupo_id', GrupoService().idAtivo)
          .eq('tipo', lancamento.tipo.name)
          .gte('data', instanteParaBanco(DateTime(data.year, data.month, 1)))
          .lt('data', instanteParaBanco(DateTime(data.year, data.month + 1, 1)))
          .order('data', ascending: false);

      return linhas
          .map(Lancamento.fromMap)
          .where((l) => ehRepetido(lancamento, l, contaFixa: contaFixa))
          .toList();
    } catch (e) {
      throw erroDe('Erro ao conferir se já foi lançado', e);
    }
  }

  /// Criar novo lançamento
  Future<void> criar(Lancamento lancamento) async {
    try {
      await supabase.from(_tabela).insert({
        ...lancamento.toMap(),
        'grupo_id': GrupoService().idAtivo,
      });
    } on PostgrestException catch (e) {
      throw ErroApp('Erro ao criar lançamento: ${e.message}');
    } catch (e) {
      throw erroDe('Erro ao criar lançamento', e);
    }
  }

  /// Atualizar lançamento
  Future<void> atualizar(String id, Lancamento lancamento) async {
    try {
      await supabase.from(_tabela).update(lancamento.toMap()).eq('id', id);
    } catch (e) {
      throw erroDe('Erro ao atualizar lançamento', e);
    }
  }

  /// Deletar lançamento
  Future<void> deletar(String id) async {
    try {
      await supabase.from(_tabela).delete().eq('id', id);
    } catch (e) {
      throw erroDe('Erro ao deletar lançamento', e);
    }
  }

  /// Calcular saldo total do mês
  Future<Map<String, double>> calcularSaldoMes(String mes) async {
    try {
      final lancamentos = await lancamentosDoMesStream(mes).first;

      double receitas = 0;
      double despesas = 0;

      for (var l in lancamentos) {
        if (l.tipo == TipoLancamento.receita) {
          receitas += l.valor;
        } else {
          despesas += l.valor;
        }
      }

      return {
        'receitas': receitas,
        'despesas': despesas,
        'saldo': receitas - despesas,
      };
    } catch (e) {
      throw erroDe('Erro ao calcular saldo', e);
    }
  }

  /// Calcular totais por categoria
  Future<Map<String, double>> calcularPorCategoria(String mes) async {
    try {
      final lancamentos = await lancamentosDoMesStream(mes).first;

      final resultado = <String, double>{};

      for (var l in lancamentos) {
        final chave = l.categoriaId;
        resultado[chave] = (resultado[chave] ?? 0) + l.valor;
      }

      return resultado;
    } catch (e) {
      throw erroDe('Erro ao calcular por categoria', e);
    }
  }
}
