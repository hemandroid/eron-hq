# EronSDK.init finds the module by reflection and the JNI symbols are looked up by name,
# so R8 must neither strip nor rename them.
-keep class dev.eron.android.ndk.EronNative { public static *** start(...); native <methods>; }
