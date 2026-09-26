import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../financeiro/models/lancamento.dart';
import '../../financeiro/screens/lancamento_form_screen.dart';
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
  Future<void> _lancarEsteMes(LancamentoFixo lancamentoFixo) {
    final agora = DateTime.now();
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LancamentoFormScreen(
          dataInicial: DateTime(
            agora.year,
            agora.month,
            lancamentoFixo.diaDoMes.clamp(1, 28),
          ),
          origemFixo: lancamentoFixo,
        ),
      ),
    );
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

          return ListView.builder(
            padding: EdgeInsets.all(8),
            itemCount: itens.length,
            itemBuilder: (context, i) {
              final item = itens[i];
              return Card(
                margin: EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                child: ListTile(
                  leading: Icon(Icons.repeat, color: cor),
                  title: Text(item.nome),
                  subtitle: Text('Todo dia ${item.diaDoMes}'),
                  onTap: () => _abrirFormulario(existente: item),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _formatarMoeda(item.valor),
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
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _abrirFormulario(),
        child: Icon(Icons.add),
        backgroundColor: Colors.blueAccent,
      ),
    );
  }
}
