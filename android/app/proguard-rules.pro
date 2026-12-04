# Rules for release builds. Flutter applies this file automatically.

# flutter_local_notifications saves scheduled reminders as JSON using Gson.
# Without these rules, code shrinking removes the type information Gson needs,
# and scheduling fails with "Missing type parameter".
-keepattributes Signature
-keepattributes *Annotation*
-keep,allowobfuscation,allowshrinking class com.google.gson.reflect.TypeToken
-keep,allowobfuscation,allowshrinking class * extends com.google.gson.reflect.TypeToken
-keep class * extends com.google.gson.TypeAdapter
-keep class * implements com.google.gson.TypeAdapterFactory
-keep class * implements com.google.gson.JsonSerializer
-keep class * implements com.google.gson.JsonDeserializer
-keepclassmembers,allowobfuscation class * {
    @com.google.gson.annotations.SerializedName <fields>;
}
-dontwarn sun.misc.**

# Saved reminders are read back after app updates, so field names must not change.
-keep class com.dexterous.flutterlocalnotifications.** { *; }
