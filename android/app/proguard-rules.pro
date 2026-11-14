-keep class net.sqlcipher.** { *; }
-keep class net.zetetic.database.sqlcipher.** { *; }

# Room creates this database through reflection during WorkManager startup.
# Preserve the implementation and its constructor in optimized release builds.
-keep class androidx.work.impl.WorkDatabase_Impl { *; }

# WorkManager also instantiates input mergers by class name and no-arg constructor.
-keep class * extends androidx.work.InputMerger {
    public <init>();
}

# ONNX Runtime JNI looks up Java classes and constructors by name.
# Required for R8 builds: https://onnxruntime.ai/docs/build/android.html
-keep class ai.onnxruntime.** { *; }

# ML Kit discovers these registrars through manifest metadata and reflection.
# Keeping the classes alone does not preserve constructors with strict R8 rules.
-keep class * implements com.google.firebase.components.ComponentRegistrar {
    public <init>();
}
