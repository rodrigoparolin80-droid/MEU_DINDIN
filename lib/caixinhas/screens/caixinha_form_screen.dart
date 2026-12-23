import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../shared/utils/texto.dart';
import '../../shared/utils/upper_case_text_formatter.dart';
import '../../shared/widgets/aviso_repetido.dart';
import '../models/caixinha.dart';
import '../services/caixinha_service.dart';

const _iconesPorTipo = {
  TipoCaixinha.viagem: '✈️',
  TipoCaixinha.emergencia: '🚨',
  TipoCaixinha.economia: '🐷',
  TipoCaixinha.custom: '🎯',
};

const _nomesPorTipo = {
  TipoCaixinha.viagem: 'Viagem',
  TipoCaixinha.emergencia: 'Emergência',
  TipoCaixinha.economia: 'Economia',
  TipoCaixinha.custom: 'Outro',
};

class CaixinhaFormScreen extends StatefulWidget {
  /// Quando informada, o formulário edita esta caixinha em vez de criar
  /// uma nova (o saldo atual não é editável aqui — só por aporte/resgate).
  final Caixinha? existente;

  CaixinhaFormScreen({this.existente});

  @override
  State<CaixinhaFormScreen> createState() => _CaixinhaFormScreenState();
}

class _CaixinhaFormScreenState extends State<CaixinhaFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _caixinhaService = CaixinhaService();

  final _nomeController = TextEditingController();
  final _valorAlvoController = TextEditingController();
  final _iconeController = TextEditingController();

  TipoCaixinha _tipo = TipoCaixinha.viagem;
  DateTime? _dataPrazo;
  bool _salvando = false;

  // Só sugere o ícone padrão do tipo enquanto o usuário não mexer nesse
  // campo (ou quando a caixinha já tem um ícone próprio, na edição).
  bool _iconeEditadoManualmente = false;

  @override
  void initState() {
    super.initState();
    final existente = widget.existente;
    if (existente != null) {
      _nomeController.text = existente.nome.toUpperCase();
      _tipo = existente.tipo;
      if (existente.valorAlvo != null) {
        _valorAlvoController.text =
            existente.valorAlvo!.toStringAsFixed(2).replaceAll('.', ',');
      }
      _iconeController.text = existente.icone;
      _dataPrazo = existente.dataPrazo;
      _iconeEditadoManualmente = true;
    } else {
      _iconeController.text = _iconesPorTipo[_tipo]!;
    }
  }

  @override
  void dispose() {
    _nomeController.dispose();
    _valorAlvoController.dispose();
    _iconeController.dispose();
    super.dispose();
  }

  Future<void> _selecionarPrazo() async {
    final selecionada = await showDatePicker(
      context: context,
      initialDate: _dataPrazo ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2100),
    );
    if (selecionada != null) {
      setState(() => _dataPrazo = selecionada);
    }
  }

  String _formatarMoeda(double valor) {
    return NumberFormat.currency(
      locale: 'pt_BR',
      symbol: 'R\$ ',
      decimalDigits: 2,
    ).format(valor);
  }

  /// Confere se já existe caixinha com o mesmo nome e, se existir, pergunta.
  /// Devolve false quando é pra voltar ao formulário sem salvar.
  Future<bool> _podeSalvar(Caixinha caixinha) async {
    final existente = widget.existente;
    if (existente != null && mesmoTexto(existente.nome, caixinha.nome)) {
      return true;
    }

    final repetidas = await _caixinhaService.repetidas(caixinha);
    if (!mounted) return false;
    if (repetidas.isEmpty) return true;

    return confirmarRepetido(
      context,
      titulo: 'Já existe caixinha com esse nome',
      existentes: [
        for (final c in repetidas)
          '${c.icone}  ${c.nome} · ${_formatarMoeda(c.saldoAtual)} guardado',
      ],
    );
  }

  Future<void> _salvar() async {
    if (_salvando) return; // toque duplo no Salvar
    if (!_formKey.currentState!.validate()) return;

    final valorAlvoTexto = _valorAlvoController.text.trim();
    final valorAlvo = valorAlvoTexto.isEmpty
        ? null
        : double.parse(valorAlvoTexto.replaceAll(',', '.'));
    final icone = _iconeController.text.trim();
    final existente = widget.existente;

    // Não usa copyWith na edição: valorAlvo/dataPrazo podem ter sido apagados
    // (voltar pra null), e copyWith não distingue "sem mudança" de "limpar o
    // campo".
    final caixinha = existente == null
        ? Caixinha.novo(
            nome: _nomeController.text.trim(),
            tipo: _tipo,
            valorAlvo: valorAlvo,
            dataPrazo: _dataPrazo,
            icone: icone.isEmpty ? _iconesPorTipo[_tipo]! : icone,
          )
        : Caixinha(
            id: existente.id,
            nome: _nomeController.text.trim(),
            tipo: _tipo,
            valorAlvo: valorAlvo,
            saldoAtual: existente.saldoAtual,
            dataPrazo: _dataPrazo,
            icone: icone.isEmpty ? _iconesPorTipo[_tipo]! : icone,
            criadoEm: existente.criadoEm,
          );

    setState(() => _salvando = true);
    try {
      if (!await _podeSalvar(caixinha)) return;

      if (existente == null) {
        await _caixinhaService.criar(caixinha);
      } else {
        await _caixinhaService.atualizar(existente.id, caixinha);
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

    return Scaffold(
      appBar: AppBar(
        title: Text(ehEdicao ? 'Editar caixinha' : 'Nova caixinha'),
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
                hintText: 'Ex: Viagem pra praia, Casa própria...',
                border: OutlineInputBorder(),
              ),
              inputFormatters: [UpperCaseTextFormatter()],
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Informe um nome' : null,
            ),
            SizedBox(height: 16),
            DropdownButtonFormField<TipoCaixinha>(
              initialValue: _tipo,
              decoration: InputDecoration(
                labelText: 'Tipo',
                border: OutlineInputBorder(),
              ),
              items: TipoCaixinha.values
                  .map((t) => DropdownMenuItem(
                        value: t,
                        child: Text('${_iconesPorTipo[t]}  ${_nomesPorTipo[t]}'),
                      ))
                  .toList(),
              onChanged: (t) {
                if (t == null) return;
                setState(() {
                  _tipo = t;
                  if (!_iconeEditadoManualmente) {
                    _iconeController.text = _iconesPorTipo[t]!;
                  }
                });
              },
            ),
            SizedBox(height: 16),
            TextFormField(
              controller: _valorAlvoController,
              decoration: InputDecoration(
                labelText: 'Valor-alvo (opcional)',
                helperText: 'Deixe em branco se não tiver um teto definido',
                prefixText: 'R\$ ',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.numberWithOptions(decimal: true),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return null;
                final valor = double.tryParse(v.replaceAll(',', '.'));
                if (valor == null || valor <= 0) return 'Valor inválido';
                return null;
              },
            ),
            SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('Prazo (opcional)'),
              subtitle: Text(
                _dataPrazo == null
                    ? 'Sem prazo definido'
                    : '${_dataPrazo!.day.toString().padLeft(2, '0')}/'
                        '${_dataPrazo!.month.toString().padLeft(2, '0')}/'
                        '${_dataPrazo!.year}',
              ),
              trailing: _dataPrazo == null
                  ? Icon(Icons.calendar_today)
                  : IconButton(
                      icon: Icon(Icons.clear),
                      tooltip: 'Remover prazo',
                      onPressed: () => setState(() => _dataPrazo = null),
                    ),
              onTap: _selecionarPrazo,
            ),
            SizedBox(height: 16),
            TextFormField(
              controller: _iconeController,
              decoration: InputDecoration(
                labelText: 'Ícone (emoji)',
                border: OutlineInputBorder(),
              ),
              onChanged: (_) => _iconeEditadoManualmente = true,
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
