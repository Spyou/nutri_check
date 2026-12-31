import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../widgets/ui.dart';

/// Live camera that reports barcodes. Ignores everything while [busy].
class BarcodeCamera extends StatefulWidget {
  const BarcodeCamera({super.key, required this.busy, required this.onCode});

  final bool busy;
  final ValueChanged<String> onCode;

  @override
  State<BarcodeCamera> createState() => _BarcodeCameraState();
}

class _BarcodeCameraState extends State<BarcodeCamera> {
  final _camera = MobileScannerController(
    formats: const [
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
    ],
  );
  String? _last;
  DateTime _lastAt = DateTime(0);

  @override
  void dispose() {
    _camera.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    final code = capture.barcodes.firstOrNull?.rawValue;
    if (code == null) return;
    // A product fires once, until it has been out of view for a while. This
    // counts while its page is open too, or going back would open it again.
    final now = DateTime.now();
    final again =
        code == _last && now.difference(_lastAt) < const Duration(seconds: 4);
    if (widget.busy && code != _last) return;
    _last = code;
    _lastAt = now;
    if (!again && !widget.busy) widget.onCode(code);
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      MobileScanner(
        controller: _camera,
        onDetect: _onDetect,
        placeholderBuilder: (_) => const ColoredBox(color: Colors.black),
        errorBuilder: (context, error) => _noCamera(
          context,
          denied: error.errorCode == MobileScannerErrorCode.permissionDenied,
        ),
      ),
      ValueListenableBuilder(
        valueListenable: _camera,
        builder: (context, state, _) => state.error != null
            ? const SizedBox()
            : Stack(
                children: [
                  Align(
                    alignment: const Alignment(0, .8),
                    child: CameraLabel(
                      widget.busy
                          ? 'Finding product'
                          : state.isRunning
                          ? 'Point at the barcode'
                          : 'Starting camera',
                      busy: widget.busy || !state.isRunning,
                    ),
                  ),
                  if (state.torchState != TorchState.unavailable)
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: RoundButton(
                        state.torchState == TorchState.on
                            ? Icons.flashlight_on_rounded
                            : Icons.flashlight_off_rounded,
                        label: 'Torch',
                        color: Colors.white,
                        background: Colors.black54,
                        onTap: _camera.toggleTorch,
                      ),
                    ),
                ],
              ),
      ),
    ],
  );

  Widget _noCamera(BuildContext context, {required bool denied}) => ColoredBox(
    color: context.fill,
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            denied
                ? 'NutriCore needs camera access to scan. '
                      'You can also type the number below.'
                : 'The camera is not available. Type the number below.',
            textAlign: TextAlign.center,
          ),
          if (denied)
            const TextButton(
              onPressed: openAppSettings,
              child: Text('Open settings'),
            ),
        ],
      ),
    ),
  );
}

/// Text that stays readable over a picture.
class CameraLabel extends StatelessWidget {
  const CameraLabel(this.text, {super.key, this.busy = false});

  final String text;
  final bool busy;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.black54,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (busy) ...[
          const SizedBox.square(
            dimension: 14,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 10),
        ],
        Text(
          text,
          style: context.text.labelMedium?.copyWith(color: Colors.white),
        ),
      ],
    ),
  );
}
