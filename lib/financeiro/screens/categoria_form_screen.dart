import 'package:flutter/material.dart';
import '../../shared/utils/texto.dart';
import '../../shared/utils/upper_case_text_formatter.dart';
import '../../shared/widgets/aviso_repetido.dart';
import '../models/categoria.dart';
import '../services/categoria_service.dart';

/// Paleta de cores pra escolher na categoria (mesmos hex usados nas
/// categorias padrão em categoria.dart).
const _paletaCores = [
  '#22C55E',
  '#3B82F6',
  '#F59E0B',
  '#EF4444',
  '#EC4899',
  '#8B5CF6',
  '#06B6D4',
  '#F97316',
  '#14B8A6',
  '#6B7280',
];

class CategoriaFormScreen extends StatefulWidget {
  final TipoCategoria tipo;

  /// Quando informado, o formulário edita esta categoria em vez de criar
  /// uma nova.
  final Categoria? existente;

  CategoriaFormScreen({required this.tipo, this.existente});

  @override
  State<CategoriaFormScreen> createState() => _CategoriaFormScreenState();
}

class _CategoriaFormScreenState extends State<CategoriaFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _categoriaService = CategoriaService();

  final _nomeController = TextEditingController();
  final _iconeController = TextEditingController();

  late String _cor;
  bool _salvando = false;

  @override
  void initState() {
    super.initState();
    final existente = widget.existente;
    if (existente != null) {
      _nomeController.text = existente.nome.toUpperCase();
      _iconeController.text = existente.icone;
      _cor = existente.cor;
    } else {
      _iconeController.text = widget.tipo == TipoCategoria.receita ? '💵' : '📌';
      _cor = _paletaCores.first;
    }
  }

  @override
  void dispose() {
    _nomeController.dispose();
    _iconeController.dispose();
    super.dispose();
  }

  /// Confere se já existe categoria com o mesmo nome e, se existir, pergunta.
  /// Devolve false quando é pra voltar ao formulário sem salvar.
  Future<bool> _podeSalvar(Categoria categoria) async {
    final existente = widget.existente;
    if (existente != null && mesmoTexto(existente.nome, categoria.nome)) {
      return true;
    }

    final repetidas = await _categoriaService.repetidas(categoria);
    if (!mounted) return false;
    if (repetidas.isEmpty) return true;

    return confirmarRepetido(
      context,
      titulo: 'Já existe categoria com esse nome',
      existentes: [for (final c in repetidas) '${c.icone}  ${c.nome}'],
    );
  }

  Future<void> _salvar() async {
    if (_salvando) return; // toque duplo no Salvar
    if (!_formKey.currentState!.validate()) return;

    final existente = widget.existente;
    final icone = _iconeController.text.trim();

    final categoria = existente == null
        ? Categoria(
            id: _categoriaService.gerarId(),
            nome: _nomeController.text.trim(),
            tipo: widget.tipo,
            cor: _cor,
            icone: icone.isEmpty ? '📌' : icone,
            ordem: ordemParaNovaCategoria(DateTime.now()),
          )
        : existente.copyWith(
            nome: _nomeController.text.trim(),
            cor: _cor,
            icone: icone.isEmpty ? '📌' : icone,
          );

    setState(() => _salvando = true);
    try {
      if (!await _podeSalvar(categoria)) return;

      if (existente == null) {
        await _categoriaService.criarCategoria(categoria);
      } else {
        await _categoriaService.atualizarCategoria(categoria);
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

  Color _corDoHex(String hex) {
    final valor = int.parse(hex.replaceFirst('#', 'FF'), radix: 16);
    return Color(valor);
  }

  @override
  Widget build(BuildContext context) {
    final ehEdicao = widget.existente != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(ehEdicao ? 'Editar categoria' : 'Nova categoria'),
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
                border: OutlineInputBorder(),
              ),
              inputFormatters: [UpperCaseTextFormatter()],
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Informe um nome' : null,
            ),
            SizedBox(height: 16),
            TextFormField(
              controller: _iconeController,
              decoration: InputDecoration(
                labelText: 'Ícone (emoji)',
                hintText: '📌',
                border: OutlineInputBorder(),
              ),
            ),
            SizedBox(height: 16),
            Text('Cor', style: TextStyle(fontWeight: FontWeight.bold)),
            SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: _paletaCores.map((hex) {
                final selecionada = hex == _cor;
                return GestureDetector(
                  onTap: () => setState(() => _cor = hex),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: _corDoHex(hex),
                      shape: BoxShape.circle,
                      border: selecionada
                          ? Border.all(color: Colors.black, width: 3)
                          : null,
                    ),
                  ),
                );
              }).toList(),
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
