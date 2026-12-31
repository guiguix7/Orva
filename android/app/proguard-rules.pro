# Flutter loads GeneratedPluginRegistrant by reflection. R8 cannot see that
# reference and removes the class in release builds. Without it, Java plugins
# (including jni_flutter) are not registered, so Dart JNI calls crash before
# main() with "JNI is not initialized".
-keep class io.flutter.plugins.GeneratedPluginRegistrant { *; }
