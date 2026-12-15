import 'package:flutter/material.dart';
import '../auth/widgets/aviso_visitante.dart';
import '../caixinhas/screens/caixinhas_screen.dart';
import '../dashboard/screens/dashboard_screen.dart';
import '../financeiro/models/lancamento.dart';
import '../financeiro/screens/categorias_screen.dart';
import '../recorrentes/screens/lancamentos_fixos_screen.dart';

/// Casca de navegação do app, mostrada depois do login. Em telas largas
/// (desktop) usa um menu lateral fixo (NavigationRail), parecido com o
/// das Configurações do Windows; em telas estreitas (celular) usa uma
/// barra de navegação inferior, pra caber os mesmos destinos sem
/// depender de um menu escondido.
class AppShell extends StatefulWidget {
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static const _larguraTelaLarga = 700.0;

  int _indice = 0;

  static const _destinos = [
    (icone: Icons.dashboard_outlined, selecionado: Icons.dashboard, rotulo: 'Painel'),
    (icone: Icons.arrow_upward, selecionado: Icons.arrow_upward, rotulo: 'Despesas Fixas'),
    (icone: Icons.arrow_downward, selecionado: Icons.arrow_downward, rotulo: 'Receitas Fixas'),
    (icone: Icons.category_outlined, selecionado: Icons.category, rotulo: 'Categorias'),
    (icone: Icons.savings_outlined, selecionado: Icons.savings, rotulo: 'Caixinhas'),
  ];

  Widget _telaAtual() {
    switch (_indice) {
      case 1:
        return LancamentosFixosScreen(tipo: TipoLancamento.despesa);
      case 2:
        return LancamentosFixosScreen(tipo: TipoLancamento.receita);
      case 3:
        return CategoriasScreen();
      case 4:
        return CaixinhasScreen();
      case 0:
      default:
        return DashboardScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final larguraTela = MediaQuery.sizeOf(context).width;
    final telaLarga = larguraTela >= _larguraTelaLarga;

    // Cada tela (Painel, Despesas Fixas...) já é um Scaffold completo, com
    // sua própria AppBar/FAB; o shell só decide o que aparece ao redor.
    if (telaLarga) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: _indice,
              onDestinationSelected: (i) => setState(() => _indice = i),
              labelType: NavigationRailLabelType.all,
              leading: Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Icon(Icons.account_balance_wallet,
                    color: Colors.blueAccent, size: 32),
              ),
              destinations: _destinos
                  .map((d) => NavigationRailDestination(
                        icon: Icon(d.icone),
                        selectedIcon: Icon(d.selecionado),
                        label: Text(d.rotulo),
                      ))
                  .toList(),
            ),
            VerticalDivider(width: 1),
            Expanded(child: AvisoVisitante(child: _telaAtual())),
          ],
        ),
      );
    }

    return Scaffold(
      body: AvisoVisitante(child: _telaAtual()),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _indice,
        onDestinationSelected: (i) => setState(() => _indice = i),
        destinations: _destinos
            .map((d) => NavigationDestination(
                  icon: Icon(d.icone),
                  selectedIcon: Icon(d.selecionado),
                  label: d.rotulo,
                ))
            .toList(),
      ),
    );
  }
}
