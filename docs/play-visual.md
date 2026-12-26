# Materi Google Play

Ikon dan gambar fitur dibuat dengan ImageGen bawaan memakai referensi menu game. Ekspor akhir PNG menggunakan Lanczos. Ikon listing 512 × 512 RGBA dan gambar fitur 1024 × 500 RGB. File asli tetap di penyimpanan ImageGen. Sejak 8.0.2, launcher dan logo pembuka Android memakai ikon listing yang sama.

Render ulang demo dari root proyek dengan lingkungan tool/env.ps1, lalu jalankan `flutter test --no-pub tool/play_capture_test.dart` dan `python tool/play_media.py` dengan FFmpeg di PATH. Demo memakai hasil dadu terkontrol dalam tes saja dan jam animasi virtual. Angka FPS hasil ekspor tidak mengukur kinerja perangkat.

## Prompt ikon

Create a square full-bleed 1:1 mobile board game store icon for Ular Tangga based on the reference game menu. Keep the same friendly bright emerald green snake, huge luminous curious eyes, warm yellow chin, tiny smiling red forked tongue, wrapping around one ivory die with exactly five dark round pips on the top face, a tiny diagonal bamboo ladder just behind. Charming glossy hand-painted 3D illustrated style with vivid golden rim lighting, jungle teal foliage at edges. Bold simple silhouette and oversized face and die occupy 85% of the frame. Very high clarity at tiny sizes. No text or numbers, no user interface, no border, no rounded corners, no white margins. Opaque square.

## Prompt gambar fitur

Create a polished extra-wide 2.048:1 landscape promotional feature graphic for this same Indonesian jungle board game. Full bleed cinematic hand-painted 3D game art matching the provided menu. Left half: prominent custom ornate warm golden cream dimensional serif title in TWO LINES reading exactly 'Ular' then 'Tangga', shaded deep green and warm brown, accent tiny curling green leaves; right half: same cheerful bright green friendly snake mascot with yellow chin, huge bright eyes, red forked tongue, coiling around one large cream die with five dots on top and a small golden wooden ladder behind it. Bold silhouettes, expressive detail, radiant shafts of golden sunshine through lush deep emerald tropical rainforest and warm fireflies. Keep the title and snake face well inside the central 75% width, middle 70% height for safe cropping. No UI, no app icons, no play button, no additional text, no watermark. Opaque edge to edge.
