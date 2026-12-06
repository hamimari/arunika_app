## ADDED Requirements
### Requirement: Family Key and Record Encryption
The app SHALL encrypt every moment and letter record with a 256-bit family key using XChaCha20-Poly1305 with a random 24-byte nonce and the record id, kind, child id and key version as associated data, SHALL keep the device's X25519 private key and unwrapped family keys only in secure storage, and SHALL send the server only ciphertext.

#### Scenario: Round trip
- **WHEN** a record is encrypted and decrypted with the same family key
- **THEN** the body is identical

#### Scenario: Wrong key or swapped record
- **WHEN** a ciphertext is decrypted with another key or under another record id
- **THEN** decryption fails and the record is not shown

### Requirement: Device Setup and Approval
On first opening Momen the app SHALL ask "Siapa yang memakai HP ini?" (Bunda / Ayah), register the device, and either create the family key (first device) or wait for approval; a trusted device SHALL show "{Ayah} ingin melihat Momen di HP baru" with "Izinkan" and "Tolak", and "Izinkan" SHALL wrap the family key for the new device.

#### Scenario: Approve a new phone
- **WHEN** Bunda taps "Izinkan" for Ayah's new phone
- **THEN** Ayah's phone receives the key on its next refresh and its timeline fills with the synced notes

### Requirement: Recovery
The app SHALL show a 24-word recovery code once after the family key is created, ask the parent to confirm it is saved, and recover the family key on a new device from that code; when Drive is connected it SHALL offer a 6-digit PIN Momen that protects a key backup in the Drive app-data folder, and recover from Drive plus PIN.

#### Scenario: New phone with the code
- **WHEN** a parent on a new phone with no trusted device online enters the 24 words
- **THEN** the device becomes trusted and every note comes back

#### Scenario: Wrong code
- **WHEN** a word is wrong or the checksum fails
- **THEN** the app says "Kode pemulihan tidak cocok" and nothing changes

### Requirement: Sealed Letter Keys
Each letter body SHALL be encrypted with its own key; the envelope (title, author, written and open dates) SHALL be encrypted with the family key so every device sees it; the letter key wrapped with the family key SHALL be kept by the writer device and released by the server to other devices only from the open date.

#### Scenario: Envelope readable, body not
- **WHEN** an Ayah device syncs a letter Bunda sealed
- **THEN** it can show the envelope but cannot decrypt the body before the open date
