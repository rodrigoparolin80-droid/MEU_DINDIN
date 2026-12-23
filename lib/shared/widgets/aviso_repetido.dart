import 'package:flutter/material.dart';

/// Quantos registros o aviso lista antes de resumir em "e mais N".
const _maximoNaLista = 3;

/// Avisa que já existe registro igual e pergunta se é pra salvar mesmo assim.
/// Só avisa, não proíbe: duas compras iguais no mesmo dia podem ser reais.
///
/// [existentes] são os textos dos registros encontrados. Devolve true só se a
/// pessoa confirmou; fechar o aviso conta como "Voltar".
Future<bool> confirmarRepetido(
  BuildContext context, {
  required String titulo,
  required List<String> existentes,
  String? dica,
}) async {
  final sobra = existentes.length - _maximoNaLista;

  final confirmou = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(titulo),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final texto in existentes.take(_maximoNaLista))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  texto,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            if (sobra > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text('e mais $sobra'),
              ),
            const Text('Quer salvar mesmo assim?'),
            if (dica != null) ...[
              const SizedBox(height: 8),
              Text(
                dica,
                style: const TextStyle(color: Colors.grey, fontSize: 13),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Voltar'),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: const Text('Salvar mesmo assim'),
        ),
      ],
    ),
  );

  return confirmou == true;
}
