# Flutter's Gradle plugin picks this file up for release builds
# (FlutterPlugin.kt adds android/app/proguard-rules.pro when it exists).

# Room builds its generated *_Impl database classes by reflection, through the
# no-argument constructor. R8 sees no caller, drops that constructor, and the
# app dies at launch in androidx.startup.InitializationProvider ->
# WorkManagerInitializer ("Failed to create an instance of
# androidx.work.impl.WorkDatabase"). WorkManager arrives with google_mobile_ads.
-keep class * extends androidx.room.RoomDatabase {
    <init>();
}
