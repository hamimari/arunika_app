## ADDED Requirements

### Requirement: Levels grouped by stage (BO-1)
The Angka levels tab SHALL:
- be titled "Tahap & level · {published} / {total}";
- show the note about starting stages and automatic free levels;
- show a legend for "Benar pertama (14 hari)", with "Pas: papan 60–85%, pilih 70–90%", "Terlalu mudah" and "Terlalu sulit";
- show a table grouped by stage rows ("Tahap n", the name, ages · range · level count, "Ubah tahap").

The level columns SHALL be: drag handle, Level, Nama (with "Gratis" on the first level of each stage), Rentang, Susunan, Cara menjawab, Pengecoh, Ulangan, Benar pertama (with a "mudah" or "sulit" tag), Status and Aksi. "Atur tahap" SHALL open the stage settings (BO-6).

#### Scenario: Too hard flag
- **WHEN** a Papan angka level has 52% first-try accuracy
- **THEN** its row shows 52% with the "sulit" tag

### Requirement: Level editor (BO-2)
The level editor SHALL show:
- **Identitas:** Nama level, Tahap, Urutan, a read-only "Terbuka setelah", "Tampil di aplikasi", and the automatic-free note;
- **Soal:** the range, Soal per level, Cara menjawab (Pilih dari 3 angka or Papan angka) and Susunan gambar (7 cards with icons and descriptions);
- Benda pengecoh (switch, count range, objects), "Soal ulangan dari tahap sebelumnya", "Mudah dulu", "Angka yang sering salah lebih sering muncul" and the objects;
- **Penilaian:** stars and "Percobaan sebelum jawaban ditunjukkan", with the note for the answer method.

It SHALL show the server's layout validation messages, and the preview SHALL render the chosen layout and answer method.

#### Scenario: Switch to Pilih dari 3
- **WHEN** an editor switches a new level to Pilih dari 3
- **THEN** the star defaults become 10 and 8, the note mentions the 70–90% band, and the preview shows three answer buttons

### Requirement: Number tracing editor
The Kenal Angka tab SHALL list 0–20. The number drawer SHALL have a Tebalkan section for 0–9:
- "Aktifkan untuk angka ini";
- the stroke editor on the 300 grid, in single-case mode;
- Toleransi garis (Longgar, Sedang, Ketat);
- "Tulisan cermin diterima" and "Wajib ikut arah";
- Usia minimum;
- Judul saat selesai, Kalimat saat arah terbalik, and Kalimat di badan pop-up.

#### Scenario: Draw the 4
- **WHEN** an editor draws two strokes for 4 and publishes
- **THEN** the app's Tebalkan tab for 4 shows the two numbered strokes
