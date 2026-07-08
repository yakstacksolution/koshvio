import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with your Firebase apps.
///
/// Values mirror android/app/google-services.json and
/// ios/Runner/GoogleService-Info.plist. macOS reuses the iOS app
/// registration (same bundle id: com.np.koshvio).
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      throw UnsupportedError(
        'DefaultFirebaseOptions have not been configured for web.',
      );
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDNWYEnJsXg77LcETizUDGhZ8ZR9UnLDFo',
    appId: '1:624785389386:android:68e16ef83924a1590d33b3',
    messagingSenderId: '624785389386',
    projectId: 'koshvio',
    storageBucket: 'koshvio.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDX6dOredGNIN0TABcjqYRbJwzdqcscyrk',
    appId: '1:624785389386:ios:9238bd78caf3cddb0d33b3',
    messagingSenderId: '624785389386',
    projectId: 'koshvio',
    storageBucket: 'koshvio.firebasestorage.app',
    iosClientId:
        '624785389386-57u5bta4f12ahg12lqtek92d1ml9ven5.apps.googleusercontent.com',
    iosBundleId: 'com.np.koshvio',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyDX6dOredGNIN0TABcjqYRbJwzdqcscyrk',
    appId: '1:624785389386:ios:9238bd78caf3cddb0d33b3',
    messagingSenderId: '624785389386',
    projectId: 'koshvio',
    storageBucket: 'koshvio.firebasestorage.app',
    iosClientId:
        '624785389386-57u5bta4f12ahg12lqtek92d1ml9ven5.apps.googleusercontent.com',
    iosBundleId: 'com.np.koshvio',
  );
}
