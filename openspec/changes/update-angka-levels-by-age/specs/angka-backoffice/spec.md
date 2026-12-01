## REMOVED Requirements

### Requirement: Levels grouped by stage (BO-1)
**Reason:** Stages are removed; free access is a per-level toggle.
**Migration:** See "Levels grouped by age (BO-1)".

## ADDED Requirements

### Requirement: Levels grouped by age (BO-1)
The Angka levels tab SHALL:
- be titled "Level · {published} / {total} · {k} level gratis" (orange when 0);
- show the legend for "Benar pertama (14 hari)", with "Pas: papan 60–85%, pilih 70–90%", "Terlalu mudah" and "Terlalu sulit";
- show a table grouped by age ("Usia n tahun", or "Usia 6 tahun ke atas", with the range, level count and free count).

The level columns SHALL be: drag handle, Level (the number in the ordered list), Nama, Rentang, Susunan, Cara menjawab, Pengecoh, Ulangan, "Beda dari level sebelumnya", Benar pertama (with a "mudah" or "sulit" tag), an Akses column with a Gratis/Berbayar switch (publishers only; read-only for editors), Status and Aksi.

"Beda dari level sebelumnya" SHALL list the row's `changes` (range, layout, answer method, distractors), and warn when more than one of them changed, when `range.max` is lower than the previous row's, or when none changed. There SHALL be no "Atur tahap" button.

#### Scenario: Toggle free
- **WHEN** a publisher switches Level 3 to Gratis
- **THEN** the switch calls set-free, the header count goes up by one, and the app shows Level 3 as Gratis

#### Scenario: Two changes at once
- **WHEN** Level 5 changes the layout from dice to scatter and the answer method from Pilih to Papan
- **THEN** its row shows both changes with the warning "Lebih dari satu perubahan"

### Requirement: Level editor (BO-2)
The level editor SHALL show:
- **Identitas:** Nama level, Usia disarankan (3, 4, 5, 6 tahun ke atas), Urutan, a read-only "Terbuka setelah", "Tampil di aplikasi", and a note that Gratis is set in the level list;
- **Soal:** the range, Soal per level, Cara menjawab (Pilih dari 3 angka or Papan angka) and Susunan gambar (7 cards with icons and descriptions);
- Benda pengecoh (switch, count range, objects), "Soal ulangan dari angka sebelumnya", "Mudah dulu", "Angka yang sering salah lebih sering muncul" and the objects;
- **Penilaian:** stars and "Percobaan sebelum jawaban ditunjukkan", with the note for the answer method.

It SHALL show the server's validation messages, and the preview SHALL render the chosen layout and answer method. It SHALL NOT mention Tahap.

#### Scenario: Switch to Pilih dari 3
- **WHEN** an editor switches a new level to Pilih dari 3
- **THEN** the star defaults become 10 and 8, the note mentions the 70–90% band, and the preview shows three answer buttons
