import 'dart:io';

import 'package:firebase_core/firebase_core.dart';

/// The Gavel's two apps in The Arena's Firebase project (the-arena-dtd), used
/// only for push notifications. One project for both apps, so the server
/// sends to either with the same key. These identify the app to Firebase;
/// they are meant to ship in it and are not secrets.
const _android = FirebaseOptions(
  apiKey: 'AIzaSyAncGMjkzf5bcmOW9qhjiqwPJeskddhnVk',
  appId: '1:1060152155160:android:1cc8b86dfa40ba00e3f76d',
  messagingSenderId: '1060152155160',
  projectId: 'the-arena-dtd',
  storageBucket: 'the-arena-dtd.firebasestorage.app',
);

/// The iPhone app (bundle live.thegavel.gavel).
const _ios = FirebaseOptions(
  apiKey: 'AIzaSyCMI1cDgo4l4Uz1Ho5coWAW2_ux-0cJ1Es',
  appId: '1:1060152155160:ios:c31bc69871051f90e3f76d',
  messagingSenderId: '1060152155160',
  projectId: 'the-arena-dtd',
  storageBucket: 'the-arena-dtd.firebasestorage.app',
  iosBundleId: 'live.thegavel.gavel',
);

/// This phone's Firebase settings, or null where push isn't set up.
FirebaseOptions? get firebaseOptions => Platform.isAndroid ? _android : (Platform.isIOS ? _ios : null);
