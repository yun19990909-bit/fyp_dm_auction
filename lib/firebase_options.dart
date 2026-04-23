import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'dart:io' show Platform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    return android;
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyARY2ngwb8frl4L1ipsAgY5p1Lmf0Of7uY',
    appId: '1:352794756821:android:273b8a36502f665f75445c',
    messagingSenderId: '352794756821',
    projectId: 'fyp-auction-project',
    storageBucket: 'fyp-auction-project.firebasestorage.app',
  );
}
