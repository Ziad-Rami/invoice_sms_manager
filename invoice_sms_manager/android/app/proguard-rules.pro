# Keep telephony plugin's SmsManager-reflection entry points intact under
# minification/shrinking (release builds set minifyEnabled true above).
-keep class com.shounakmulay.telephony.** { *; }
-keep class io.flutter.plugins.** { *; }
