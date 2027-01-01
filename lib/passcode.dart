import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'device.dart';
import 'look.dart';

@visibleForTesting
DateTime Function() passcodeClock = DateTime.now;

/// The website's passcode. It keeps out someone who sits down at the computer,
/// not an expert with its files.
class Passcode {
  Passcode(this._device);
  final Device _device;
  static const _free = 5; // wrong tries before waiting

  Future<void> choose(String code) async {
    final random = Random.secure(), salt = base64Encode([for (var i = 0; i < 16; i++) random.nextInt(256)]);
    await _device.writeCode(jsonEncode({'salt': salt, 'hash': await _device.hashOf(code, salt), 'wrong': 0, 'until': 0}));
  }

  Future<void> remove() => _device.writeCode(null);

  /// Whether [code] is right, and otherwise how long to wait before another
  /// try. The count is kept, so that loading the page again does not help.
  Future<({bool ok, Duration wait})> check(String code) async {
    final Map<String, dynamic> kept;
    try {
      kept = jsonDecode(await _device.readCode() ?? '') as Map<String, dynamic>;
    } on FormatException {
      return (ok: false, wait: Duration.zero);
    }
    final now = passcodeClock().millisecondsSinceEpoch, until = kept['until'] as int;
    if (until > now) return (ok: false, wait: Duration(milliseconds: until - now));
    if (await _device.hashOf(code, kept['salt'] as String) == kept['hash']) {
      await _device.writeCode(jsonEncode({...kept, 'wrong': 0, 'until': 0}));
      return (ok: true, wait: Duration.zero);
    }
    final wrong = (kept['wrong'] as int) + 1;
    final wait = wrong < _free ? Duration.zero : Duration(seconds: min(900, 30 << min(wrong - _free, 5)));
    await _device.writeCode(jsonEncode({...kept, 'wrong': wrong, 'until': now + wait.inMilliseconds}));
    return (ok: false, wait: wait);
  }
}

/// Why a new passcode cannot be used, or null.
String? weakPasscode(String code) {
  if (code.length != 6) return 'Enter 6 digits.';
  if (code.split('').toSet().length == 1 || '0123456789'.contains(code) || '9876543210'.contains(code)) return 'That one is too easy to guess.';
  return null;
}

String _soon(Duration d) => d.inSeconds < 60 ? '${max(1, d.inSeconds)} seconds' : '${(d.inSeconds / 60).ceil()} minutes';

/// Six digits, shown as dots. It is not a password field, so that browsers do
/// not offer to save it.
class CodeField extends StatefulWidget {
  const CodeField({super.key, required this.label, required this.controller, this.onFull, this.autofocus = false});
  final String label;
  final TextEditingController controller;
  final ValueChanged<String>? onFull;
  final bool autofocus;

  @override
  State<CodeField> createState() => _CodeFieldState();
}

class _CodeFieldState extends State<CodeField> {
  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.label,
    child: TextField(
      controller: widget.controller,
      autofocus: widget.autofocus,
      keyboardType: TextInputType.number,
      autocorrect: false,
      enableSuggestions: false,
      enableInteractiveSelection: false,
      textAlign: TextAlign.center,
      style: type(28, weight: 700).copyWith(letterSpacing: 12),
      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
      onChanged: (s) => s.length == 6 ? widget.onFull?.call(s) : null,
      decoration: InputDecoration(
        hintText: widget.label,
        hintStyle: type(16, color: muted),
        filled: true,
        fillColor: paper,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: dark ? fieldEdge : hairline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: dark ? fieldEdge : hairline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: teal, width: 2),
        ),
      ),
    ),
  );
}

/// Holds the digits but draws dots.
class CodeController extends TextEditingController {
  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) => TextSpan(text: '•' * text.length, style: style);
}

/// Asks for the passcode and calls [onRight] once it is right.
class AskPasscode extends StatefulWidget {
  const AskPasscode({super.key, required this.device, required this.onRight});
  final Device device;
  final VoidCallback onRight;

  @override
  State<AskPasscode> createState() => _AskPasscodeState();
}

class _AskPasscodeState extends State<AskPasscode> {
  final _code = CodeController();
  String? _problem;
  var _checking = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _check(String code) async {
    if (_checking) return;
    setState(() => _checking = true);
    final r = await Passcode(widget.device).check(code);
    if (!mounted) return;
    if (r.ok) return widget.onRight();
    _code.clear();
    setState(() {
      _checking = false;
      _problem = r.wait == Duration.zero ? 'That is not the passcode.' : 'Too many wrong tries. Try again in ${_soon(r.wait)}.';
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      CodeField(label: 'Passcode', controller: _code, onFull: _check, autofocus: true),
      if (_problem != null) FieldWarning(_problem!),
    ],
  );
}
