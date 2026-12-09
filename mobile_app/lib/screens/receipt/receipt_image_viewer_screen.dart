import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../services/auth_service.dart';

class ReceiptImageViewerScreen extends StatefulWidget {
  const ReceiptImageViewerScreen({
    super.key,
    required this.bytes,
    required this.owner,
  });
  final Uint8List bytes;
  final String owner;
  @override
  State<ReceiptImageViewerScreen> createState() =>
      _ReceiptImageViewerScreenState();
}

class _ReceiptImageViewerScreenState extends State<ReceiptImageViewerScreen> {
  StreamSubscription<dynamic>? _session;
  bool _allowed = true;
  @override
  void initState() {
    super.initState();
    _allowed = AuthService().currentUser?.uid == widget.owner;
    _session = AuthService().authStateChanges.listen(
      (user) {
        if (mounted && user?.uid != widget.owner) {
          setState(() => _allowed = false);
        }
      },
      onError: (Object error) {
        if (mounted) setState(() => _allowed = false);
      },
    );
  }

  @override
  void dispose() {
    _session?.cancel();
    MemoryImage(widget.bytes).evict();
    ResizeImage(MemoryImage(widget.bytes), width: 1600).evict();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(title: const Text('Original Receipt')),
    body: SafeArea(
      child: !_allowed
          ? const Center(
              child: Text(
                'Session ended.',
                style: TextStyle(color: Colors.white),
              ),
            )
          : InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              child: SizedBox.expand(
                child: Image.memory(
                  widget.bytes,
                  cacheWidth: 1600,
                  fit: BoxFit.contain,
                  semanticLabel: 'Original receipt image',
                  errorBuilder: (_, error, stack) => const Center(
                    child: Text(
                      'Unable to display image.',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ),
            ),
    ),
  );
}
