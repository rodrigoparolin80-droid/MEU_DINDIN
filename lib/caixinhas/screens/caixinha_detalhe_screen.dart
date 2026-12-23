import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../auth/services/auth_service.dart';
import '../../financeiro/models/categoria.dart';
import '../../financeiro/models/lancamento.dart';
import '../../financeiro/repetidos.dart';
import '../../financeiro/services/lancamento_service.dart';
import '../../shared/utils/upper_case_text_formatter.dart';
import '../../shared/widgets/aviso_repetido.dart';
import '../models/caixinha.dart';
import '../services/caixinha_service.dart';
import 'caixinha_form_screen.dart';

/// Tela de detalhe de uma caixinha: saldo, progresso e as ações de
/// aportar/resgatar. Acompanha a caixinha em tempo real (o saldo muda
/// assim que um aporte/resgate é confirmado).
class CaixinhaDetalheScreen extends StatefulWidget {
  final String caixinhaId;

  CaixinhaDetalheScreen({required this.caixinhaId});

  @override
  State<CaixinhaDetalheScreen> createState() => _CaixinhaDetalheScreenState();
}

class _CaixinhaDetalheScreenState extends State<CaixinhaDetalheScreen> {
  final _caixinhaService = CaixinhaService();

  /// Aporte/resgate sendo gravado: trava os botões pra não registrar dois.
  bool _movimentando = false;

  /// Aberto uma vez só: criado no build, cada setState reabriria o Realtime.
  late final Stream<Caixinha?> _caixinhaStream;

  @override
  void initState() {
    super.initState();
    _caixinhaStream = _caixinhaService.caixinhaStream(widget.caixinhaId);
  }

  String _formatarMoeda(double valor) {
    return NumberFormat.currency(
      locale: 'pt_BR',
      symbol: 'R\$ ',
      decimalDigits: 2,
    ).format(valor);
  }

  Future<void> _editar(Caixinha caixinha) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CaixinhaFormScreen(existente: caixinha),
      ),
    );
  }

  Future<void> _confirmarExclusao(Caixinha caixinha) async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Excluir caixinha'),
        content: Text(
          caixinha.saldoAtual > 0
              ? 'Tem certeza que deseja excluir "${caixinha.nome}"? O saldo '
                  'guardado nela (${_formatarMoeda(caixinha.saldoAtual)}) '
                  'volta pro disponível como uma receita de encerramento. '
                  'O histórico de aportes/resgates anteriores continua no '
                  'Painel.'
              : 'Tem certeza que deseja excluir "${caixinha.nome}"? O '
                  'histórico de aportes/resgates anteriores continua no '
                  'Painel.',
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
      await _caixinhaService.deletar(caixinha);
      if (mounted) Navigator.of(context).pop();
    }
  }

  /// Confere se esta caixinha já teve hoje um aporte/resgate do mesmo valor e,
  /// se teve, pergunta. Devolve false quando é pra desistir.
  Future<bool> _podeMovimentar(
    Caixinha caixinha,
    double valor, {
    required bool aporte,
  }) async {
    // O lançamento de verdade é criado pela função do banco, com data de agora.
    final repetidos = await LancamentoService().repetidos(Lancamento.novo(
      data: DateTime.now(),
      categoriaId:
          (aporte ? categoriaAporteCaixinha : categoriaResgateCaixinha).id,
      valor: valor,
      tipo: aporte ? TipoLancamento.despesa : TipoLancamento.receita,
      descricao: '',
      caixinhaId: caixinha.id,
    ));
    if (!mounted) return false;
    if (repetidos.isEmpty) return true;

    final usuario = AuthService().usuarioId;
    return confirmarRepetido(
      context,
      titulo: aporte
          ? 'Já teve um aporte igual hoje'
          : 'Já teve um resgate igual hoje',
      existentes: [
        for (final l in repetidos) descreverLancamento(l, usuarioAtual: usuario),
      ],
    );
  }

  Future<void> _abrirMovimentacao(Caixinha caixinha, {required bool aporte}) async {
    final formKey = GlobalKey<FormState>();
    final valorController = TextEditingController();
    final descricaoController = TextEditingController();

    final confirmou = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(aporte ? 'Aportar' : 'Resgatar'),
        content: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!aporte)
                Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Saldo disponível: ${_formatarMoeda(caixinha.saldoAtual)}',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              TextFormField(
                controller: valorController,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: 'Valor',
                  prefixText: 'R\$ ',
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.numberWithOptions(decimal: true),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return 'Informe o valor';
                  final valor = double.tryParse(v.replaceAll(',', '.'));
                  if (valor == null || valor <= 0) return 'Valor inválido';
                  if (!aporte && valor > caixinha.saldoAtual) {
                    return 'Maior que o saldo disponível';
                  }
                  return null;
                },
              ),
              SizedBox(height: 12),
              TextFormField(
                controller: descricaoController,
                inputFormatters: [UpperCaseTextFormatter()],
                decoration: InputDecoration(
                  labelText: aporte
                      ? 'Descrição (opcional)'
                      : 'Pra que vai usar? (opcional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.of(context).pop(true);
              }
            },
            child: Text('Confirmar'),
          ),
        ],
      ),
    );

    if (confirmou != true || !mounted || _movimentando) return;

    final valor = double.parse(valorController.text.replaceAll(',', '.'));
    setState(() => _movimentando = true);
    try {
      if (!await _podeMovimentar(caixinha, valor, aporte: aporte)) return;

      if (aporte) {
        await _caixinhaService.aportar(
          caixinha: caixinha,
          valor: valor,
          descricao: descricaoController.text,
        );
      } else {
        await _caixinhaService.resgatar(
          caixinha: caixinha,
          valor: valor,
          descricao: descricaoController.text,
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(aporte ? 'Aporte registrado!' : 'Resgate registrado!'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _movimentando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Caixinha?>(
      stream: _caixinhaStream,
      builder: (context, snapshot) {
        final caixinha = snapshot.data;

        if (!snapshot.hasData) {
          return Scaffold(
            appBar: AppBar(),
            body: Center(child: CircularProgressIndicator()),
          );
        }

        if (caixinha == null) {
          // Foi excluída (por este dispositivo ou outro)
          return Scaffold(
            appBar: AppBar(),
            body: Center(child: Text('Esta caixinha foi excluída')),
          );
        }

        final percentual = caixinha.percentualAtingido;
        final diasRestantes = caixinha.diasRestantes;

        return Scaffold(
          appBar: AppBar(
            title: Text(caixinha.nome),
            actions: [
              IconButton(
                icon: Icon(Icons.edit_outlined),
                tooltip: 'Editar',
                onPressed: () => _editar(caixinha),
              ),
              IconButton(
                icon: Icon(Icons.delete_outline),
                tooltip: 'Excluir',
                onPressed: () => _confirmarExclusao(caixinha),
              ),
            ],
          ),
          body: ListView(
            padding: EdgeInsets.all(16),
            children: [
              Center(
                child: Text(caixinha.icone, style: TextStyle(fontSize: 56)),
              ),
              SizedBox(height: 16),
              Center(
                child: Text(
                  _formatarMoeda(caixinha.saldoAtual),
                  style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold),
                ),
              ),
              if (caixinha.valorAlvo != null)
                Center(
                  child: Text(
                    'de ${_formatarMoeda(caixinha.valorAlvo!)}',
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              if (percentual != null) ...[
                SizedBox(height: 16),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(value: percentual, minHeight: 8),
                ),
                SizedBox(height: 4),
                Text('${(percentual * 100).toStringAsFixed(0)}% atingido'),
              ],
              if (diasRestantes != null) ...[
                SizedBox(height: 8),
                Text(
                  diasRestantes >= 0
                      ? 'Faltam $diasRestantes dias pro prazo'
                      : 'Prazo vencido',
                  style: TextStyle(color: Colors.grey),
                ),
              ],
              SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _movimentando
                          ? null
                          : () => _abrirMovimentacao(caixinha, aporte: true),
                      icon: Icon(Icons.add),
                      label: Text('Aportar'),
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _movimentando || caixinha.saldoAtual <= 0
                          ? null
                          : () => _abrirMovimentacao(caixinha, aporte: false),
                      icon: Icon(Icons.remove),
                      label: Text('Resgatar'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
