import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../game_type.dart';
import 'custom_game_storage.dart';

/// What [CustomGameEditor] did.
class EditorResult {
  /// The saved game; null when it was deleted.
  final GameType? saved;
  final GameType? deleted;

  const EditorResult.saved(GameType this.saved) : deleted = null;
  const EditorResult.deleted(GameType this.deleted) : saved = null;
}

/// Creates a custom game, or changes [game]. Pops with an [EditorResult], or
/// null when left without saving.
class CustomGameEditor extends StatefulWidget {
  final GameType? game;

  const CustomGameEditor({super.key, this.game});

  @override
  State<CustomGameEditor> createState() => _CustomGameEditorState();
}

class _CustomGameEditorState extends State<CustomGameEditor> {
  static const _emojis = [
    '🎲', '🃏', '♟️', '🎯', '🏆', '🧩', '🗺️', '🏰', '🐉', '🚂', '🌾', '🐑',
    '🦜', '🌊', '🚀', '⚔️', '💎', '🍀', '🎴', '🀄', '🎳', '⛳', '🍕', '👑',
  ];
  static const _colors = [
    Colors.deepPurple, Colors.indigo, Colors.blue, Colors.teal, Colors.green,
    Colors.lime, Colors.amber, Colors.orange, Colors.deepOrange, Colors.red,
    Colors.pink, Colors.brown, Colors.blueGrey,
  ];

  late final GameType? _original = widget.game;
  bool get _isNew => _original == null;

  late final TextEditingController _name = TextEditingController(text: _original?.name ?? '');
  late String _emoji = _original?.emoji ?? _emojis.first;
  late Color _color = _original?.color ?? _colors.first;
  late bool _lowestWins = _original?.lowestWins ?? false;

  late final CustomRules _r = _original?.rules ?? const CustomRules(mode: ScoringMode.rounds);
  late ScoringMode _mode = _r.mode;
  late EndRule _endRule = _r.endRule;
  late final TextEditingController _endValue =
      TextEditingController(text: _r.endValue > 0 ? '${_r.endValue}' : '');
  late bool _allowNegative = _r.allowNegative;

  late final List<Category> _categories = [..._r.categories];
  late final Map<String, TextEditingController> _categoryNames = {
    for (final c in _categories) c.id: TextEditingController(text: c.name),
  };

  late TieBreakKind _tieKind = _r.tieBreaker.kind;
  late final TextEditingController _tieLabel = TextEditingController(text: _r.tieBreaker.label);
  late String? _tieCategory = _r.tieBreaker.categoryId;
  late bool _tieHighest = _r.tieBreaker.highestWins;

  int _nextCategory = 0;

  @override
  void initState() {
    super.initState();
    if (_categories.isEmpty) {
      _addCategory();
      _addCategory();
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _endValue.dispose();
    _tieLabel.dispose();
    for (final c in _categoryNames.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _addCategory() {
    final id = '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_nextCategory++}';
    _categories.add(Category(id: id, name: ''));
    _categoryNames[id] = TextEditingController();
  }

  void _removeCategory(Category c) {
    _categories.remove(c);
    _categoryNames.remove(c.id)?.dispose();
    if (_tieCategory == c.id) _tieCategory = null;
  }

  List<Category> get _namedCategories => [
        for (final c in _categories)
          if (_categoryNames[c.id]!.text.trim().isNotEmpty) c.copyWith(name: _categoryNames[c.id]!.text.trim()),
      ];

  /// What is missing before the game can be saved, or null.
  String? get _problem {
    if (_name.text.trim().isEmpty) return 'Give the game a name';
    if (_mode == ScoringMode.rounds && _endRule != EndRule.manual) {
      final v = int.tryParse(_endValue.text);
      if (v == null || v <= 0) {
        return _endRule == EndRule.targetScore ? 'Enter the points that end the game' : 'Enter the number of rounds';
      }
    }
    if (_mode == ScoringMode.categories) {
      final names = _namedCategories.map((c) => c.name.toLowerCase()).toList();
      if (names.isEmpty) return 'Add at least one category';
      if (names.toSet().length != names.length) return 'Two categories have the same name';
      if (_tieKind == TieBreakKind.category && !_namedCategories.any((c) => c.id == _tieCategory)) {
        return 'Choose the category that breaks a tie';
      }
    }
    return null;
  }

  Future<void> _save() async {
    final problem = _problem;
    if (problem != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(problem)));
      return;
    }
    final categories = _mode == ScoringMode.categories ? _namedCategories : <Category>[];
    var tieKind = _tieKind;
    if (tieKind == TieBreakKind.category && _mode != ScoringMode.categories) tieKind = TieBreakKind.shared;
    final rules = CustomRules(
      mode: _mode,
      endRule: _mode == ScoringMode.rounds ? _endRule : EndRule.manual,
      endValue: _mode == ScoringMode.rounds && _endRule != EndRule.manual ? int.parse(_endValue.text) : 0,
      allowNegative: _allowNegative,
      categories: categories,
      tieBreaker: TieBreaker(
        kind: tieKind,
        label: tieKind == TieBreakKind.value ? _tieLabel.text.trim() : '',
        categoryId: tieKind == TieBreakKind.category ? _tieCategory : null,
        highestWins: _tieHighest,
      ),
    );
    final game = GameType.custom(
      id: _original?.id ?? CustomGameStorage.newId(),
      name: _name.text.trim(),
      emoji: _emoji,
      color: _color,
      lowestWins: _lowestWins,
      rules: rules,
    );
    await CustomGameStorage.save(game);
    if (mounted) Navigator.pop(context, EditorResult.saved(game));
  }

  Future<void> _delete() async {
    final game = _original!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.grey[900],
        title: Text('Delete ${game.name}?', style: const TextStyle(color: Colors.white)),
        content: const Text(
          'The game and all its statistics on this device are deleted. This cannot be undone.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(foregroundColor: Colors.white70),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red.shade700, foregroundColor: Colors.white),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await CustomGameStorage.delete(game);
    if (mounted) Navigator.pop(context, EditorResult.deleted(game));
  }

  // ----------------------------------------------------------------- build

  InputDecoration _input(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.white.withValues(alpha: 0.3)),
        filled: true,
        fillColor: Colors.grey[850],
        isDense: true,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
      );

  Widget _section(String title, List<Widget> children, {String? note}) => Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.grey[900], borderRadius: BorderRadius.circular(12)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
            if (note != null) ...[
              const SizedBox(height: 2),
              Text(note, style: const TextStyle(color: Colors.white54, fontSize: 13)),
            ],
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      );

  Widget _choice<T>(T value, T selected, String label, ValueChanged<T> onSelected, {String? detail}) {
    final on = value == selected;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: on ? _color.withValues(alpha: 0.35) : Colors.grey[850],
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(color: on ? _color : Colors.transparent, width: 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => onSelected(value)),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(on ? Icons.radio_button_checked : Icons.radio_button_off, color: on ? Colors.white : Colors.white54, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: const TextStyle(color: Colors.white, fontSize: 15)),
                      if (detail != null) Text(detail, style: const TextStyle(color: Colors.white54, fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _numberField(TextEditingController c, String hint) => SizedBox(
        width: 120,
        child: TextField(
          controller: c,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
          style: const TextStyle(color: Colors.white, fontSize: 16),
          decoration: _input(hint),
          onChanged: (_) => setState(() {}),
        ),
      );

  List<Widget> _lookSection() => [
        TextField(
          controller: _name,
          autofocus: _isNew,
          textCapitalization: TextCapitalization.words,
          style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
          decoration: _input('Name, e.g. Catan'),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final e in _emojis)
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => setState(() => _emoji = e),
                child: Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: e == _emoji ? _color.withValues(alpha: 0.5) : Colors.grey[850],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: e == _emoji ? _color : Colors.transparent, width: 2),
                  ),
                  child: Text(e, style: const TextStyle(fontSize: 22)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in _colors)
              InkWell(
                customBorder: const CircleBorder(),
                onTap: () => setState(() => _color = c),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: c,
                    shape: BoxShape.circle,
                    border: Border.all(color: c.toARGB32() == _color.toARGB32() ? Colors.white : Colors.transparent, width: 3),
                  ),
                ),
              ),
          ],
        ),
      ];

  List<Widget> _categoriesSection() => [
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          onReorder: (from, to) => setState(() {
            if (to > from) to--;
            _categories.insert(to, _categories.removeAt(from));
          }),
          children: [
            for (var i = 0; i < _categories.length; i++)
              Padding(
                key: ValueKey(_categories[i].id),
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    ReorderableDragStartListener(
                      index: i,
                      child: const Padding(
                        padding: EdgeInsets.only(right: 6),
                        child: Icon(Icons.drag_indicator, color: Colors.white38),
                      ),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _categoryNames[_categories[i].id],
                        textCapitalization: TextCapitalization.sentences,
                        style: const TextStyle(color: Colors.white),
                        decoration: _input('Category ${i + 1}'),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Tooltip(
                      message: 'Points are subtracted',
                      child: FilterChip(
                        label: const Text('−'),
                        selected: _categories[i].negative,
                        onSelected: (v) => setState(() => _categories[i] = _categories[i].copyWith(negative: v)),
                        selectedColor: Colors.red.shade700,
                        backgroundColor: Colors.grey[850],
                        labelStyle: const TextStyle(color: Colors.white, fontSize: 18),
                        showCheckmark: false,
                      ),
                    ),
                    IconButton(
                      onPressed: _categories.length <= 1 ? null : () => setState(() => _removeCategory(_categories[i])),
                      icon: const Icon(Icons.close),
                      color: Colors.white54,
                      tooltip: 'Remove category',
                    ),
                  ],
                ),
              ),
          ],
        ),
        TextButton.icon(
          onPressed: () => setState(_addCategory),
          icon: const Icon(Icons.add),
          label: const Text('Add category'),
          style: TextButton.styleFrom(foregroundColor: Colors.white),
        ),
      ];

  List<Widget> _tieSection() {
    final categories = _namedCategories;
    return [
      _choice(TieBreakKind.shared, _tieKind, 'Shared win', (v) => _tieKind = v),
      if (_mode == ScoringMode.categories)
        _choice(TieBreakKind.category, _tieKind, 'Points in one category', (v) => _tieKind = v),
      _choice(TieBreakKind.value, _tieKind, 'Enter one more number', (v) => _tieKind = v,
          detail: 'Asked only when there is a tie, e.g. leftover resources'),
      if (_tieKind == TieBreakKind.value) ...[
        const SizedBox(height: 4),
        TextField(
          controller: _tieLabel,
          textCapitalization: TextCapitalization.sentences,
          style: const TextStyle(color: Colors.white),
          decoration: _input('What is counted, e.g. Leftover resources'),
        ),
      ],
      if (_tieKind == TieBreakKind.category && _mode == ScoringMode.categories) ...[
        const SizedBox(height: 4),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final c in categories)
              ChoiceChip(
                label: Text(c.name),
                selected: c.id == _tieCategory,
                onSelected: (_) => setState(() => _tieCategory = c.id),
                selectedColor: _color,
                backgroundColor: Colors.grey[850],
                labelStyle: const TextStyle(color: Colors.white),
              ),
          ],
        ),
      ],
      if (_tieKind != TieBreakKind.shared) ...[
        const SizedBox(height: 8),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('More wins')),
            ButtonSegment(value: false, label: Text('Less wins')),
          ],
          selected: {_tieHighest},
          onSelectionChanged: (s) => setState(() => _tieHighest = s.first),
          style: SegmentedButton.styleFrom(
            foregroundColor: Colors.white70,
            selectedForegroundColor: Colors.white,
            selectedBackgroundColor: _color,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'If the tiebreak is also equal, the tied players share the win.',
          style: TextStyle(color: Colors.white54, fontSize: 12),
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final ready = _problem == null;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'New game' : 'Edit ${_original!.name}', style: const TextStyle(color: Colors.white)),
        actions: [
          if (!_isNew)
            IconButton(onPressed: _delete, icon: const Icon(Icons.delete_outline), tooltip: 'Delete game'),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: ListView(
            padding: const EdgeInsets.only(top: 12, bottom: 12),
            children: [
              _section('Game', _lookSection()),
              _section(
                'Scoring',
                [
                  if (_isNew) ...[
                    _choice(ScoringMode.rounds, _mode, 'Round by round', (v) => _mode = v,
                        detail: 'Everyone scores every round, totals add up'),
                    _choice(ScoringMode.categories, _mode, 'Count at the end', (v) => _mode = v,
                        detail: 'Points per category, counted once when the game is over'),
                  ] else
                    Text(
                      _mode == ScoringMode.rounds ? 'Round by round' : 'Count at the end',
                      style: const TextStyle(color: Colors.white, fontSize: 15),
                    ),
                  const SizedBox(height: 8),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Highest wins')),
                      ButtonSegment(value: true, label: Text('Lowest wins')),
                    ],
                    selected: {_lowestWins},
                    onSelectionChanged: (s) => setState(() => _lowestWins = s.first),
                    style: SegmentedButton.styleFrom(
                      foregroundColor: Colors.white70,
                      selectedForegroundColor: Colors.white,
                      selectedBackgroundColor: _color,
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _allowNegative,
                    onChanged: (v) => setState(() => _allowNegative = v),
                    activeThumbColor: _color,
                    title: const Text('Allow negative points', style: TextStyle(color: Colors.white)),
                  ),
                ],
                note: _isNew ? null : 'How the game is scored can\'t be changed once it is created.',
              ),
              if (_mode == ScoringMode.rounds)
                _section('Game end', [
                  _choice(EndRule.manual, _endRule, 'When you tap "Finish game"', (v) => _endRule = v),
                  _choice(EndRule.targetScore, _endRule, 'When someone reaches a score', (v) => _endRule = v,
                      detail: 'The round is played to the end'),
                  _choice(EndRule.fixedRounds, _endRule, 'After a number of rounds', (v) => _endRule = v),
                  if (_endRule != EndRule.manual)
                    Row(
                      children: [
                        _numberField(_endValue, _endRule == EndRule.targetScore ? 'Points' : 'Rounds'),
                        const SizedBox(width: 10),
                        Text(
                          _endRule == EndRule.targetScore ? 'points' : 'rounds',
                          style: const TextStyle(color: Colors.white70),
                        ),
                      ],
                    ),
                ])
              else
                _section('Categories', _categoriesSection(),
                    note: 'In the order you count them. Mark with − what is subtracted.'),
              _section('Tie for first place', _tieSection()),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: ElevatedButton(
            onPressed: _save,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              backgroundColor: ready ? _color : Colors.grey[800],
              foregroundColor: ready ? Colors.white : Colors.white54,
            ),
            child: Text(ready ? (_isNew ? 'Create game' : 'Save') : _problem!, style: const TextStyle(fontSize: 17)),
          ),
        ),
      ),
    );
  }
}
