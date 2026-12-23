const _acentos = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a',
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e',
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i',
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o',
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u',
  'ç': 'c',
};

/// Texto pronto pra comparar: sem diferença de maiúscula, acento e espaço
/// sobrando ("  ÁGUA " e "agua" ficam iguais). Não serve pra mostrar na tela.
String normalizarTexto(String texto) => texto
    .toLowerCase()
    .split('')
    .map((letra) => _acentos[letra] ?? letra)
    .join()
    .trim()
    .replaceAll(RegExp(r'\s+'), ' ');

/// Se dois nomes são o mesmo, ignorando maiúscula, acento e espaço sobrando.
bool mesmoTexto(String a, String b) => normalizarTexto(a) == normalizarTexto(b);
