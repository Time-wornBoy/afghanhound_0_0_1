-keep class net.sqlcipher.** { *; }
-keep class net.zetetic.database.sqlcipher.** { *; }

# Room creates this database through reflection during WorkManager startup.
# Preserve the implementation and its constructor in optimized release builds.
-keep class androidx.work.impl.WorkDatabase_Impl { *; }
