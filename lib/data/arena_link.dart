import 'dart:io';

import 'package:url_launcher/url_launcher.dart';

import '../config.dart';

/// Opens The Arena on this phone: at an invitation (which The Arena accepts,
/// taking the seat only once it is open here) or at a room. Without The Arena
/// installed (or an older one that doesn't know these links), its store page.
/// True if The Arena itself opened.
Future<bool> openArena({String? invite, String? room}) async {
  final link = invite != null ? 'thearenadtd://invite/$invite' : (room != null ? 'thearenadtd://room/$room' : null);
  if (link != null) {
    try {
      if (await launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication)) return true;
    } catch (_) {
      // Not installed: the store below.
    }
  }
  await launchUrl(
    Uri.parse(Platform.isIOS ? arenaAppStoreUrl : arenaPlayStoreUrl),
    mode: LaunchMode.externalApplication,
  );
  return false;
}
