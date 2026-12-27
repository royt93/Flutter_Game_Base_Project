import 'dart:typed_data';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

// Measures what StackedAvatarGroup's ResizeImage change buys on a real
// device: the decoded size an image takes in Flutter's imageCache and the
// process RSS, full resolution vs. a 108 px decode. Flutter engine behavior
// only; the kit's own width choice is covered by a unit test.
Future<Uint8List> _png(int side) async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(
    ui.Rect.fromLTWH(0, 0, side.toDouble(), side.toDouble()),
    ui.Paint()..color = const ui.Color(0xFF3366CC),
  );
  final image = await recorder.endRecording().toImage(side, side);
  final data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Future<int> _cacheBytesAfter(
  WidgetTester tester,
  ImageProvider provider,
) async {
  PaintingBinding.instance.imageCache
    ..clear()
    ..clearLiveImages();
  await tester.pumpWidget(
    MaterialApp(home: Image(image: provider, width: 40, height: 40)),
  );
  await tester.runAsync(() async {
    await precacheImage(provider, tester.element(find.byType(Image)));
  });
  await tester.pump();
  return PaintingBinding.instance.imageCache.currentSizeBytes;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('ResizeImage keeps a large image small in imageCache', (
    tester,
  ) async {
    final png = await tester.runAsync(() => _png(2048));
    final rssBefore = ProcessInfo.currentRss;
    final full = await _cacheBytesAfter(tester, MemoryImage(png!));
    final rssFull = ProcessInfo.currentRss;
    final small = await _cacheBytesAfter(
      tester,
      ResizeImage(MemoryImage(png), width: 108),
    );
    final rssSmall = ProcessInfo.currentRss;
    // ignore: avoid_print
    print(
      'roy93~ IMAGE_MEMORY full=$full small=$small '
      'rssBefore=$rssBefore rssAfterFull=$rssFull rssAfterSmall=$rssSmall',
    );
    expect(full, 2048 * 2048 * 4);
    expect(small, lessThan(full ~/ 100));
  });
}
