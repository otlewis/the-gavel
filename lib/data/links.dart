import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';

/// Links that open The Gavel at a tab, from The Arena:
///   thegavel://people   People (sign up to moderate or judge)
///   thegavel://new      New debate (schedule one)
/// A link that arrives before sign-in waits here until the tabs show.
class Links {
  Links._();
  static final instance = Links._();

  /// The tab a link asked for (an index into HomeShell's tabs), until taken.
  final tab = ValueNotifier<int?>(null);

  var _started = false;

  void start() {
    if (_started) return;
    _started = true;
    final links = AppLinks();
    links.getInitialLink().then(_take).catchError((_) {});
    links.uriLinkStream.listen(_take, onError: (_) {});
  }

  void _take(Uri? uri) {
    final t = tabFor(uri);
    if (t != null) tab.value = t;
  }
}

/// The tab [uri] asks for: People is 2, New debate is 3.
int? tabFor(Uri? uri) {
  if (uri == null || uri.scheme != 'thegavel') return null;
  return switch (uri.host) {
    'people' => 2,
    'new' => 3,
    _ => null,
  };
}
