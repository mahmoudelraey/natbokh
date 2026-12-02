# Release builds are shrunk by R8. Keep what is only created by reflection.

# WorkManager (pulled in by Google Mobile Ads) builds its Room database by reflection:
# without these rules R8 removes WorkDatabase_Impl and the app crashes at launch with
# "Failed to create an instance of androidx.work.impl.WorkDatabase".
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
-keep class androidx.work.** { *; }
-keep class androidx.room.** { *; }
-dontwarn androidx.room.paging.**

# Google Mobile Ads / User Messaging Platform (consent).
-keep class com.google.android.gms.ads.** { *; }
-keep class com.google.android.ump.** { *; }
-dontwarn com.google.android.gms.**
