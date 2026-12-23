import '../models/caixinha.dart';
import '../../config/supabase_config.dart';
import '../../grupos/services/grupo_service.dart';
import '../../shared/erro_app.dart';
import '../../shared/utils/texto.dart';

class CaixinhaService {
  static final instance = CaixinhaService._internal();

  factory CaixinhaService() => instance;

  CaixinhaService._internal();

  static const _tabela = 'caixinhas';

  /// Stream com as caixinhas cadastradas (da mais antiga pra mais nova)
  Stream<List<Caixinha>> caixinhasStream() {
    return supabase
        .from(_tabela)
        .stream(primaryKey: ['id'])
        .eq('grupo_id', GrupoService().idAtivo)
        .order('criado_em', ascending: true)
        .map((linhas) => linhas.map(Caixinha.fromMap).toList());
  }

  /// Stream de uma caixinha específica, pra tela de detalhe acompanhar o
  /// saldo em tempo real conforme aportes/resgates acontecem. Emite null
  /// quando ela não existe (ou foi encerrada).
  Stream<Caixinha?> caixinhaStream(String id) {
    return supabase
        .from(_tabela)
        .stream(primaryKey: ['id'])
        .eq('id', id)
        .map((linhas) => linhas.isEmpty ? null : Caixinha.fromMap(linhas.first));
  }

  /// Caixinhas do grupo ativo com o mesmo nome de [caixinha] (sem contar ela
  /// própria, na edição).
  Future<List<Caixinha>> repetidas(Caixinha caixinha) async {
    try {
      final linhas = await supabase
          .from(_tabela)
          .select()
          .eq('grupo_id', GrupoService().idAtivo);

      return linhas
          .map(Caixinha.fromMap)
          .where((c) => c.id != caixinha.id && mesmoTexto(c.nome, caixinha.nome))
          .toList();
    } catch (e) {
      throw erroDe('Erro ao conferir se a caixinha já existe', e);
    }
  }

  /// Criar nova caixinha (o saldo nasce zerado no banco)
  Future<void> criar(Caixinha caixinha) async {
    try {
      await supabase.from(_tabela).insert({
        ...caixinha.toMap(),
        'grupo_id': GrupoService().idAtivo,
      });
    } catch (e) {
      throw erroDe('Erro ao criar caixinha', e);
    }
  }

  /// Atualizar dados da caixinha (nome, tipo, valor-alvo, prazo, ícone).
  /// Não mexe no saldo: ele só muda por aportar/resgatar/deletar.
  Future<void> atualizar(String id, Caixinha caixinha) async {
    try {
      await supabase.from(_tabela).update(caixinha.toMap()).eq('id', id);
    } catch (e) {
      throw erroDe('Erro ao atualizar caixinha', e);
    }
  }

  /// Encerra (exclui) uma caixinha. Se ela ainda tinha saldo guardado, ele
  /// volta pro disponível como uma receita de encerramento — isso e a
  /// exclusão acontecem juntas, na função SQL `encerrar_caixinha` (uma
  /// transação só), pra o saldo nunca ficar "perdido" (já tinha sido
  /// descontado como despesa no aporte). O histórico de aportes/resgates
  /// anteriores não é apagado, só o cadastro da caixinha em si.
  /// O saldo usado é o do banco, não o da tela.
  Future<void> deletar(Caixinha caixinha) async {
    try {
      await supabase
          .rpc('encerrar_caixinha', params: {'p_caixinha_id': caixinha.id});
    } catch (e) {
      throw erroDe('Erro ao deletar caixinha', e);
    }
  }

  /// Aporta um valor na caixinha: soma no saldo dela e registra como uma
  /// despesa do mês (o dinheiro saiu do disponível pra ficar reservado).
  /// As duas escritas (caixinha + lançamento) acontecem numa transação só.
  Future<void> aportar({
    required Caixinha caixinha,
    required double valor,
    String? descricao,
  }) async {
    try {
      await supabase.rpc('aportar_caixinha', params: {
        'p_caixinha_id': caixinha.id,
        'p_valor': valor,
        'p_descricao': descricao,
      });
    } catch (e) {
      throw erroDe('Erro ao aportar', e);
    }
  }

  /// Resgata um valor da caixinha: subtrai do saldo dela e registra como
  /// uma receita do mês (o dinheiro guardado volta a ficar disponível pra
  /// cobrir a despesa real, lançada separadamente). O banco também recusa se
  /// o saldo não cobrir, mesmo com dois aparelhos resgatando ao mesmo tempo.
  Future<void> resgatar({
    required Caixinha caixinha,
    required double valor,
    String? descricao,
  }) async {
    if (valor > caixinha.saldoAtual) {
      throw const ErroApp('Saldo insuficiente na caixinha');
    }

    try {
      await supabase.rpc('resgatar_caixinha', params: {
        'p_caixinha_id': caixinha.id,
        'p_valor': valor,
        'p_descricao': descricao,
      });
    } catch (e) {
      throw erroDe('Erro ao resgatar', e);
    }
  }
}
