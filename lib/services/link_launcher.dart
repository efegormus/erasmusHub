import 'package:url_launcher/url_launcher.dart';

/// Opens a web link outside the app. A seam so tests never leave the app.
abstract class LinkLauncher {
  /// True when the link was handed to a browser or another app.
  Future<bool> open(Uri uri);
}

class UrlLauncherLinkLauncher implements LinkLauncher {
  const UrlLauncherLinkLauncher();

  @override
  Future<bool> open(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);
}
