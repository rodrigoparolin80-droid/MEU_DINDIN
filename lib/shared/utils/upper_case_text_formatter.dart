import 'package:flutter/services.dart';

/// Converte o texto digitado pra caixa alta em tempo real. Usado nos
/// campos de texto livre (nome, descrição...) dos formulários de
/// cadastro, pra manter tudo padronizado.
class UpperCaseTextFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    return newValue.copyWith(
      text: newValue.text.toUpperCase(),
      selection: newValue.selection,
    );
  }
}
