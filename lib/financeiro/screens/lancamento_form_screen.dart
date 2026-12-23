import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/categoria.dart';
import '../models/lancamento.dart';
import '../repetidos.dart';
import '../services/categoria_service.dart';
import '../services/lancamento_service.dart';
import '../../auth/services/auth_service.dart';
import '../../recorrentes/models/lancamento_fixo.dart';
import '../../recorrentes/services/lancamento_fixo_service.dart';
import '../../shared/utils/upper_case_text_formatter.dart';
import '../../shared/widgets/aviso_repetido.dart';

class LancamentoFormScreen extends StatefulWidget {
  final DateTime? dataInicial;

  /// Quando informado, o formulário nasce preenchido com os dados desta
  /// receita/despesa fixa (nome, categoria, tipo e valor de referência).
  /// Ao salvar, o valor de referência do cadastro fixo é atualizado pro
  /// valor lançado aqui — útil pra contas de valor variável (água, luz).
  final LancamentoFixo? origemFixo;

  /// Quando informado, o formulário edita este lançamento em vez de criar
  /// um novo (pra corrigir digitação errada, por exemplo).
  final Lancamento? existente;

  LancamentoFormScreen({this.dataInicial, this.origemFixo, this.existente});

  @override
  State<LancamentoFormScreen> createState() => _LancamentoFormScreenState();
}

class _LancamentoFormScreenState extends State<LancamentoFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _lancamentoService = LancamentoService();
  final _categoriaService = CategoriaService();
  final _lancamentoFixoService = LancamentoFixoService();

  final _valorController = TextEditingController();
  final _descricaoController = TextEditingController();
  final _valorFocus = FocusNode();

  TipoLancamento _tipo = TipoLancamento.despesa;
  late DateTime _data;
  String? _categoriaId;
  bool _salvando = false;

  /// Despesa/receita fixa usada pra preencher o formulário (via "Lançar
  /// este mês" ou escolhida aqui mesmo). Ao salvar, o valor de referência
  /// dela é atualizado pro valor lançado.
  LancamentoFixo? _origemFixoSelecionada;

  @override
  void initState() {
    super.initState();

    final existente = widget.existente;
    final origemFixo = widget.origemFixo;

    if (existente != null) {
      _data = existente.data;
      _tipo = existente.tipo;
      _categoriaId = existente.categoriaId;
      _descricaoController.text = existente.descricao.toUpperCase();
      _valorController.text =
          existente.valor.toStringAsFixed(2).replaceAll('.', ',');
    } else {
      _data = widget.dataInicial ?? DateTime.now();
      _origemFixoSelecionada = origemFixo;
      if (origemFixo != null) {
        _tipo = origemFixo.tipo;
        _categoriaId = origemFixo.categoriaId;
        _descricaoController.text = origemFixo.nome.toUpperCase();
        _valorController.text =
            origemFixo.valor.toStringAsFixed(2).replaceAll('.', ',');
        if (origemFixo.valorVariavel) _focarValorSelecionado();
      }
    }
  }

  /// Conta de valor variável: leva o cursor pro campo Valor com o número
  /// selecionado, pra digitar o valor real da fatura por cima da estimativa.
  void _focarValorSelecionado() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _valorFocus.requestFocus();
      _valorController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _valorController.text.length,
      );
    });
  }

  String _formatarMoeda(double valor) {
    return NumberFormat.currency(
      locale: 'pt_BR',
      symbol: 'R\$ ',
      decimalDigits: 2,
    ).format(valor);
  }

  /// Aplica no formulário os dados da despesa/receita fixa escolhida no
  /// campo de seleção (categoria, nome e valor). Em conta variável o valor
  /// sugerido é a média dos últimos lançamentos.
  Future<void> _aplicarFixaSelecionada(LancamentoFixo escolhida) async {
    final sugerido = await _lancamentoFixoService.estimativa(escolhida);
    if (!mounted) return;
    setState(() {
      _origemFixoSelecionada = escolhida;
      _categoriaId = escolhida.categoriaId;
      _descricaoController.text = escolhida.nome.toUpperCase();
      _valorController.text =
          sugerido.toStringAsFixed(2).replaceAll('.', ',');
    });
    if (escolhida.valorVariavel) _focarValorSelecionado();
  }

  @override
  void dispose() {
    _valorController.dispose();
    _descricaoController.dispose();
    _valorFocus.dispose();
    super.dispose();
  }

  Future<void> _selecionarData() async {
    final selecionada = await showDatePicker(
      context: context,
      initialDate: _data,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (selecionada != null) {
      setState(() => _data = selecionada);
    }
  }

  /// Confere se já existe lançamento igual no grupo e, se existir, pergunta.
  /// Devolve false quando é pra voltar ao formulário sem salvar.
  Future<bool> _podeSalvar(Lancamento lancamento) async {
    final existente = widget.existente;
    if (existente != null && !mudouParaRepeticao(existente, lancamento)) {
      return true;
    }

    final repetidos = await _lancamentoService.repetidos(lancamento);
    if (!mounted) return false;
    if (repetidos.isEmpty) return true;

    final usuario = AuthService().usuarioId;
    return confirmarRepetido(
      context,
      titulo: 'Parece que já foi lançado',
      existentes: [
        for (final l in repetidos) descreverLancamento(l, usuarioAtual: usuario),
      ],
    );
  }

  Future<void> _salvar() async {
    if (_salvando) return; // toque duplo no Salvar
    if (!_formKey.currentState!.validate()) return;

    if (_categoriaId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Escolha uma categoria')),
      );
      return;
    }

    final valor = double.parse(_valorController.text.replaceAll(',', '.'));
    final existente = widget.existente;
    final lancamento = existente == null
        ? Lancamento.novo(
            data: _data,
            categoriaId: _categoriaId!,
            valor: valor,
            tipo: _tipo,
            descricao: _descricaoController.text.trim(),
            fixoId: _origemFixoSelecionada?.id,
          )
        : existente.copyWith(
            data: _data,
            categoriaId: _categoriaId,
            valor: valor,
            tipo: _tipo,
            descricao: _descricaoController.text.trim(),
          );

    setState(() => _salvando = true);
    try {
      if (!await _podeSalvar(lancamento)) return;

      if (existente == null) {
        await _lancamentoService.criar(lancamento);

        final origemFixo = _origemFixoSelecionada;
        if (origemFixo != null && origemFixo.valor != valor) {
          await _lancamentoFixoService.atualizarValorReferencia(
            origemFixo.id,
            valor,
          );
        }
      } else {
        await _lancamentoService.atualizar(existente.id, lancamento);
      }

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro ao salvar: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _salvando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ehReceita = _tipo == TipoLancamento.receita;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existente != null
              ? 'Editar lançamento'
              : widget.origemFixo != null
                  ? 'Lançar ${widget.origemFixo!.nome}'
                  : 'Novo lançamento',
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: EdgeInsets.all(16),
          children: [
            SegmentedButton<TipoLancamento>(
              segments: [
                ButtonSegment(
                  value: TipoLancamento.despesa,
                  label: Text('Despesa'),
                  icon: Icon(Icons.arrow_upward),
                ),
                ButtonSegment(
                  value: TipoLancamento.receita,
                  label: Text('Receita'),
                  icon: Icon(Icons.arrow_downward),
                ),
              ],
              selected: {_tipo},
              onSelectionChanged: (selecao) {
                setState(() {
                  _tipo = selecao.first;
                  _categoriaId = null; // a lista de categorias muda com o tipo
                  _origemFixoSelecionada = null; // não vale mais pro novo tipo
                });
              },
            ),
            if (widget.existente == null) ...[
              SizedBox(height: 16),
              StreamBuilder<List<LancamentoFixo>>(
                stream: ehReceita
                    ? _lancamentoFixoService.receitasFixasStream()
                    : _lancamentoFixoService.despesasFixasStream(),
                builder: (context, snapshot) {
                  final itens = snapshot.data ?? [];
                  final idsValidos = itens.map((i) => i.id).toSet();
                  final valorAtual = _origemFixoSelecionada != null &&
                          idsValidos.contains(_origemFixoSelecionada!.id)
                      ? _origemFixoSelecionada!.id
                      : null;

                  return DropdownButtonFormField<String?>(
                    initialValue: valorAtual,
                    decoration: InputDecoration(
                      labelText: ehReceita
                          ? 'Receita fixa (opcional)'
                          : 'Despesa fixa (opcional)',
                      helperText: 'Preenche categoria, nome e valor '
                          'automaticamente',
                      helperMaxLines: 2,
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Nenhuma — lançamento avulso'),
                      ),
                      ...itens.map((item) => DropdownMenuItem<String?>(
                            value: item.id,
                            child: Text(
                              '${item.nome} (${_formatarMoeda(item.valor)})',
                            ),
                          )),
                    ],
                    onChanged: (id) {
                      if (id == null) {
                        setState(() => _origemFixoSelecionada = null);
                        return;
                      }
                      _aplicarFixaSelecionada(
                        itens.firstWhere((i) => i.id == id),
                      );
                    },
                  );
                },
              ),
            ],
            SizedBox(height: 16),
            TextFormField(
              controller: _valorController,
              focusNode: _valorFocus,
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
                return null;
              },
            ),
            SizedBox(height: 16),
            StreamBuilder<List<Categoria>>(
              stream: ehReceita
                  ? _categoriaService.categoriasReceitaStream()
                  : _categoriaService.categoriasDespesaStream(),
              builder: (context, snapshot) {
                final categorias = snapshot.data ?? [];

                return DropdownButtonFormField<String>(
                  initialValue: _categoriaId,
                  decoration: InputDecoration(
                    labelText: 'Categoria',
                    border: OutlineInputBorder(),
                  ),
                  items: categorias
                      .map((c) => DropdownMenuItem(
                            value: c.id,
                            child: Text('${c.icone}  ${c.nome}'),
                          ))
                      .toList(),
                  onChanged: (v) => setState(() => _categoriaId = v),
                );
              },
            ),
            SizedBox(height: 16),
            TextFormField(
              controller: _descricaoController,
              decoration: InputDecoration(
                labelText: 'Descrição',
                border: OutlineInputBorder(),
              ),
              inputFormatters: [UpperCaseTextFormatter()],
              validator: (v) => (v == null || v.trim().isEmpty)
                  ? 'Informe uma descrição'
                  : null,
            ),
            SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Data'),
              subtitle: Text(
                '${_data.day.toString().padLeft(2, '0')}/'
                '${_data.month.toString().padLeft(2, '0')}/'
                '${_data.year}',
              ),
              trailing: Icon(Icons.calendar_today),
              onTap: _selecionarData,
            ),
            SizedBox(height: 24),
            FilledButton(
              onPressed: _salvando ? null : _salvar,
              child: _salvando
                  ? SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text('Salvar'),
            ),
          ],
        ),
      ),
    );
  }
}
