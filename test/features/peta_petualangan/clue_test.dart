import 'package:arunika_app/features/peta_petualangan/domain/clue.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('door prefix added unless starts with Sekarang', () {
    expect(
      clueText(body: 'Cari bunga', layer: 'luar', crossesDoor: 'door_front'),
      'Sekarang keluar lewat pintu depan! Cari bunga',
    );
    expect(
      clueText(body: 'Cari kasur', layer: 'dalam', crossesDoor: 'door_front'),
      'Sekarang masuk ke dalam rumah! Cari kasur',
    );
    expect(
      clueText(
        body: 'Sekarang lari ke taman',
        layer: 'luar',
        crossesDoor: 'door_front',
      ),
      'Sekarang lari ke taman',
    );
    expect(
      clueText(body: 'Cari bunga', layer: 'luar', crossesDoor: null),
      'Cari bunga',
    );
    expect(
      clueText(body: '', layer: 'luar', crossesDoor: 'door_front'),
      'Sekarang keluar lewat pintu depan!',
    );
  });

  test('typed text wins over the library riddle', () {
    const clue = Clue(
      id: 'c',
      position: 1,
      layer: 'dalam',
      x: 0,
      y: 0,
      text: '  Tulisanku ',
      riddleText: 'Dari pustaka',
    );
    expect(clue.body, 'Tulisanku');
    expect(clue.copyWith(clearText: true).body, 'Dari pustaka');
    expect(
      clue.copyWith(clearText: true, clearRiddle: true).body,
      isEmpty,
    );
  });
}
