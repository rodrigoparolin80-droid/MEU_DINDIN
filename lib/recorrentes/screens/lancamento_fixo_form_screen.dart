import 'package:flutter/material.dart';
import '../../auth/services/auth_service.dart';
import '../../financeiro/models/categoria.dart';
import '../../financeiro/models/lancamento.dart';
import '../../financeiro/repetidos.dart';
import '../../financeiro/services/categoria_service.dart';
import '../../financeiro/services/lancamento_service.dart';
import '../../shared/utils/texto.dart';
import '../../shared/utils/upper_case_text_formatter.dart';
import '../../shared/widgets/aviso_repetido.dart';
import '../models/lancamento_fixo.dart';
import '../services/lancamento_fixo_service.dart';

class LancamentoFixoFormScreen extends StatefulWidget {
  /// Tipo do cadastro (receita ou despesa fixa). Ignorado quando
  /// [existente] é informado, que já carrega o próprio tipo.
  final TipoLancamento tipo;

  /// Quando informado, o formulário edita este cadastro em vez de criar
  /// um novo.
  final LancamentoFixo? existente;

  LancamentoFixoFormScreen({required this.tipo, this.existente});

  @override
  State<LancamentoFixoFormScreen> createState() =>
      _LancamentoFixoFormScreenState();
}

class _LancamentoFixoFormScreenState extends State<LancamentoFixoFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _lancamentoFixoService = LancamentoFixoService();
  final _categoriaService = CategoriaService();

  final _nomeController = TextEditingController();
  final _valorController = TextEditingController();

  String? _categoriaId;
  int _diaDoMes = 1;
  bool _valorVariavel = false;
  bool _lancarNoMes = true;
  bool _salvando = false;

  bool get _ehReceita => widget.existente?.tipo == TipoLancamento.receita ||
      (widget.existente == null && widget.tipo == TipoLancamento.receita);

  @override
  void initState() {
    super.initState();
    final existente = widget.existente;
    if (existente != null) {
      _nomeController.text = existente.nome.toUpperCase();
      _valorController.text =
          existente.valor.toStringAsFixed(2).replaceAll('.', ',');
      _categoriaId = existente.categoriaId;
      _diaDoMes = existente.diaDoMes;
      _valorVariavel = existente.valorVariavel;
    }
  }

  @override
  void dispose() {
    _nomeController.dispose();
    _valorController.dispose();
    super.dispose();
  }

  /// Confere antes de gravar qualquer coisa: primeiro o cadastro fixo, depois
  /// o lançamento deste mês (quando "Lançar também neste mês" está ligado).
  /// Devolve false quando é pra voltar ao formulário sem salvar.
  Future<bool> _podeSalvar(LancamentoFixo cadastro, Lancamento? doMes) async {
    final existente = widget.existente;
    if (existente == null || !mesmoTexto(existente.nome, cadastro.nome)) {
      final repetidos = await _lancamentoFixoService.repetidos(cadastro);
      if (!mounted) return false;
      if (repetidos.isNotEmpty) {
        final confirmou = await confirmarRepetido(
          context,
          titulo: 'Já está cadastrada',
          existentes: [
            for (final f in repetidos) '${f.nome} · todo dia ${f.diaDoMes}',
          ],
        );
        if (!confirmou || !mounted) return false;
      }
    }

    if (doMes == null) return true;

    final lancados =
        await LancamentoService().repetidos(doMes, contaFixa: true);
    if (!mounted) return false;
    if (lancados.isEmpty) return true;

    final usuario = AuthService().usuarioId;
    return confirmarRepetido(
      context,
      titulo: 'Parece que já foi lançado neste mês',
      existentes: [
        for (final l in lancados) descreverLancamento(l, usuarioAtual: usuario),
      ],
      dica: 'Pra só cadastrar, volte e desligue "Lançar também neste mês".',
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
    final nome = _nomeController.text.trim();
    final existente = widget.existente;
    final cadastro = existente == null
        ? LancamentoFixo.novo(
            nome: nome,
            categoriaId: _categoriaId!,
            valor: valor,
            tipo: widget.tipo,
            diaDoMes: _diaDoMes,
            valorVariavel: _valorVariavel,
          )
        : existente.copyWith(
            nome: nome,
            categoriaId: _categoriaId,
            valor: valor,
            diaDoMes: _diaDoMes,
            valorVariavel: _valorVariavel,
          );

    Lancamento? doMes;
    if (existente == null && _lancarNoMes) {
      // Dia do cadastro, limitado ao último dia do mês (ex.: 31 em abril).
      final hoje = DateTime.now();
      final ultimoDia = DateTime(hoje.year, hoje.month + 1, 0).day;
      final dia = _diaDoMes > ultimoDia ? ultimoDia : _diaDoMes;
      doMes = Lancamento.novo(
        data: DateTime(hoje.year, hoje.month, dia),
        categoriaId: _categoriaId!,
        valor: valor,
        tipo: widget.tipo,
        descricao: nome,
      );
    }

    setState(() => _salvando = true);
    try {
      if (!await _podeSalvar(cadastro, doMes)) return;

      if (existente == null) {
        final fixoId = await _lancamentoFixoService.criar(cadastro);
        if (doMes != null) {
          await LancamentoService().criar(doMes.copyWith(fixoId: fixoId));
        }
      } else {
        await _lancamentoFixoService.atualizar(existente.id, cadastro);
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
    final ehEdicao = widget.existente != null;
    final rotuloTipo = _ehReceita ? 'receita fixa' : 'despesa fixa';

    return Scaffold(
      appBar: AppBar(
        title: Text(ehEdicao ? 'Editar $rotuloTipo' : 'Nova $rotuloTipo'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _nomeController,
              decoration: InputDecoration(
                labelText: 'Nome',
                hintText: _ehReceita
                    ? 'Ex: Salário, Aluguel recebido...'
                    : 'Ex: Aluguel, Internet, Streaming...',
                border: OutlineInputBorder(),
              ),
              inputFormatters: [UpperCaseTextFormatter()],
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Informe um nome' : null,
            ),
            SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('O valor muda todo mês'),
              subtitle: Text(
                'Energia, água, gás... A estimativa passa a ser a média dos '
                'últimos 3 lançamentos desta conta.',
              ),
              value: _valorVariavel,
              onChanged: (v) => setState(() => _valorVariavel = v),
            ),
            SizedBox(height: 8),
            TextFormField(
              controller: _valorController,
              decoration: InputDecoration(
                labelText:
                    _valorVariavel ? 'Estimativa inicial' : 'Valor de referência',
                helperText: _valorVariavel
                    ? 'Vale até você lançar o primeiro mês; depois vira a '
                        'média dos últimos lançamentos.'
                    : 'Valor que se repete todo mês.',
                helperMaxLines: 2,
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
              stream: _ehReceita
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
            DropdownButtonFormField<int>(
              initialValue: _diaDoMes,
              decoration: InputDecoration(
                labelText: 'Todo dia',
                border: OutlineInputBorder(),
              ),
              items: List.generate(31, (i) => i + 1)
                  .map((dia) =>
                      DropdownMenuItem(value: dia, child: Text('Dia $dia')))
                  .toList(),
              onChanged: (v) => setState(() => _diaDoMes = v!),
            ),
            if (!ehEdicao)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Lançar também neste mês'),
                subtitle: Text(
                  _valorVariavel
                      ? 'Registra já com a estimativa; ajuste o valor depois '
                          'se a fatura vier diferente.'
                      : 'Já registra o lançamento deste mês no dia escolhido.',
                ),
                value: _lancarNoMes,
                onChanged: (v) => setState(() => _lancarNoMes = v),
              ),
            SizedBox(height: 16),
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
