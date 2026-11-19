# Flutter wrapper rules
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Flutter Play Core Split / Deferred Components (not used)
-dontwarn com.google.android.play.core.**

# Google ML Kit Text Recognition rules:
# Suppress warnings for optional language packs (Chinese, Devanagari, Japanese, Korean)
# that are referenced by the plugin wrapper but not packaged with the default Latin OCR engine.
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
