// Testes do aviso de lançamento repetido (rodam sem Supabase e sem internet).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:meu_dindin/financeiro/models/lancamento.dart';
import 'package:meu_dindin/financeiro/repetidos.dart';
import 'package:meu_dindin/shared/utils/texto.dart';
import 'package:meu_dindin/shared/widgets/aviso_repetido.dart';

Lancamento _lancamento({
  String id = '',
  DateTime? data,
  double valor = 50,
  TipoLancamento tipo = TipoLancamento.despesa,
  String descricao = 'MERCADO',
  String categoriaId = 'alimentacao',
  String? caixinhaId,
  String? fixoId,
  String? usuarioId,
}) {
  return Lancamento(
    id: id,
    data: data ?? DateTime(2026, 12, 10, 9),
    categoriaId: categoriaId,
    valor: valor,
    tipo: tipo,
    descricao: descricao,
    criadoEm: DateTime(2026, 12, 10, 9),
    caixinhaId: caixinhaId,
    fixoId: fixoId,
    usuarioId: usuarioId,
  );
}

void main() {
  group('normalizarTexto', () {
    test('ignora maiúscula, acento e espaço sobrando', () {
      expect(mesmoTexto('ÁGUA', 'agua'), isTrue);
      expect(mesmoTexto('  CONTA   DE LUZ ', 'Conta de luz'), isTrue);
      expect(mesmoTexto('LUZ', 'ÁGUA'), isFalse);
    });
  });

  group('ehRepetido: lançamento comum', () {
    final existente = _lancamento(id: 'a');

    test('mesmo tipo, valor e dia repete, com outra hora e outra descrição',
        () {
      final novo = _lancamento(
        data: DateTime(2026, 12, 10, 21, 30),
        descricao: 'SUPERMERCADO',
        categoriaId: 'compras',
      );
      expect(ehRepetido(novo, existente), isTrue);
    });

    test('mesma descrição e valor repete em outro dia do mês', () {
      for (final tipo in TipoLancamento.values) {
        expect(
          ehRepetido(
            _lancamento(
              data: DateTime(2026, 12, 23),
              descricao: 'Mercado',
              tipo: tipo,
            ),
            _lancamento(id: 'a', tipo: tipo),
          ),
          isTrue,
        );
      }
    });

    test('em outro dia, com outra descrição ou em outro mês, não repete', () {
      expect(
        ehRepetido(
          _lancamento(data: DateTime(2026, 12, 11), descricao: 'PADARIA'),
          existente,
        ),
        isFalse,
      );
      expect(
        ehRepetido(_lancamento(data: DateTime(2027, 1, 10)), existente),
        isFalse,
      );
    });

    test('outro valor ou outro tipo não repete', () {
      expect(ehRepetido(_lancamento(valor: 50.01), existente), isFalse);
      expect(
        ehRepetido(_lancamento(tipo: TipoLancamento.receita), existente),
        isFalse,
      );
    });

    test('compara o valor em centavos', () {
      expect(
        ehRepetido(
          _lancamento(valor: 0.1 + 0.2),
          _lancamento(id: 'a', valor: 0.3),
        ),
        isTrue,
      );
    });

    test('na edição, não acusa o próprio lançamento', () {
      expect(ehRepetido(_lancamento(id: 'a'), existente), isFalse);
      expect(ehRepetido(_lancamento(id: 'b'), existente), isTrue);
    });
  });

  group('ehRepetido: conta fixa', () {
    final internet = _lancamento(
      id: 'a',
      descricao: 'INTERNET',
      valor: 99.9,
      fixoId: 'f1',
    );

    test('a mesma conta no mesmo mês repete, mesmo com outro valor e dia', () {
      final novo = _lancamento(
        data: DateTime(2026, 12, 20),
        descricao: 'INTERNET FIBRA',
        valor: 120,
        fixoId: 'f1',
      );
      expect(ehRepetido(novo, internet), isTrue);
    });

    test('a mesma conta no mês seguinte não repete', () {
      final novo = _lancamento(
        data: DateTime(2027, 1, 10),
        descricao: 'INTERNET',
        valor: 99.9,
        fixoId: 'f1',
      );
      expect(ehRepetido(novo, internet), isFalse);
    });

    test('digitada na mão com o mesmo nome repete, nos dois sentidos', () {
      final naMao = _lancamento(
        id: 'b',
        data: DateTime(2026, 12, 15),
        descricao: 'Internet',
        valor: 100,
      );
      expect(ehRepetido(naMao, internet), isTrue);
      expect(ehRepetido(internet, naMao), isTrue);
    });

    test('duas contas fixas diferentes de mesmo valor e dia não repetem', () {
      final streaming = _lancamento(
        descricao: 'STREAMING',
        valor: 99.9,
        fixoId: 'f2',
      );
      expect(ehRepetido(streaming, internet), isFalse);
    });

    test('contaFixa confere o cadastro que ainda não tem id', () {
      final naMao = _lancamento(
        id: 'b',
        data: DateTime(2026, 12, 2),
        descricao: 'ÁGUA',
        valor: 80,
      );
      final doCadastro = _lancamento(
        data: DateTime(2026, 12, 10),
        descricao: 'AGUA',
        valor: 85,
      );
      expect(ehRepetido(doCadastro, naMao), isFalse);
      expect(ehRepetido(doCadastro, naMao, contaFixa: true), isTrue);
    });
  });

  test('ehRepetido: aporte só repete na mesma caixinha', () {
    final aporte = _lancamento(id: 'a', caixinhaId: 'viagem');
    expect(ehRepetido(_lancamento(caixinhaId: 'viagem'), aporte), isTrue);
    expect(ehRepetido(_lancamento(caixinhaId: 'casa'), aporte), isFalse);
    expect(ehRepetido(_lancamento(), aporte), isFalse);
    // guardar o mesmo valor em outro dia é normal
    expect(
      ehRepetido(
        _lancamento(caixinhaId: 'viagem', data: DateTime(2026, 12, 17)),
        aporte,
      ),
      isFalse,
    );
  });

  test('mudouParaRepeticao: trocar só a categoria não conta', () {
    final antes = _lancamento(id: 'a');
    expect(
      mudouParaRepeticao(antes, antes.copyWith(categoriaId: 'lazer')),
      isFalse,
    );
    expect(mudouParaRepeticao(antes, antes.copyWith(valor: 60)), isTrue);
    expect(
      mudouParaRepeticao(antes, antes.copyWith(data: DateTime(2026, 12, 9))),
      isTrue,
    );
  });

  test('descreverLancamento diz quando foi outra pessoa do grupo', () {
    final l = _lancamento(id: 'a', usuarioId: 'ana');
    expect(
      descreverLancamento(l, usuarioAtual: 'rui'),
      contains('outra pessoa do grupo'),
    );
    expect(
      descreverLancamento(l, usuarioAtual: 'ana'),
      isNot(contains('outra pessoa')),
    );
    expect(descreverLancamento(l), contains('MERCADO'));
  });

  group('confirmarRepetido', () {
    Future<List<bool>> abrirAviso(
      WidgetTester tester, {
      List<String> existentes = const ['MERCADO'],
    }) async {
      final respostas = <bool>[];
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => respostas.add(await confirmarRepetido(
              context,
              titulo: 'Parece que já foi lançado',
              existentes: existentes,
            )),
            child: const Text('abrir'),
          ),
        ),
      ));
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      return respostas;
    }

    testWidgets('"Salvar mesmo assim" confirma', (tester) async {
      final respostas = await abrirAviso(tester);
      expect(find.text('MERCADO'), findsOneWidget);
      await tester.tap(find.text('Salvar mesmo assim'));
      await tester.pumpAndSettle();
      expect(respostas, [true]);
    });

    testWidgets('"Voltar" não confirma', (tester) async {
      final respostas = await abrirAviso(tester);
      await tester.tap(find.text('Voltar'));
      await tester.pumpAndSettle();
      expect(respostas, [false]);
    });

    testWidgets('fechar tocando fora não confirma', (tester) async {
      final respostas = await abrirAviso(tester);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(respostas, [false]);
    });

    testWidgets('lista no máximo três e resume o resto', (tester) async {
      await abrirAviso(tester, existentes: ['A', 'B', 'C', 'D', 'E']);
      expect(find.text('C'), findsOneWidget);
      expect(find.text('D'), findsNothing);
      expect(find.text('e mais 2'), findsOneWidget);
    });
  });
}
