import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../auth/widgets/sair_da_conta.dart';
import '../../caixinhas/models/caixinha.dart';
import '../../caixinhas/services/caixinha_service.dart';
import '../../financeiro/services/lancamento_service.dart';
import '../../financeiro/services/categoria_service.dart';
import '../../financeiro/models/lancamento.dart';
import '../../financeiro/models/categoria.dart';
import '../../financeiro/screens/lancamento_form_screen.dart';

const _nomesMeses = [
  'Janeiro',
  'Fevereiro',
  'Março',
  'Abril',
  'Maio',
  'Junho',
  'Julho',
  'Agosto',
  'Setembro',
  'Outubro',
  'Novembro',
  'Dezembro',
];

class DashboardScreen extends StatefulWidget {
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final _lancamentoService = LancamentoService();
  final _categoriaService = CategoriaService();
  final _caixinhaService = CaixinhaService();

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

  void _irParaMes(DateTime data) {
    setState(() {
      _mesSelecionado =
          '${data.year}-${data.month.toString().padLeft(2, '0')}';
      _lancamentosStream =
          _lancamentoService.lancamentosDoMesStream(_mesSelecionado);
    });
  }

  void _mudarMes(int offset) {
    final partes = _mesSelecionado.split('-');
    final ano = int.parse(partes[0]);
    final mes = int.parse(partes[1]);
    _irParaMes(DateTime(ano, mes + offset, 1));
  }

  /// Abre um seletor de ano + grade de meses (tipo calendário),
  /// pra pular direto pro mês desejado em vez de ir mês a mês.
  Future<void> _selecionarMes() async {
    final partes = _mesSelecionado.split('-');
    final anoAtual = int.parse(partes[0]);
    final mesAtual = int.parse(partes[1]);
    var ano = anoAtual;

    final escolhido = await showDialog<DateTime>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: Icon(Icons.chevron_left),
                    onPressed: () => setDialogState(() => ano--),
                  ),
                  Text('$ano', style: TextStyle(fontWeight: FontWeight.bold)),
                  IconButton(
                    icon: Icon(Icons.chevron_right),
                    onPressed: () => setDialogState(() => ano++),
                  ),
                ],
              ),
              content: SizedBox(
                width: 280,
                child: GridView.builder(
                  shrinkWrap: true,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    childAspectRatio: 1.8,
                  ),
                  itemCount: 12,
                  itemBuilder: (context, i) {
                    final mes = i + 1;
                    final selecionado = mes == mesAtual && ano == anoAtual;
                    return Padding(
                      padding: EdgeInsets.all(4),
                      child: ChoiceChip(
                        label: Text(_nomesMeses[i].substring(0, 3)),
                        selected: selecionado,
                        onSelected: (_) {
                          Navigator.of(context).pop(DateTime(ano, mes, 1));
                        },
                      ),
                    );
                  },
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text('Cancelar'),
                ),
              ],
            );
          },
        );
      },
    );

    if (escolhido != null) {
      _irParaMes(escolhido);
    }
  }

  /// Data inicial sugerida pro formulário de novo lançamento: hoje, se o
  /// mês em exibição for o mês atual; senão o dia 1 do mês em exibição.
  DateTime _dataInicialParaNovoLancamento() {
    final partes = _mesSelecionado.split('-');
    final ano = int.parse(partes[0]);
    final mes = int.parse(partes[1]);
    final agora = DateTime.now();
    if (ano == agora.year && mes == agora.month) {
      return agora;
    }
    return DateTime(ano, mes, 1);
  }

  /// Abre o formulário já preenchido pra corrigir um lançamento errado.
  Future<void> _editarLancamento(Lancamento lancamento) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => LancamentoFormScreen(existente: lancamento),
      ),
    );
  }

  Future<void> _confirmarExclusaoLancamento(Lancamento lancamento) async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Excluir lançamento'),
        content: Text(
          'Tem certeza que deseja excluir "${lancamento.descricao}"?',
        ),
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
      await _lancamentoService.deletar(lancamento.id);
      // O Realtime do Supabase não avisa exclusões quando o stream tem filtro
      // (aqui, por data): reabre o stream pra lista e o saldo atualizarem.
      if (mounted) {
        setState(() {
          _lancamentosStream =
              _lancamentoService.lancamentosDoMesStream(_mesSelecionado);
        });
      }
    }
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
          IconButton(
            icon: Icon(Icons.logout),
            tooltip: 'Sair',
            onPressed: () => sairDaConta(context),
          ),
        ],
      ),
      // UM único StreamBuilder: o stream() do Supabase não lida bem com dois
      // ouvintes, então resumo e lista recebem a mesma lista daqui.
      body: StreamBuilder<List<Lancamento>>(
        stream: _lancamentosStream,
        builder: (context, snapshot) => Column(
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
                    InkWell(
                      onTap: _selecionarMes,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${_nomesMeses[int.parse(_mesSelecionado.split('-')[1]) - 1]} '
                              '${_mesSelecionado.split('-')[0]}',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            SizedBox(width: 4),
                            Icon(
                              Icons.calendar_month,
                              color: Colors.white,
                              size: 18,
                            ),
                          ],
                        ),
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
                Builder(
                  builder: (context) {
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
            child: StreamBuilder<List<Categoria>>(
              stream: _categoriaService.todasCategoriasStream(),
              builder: (context, categoriasSnapshot) {
                final categoriasPorId = {
                  for (final c in categoriasSnapshot.data ?? <Categoria>[])
                    c.id: c,
                };

                return StreamBuilder<List<Caixinha>>(
                  stream: _caixinhaService.caixinhasStream(),
                  builder: (context, caixinhasSnapshot) {
                    final caixinhasPorId = {
                      for (final c in caixinhasSnapshot.data ?? <Caixinha>[])
                        c.id: c,
                    };

                    return _listaDeLancamentos(
                      snapshot,
                      categoriasPorId,
                      caixinhasPorId,
                    );
                  },
                );
              },
            ),
          ),
        ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final salvo = await Navigator.of(context).push<bool>(
            MaterialPageRoute(
              builder: (_) => LancamentoFormScreen(
                dataInicial: _dataInicialParaNovoLancamento(),
              ),
            ),
          );
          if (salvo == true && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Lançamento salvo!')),
            );
          }
        },
        child: Icon(Icons.add),
        backgroundColor: Colors.blueAccent,
      ),
    );
  }

  Widget _listaDeLancamentos(
    AsyncSnapshot<List<Lancamento>> snapshot,
    Map<String, Categoria> categoriasPorId,
    Map<String, Caixinha> caixinhasPorId,
  ) {
    return Builder(
      builder: (context) {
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
            final categoria = categoriasPorId[l.categoriaId];

            // Lançamentos de aporte/resgate mostram o nome *atual* da
            // caixinha, não o texto congelado em l.descricao — assim uma
            // caixinha renomeada depois aparece atualizada aqui também.
            final caixinha =
                l.caixinhaId != null ? caixinhasPorId[l.caixinhaId] : null;
            final titulo = caixinha != null
                ? '${ehReceita ? 'Resgate' : 'Aporte'}: ${caixinha.nome}'
                : l.descricao;

            return Card(
              margin: EdgeInsets.symmetric(vertical: 4, horizontal: 8),
              child: ListTile(
                leading: Text(
                  categoria?.icone ?? (ehReceita ? '⬇️' : '⬆️'),
                  style: TextStyle(fontSize: 20),
                ),
                title: Text(titulo),
                subtitle: Text(
                  categoria?.nome ?? l.categoriaId,
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
                onTap: () => _editarLancamento(l),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${ehReceita ? '+' : '-'}${_formatarMoeda(l.valor)}',
                      style: TextStyle(color: cor, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: Icon(Icons.delete_outline, color: Colors.grey),
                      tooltip: 'Excluir',
                      onPressed: () => _confirmarExclusaoLancamento(l),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
