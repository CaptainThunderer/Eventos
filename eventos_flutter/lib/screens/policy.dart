String? invalidRegistration(
  String name,
  String username,
  String contact,
  String password,
  String confirmation,
) {
  if (name.trim().isEmpty || name.trim().length > 80) {
    return 'Enter a full name of up to 80 characters.';
  }
  if (!RegExp(
    r'^[a-z0-9][a-z0-9_.-]{2,31}$',
  ).hasMatch(username.trim().toLowerCase())) {
    return 'Use 3–32 letters, digits, dots, underscores or hyphens. Start with a letter or digit.';
  }
  if (contact.trim().isNotEmpty &&
      (contact.length > 254 ||
          !RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(contact.trim()))) {
    return 'Check your email address.';
  }
  if (password != confirmation) return 'The passwords must match.';
  if (password.runes.length < 12 || password.runes.length > 256) {
    return 'Use 12–256 characters. Spaces are welcome.';
  }
  final plain = password.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  if (password.trim().runes.toSet().length < 5 ||
      RegExp(r'^(.{1,6})\1+$').hasMatch(password) ||
      RegExp(
        r'^(password|p[4a]ssw[0o]rd|qwerty|letmein|welcome|admin|eventos|iloveyou|changeme|123456|abcdefgh|correcthorsebatterystaple)([0-9]*|qwerty|asdfgh|ijklmnopqrstuvwxyz)$',
      ).hasMatch(plain) ||
      plain == username.trim().toLowerCase()) {
    return 'Choose a less common passphrase without repeated patterns.';
  }
  return null;
}
