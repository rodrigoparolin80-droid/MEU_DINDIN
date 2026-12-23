import 'package:flutter/material.dart';
import '../models/categoria.dart';
import '../services/categoria_service.dart';
import 'categoria_form_screen.dart';

/// Tela de cadastro das categorias de receita e despesa, usadas nos
/// lançamentos e nas receitas/despesas fixas. Acessada pelo menu de
/// navegação principal.
class CategoriasScreen extends StatefulWidget {
  @override
  State<CategoriasScreen> createState() => _CategoriasScreenState();
}

class _CategoriasScreenState extends State<CategoriasScreen>
    with SingleTickerProviderStateMixin {
  final _categoriaService = CategoriaService();
  late final _tabController = TabController(length: 2, vsync: this);

  TipoCategoria get _tipoAtual =>
      _tabController.index == 0 ? TipoCategoria.despesa : TipoCategoria.receita;

  Future<void> _abrirFormulario({Categoria? existente}) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CategoriaFormScreen(
          tipo: existente?.tipo ?? _tipoAtual,
          existente: existente,
        ),
      ),
    );
  }

  Future<void> _confirmarExclusao(Categoria categoria) async {
    final confirmou = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Excluir categoria'),
        content: Text(
          'Tem certeza que deseja excluir "${categoria.nome}"? Lançamentos '
          'já cadastrados com ela não serão apagados.',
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
      await _categoriaService.deletarCategoria(categoria.id);
      // Exclusões não chegam pelo Realtime com filtro: reabre o stream.
      if (mounted) setState(() {});
    }
  }

  Widget _lista(TipoCategoria tipo) {
    final stream = tipo == TipoCategoria.receita
        ? _categoriaService.categoriasReceitaStream()
        : _categoriaService.categoriasDespesaStream();

    return StreamBuilder<List<Categoria>>(
      stream: stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text('Erro: ${snapshot.error}'));
        }

        final categorias = snapshot.data ?? [];

        if (categorias.isEmpty) {
          return Center(
            child: Text(
              'Nenhuma categoria cadastrada',
              style: TextStyle(color: Colors.grey, fontSize: 16),
            ),
          );
        }

        return ListView.builder(
          padding: EdgeInsets.all(8),
          itemCount: categorias.length,
          itemBuilder: (context, i) {
            final categoria = categorias[i];
            return Card(
              margin: EdgeInsets.symmetric(vertical: 4, horizontal: 8),
              child: ListTile(
                leading: Text(
                  categoria.icone,
                  style: TextStyle(fontSize: 22),
                ),
                title: Text(categoria.nome),
                onTap: () => _abrirFormulario(existente: categoria),
                trailing: IconButton(
                  icon: Icon(Icons.delete_outline, color: Colors.grey),
                  tooltip: 'Excluir',
                  onPressed: () => _confirmarExclusao(categoria),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Categorias'),
        bottom: TabBar(
          controller: _tabController,
          onTap: (_) => setState(() {}),
          tabs: [
            Tab(text: 'Despesas'),
            Tab(text: 'Receitas'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _lista(TipoCategoria.despesa),
          _lista(TipoCategoria.receita),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _abrirFormulario(),
        child: Icon(Icons.add),
        backgroundColor: Colors.blueAccent,
      ),
    );
  }
}
