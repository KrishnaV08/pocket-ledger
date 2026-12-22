/// "AIzaSy...k3Fz" -> "AIz••••k3Fz". Short keys are fully hidden.
String maskKey(String key) {
  final t = key.trim();
  if (t.length <= 8) return '••••';
  return '${t.substring(0, 3)}••••${t.substring(t.length - 4)}';
}