// Conversões entre o que o Postgres devolve/aceita e os tipos do Dart.

/// Coluna `date` ('yyyy-MM-dd'). Use para datas sem hora (ex.: prazo da caixinha).
String dataParaBanco(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Coluna `timestamptz`. Sempre em UTC; o banco guarda o instante exato.
String instanteParaBanco(DateTime d) => d.toUtc().toIso8601String();

/// Lê `timestamptz` ou `date` e devolve DateTime no horário local.
DateTime lerData(Object? valor) =>
    DateTime.tryParse(valor?.toString() ?? '')?.toLocal() ?? DateTime.now();

DateTime? lerDataOpcional(Object? valor) {
  if (valor == null) return null;
  return DateTime.tryParse(valor.toString())?.toLocal();
}

/// `numeric` pode chegar como número ou como texto, dependendo do caminho.
double lerNumero(Object? valor) {
  if (valor is num) return valor.toDouble();
  return double.tryParse(valor?.toString() ?? '') ?? 0;
}

double? lerNumeroOpcional(Object? valor) {
  if (valor == null) return null;
  return lerNumero(valor);
}
