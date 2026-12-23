import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../financeiro/models/lancamento.dart';
import '../../financeiro/screens/lancamento_form_screen.dart';
import '../../financeiro/services/lancamento_service.dart';
import '../models/lancamento_fixo.dart';
import '../services/lancamento_fixo_service.dart';
import 'lancamento_fixo_form_screen.dart';

/// Tela de cadastro das receitas ou despesas fixas/recorrentes do mês,
/// conforme [tipo]. Acessada pelo menu de navegação principal.
class LancamentosFixosScreen extends StatefulWidget {
  final TipoLancamento tipo;

  LancamentosFixosScreen({required this.tipo});

  @override
  State<LancamentosFixosScreen> createState() =>
      _LancamentosFixosScreenState();
}

class _LancamentosFixosScreenState extends State<LancamentosFixosScreen> {
  final _lancamentoFixoService = LancamentoFixoService();
  final _lancamentoService = LancamentoService();

  /// Lançamentos do mês atual: dizem quais contas fixas já foram lançadas.
  late final Stream<List<Lancamento>> _lancamentosDoMes;

  /// Média dos últimos lançamentos de cada conta (id do cadastro -> média).
  Map<String, double> _medias = {};

  @override
  void initState() {
    super.initState();
    final agora = DateTime.now();
    _lancamentosDoMes = _lancamentoService.lancamentosDoMesStream(
      '${agora.year}-${agora.month.toString().padLeft(2, '0')}',
    );
    _carregarMedias();
  }

  Future<void> _carregarMedias() async {
    try {
      final medias = await _lancamentoFixoService.mediasPorFixo();
      if (mounted) setState(() => _medias = medias);
    } catch (_) {
      // sem a média, a tela mostra o valor de referência
    }
  }

  /// Valor mostrado/sugerido: média dos últimos lançamentos nas contas
  /// variáveis que já têm histórico; senão o valor de referência.
  double _estimativa(LancamentoFixo item) =>
      item.valorVariavel ? (_medias[item.id] ?? item.valor) : item.valor;

  bool get _ehReceita => widget.tipo == TipoLancamento.receita;

  String _formatarMoeda(double valor) {
    return NumberFormat.currency(
      locale: 'pt_BR',
      symbol: 'R\$ ',
      decimalDigits: 2,
    ).format(valor);
  }

  Future<void> _abrirFormulario({LancamentoFixo? existente}) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LancamentoFixoFormScreen(
          tipo: widget.tipo,
          existente: existente,
        ),
      ),
    );
  }

  /// Abre o formulário de lançamento já preenchido com os dados do
  /// cadastro fixo, pra registrar o valor real deste mês (útil pra contas
  /// de valor variável, tipo água e luz).
  Future<void> _lancarEsteMes(LancamentoFixo lancamentoFixo) async {
    final agora = DateTime.now();
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LancamentoFormScreen(
          dataInicial: DateTime(
            agora.year,
            agora.month,
            lancamentoFixo.diaDoMes.clamp(1, 28),
          ),
          origemFixo:
              lancamentoFixo.copyWith(valor: _estimativa(lancamentoFixo)),
        ),
      ),
    );
    _carregarMedias();
  }

  Future<void> _confirmarExclusao(LancamentoFixo lancamentoFixo) async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_ehReceita ? 'Excluir receita fixa' : 'Excluir despesa fixa'),
        content:
            Text('Tem certeza que deseja excluir "${lancamentoFixo.nome}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text('Excluir'),
          ),
        ],
      ),
    );

    if (confirmou == true) {
      await _lancamentoFixoService.deletar(lancamentoFixo.id);
      // Exclusões não chegam pelo Realtime com filtro: reabre o stream.
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final titulo = _ehReceita ? 'Receitas Fixas' : 'Despesas Fixas';
    final cor = _ehReceita ? Colors.green : Colors.red;

    return Scaffold(
      appBar: AppBar(title: Text(titulo)),
      body: StreamBuilder<List<LancamentoFixo>>(
        stream: _ehReceita
            ? _lancamentoFixoService.receitasFixasStream()
            : _lancamentoFixoService.despesasFixasStream(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Erro: ${snapshot.error}'));
          }

          final itens = snapshot.data ?? [];

          if (itens.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.repeat, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    _ehReceita
                        ? 'Nenhuma receita fixa cadastrada'
                        : 'Nenhuma despesa fixa cadastrada',
                    style: TextStyle(color: Colors.grey, fontSize: 16),
                  ),
                  SizedBox(height: 4),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      _ehReceita
                          ? 'Toque no + pra cadastrar salário, aluguel '
                              'recebido e outras entradas fixas do mês'
                          : 'Toque no + pra cadastrar aluguel, internet, '
                              'assinaturas e outras contas do mês',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey, fontSize: 13),
                    ),
                  ),
                ],
              ),
            );
          }

          return StreamBuilder<List<Lancamento>>(
            stream: _lancamentosDoMes,
            builder: (context, mesSnapshot) {
              // quanto já foi lançado neste mês em cada conta fixa
              final lancadoPorFixo = <String, double>{};
              for (final l in mesSnapshot.data ?? <Lancamento>[]) {
                final fixoId = l.fixoId;
                if (fixoId != null) {
                  lancadoPorFixo[fixoId] = (lancadoPorFixo[fixoId] ?? 0) + l.valor;
                }
              }

              return ListView.builder(
            padding: EdgeInsets.all(8),
            itemCount: itens.length,
            itemBuilder: (context, i) {
              final item = itens[i];
              final lancado = lancadoPorFixo[item.id];
              final aproximado = item.valorVariavel && lancado == null;
              return Card(
                margin: EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                child: ListTile(
                  leading: Icon(Icons.repeat, color: cor),
                  title: Text(item.nome),
                  subtitle: Text(
                    lancado != null
                        ? 'Todo dia ${item.diaDoMes} · ✔ lançado neste mês'
                        : 'Todo dia ${item.diaDoMes} · pendente'
                            '${item.valorVariavel ? ' · valor varia' : ''}',
                    style: TextStyle(
                      color: lancado != null ? Colors.green : null,
                    ),
                  ),
                  onTap: () => _abrirFormulario(existente: item),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${aproximado ? '≈ ' : ''}'
                        '${_formatarMoeda(lancado ?? _estimativa(item))}',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        icon: Icon(Icons.send_outlined, color: Colors.grey),
                        tooltip: 'Lançar este mês',
                        onPressed: () => _lancarEsteMes(item),
                      ),
                      IconButton(
                        icon: Icon(Icons.delete_outline, color: Colors.grey),
                        tooltip: 'Excluir',
                        onPressed: () => _confirmarExclusao(item),
                      ),
                    ],
                  ),
                ),
              );
            },
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _abrirFormulario(),
        child: Icon(Icons.add),
        backgroundColor: Colors.blueAccent,
      ),
    );
  }
}
