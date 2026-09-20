import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../auth/services/auth_service.dart';
import '../../financeiro/services/lancamento_service.dart';
import '../../financeiro/services/categoria_service.dart';
import '../../financeiro/models/lancamento.dart';
import '../../financeiro/models/categoria.dart';

class DashboardScreen extends StatefulWidget {
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _authService = AuthService();
  final _lancamentoService = LancamentoService();
  final _categoriaService = CategoriaService();

  late Stream<List<Lancamento>> _lancamentosStream;
  String _mesSelecionado = '';

  @override
  void initState() {
    super.initState();
    // Define o mês atual no formato YYYY-MM
    final agora = DateTime.now();
    _mesSelecionado = '${agora.year}-${agora.month.toString().padLeft(2, '0')}';
    _lancamentosStream =
        _lancamentoService.lancamentosDoMesStream(_mesSelecionado);
  }

  void _mudarMes(int offset) {
    final partes = _mesSelecionado.split('-');
    final ano = int.parse(partes[0]);
    final mes = int.parse(partes[1]);

    final novaData = DateTime(ano, mes + offset, 1);
    setState(() {
      _mesSelecionado =
          '${novaData.year}-${novaData.month.toString().padLeft(2, '0')}';
      _lancamentosStream =
          _lancamentoService.lancamentosDoMesStream(_mesSelecionado);
    });
  }

  String _formatarMoeda(double valor) {
    return NumberFormat.currency(
      locale: 'pt_BR',
      symbol: 'R\$ ',
      decimalDigits: 2,
    ).format(valor);
  }

  String _formatarData(DateTime data) {
    return DateFormat('dd/MM').format(data);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('MEU DINDIN'),
        backgroundColor: Colors.blueAccent,
        elevation: 0,
        actions: [
          PopupMenuButton(
            itemBuilder: (context) => [
              PopupMenuItem(
                child: Text('Logout'),
                onTap: () {
                  _authService.logout();
                },
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Header com mês e saldo
          Container(
            color: Colors.blueAccent,
            padding: EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Navegador de mês
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: Icon(Icons.chevron_left, color: Colors.white),
                      onPressed: () => _mudarMes(-1),
                    ),
                    Text(
                      _mesSelecionado,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.chevron_right, color: Colors.white),
                      onPressed: () => _mudarMes(1),
                    ),
                  ],
                ),
                SizedBox(height: 16),
                // Resumo de saldo
                StreamBuilder<List<Lancamento>>(
                  stream: _lancamentosStream,
                  builder: (context, snapshot) {
                    if (!snapshot.hasData) {
                      return SizedBox.shrink();
                    }

                    final lancamentos = snapshot.data!;
                    double receitas = 0;
                    double despesas = 0;

                    for (var l in lancamentos) {
                      if (l.tipo == TipoLancamento.receita) {
                        receitas += l.valor;
                      } else {
                        despesas += l.valor;
                      }
                    }

                    final saldo = receitas - despesas;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SALDO',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          _formatarMoeda(saldo),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 8),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Receitas',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                  ),
                                ),
                                Text(
                                  _formatarMoeda(receitas),
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Despesas',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 11,
                                  ),
                                ),
                                Text(
                                  _formatarMoeda(despesas),
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          // Lista de lançamentos
          Expanded(
            child: StreamBuilder<List<Lancamento>>(
              stream: _lancamentosStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Erro: ${snapshot.error}'));
                }

                if (!snapshot.hasData) {
                  return Center(child: CircularProgressIndicator());
                }

                final lancamentos = snapshot.data!;

                if (lancamentos.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.inbox_outlined, size: 64, color: Colors.grey),
                        SizedBox(height: 16),
                        Text(
                          'Nenhum lançamento',
                          style: TextStyle(color: Colors.grey, fontSize: 16),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: EdgeInsets.all(8),
                  itemCount: lancamentos.length,
                  itemBuilder: (context, i) {
                    final l = lancamentos[i];
                    final ehReceita = l.tipo == TipoLancamento.receita;
                    final cor = ehReceita ? Colors.green : Colors.red;

                    return Card(
                      margin: EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                      child: ListTile(
                        leading: Icon(
                          ehReceita ? Icons.arrow_downward : Icons.arrow_upward,
                          color: cor,
                        ),
                        title: Text(l.descricao),
                        subtitle: Text(
                          l.categoriaId,
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                        trailing: Text(
                          '${ehReceita ? '+' : '-'}${_formatarMoeda(l.valor)}',
                          style: TextStyle(
                            color: cor,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Novo lançamento (em breve!)')),
          );
        },
        child: Icon(Icons.add),
        backgroundColor: Colors.blueAccent,
      ),
    );
  }
}
