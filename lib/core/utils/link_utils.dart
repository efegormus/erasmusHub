/// Turns what a student typed into a web address the phone can open, or null
/// when it is not a plain http(s) link ("linkedin.com/in/ada" becomes
/// https://linkedin.com/in/ada, "javascript:..." or free text become null).
Uri? webUri(String raw) {
  final text = raw.trim();
  if (text.isEmpty || text.contains(RegExp(r'\s'))) return null;
  final uri = Uri.tryParse(text.contains('://') ? text : 'https://$text');
  if (uri == null) return null;
  if (uri.scheme != 'http' && uri.scheme != 'https') return null;
  if (uri.userInfo.isNotEmpty || !uri.host.contains('.')) return null;
  return uri;
}

/// Instagram profile link from "@name", "name" or a full instagram.com
/// address; null when the text cannot be an Instagram account.
Uri? instagramUri(String raw) {
  var text = raw.trim();
  if (text.startsWith('@')) text = text.substring(1);
  if (RegExp(r'^[A-Za-z0-9._]{1,30}$').hasMatch(text)) {
    return Uri.https('www.instagram.com', '/$text');
  }
  final uri = webUri(text);
  if (uri != null &&
      (uri.host == 'instagram.com' || uri.host.endsWith('.instagram.com'))) {
    return uri;
  }
  return null;
}

/// The Instagram username without the leading @ ("@ada" and "ada" both give
/// "ada"). The app shows the @ itself, so students only type the name.
String instagramHandle(String raw) {
  final text = raw.trim();
  return text.startsWith('@') ? text.substring(1).trim() : text;
}

/// Null when [raw] is empty or a valid Instagram username, else a message.
String? validateInstagramHandle(String? raw) {
  final handle = instagramHandle(raw ?? '');
  if (handle.isEmpty) return null;
  return RegExp(r'^[A-Za-z0-9._]{1,30}$').hasMatch(handle)
      ? null
      : 'Use only letters, numbers, dots and underscores.';
}

final _linkedinInPath = RegExp(
  r'linkedin\.com/in/([^/?#\s]+)',
  caseSensitive: false,
);
final _linkedinHandle = RegExp(r'^[A-Za-z0-9-]{3,100}$');

/// The LinkedIn username ("onur-utku-batmaz") from a username or from a full
/// linkedin.com/in/... address. The app shows "linkedin.com/in/" itself, so
/// students only type the name.
String linkedinHandle(String raw) {
  final text = raw.trim();
  final match = _linkedinInPath.firstMatch(text);
  return match == null ? text : match.group(1)!;
}

/// Null when [raw] is empty or a valid LinkedIn username, else a message.
String? validateLinkedinHandle(String? raw) {
  final handle = linkedinHandle(raw ?? '');
  if (handle.isEmpty) return null;
  return _linkedinHandle.hasMatch(handle)
      ? null
      : 'Use 3 or more letters, numbers or hyphens.';
}

/// LinkedIn profile link from a username or a full address; null when the text
/// cannot be opened as a web link.
Uri? linkedinUri(String raw) {
  final handle = linkedinHandle(raw);
  if (_linkedinHandle.hasMatch(handle)) {
    return Uri.https('www.linkedin.com', '/in/$handle');
  }
  return webUri(raw);
}

/// Optional phone number that must start with the country code ("+90 555 111
/// 22 33"). Spaces, dashes and brackets are allowed; 8 to 15 digits in total.
String? validatePhoneNumber(String? raw) {
  final text = raw?.trim() ?? '';
  if (text.isEmpty) return null;
  if (!text.startsWith('+')) {
    return 'Include the country code, e.g. +90 555 111 22 33.';
  }
  final digits = text.replaceAll(RegExp(r'\D'), '');
  if (!RegExp(r'^\+[0-9 ()-]+$').hasMatch(text) ||
      digits.startsWith('0') ||
      digits.length < 8 ||
      digits.length > 15) {
    return 'Enter a valid number with its country code.';
  }
  return null;
}
