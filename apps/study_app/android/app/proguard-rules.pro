# Play Core is referenced by Flutter's deferred-components support, which this
# app does not use; without this R8 fails on the missing classes.
-dontwarn com.google.android.play.core.**

# Play Billing Library.
-keep class com.android.vending.billing.** { *; }
