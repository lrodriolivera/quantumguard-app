package io.postcuantica.quantumguard

import io.flutter.embedding.android.FlutterFragmentActivity

// FlutterFragmentActivity (not FlutterActivity) is required by local_auth,
// which hosts the biometric prompt in a Fragment.
class MainActivity : FlutterFragmentActivity()
