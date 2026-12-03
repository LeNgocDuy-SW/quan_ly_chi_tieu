# Bỏ qua cảnh báo thiếu class cho các bộ ngôn ngữ không dùng của ML Kit Text Recognition
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**

# Giữ lại các class cốt lõi của ML Kit
-keep class com.google.mlkit.** { *; }
-keep interface com.google.mlkit.** { *; }