import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// One number entered with [showScorePad].
class ScorePadField {
  final String title;
  final String? subtitle;
  final int? initial;

  /// The number is entered as a positive amount and subtracted: the result
  /// is negative.
  final bool subtract;

  const ScorePadField(this.title, {this.subtitle, this.initial, this.subtract = false});
}

/// A number pad that steps through [fields], starting at [start]. Returns
/// one value per field (null where nothing was entered), or null when
/// dismissed. With [requireAll], it only closes once every field has a value.
/// With [wrap], it goes on from the last field to the first, ending at the
/// one before [start]: every player of a round, starting with the one tapped.
Future<List<int?>?> showScorePad(
  BuildContext context, {
  required List<ScorePadField> fields,
  int start = 0,
  bool allowNegative = false,
  bool requireAll = false,
  bool wrap = false,
  Color color = Colors.deepPurple,
}) {
  return showModalBottomSheet<List<int?>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.grey[900],
    builder: (_) => _ScorePad(
      fields: fields,
      start: start,
      allowNegative: allowNegative,
      requireAll: requireAll,
      wrap: wrap,
      color: color,
    ),
  );
}

class _ScorePad extends StatefulWidget {
  final List<ScorePadField> fields;
  final int start;
  final bool allowNegative;
  final bool requireAll;
  final bool wrap;
  final Color color;

  const _ScorePad({
    required this.fields,
    required this.start,
    required this.allowNegative,
    required this.requireAll,
    required this.wrap,
    required this.color,
  });

  @override
  State<_ScorePad> createState() => _ScorePadState();
}

class _ScorePadState extends State<_ScorePad> {
  static const int _maxDigits = 6;

  late int _index = widget.start.clamp(0, widget.fields.length - 1);

  /// Digits typed per field, without sign; empty = no value.
  late final List<String> _digits = [
    for (final f in widget.fields) f.initial == null ? '' : '${f.initial!.abs()}',
  ];

  /// Minus sign per field (only for fields that aren't [ScorePadField.subtract]).
  late final List<bool> _minus = [
    for (final f in widget.fields) !f.subtract && (f.initial ?? 0) < 0,
  ];

  /// When true, the next digit replaces the value shown (it came from
  /// [ScorePadField.initial]) instead of adding to it.
  late final List<bool> _fresh = [for (final f in widget.fields) f.initial != null];

  ScorePadField get _field => widget.fields[_index];
  int get _first => widget.wrap ? widget.start.clamp(0, widget.fields.length - 1) : 0;
  int _after(int i) => (i + 1) % widget.fields.length;
  int _before(int i) => (i - 1 + widget.fields.length) % widget.fields.length;
  bool get _isLast => _after(_index) == _first;

  int? _value(int i) {
    if (_digits[i].isEmpty) return null;
    final n = int.parse(_digits[i]);
    return (widget.fields[i].subtract || _minus[i]) ? -n : n;
  }

  bool get _allEntered => _digits.every((d) => d.isNotEmpty);

  void _digit(int d) => setState(() {
        if (_fresh[_index]) {
          _digits[_index] = '';
          _minus[_index] = false;
          _fresh[_index] = false;
        }
        if (_digits[_index].length >= _maxDigits) return;
        _digits[_index] = _digits[_index] == '0' ? '$d' : '${_digits[_index]}$d';
      });

  void _backspace() => setState(() {
        _fresh[_index] = false;
        final s = _digits[_index];
        if (s.isNotEmpty) _digits[_index] = s.substring(0, s.length - 1);
      });

  void _toggleMinus() => setState(() {
        _fresh[_index] = false;
        _minus[_index] = !_minus[_index];
      });

  void _go(int index) => setState(() => _index = index);

  void _next() {
    if (!_isLast) {
      _go(_after(_index));
      return;
    }
    if (widget.requireAll && !_allEntered) {
      _go(_digits.indexWhere((d) => d.isEmpty));
      return;
    }
    Navigator.pop(context, [for (var i = 0; i < widget.fields.length; i++) _value(i)]);
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final ch = event.character;
    if (ch != null && ch.length == 1 && '0123456789'.contains(ch)) {
      _digit(int.parse(ch));
    } else if (key == LogicalKeyboardKey.backspace) {
      _backspace();
    } else if (ch == '-' && widget.allowNegative && !_field.subtract) {
      _toggleMinus();
    } else if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter || key == LogicalKeyboardKey.tab) {
      _next();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  Widget _key(Widget child, VoidCallback? onTap, {String? tooltip}) {
    final button = Material(
      color: onTap == null ? Colors.transparent : Colors.grey[800],
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Center(child: child),
      ),
    );
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: SizedBox(height: 56, child: tooltip == null ? button : Tooltip(message: tooltip, child: button)),
      ),
    );
  }

  Widget _digitKey(int d) => _key(
        Text('$d', style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w600)),
        () => _digit(d),
      );

  @override
  Widget build(BuildContext context) {
    final field = _field;
    final digits = _digits[_index];
    final sign = field.subtract || _minus[_index] ? '−' : '';
    final shown = digits.isEmpty ? (sign.isEmpty ? '–' : sign) : '$sign$digits';
    final canMinus = widget.allowNegative && !field.subtract;
    final many = widget.fields.length > 1;

    return Focus(
      autofocus: true,
      onKeyEvent: _onKey,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          field.title,
                          style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (field.subtitle != null)
                          Text(field.subtitle!, style: const TextStyle(color: Colors.white60, fontSize: 14)),
                      ],
                    ),
                  ),
                  if (many)
                    Text(
                      '${_index + 1}/${widget.fields.length}',
                      style: const TextStyle(color: Colors.white54, fontSize: 14),
                    ),
                ],
              ),
              if (many) ...[
                const SizedBox(height: 8),
                // One dot per field; filled when entered. Tap to jump.
                Wrap(
                  spacing: 6,
                  children: [
                    for (var i = 0; i < widget.fields.length; i++)
                      GestureDetector(
                        onTap: () => _go(i),
                        child: Container(
                          width: i == _index ? 22 : 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: _digits[i].isNotEmpty ? widget.color : Colors.grey[700],
                            borderRadius: BorderRadius.circular(5),
                            border: i == _index ? Border.all(color: Colors.white, width: 1.5) : null,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 8),
              Text(
                shown,
                style: TextStyle(
                  color: digits.isEmpty ? Colors.white38 : Colors.white,
                  fontSize: 48,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Row(children: [_digitKey(1), _digitKey(2), _digitKey(3)]),
              Row(children: [_digitKey(4), _digitKey(5), _digitKey(6)]),
              Row(children: [_digitKey(7), _digitKey(8), _digitKey(9)]),
              Row(
                children: [
                  _key(
                    canMinus ? const Text('±', style: TextStyle(color: Colors.white, fontSize: 26)) : const SizedBox(),
                    canMinus ? _toggleMinus : null,
                    tooltip: canMinus ? 'Negative' : null,
                  ),
                  _digitKey(0),
                  _key(const Icon(Icons.backspace_outlined, color: Colors.white), _backspace, tooltip: 'Delete'),
                ],
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  if (many)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: IconButton(
                        onPressed: _index == _first ? null : () => _go(_before(_index)),
                        icon: const Icon(Icons.arrow_back),
                        color: Colors.white,
                        tooltip: 'Previous',
                      ),
                    ),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _next,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        backgroundColor: widget.color,
                        foregroundColor: Colors.white,
                      ),
                      child: Text(
                        _isLast ? 'Done' : 'Next: ${widget.fields[_after(_index)].title}',
                        style: const TextStyle(fontSize: 16),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
