// Testes simples dos models (rodam sem Supabase e sem internet).
// O teste de contador que veio do `flutter create` foi removido: ele
// referenciava `MyApp`, que não existe.
import 'package:flutter_test/flutter_test.dart';
import 'package:meu_dindin/auth/validadores.dart';
import 'package:meu_dindin/caixinhas/models/caixinha.dart';
import 'package:meu_dindin/financeiro/models/categoria.dart';
import 'package:meu_dindin/financeiro/models/lancamento.dart';
import 'package:meu_dindin/grupos/models/grupo.dart';
import 'package:meu_dindin/recorrentes/models/lancamento_fixo.dart';

void main() {
  test('Lancamento.novo grava o valor sempre positivo', () {
    final l = Lancamento.novo(
      data: DateTime(2026, 11, 11),
      categoriaId: 'alimentacao',
      valor: -25.5,
      tipo: TipoLancamento.despesa,
      descricao: 'Mercado',
    );
    expect(l.valor, 25.5);
  });

  test('Lancamento: toMap -> fromMap preserva os dados', () {
    final original = Lancamento(
      id: 'abc',
      data: DateTime(2026, 11, 11, 14, 30),
      categoriaId: 'salario',
      valor: 1234.56,
      tipo: TipoLancamento.receita,
      descricao: 'Salário',
      tags: const ['a', 'b'],
      criadoEm: DateTime(2026, 11, 11, 15),
      caixinhaId: null,
    );

    final lido = Lancamento.fromMap({...original.toMap(), 'id': 'abc'});

    expect(lido.id, 'abc');
    expect(lido.data, original.data);
    expect(lido.categoriaId, 'salario');
    expect(lido.valor, 1234.56);
    expect(lido.tipo, TipoLancamento.receita);
    expect(lido.tags, ['a', 'b']);
    expect(lido.caixinhaId, isNull);
  });

  test('Categoria.fromMap lê uma linha do banco', () {
    final c = Categoria.fromMap({
      'id': 'aporte_caixinha',
      'nome': 'Caixinhas',
      'tipo': 'despesa',
      'cor': '#0EA5E9',
      'icone': '🐷',
      'ordem': 50,
    });
    expect(c.id, 'aporte_caixinha');
    expect(c.tipo, TipoCategoria.despesa);
    expect(c.ordem, 50);
  });

  test('ordemParaNovaCategoria cabe no integer e vem depois das padrão', () {
    final ordem = ordemParaNovaCategoria(DateTime(2026, 12, 23, 10));
    expect(ordem, lessThanOrEqualTo(2147483647));
    expect(ordem, greaterThan(99));
    expect(
      ordemParaNovaCategoria(DateTime(2026, 12, 23, 11)),
      greaterThan(ordem),
    );
  });

  test('Lancamento: fixo_id só vai no toMap quando existe', () {
    final avulso = Lancamento.novo(
      data: DateTime(2026, 11, 11),
      categoriaId: 'servicos',
      valor: 10,
      tipo: TipoLancamento.despesa,
      descricao: 'Avulso',
    );
    final deFixo = Lancamento.novo(
      data: DateTime(2026, 11, 11),
      categoriaId: 'servicos',
      valor: 10,
      tipo: TipoLancamento.despesa,
      descricao: 'ENERGIA',
      fixoId: 'fixo-1',
    );
    expect(avulso.toMap().containsKey('fixo_id'), isFalse);
    expect(deFixo.toMap()['fixo_id'], 'fixo-1');
    expect(Lancamento.fromMap({...deFixo.toMap(), 'id': 'x'}).fixoId, 'fixo-1');
  });

  test('LancamentoFixo: valor_variavel faz o caminho de ida e volta', () {
    final energia = LancamentoFixo.novo(
      nome: 'ENERGIA',
      categoriaId: 'habitacao',
      valor: 180,
      tipo: TipoLancamento.despesa,
      diaDoMes: 10,
      valorVariavel: true,
    );
    final lido = LancamentoFixo.fromMap({...energia.toMap(), 'id': 'f1'});
    expect(lido.valorVariavel, isTrue);
    expect(lido.copyWith(valorVariavel: false).valorVariavel, isFalse);
    // linha antiga, sem a coluna: assume valor fixo
    expect(
      LancamentoFixo.fromMap({'id': 'f2', 'nome': 'X'}).valorVariavel,
      isFalse,
    );
  });

  test('validarEmail aceita e-mails comuns e recusa os malformados', () {
    expect(validarEmail('ana@exemplo.com'), isNull);
    expect(validarEmail('  ana@exemplo.com  '), isNull);
    expect(validarEmail(''), isNotNull);
    expect(validarEmail(null), isNotNull);
    expect(validarEmail('ana@'), isNotNull);
    expect(validarEmail('ana exemplo@x.com'), isNotNull);
  });

  test('validarNovaSenha exige o tamanho mínimo', () {
    expect(validarNovaSenha('12345'), isNotNull);
    expect(validarNovaSenha(''), isNotNull);
    expect(validarNovaSenha(null), isNotNull);
    expect(validarNovaSenha('123456'), isNull);
  });

  test('Caixinha: percentual atingido e toMap não leva o saldo', () {
    final c = Caixinha(
      id: 'x',
      nome: 'Viagem',
      tipo: TipoCaixinha.viagem,
      valorAlvo: 1000,
      saldoAtual: 250,
      icone: '✈️',
      criadoEm: DateTime(2026, 11, 11),
    );
    expect(c.percentualAtingido, 0.25);
    expect(c.toMap().containsKey('saldo_atual'), isFalse);
  });

  test('Grupo.fromMap lê papel e quantidade de membros', () {
    final g = Grupo.fromMap({
      'id': 'g1',
      'nome': 'Família Silva',
      'pessoal': false,
      'papel': 'administrador',
      'qtd_membros': 3,
    });
    expect(g.ehAdministrador, isTrue);
    expect(g.qtdMembros, 3);
    expect(g.pessoal, isFalse);

    // Papel desconhecido nunca vira administrador
    final m = Grupo.fromMap({'id': 'g2', 'nome': 'X', 'papel': 'dono'});
    expect(m.papel, PapelGrupo.membro);
    expect(m.qtdMembros, 1);
  });

  test('MembroGrupo aceita visitante sem e-mail', () {
    final m = MembroGrupo.fromMap({
      'user_id': 'u1',
      'email': null,
      'papel': 'membro',
      'entrou_em': '2026-12-01T10:00:00Z',
    });
    expect(m.email, isNull);
    expect(m.ehAdministrador, isFalse);
  });

  test('CodigoConvite lê o código e a validade', () {
    final c = CodigoConvite.fromMap({
      'codigo': 'K7M2QX9P',
      'expira_em': '2026-12-22T10:00:00Z',
    });
    expect(c.codigo, 'K7M2QX9P');
    expect(c.expiraEm.toUtc().day, 22);
  });

  test('Lancamento guarda o grupo lido, mas não o envia no toMap', () {
    final l = Lancamento.fromMap({
      'id': 'l1',
      'grupo_id': 'g1',
      'data': '2026-12-01T10:00:00Z',
      'categoria_id': 'salario',
      'valor': 100,
      'tipo': 'receita',
      'criado_em': '2026-12-01T10:00:00Z',
    });
    expect(l.grupoId, 'g1');
    expect(l.copyWith(valor: 5).grupoId, 'g1');
    // quem grava o grupo é o service, com o grupo ativo
    expect(l.toMap().containsKey('grupo_id'), isFalse);
  });
}
