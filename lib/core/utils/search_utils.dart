/// Normaliza texto para búsquedas sin distinguir mayúsculas ni tildes.
///
/// Conserva la `ñ` como carácter propio del español, pero elimina tildes y
/// diéresis (`áéíóúü` → `aeiouu`) para que `riñon` coincida con `riñón`.
String normalizeForSearch(String input) {
  final lower = input.toLowerCase();
  final buf = StringBuffer();
  for (var i = 0; i < lower.length; i++) {
    final ch = lower[i];
    buf.write(switch (ch) {
      'á' || 'à' || 'ä' || 'â' => 'a',
      'é' || 'è' || 'ë' || 'ê' => 'e',
      'í' || 'ì' || 'ï' || 'î' => 'i',
      'ó' || 'ò' || 'ö' || 'ô' => 'o',
      'ú' || 'ù' || 'ü' || 'û' => 'u',
      _ => ch,
    });
  }
  return buf.toString();
}

/// Comprueba si [haystack] contiene [needle] ignorando mayúsculas y tildes.
bool containsNormalized(String haystack, String needle) {
  final q = normalizeForSearch(needle.trim());
  if (q.isEmpty) return true;
  return normalizeForSearch(haystack).contains(q);
}
