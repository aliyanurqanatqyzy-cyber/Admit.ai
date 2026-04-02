import 'dart:async';

import 'package:admitai/firebase_options.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';

bool get isFlutterWidgetTestEnvironment {
  return WidgetsBinding.instance.runtimeType.toString().contains(
    'TestWidgetsFlutterBinding',
  );
}

Future<FirebaseApp?> ensureFirebaseApp() async {
  if (isFlutterWidgetTestEnvironment) {
    return null;
  }
  try {
    if (Firebase.apps.isNotEmpty) {
      return Firebase.app();
    }
    return await _initializeFirebase()
        .then<FirebaseApp?>((app) => app)
        .timeout(const Duration(milliseconds: 800), onTimeout: () => null);
  } catch (_) {
    return null;
  }
}

Future<FirebaseApp?> _initializeFirebase() async {
  try {
    return await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (_) {
    try {
      return await Firebase.initializeApp();
    } catch (_) {
      return null;
    }
  }
}
