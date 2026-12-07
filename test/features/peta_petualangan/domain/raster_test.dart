import 'dart:math';

import 'package:arunika_app/features/peta_petualangan/domain/clue.dart';
import 'package:arunika_app/features/peta_petualangan/domain/component.dart';
import 'package:arunika_app/features/peta_petualangan/domain/raster.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lines reach both ends in all eight octants', () {
    const from = Point(5, 5);
    for (final to in const [
      Point(8, 6),
      Point(6, 8),
      Point(4, 8),
      Point(2, 6),
      Point(2, 4),
      Point(4, 2),
      Point(6, 2),
      Point(8, 4),
    ]) {
      final cells = lineCells(from, to);
      expect(cells.first, from);
      expect(cells.last, to);
      expect(cells, hasLength(4));
    }
    expect(lineCells(from, from), [from]);
    expect(pathCells(const [from]), {from});
  });

  test('rotation swaps the footprint and distance is Chebyshev', () {
    const meta = ComponentMeta(id: 'sofa', w: 2, h: 1);
    final turned = Footprint.at(3, 3, meta, 90);
    expect((turned.w, turned.h), (1, 2));
    expect(turned.contains(3, 4), isTrue);
    expect(turned.distance(5, 6), 2);
    expect(turned.distance(3, 3), 0);
    expect(turned.cells, hasLength(2));
  });

  test('door prefix added unless starts with Sekarang', () {
    expect(
      clueText(body: 'Cari bunga!', layer: 'luar', crossesDoor: 'door_front'),
      'Sekarang keluar lewat pintu depan! Cari bunga!',
    );
    expect(
      clueText(body: 'Cari sofa!', layer: 'dalam', crossesDoor: 'door_front'),
      'Sekarang masuk ke dalam rumah! Cari sofa!',
    );
    expect(
      clueText(
        body: 'Sekarang lari!',
        layer: 'luar',
        crossesDoor: 'door_front',
      ),
      'Sekarang lari!',
    );
    expect(
      clueText(body: 'Cari sofa!', layer: 'dalam', crossesDoor: null),
      'Cari sofa!',
    );
  });
}
