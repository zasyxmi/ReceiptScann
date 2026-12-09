import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_app/screens/receipt/receipt_preview_screen.dart';
import 'package:mobile_app/screens/receipt/receipt_scanner_screen.dart';
import 'package:mobile_app/services/receipt_image_service.dart';
import 'package:mobile_app/theme/app_theme.dart';

void main() {
  for (final size in [const Size(320, 568), const Size(800, 600)]) {
    testWidgets('Scanner and preview fit $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final picker = _TestImagePicker();
      await _scanner(tester, picker);
      expect(find.text('Capture Your Receipt'), findsOneWidget);
      final service = ReceiptImageService(picker: picker);
      final image = (await tester.runAsync(
        () => service.validate(_validImage()),
      ))!;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: ReceiptPreviewScreen(image: image, imageService: service),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      expect(tester.widget<Image>(find.byType(Image)).fit, BoxFit.contain);
      await tester.ensureVisible(find.text('Scan Receipt'));
      await tester.pumpAndSettle();
      expect(find.text('PNG'), findsOneWidget);
      expect(find.text('Validated • Ready for OCR'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final source in ImageSource.values) {
    testWidgets(
      '$source opens a single preview; replacement preserves or updates image',
      (tester) async {
        final picker = _TestImagePicker()..capture = () async => _validImage();
        await _scanner(tester, picker);
        final callback = source == ImageSource.camera
            ? tester
                  .widget<ElevatedButton>(find.byType(ElevatedButton))
                  .onPressed!
            : tester
                  .widget<OutlinedButton>(find.byType(OutlinedButton))
                  .onPressed!;
        callback();
        callback();
        await _waitForPreview(tester);
        expect(picker.requests, 1);
        expect(picker.lastSource, source);
        expect(find.byType(ReceiptPreviewScreen), findsOneWidget);
        expect(find.text('receipt.txt'), findsOneWidget);

        // Cancellation and failed validation leave the current preview intact.
        picker.capture = () async => null;
        await _replace(tester, 'Change Image');
        expect(picker.lastSource, ImageSource.gallery);
        expect(find.text('receipt.txt'), findsOneWidget);
        picker.capture = () async => XFile.fromData(Uint8List(20));
        await _replace(tester, 'Change Image');
        expect(find.textContaining('Only JPEG, PNG and WebP'), findsOneWidget);
        expect(find.text('receipt.txt'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        picker.capture = () async => _validImage(name: 'retaken.png');
        await _replace(tester, 'Retake Photo');
        expect(picker.lastSource, ImageSource.camera);
        expect(find.text('retaken.png'), findsOneWidget);
        expect(find.byType(ReceiptPreviewScreen), findsOneWidget);
      },
    );
  }

  testWidgets('Recovered image reaches preview after scanner entry', (
    tester,
  ) async {
    final picker = _TestImagePicker()
      ..lostData = LostDataResponse(files: [_validImage()]);
    await _scanner(tester, picker);
    await _waitForPreview(tester);
    expect(find.text('Preview Receipt'), findsOneWidget);
    expect(picker.requests, 0);
  });

  testWidgets('Back confirms discard to scanner', (tester) async {
    final picker = _TestImagePicker()..capture = () async => _validImage();
    await _scanner(tester, picker);
    tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed!();
    await _waitForPreview(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Discard receipt image?'), findsOneWidget);
    await tester.tap(find.text('Keep Reviewing'));
    await tester.pumpAndSettle();
    expect(find.byType(ReceiptPreviewScreen), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(ReceiptPreviewScreen), findsNothing);
    expect(find.byType(ReceiptScannerScreen), findsOneWidget);
  });

  testWidgets(
    'Both picker buttons share a lock and recover after cancellation',
    (tester) async {
      final pending = Completer<XFile?>();
      final picker = _TestImagePicker()..capture = () => pending.future;
      await _scanner(tester, picker);
      final camera = tester
          .widget<ElevatedButton>(find.byType(ElevatedButton))
          .onPressed!;
      final gallery = tester
          .widget<OutlinedButton>(find.byType(OutlinedButton))
          .onPressed!;
      camera();
      gallery();
      camera();
      await tester.pump();
      expect(picker.requests, 1);
      expect(
        tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
        isNull,
      );
      pending.complete(null);
      await tester.pumpAndSettle();
      expect(
        tester.widget<ElevatedButton>(find.byType(ElevatedButton)).onPressed,
        isNotNull,
      );
    },
  );

  test(
    'Shared validation rejects missing, oversized and corrupt images',
    () async {
      final service = ReceiptImageService();
      for (final file in [
        XFile('nonexistent-receiptscan-test.png'),
        XFile.fromData(Uint8List(0)),
        XFile.fromData(Uint8List(5 * 1024 * 1024 + 1)),
        XFile.fromData(
          Uint8List.fromList([0xFF, 0xD8, 0xFF, ...List.filled(17, 0)]),
        ),
      ]) {
        await expectLater(
          service.validate(file),
          throwsA(isA<ReceiptImageException>()),
        );
      }
    },
  );
}

Future<void> _scanner(WidgetTester tester, _TestImagePicker picker) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      home: ReceiptScannerScreen(imagePicker: picker),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _waitForPreview(WidgetTester tester) async {
  // Native image decoding runs outside the widget test's fake clock.
  for (var i = 0; i < 40; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 10)),
    );
    await tester.pumpAndSettle();
    if (find.byType(ReceiptPreviewScreen).evaluate().isNotEmpty) return;
  }
  fail('Expected automatic navigation to preview');
}

Future<void> _replace(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  final finder = find.widgetWithText(OutlinedButton, label);
  await tester.runAsync(() async {
    final callback = tester.widget<OutlinedButton>(finder).onPressed!;
    await (callback as dynamic)();
  });
  await tester.pumpAndSettle();
}

XFile _validImage({String name = 'receipt.txt'}) => XFile.fromData(
  base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR4nGP4////fwAJ+wP9KobjigAAAABJRU5ErkJggg==',
  ),
  path: name,
);

class _TestImagePicker extends ImagePicker {
  Future<XFile?> Function() capture = () async => null;
  LostDataResponse lostData = LostDataResponse.empty();
  int requests = 0;
  ImageSource? lastSource;
  @override
  Future<LostDataResponse> retrieveLostData() async => lostData;
  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) {
    requests++;
    lastSource = source;
    expect(maxWidth, 2000);
    expect(imageQuality, 85);
    expect(preferredCameraDevice, CameraDevice.rear);
    expect(requestFullMetadata, isFalse);
    return capture();
  }
}
