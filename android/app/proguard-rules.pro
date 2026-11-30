# flutter_local_notifications: scheduled notifications are stored with Gson.
-keep class com.dexterous.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-keep class com.google.gson.reflect.TypeToken { *; }
-keep class * extends com.google.gson.reflect.TypeToken

# WorkManager (pulled in by Google Mobile Ads) creates its Room database by reflection
# (WorkDatabase_Impl). Without these rules R8 strips the generated class and the app
# crashes at startup in androidx.startup.InitializationProvider (1.0/1.1 release builds).
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
-keep class androidx.work.impl.** { *; }

# Play Core (deferred components) is referenced by the Flutter engine but not used.
-dontwarn com.google.android.play.core.**
