# Safe R8 shrinking: strip unused UI/resources without obfuscating or breaking JSONMessageCodec
-dontobfuscate
-dontoptimize

-keep class com.lagradost.cloudstream3.** { *; }
-keep interface com.lagradost.cloudstream3.** { *; }
-keep class com.lagradost.cloudstream4.** { *; }
-keep class com.lagradost.api.** { *; }
-keep class com.lagradost.nicehttp.** { *; }
-keep class okhttp3.** { *; }
-keep class okio.** { *; }
-keep class org.jsoup.** { *; }
-keep class com.fasterxml.jackson.** { *; }
-keep class com.google.gson.** { *; }
-keep class kotlinx.serialization.** { *; }
-keep class kotlinx.coroutines.** { *; }
-keep class org.mozilla.javascript.** { *; }
-keep class app.cash.zipline.** { *; }
-keep class io.flutter.** { *; }
-keep class org.json.** { *; }
-keep class androidx.media3.** { *; }
-keep class com.lagradost.cloudstream3.scene.** { *; }
-keep class com.lagradost.cloudstream3.scene.bridge.** { *; }
-keep class kotlin.Metadata { *; }

-keepclassmembers class * {
    @com.fasterxml.jackson.annotation.* <fields>;
    @com.google.gson.annotations.* <fields>;
    @kotlinx.serialization.SerialName <fields>;
}

-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod,SourceFile,LineNumberTable
-dontwarn kotlin.**
-dontwarn kotlinx.**
-dontwarn org.slf4j.**
-dontwarn java.lang.invoke.**
-dontwarn javax.naming.**
-dontwarn org.mozilla.javascript.**
-dontwarn com.fasterxml.jackson.**
-dontwarn okio.**
-dontwarn okhttp3.**
-dontwarn retrofit2.**
-dontwarn org.bouncycastle.**
-dontwarn org.conscrypt.**
-dontwarn org.openjsse.**
-dontwarn com.google.android.play.core.**
