import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('all required pixel-art spritesheets, atlas manifest, and retro WAV assets exist and are valid', () {
    const requiredPngs = [
      'assets/images/hero_sheet.png',
      'assets/images/hero_belt_overlay.png',
      'assets/images/enemies_sheet.png',
      'assets/images/tiles_and_props.png',
    ];
    const requiredWavs = [
      'assets/audio/kick_light.wav',
      'assets/audio/kick_heavy.wav',
      'assets/audio/special_tornado.wav',
      'assets/audio/ki_cast.wav',
      'assets/audio/dash.wav',
      'assets/audio/perfect_dodge.wav',
      'assets/audio/wall_slam.wav',
      'assets/audio/hit_player.wav',
      'assets/audio/enemy_die.wav',
      'assets/audio/room_clear.wav',
      'assets/audio/boon_pick.wav',
      'assets/audio/boss_phase.wav',
      'assets/audio/bgm_korea.wav',
    ];

    for (final path in requiredPngs) {
      final f = File(path);
      expect(f.existsSync(), isTrue, reason: 'Missing $path');
      final bytes = f.readAsBytesSync();
      expect(bytes.length, greaterThan(100), reason: 'Empty $path');
      expect(
        bytes.sublist(0, 8),
        equals([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]),
        reason: 'Invalid PNG header in $path',
      );
    }

    const manifestPath = 'assets/images/atlas_manifest.json';
    final manifestFile = File(manifestPath);
    expect(manifestFile.existsSync(), isTrue, reason: 'Missing $manifestPath');
    final manifestText = manifestFile.readAsStringSync();
    expect(
      manifestText.length,
      greaterThan(100),
      reason: 'Empty $manifestPath',
    );
    final decoded = jsonDecode(manifestText);
    expect(
      decoded,
      isA<Map<String, dynamic>>(),
      reason: 'Manifest root must be a JSON object',
    );
    final manifest = decoded as Map<String, dynamic>;
    expect(manifest.containsKey('hero_sheet'), isTrue);
    expect(manifest.containsKey('hero_belt_overlay'), isTrue);
    expect(manifest.containsKey('enemies_sheet'), isTrue);
    expect(manifest.containsKey('tiles_and_props'), isTrue);

    for (final path in requiredWavs) {
      final f = File(path);
      expect(f.existsSync(), isTrue, reason: 'Missing $path');
      final bytes = f.readAsBytesSync();
      expect(bytes.length, greaterThan(100), reason: 'Empty $path');
      expect(
        String.fromCharCodes(bytes.sublist(0, 4)),
        equals('RIFF'),
        reason: 'Invalid RIFF header in $path',
      );
      expect(
        String.fromCharCodes(bytes.sublist(8, 12)),
        equals('WAVE'),
        reason: 'Invalid WAVE header in $path',
      );
    }
  });
}
