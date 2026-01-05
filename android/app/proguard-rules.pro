# ========================================
# ProGuard Rules - Mobile Nasiya Business
# ========================================

# ========================================
# FLUTTER CORE
# ========================================
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# Flutter plugin handlers
-keep class ** implements io.flutter.plugin.common.PluginRegistry$PluginRegistrantCallback { *; }
-keep class ** implements io.flutter.plugin.common.MethodChannel$MethodCallHandler { *; }
-keep class ** implements io.flutter.plugin.common.EventChannel$StreamHandler { *; }

# ========================================
# KOTLIN
# ========================================
-keep class kotlin.** { *; }
-keep class kotlin.Metadata { *; }
-dontwarn kotlin.**

# ========================================
# FIREBASE VA GOOGLE SERVICES
# ========================================
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**

# ========================================
# GOOGLE PLAY CORE
# ========================================
-keep class com.google.android.play.core.** { *; }
-dontwarn com.google.android.play.core.**
-dontwarn com.google.android.play.core.splitcompat.**
-dontwarn com.google.android.play.core.splitinstall.**
-dontwarn com.google.android.play.core.tasks.**

# ========================================
# NETWORKING (DIO/OKHTTP)
# ========================================
-keepattributes Signature
-keepattributes *Annotation*
-keepattributes Exceptions
-keep class okhttp3.** { *; }
-keep interface okhttp3.** { *; }
-keep class okio.** { *; }
-dontwarn okhttp3.**
-dontwarn okio.**

# View constructors
-keepclasseswithmembers class * {
    public <init>(android.content.Context, android.util.AttributeSet);
}

# Enum classes
-keepclassmembers enum * {
    public static **[] values();
    public static ** valueOf(java.lang.String);
}

# ========================================
# PARCELABLE
# ========================================
-keep class * implements android.os.Parcelable {
    public static final android.os.Parcelable$Creator *;
}

# ========================================
# REFLECTION VA NATIVE
# ========================================
-keepattributes InnerClasses
-keepattributes EnclosingMethod
-keepattributes SourceFile,LineNumberTable
-keepattributes Signature
-keepattributes Exceptions

-keepclasseswithmembers class * {
    native <methods>;
}

# ========================================
# LOGGING O'CHIRISH (Release uchun)
# ========================================
-assumenosideeffects class android.util.Log {
    public static *** d(...);
    public static *** v(...);
    public static *** i(...);
    public static *** w(...);
    public static *** e(...);
}

# ========================================
# UMUMIY OGOHLANTIRISHLAR
# ========================================
-dontwarn org.w3c.dom.bootstrap.DOMImplementationRegistry
-dontwarn java.lang.invoke.StringConcatFactory
-dontwarn j$.util.**
-dontwarn java.lang.reflect.AnnotatedType
-dontwarn java.lang.reflect.AnnotatedTypeVariable
