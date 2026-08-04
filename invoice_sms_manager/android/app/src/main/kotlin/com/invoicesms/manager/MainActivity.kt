package com.invoicesms.manager

import io.flutter.embedding.android.FlutterActivity

/**
 * Standard FlutterActivity. All SMS sending is handled by the `telephony`
 * plugin's own platform-channel + SmsManager integration, so no custom
 * MethodChannel code is needed here unless you extend native behavior
 * (e.g. a custom delivery-report BroadcastReceiver).
 */
class MainActivity : FlutterActivity()
