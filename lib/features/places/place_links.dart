// Checks for the optional links on a place. firestore.rules repeats the
// same checks, so a link that passes here is also accepted by Firestore.

const mapsUrlError =
    'Use a Google Maps link (google.com/maps or maps.app.goo.gl).';
const photoUrlError = 'Photo link must start with https://';

/// The link as a Uri when it is an https Google Maps link, else null.
/// Accepted: https://www.google.com/maps/..., https://google.com/maps/...
/// and short links https://maps.app.goo.gl/...
Uri? googleMapsUri(String? raw) {
  final text = raw?.trim() ?? '';
  if (text.isEmpty || text.contains(RegExp(r'\s'))) return null;
  final uri = Uri.tryParse(text);
  if (uri == null || uri.scheme != 'https' || uri.userInfo.isNotEmpty) {
    return null;
  }
  final isGoogleMaps =
      (uri.host == 'google.com' || uri.host == 'www.google.com') &&
      uri.path.startsWith('/maps');
  final isShortLink = uri.host == 'maps.app.goo.gl' && uri.path.length > 1;
  return isGoogleMaps || isShortLink ? uri : null;
}

/// Form validator: empty is fine, otherwise it must be a Google Maps link.
String? validateMapsUrl(String? raw) {
  if ((raw ?? '').trim().isEmpty) return null;
  return googleMapsUri(raw) == null ? mapsUrlError : null;
}

/// Form validator: empty is fine, otherwise an https link with a host.
String? validatePhotoUrl(String? raw) {
  final text = raw?.trim() ?? '';
  if (text.isEmpty) return null;
  final uri = Uri.tryParse(text);
  final ok =
      text.startsWith('https://') &&
      !text.contains(RegExp(r'\s')) &&
      uri != null &&
      uri.host.contains('.');
  return ok ? null : photoUrlError;
}
