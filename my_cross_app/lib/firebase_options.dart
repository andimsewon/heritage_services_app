// lib/firebase_options.dart
//
// Firebase ?„ë¡œ?íŠ¸ ?˜ë™ ?°ê²°???¤ì •
// ê°??Œë«??Android / iOS / Web) ë³?FirebaseOptions ?•ì˜
// ì½˜ì†”?ì„œ ë°œê¸‰ë°›ì? ??ID/App ID ê°’ìœ¼ë¡?êµì²´?´ì•¼ ?•ìƒ ?™ì‘??

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  // ?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€
  // Web
  // Firebase Console ??Web ????SDK ?¤ì •???ˆëŠ” ê°’ìœ¼ë¡?êµì²´
  // ?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€
  static const FirebaseOptions web = FirebaseOptions(
    apiKey: "<set-via-local-config>",
    authDomain: "heritageservices-23a6c.firebaseapp.com",
    projectId: "heritageservices-23a6c",
    storageBucket: "heritageservices-23a6c.firebasestorage.app", // ???¹ìš© ?¬ë°”ë¥?storageBucket
    messagingSenderId: "661570902154",
    appId: "1:661570902154:web:17d16562436aa476da3573",
    measurementId: "G-4RG8QBWDPG",
  );

  // ?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€
  // Android
  // Firebase Console ??Android ????google-services.json ?´ë? ê°?
  // ?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€?€
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: "<set-via-local-config>",
    appId: "1:661570902154:android:c8ebfca9b4b6c1deda3573",
    messagingSenderId: "661570902154",
    projectId: "heritageservices-23a6c",
    storageBucket: "heritageservices-23a6c.appspot.com", // ???˜ì •??
  );
}

