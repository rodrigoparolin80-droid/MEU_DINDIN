// Regras que dizem quando um lançamento é repetido. Ficam fora do service pra
// rodar nos testes sem Supabase. Quem busca no banco é
// LancamentoService.repetidos.
import 'package:intl/intl.dart';
import '../shared/utils/texto.dart';
import 'models/lancamento.dart';

bool _mesmoMes(DateTime a, DateTime b) => a.year == b.year && a.month == b.month;

bool _mesmoDia(DateTime a, DateTime b) => _mesmoMes(a, b) && a.day == b.day;

/// Compara em centavos, que é como o banco guarda (numeric(14,2)).
bool _mesmoValor(double a, double b) => (a * 100).round() == (b * 100).round();

/// Se [novo] parece ser o mesmo lançamento que [existente].
///
/// - Lançamento comum: mesmo tipo e mesmo valor, no mesmo dia (a descrição não
///   conta, porque cada pessoa do grupo escreve do seu jeito) ou com a mesma
///   descrição em qualquer dia do mês.
/// - Conta fixa: é uma por mês. Repete se a mesma conta (ou outro lançamento
///   com o mesmo nome) já está no mês, com qualquer valor e dia.
/// - Aporte/resgate só se compara com movimento da mesma caixinha, no mesmo dia
///   (guardar o mesmo valor toda semana é normal).
///
/// [contaFixa] é pra conferir o lançamento de um cadastro fixo que ainda não
/// foi gravado e, por isso, não tem [Lancamento.fixoId].
bool ehRepetido(
  Lancamento novo,
  Lancamento existente, {
  bool contaFixa = false,
}) {
  if (novo.id.isNotEmpty && novo.id == existente.id) return false; // edição
  if (novo.tipo != existente.tipo) return false;
  if (novo.caixinhaId != existente.caixinhaId) return false;
  if (!_mesmoMes(novo.data, existente.data)) return false;

  final novoFixo = contaFixa || novo.fixoId != null;
  final existenteFixo = existente.fixoId != null;

  if (novoFixo || existenteFixo) {
    if (novo.fixoId != null && novo.fixoId == existente.fixoId) return true;
    if (mesmoTexto(novo.descricao, existente.descricao)) return true;
    // Duas contas fixas diferentes podem ter o mesmo valor e vencimento.
    if (novoFixo && existenteFixo) return false;
  }

  if (!_mesmoValor(novo.valor, existente.valor)) return false;
  if (_mesmoDia(novo.data, existente.data)) return true;
  return novo.caixinhaId == null &&
      mesmoTexto(novo.descricao, existente.descricao);
}

/// Se a edição mexeu em algo que conta pra repetição. Trocar só a categoria de
/// um lançamento não pergunta de novo o que a pessoa já confirmou.
bool mudouParaRepeticao(Lancamento antes, Lancamento depois) =>
    antes.tipo != depois.tipo ||
    !_mesmoDia(antes.data, depois.data) ||
    !_mesmoValor(antes.valor, depois.valor) ||
    !mesmoTexto(antes.descricao, depois.descricao);

/// Texto do lançamento no aviso de repetido. [usuarioAtual] serve pra dizer
/// quando foi outra pessoa do grupo que lançou.
String descreverLancamento(Lancamento l, {String? usuarioAtual}) {
  final valor = NumberFormat.currency(
    locale: 'pt_BR',
    symbol: 'R\$ ',
    decimalDigits: 2,
  ).format(l.valor);
  final deOutraPessoa = usuarioAtual != null &&
      l.usuarioId != null &&
      l.usuarioId != usuarioAtual;

  return '${l.descricao} · $valor · ${DateFormat('dd/MM').format(l.data)}'
      '${deOutraPessoa ? ' · lançado por outra pessoa do grupo' : ''}';
}
