# google_mlkit_text_recognition mereferensikan pengenal teks Cina/Devanagari/
# Jepang/Korea, tetapi NOTS hanya memasang model Latin (ADR-05). Tanpa aturan
# ini R8 gagal pada build release ("Missing class ...").
-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
