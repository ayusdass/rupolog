import 'package:material_ui/material_ui.dart';

import '../app.dart';
import '../device.dart';
import '../look.dart';
import '../receipt.dart';
import 'entry_form.dart';

/// Reads what another app shared, then shows it in the form to check.
class ImportScreen extends StatefulWidget {
  const ImportScreen(this.shared, {super.key});
  final Shared shared;

  @override
  State<ImportScreen> createState() => _ImportScreenState();
}

class _ImportScreenState extends State<ImportScreen> {
  Receipt? _receipt;
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _read(Scope.deviceOf(context), Scope.today(context));
  }

  Future<void> _read(Device device, String today) async {
    final picture = widget.shared.picture;
    final lines = picture == null ? linesOf(widget.shared.text) : await device.readPicture(picture);
    if (mounted) setState(() => _receipt = readReceipt(lines, today: today));
  }

  @override
  Widget build(BuildContext context) {
    final r = _receipt;
    if (r == null) {
      return Backdrop(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 18),
              Text('Reading the receipt…', style: type(17)),
            ],
          ),
        ),
      );
    }
    final (title, text) = switch (r.status) {
      ReceiptStatus.paid || ReceiptStatus.unclear => ('', ''),
      ReceiptStatus.failed => ('This payment failed', _notMoved),
      ReceiptStatus.pending => ('This payment is still pending', _notMoved),
      ReceiptStatus.setUp => ('This only sets up a payment', 'It has not been added, because no money has moved yet.'),
    };
    if (title.isEmpty) return EntryForm(receipt: r);
    return AppPage(
      title: 'Shared payment',
      bottom: PillButton(label: 'OK', big: true, onTap: () => Navigator.pop(context)),
      children: [
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: Text(title, style: type(22, weight: 700, tight: -.02))),
              const SizedBox(height: 8),
              Text(text, style: type(16, color: muted)),
            ],
          ),
        ),
      ],
    );
  }

  static const _notMoved = 'It has not been added, because the money may not have moved.';
}
