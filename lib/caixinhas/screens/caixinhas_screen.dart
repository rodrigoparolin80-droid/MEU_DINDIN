import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/caixinha.dart';
import '../services/caixinha_service.dart';
import 'caixinha_detalhe_screen.dart';
import 'caixinha_form_screen.dart';

/// Lista de caixinhas (poupança pra viagem, emergência, casa própria...).
/// Acessada pelo menu de navegação principal.
class CaixinhasScreen extends StatefulWidget {
  @override
  State<CaixinhasScreen> createState() => _CaixinhasScreenState();
}

class _CaixinhasScreenState extends State<CaixinhasScreen> {
  final _caixinhaService = CaixinhaService();

  String _formatarMoeda(double valor) {
    return NumberFormat.currency(
      locale: 'pt_BR',
      symbol: 'R\$ ',
      decimalDigits: 2,
    ).format(valor);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Caixinhas')),
      body: StreamBuilder<List<Caixinha>>(
        stream: _caixinhaService.caixinhasStream(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Erro: ${snapshot.error}'));
          }

          final caixinhas = snapshot.data ?? [];

          if (caixinhas.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.savings_outlined, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    'Nenhuma caixinha cadastrada',
                    style: TextStyle(color: Colors.grey, fontSize: 16),
                  ),
                  SizedBox(height: 4),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      'Toque no + pra guardar dinheiro pra uma viagem, '
                      'as férias, a casa própria ou uma emergência',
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
            itemCount: caixinhas.length,
            itemBuilder: (context, i) {
              final caixinha = caixinhas[i];
              final percentual = caixinha.percentualAtingido;
              final diasRestantes = caixinha.diasRestantes;

              return Card(
                margin: EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                child: ListTile(
                  contentPadding: EdgeInsets.all(12),
                  leading: Text(caixinha.icone, style: TextStyle(fontSize: 28)),
                  title: Text(
                    caixinha.nome,
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: 4),
                      Text(
                        percentual != null
                            ? '${_formatarMoeda(caixinha.saldoAtual)} de '
                                '${_formatarMoeda(caixinha.valorAlvo!)}'
                            : '${_formatarMoeda(caixinha.saldoAtual)} guardado',
                      ),
                      if (percentual != null) ...[
                        SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: percentual,
                            minHeight: 6,
                          ),
                        ),
                      ],
                      if (diasRestantes != null)
                        Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text(
                            diasRestantes >= 0
                                ? 'Faltam $diasRestantes dias'
                                : 'Prazo vencido',
                            style: TextStyle(fontSize: 12, color: Colors.grey),
                          ),
                        ),
                    ],
                  ),
                  onTap: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => CaixinhaDetalheScreen(
                          caixinhaId: caixinha.id,
                        ),
                      ),
                    );
                    // Se a caixinha foi encerrada lá dentro, o Realtime não
                    // avisa (exclusão com filtro): reabre o stream.
                    if (mounted) setState(() {});
                  },
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => CaixinhaFormScreen()),
        ),
        child: Icon(Icons.add),
        backgroundColor: Colors.blueAccent,
      ),
    );
  }
}
