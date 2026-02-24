import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError('DefaultFirebaseOptions not configured for this platform.');
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'YOUR_FIREBASE_API_KEY_HERE',
    appId: '1:141289870600:android:8c006b169761b058dc88bd',
    messagingSenderId: '141289870600',
    projectId: 'healthguard-band',
    storageBucket: 'healthguard-band.firebasestorage.app',
    databaseURL: 'https://healthguard-band-default-rtdb.firebaseio.com',
  );
}
