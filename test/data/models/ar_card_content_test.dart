import 'package:arunika_app/data/models/response/ar_card_response.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses the learning content of a card', () {
    final card = ArCardResponse.fromJson({
      'english_name': 'Alpaca',
      'english_audio_url': 'https://x/en.mp3',
      'habitat': 'Gunung',
      'food': 'Rumput',
      'height': '± 90 cm',
      'facts': [
        {'text': 'Lembut.', 'icon': 'fur', 'audio_url': 'https://x/1.mp3'},
        {'text': 'Berteman.'},
      ],
    });

    expect(card.englishName, 'Alpaca');
    expect(card.englishAudioUrl, 'https://x/en.mp3');
    expect([card.habitat, card.food, card.height], [
      'Gunung',
      'Rumput',
      '± 90 cm',
    ]);
    expect(card.facts.map((f) => (f.text, f.icon, f.audioUrl)), [
      ('Lembut.', 'fur', 'https://x/1.mp3'),
      ('Berteman.', 'star', ''),
    ]);
  });

  test('a server without these fields gives empty values', () {
    final card = ArCardResponse.fromJson({'id': '1'});

    expect(card.englishName, isEmpty);
    expect(card.habitat, isEmpty);
    expect(card.facts, isEmpty);
  });

  test('facts that cannot be shown are skipped', () {
    final card = ArCardResponse.fromJson({
      'facts': [
        null,
        'text',
        {'text': '  '},
        {'text': 5},
        {'text': 'Ada.', 'audio_url': null, 'icon': 7},
      ],
    });

    expect(card.facts.map((f) => f.text), ['Ada.']);
    expect(ArCardResponse.fromJson({'facts': 'oops'}).facts, isEmpty);
  });
}
