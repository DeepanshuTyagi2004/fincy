# Release shrinking (R8) rules for code the app reaches by reflection.

# truecaller_sdk 1.2.0 hands Truecaller's result objects to Dart as Gson JSON,
# keyed by the Java field names. R8 renames those fields (authorizationCode
# becomes "a"), the Dart side then finds no code and every one-tap sign-in
# fails before the backend is called. Keep the SDK's classes and members.
-keep class com.truecaller.android.sdk.** { *; }
-keepattributes Signature,*Annotation*,InnerClasses,EnclosingMethod
