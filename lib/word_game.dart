import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'generator.dart';
import 'sfx.dart';
import 'store.dart';
import 'words.dart';

class WordGameScreen extends StatefulWidget {
  final int levelNumber;
  final int index;
  final VoidCallback onComplete;
  const WordGameScreen({
    super.key,
    required this.levelNumber,
    required this.index,
    required this.onComplete,
  });

  @override
  State<WordGameScreen> createState() => _WordGameScreenState();
}

class _WordGameScreenState extends State<WordGameScreen> {
  static const int hintCost = 10;

  bool _won = false;
  late final int _level = widget.index;
  int _bonusTotal = Store.getInt('bonus', 0);
  late Puzzle _puzzle;
  List<String> _wheel = [];
  final Set<String> _found = {};
  final Set<String> _bonusFound = {};
  final Set<int> _hinted = {};
  String _preview = '';
  String? _msg;
  Timer? _msgTimer;

  @override
  void initState() {
    super.initState();
    _startLevel();
  }

  @override
  void dispose() {
    _msgTimer?.cancel();
    super.dispose();
  }

  void _startLevel() {
    _puzzle = buildPuzzle(
      kLevels[_level % kLevels.length],
      _level,
      5 + min(_level ~/ 6, 3),
    );
    _wheel = _puzzle.letters.split('')..shuffle(Random(_level + 7));
    _found.clear();
    _bonusFound.clear();
    _hinted.clear();
    _preview = '';
    _msg = null;
    _won = false;
  }

  void _save() {
    Store.setInt('bonus', _bonusTotal);
  }

  void _say(String m) {
    _msgTimer?.cancel();
    setState(() => _msg = m);
    _msgTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _msg = null);
    });
  }

  Set<int> get _revealed {
    final s = <int>{..._hinted};
    for (final p in _puzzle.placed) {
      if (_found.contains(p.word)) s.addAll(p.cells);
    }
    return s;
  }

  void _afterProgress() {
    setState(() {
      final rev = _revealed;
      for (final p in _puzzle.placed) {
        if (p.cells.every(rev.contains)) _found.add(p.word);
      }
    });
    if (!_won && _puzzle.placed.every((p) => _found.contains(p.word))) {
      _won = true;
      Future.delayed(const Duration(milliseconds: 500), _showWin);
    }
  }

  void _submit(String w) {
    setState(() => _preview = '');
    if (w.length < 3 || _won) return;
    if (_puzzle.placed.any((e) => e.word == w)) {
      if (_found.contains(w)) {
        _say('وجدتها من قبل');
        return;
      }
      HapticFeedback.mediumImpact();
      Sfx.play('correct');
      setState(() => _found.add(w));
      _afterProgress();
    } else if (_puzzle.bonus.contains(w)) {
      if (_bonusFound.contains(w)) {
        _say('كلمة مكررة');
        return;
      }
      setState(() {
        _bonusFound.add(w);
        _bonusTotal++;
      });
      Store.addCoins(2);
      Sfx.play('bonus');
      _save();
      _say('كلمة إضافية +2');
    } else {
      HapticFeedback.heavyImpact();
      Sfx.play('wrong');
      _say('كلمة غير موجودة');
    }
  }

  void _hint() {
    if (_won) return;
    if (Store.coins.value < hintCost) {
      _say('العملات لا تكفي');
      return;
    }
    final rev = _revealed;
    final options = <int>[];
    for (final p in _puzzle.placed) {
      if (_found.contains(p.word)) continue;
      for (final c in p.cells) {
        if (!rev.contains(c)) options.add(c);
      }
    }
    if (options.isEmpty) return;
    Store.addCoins(-hintCost);
    Sfx.play('hint');
    setState(() {
      _hinted.add(options[Random().nextInt(options.length)]);
    });
    _save();
    _afterProgress();
  }

  void _shuffle() {
    Sfx.play('shuffle');
    setState(() {
      _wheel = List.of(_wheel)..shuffle();
      _preview = '';
    });
  }

  Future<void> _showWin() async {
    if (!mounted) return;
    Store.addCoins(10);
    Sfx.play('win');
    _save();
    final extra = _bonusFound.isEmpty
        ? ''
        : '\nكلمات إضافية: ${_bonusFound.length}';
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('أحسنت! 🎉', textAlign: TextAlign.center),
        content: Text(
          'أكملت المرحلة وربحت 10 عملات$extra',
          textAlign: TextAlign.center,
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('المرحلة التالية'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    widget.onComplete();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final wheelSize = min(min(size.width * 0.82, size.height * 0.36), 320.0);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _topBar(),
              Expanded(child: _grid()),
              _previewBar(),
              LetterWheel(
                letters: _wheel,
                size: wheelSize,
                onPreview: (w) => setState(() => _preview = w),
                onSubmit: _submit,
                onShuffle: _shuffle,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: FilledButton.tonalIcon(
                  onPressed: _hint,
                  icon: const Icon(Icons.lightbulb),
                  label: const Text('تلميح ($hintCost)'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          Text(
            'المرحلة ${widget.levelNumber}',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const Spacer(),
          const Icon(Icons.star, color: Colors.lightBlueAccent, size: 20),
          const SizedBox(width: 4),
          Text('$_bonusTotal', style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 16),
          const Icon(Icons.monetization_on, color: Color(0xFFFBBF24), size: 22),
          const SizedBox(width: 4),
          ValueListenableBuilder<int>(
            valueListenable: Store.coins,
            builder: (_, v, __) => Text('$v', style: const TextStyle(fontSize: 18)),
          ),
        ],
      ),
    );
  }

  Widget _grid() {
    final rev = _revealed;
    return LayoutBuilder(builder: (ctx, cons) {
      final cs = max(
        20.0,
        min(
          min((cons.maxWidth - 32) / _puzzle.cols,
              (cons.maxHeight - 16) / _puzzle.rows),
          48.0,
        ),
      );
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var r = 0; r < _puzzle.rows; r++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var c = 0; c < _puzzle.cols; c++) _cell(r, c, cs, rev),
                ],
              ),
          ],
        ),
      );
    });
  }

  Widget _cell(int r, int c, double s, Set<int> rev) {
    final k = cellKey(r, c);
    final ch = _puzzle.letterAt[k];
    if (ch == null) return SizedBox(width: s, height: s);
    final show = rev.contains(k);
    return Padding(
      padding: const EdgeInsets.all(2),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: s - 4,
        height: s - 4,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: show ? const Color(0xFFFBBF24) : const Color(0x1FFFFFFF),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0x3DFFFFFF)),
        ),
        child: show
            ? Text(
                ch,
                style: TextStyle(
                  fontSize: (s - 4) * 0.6,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1F2937),
                ),
              )
            : null,
      ),
    );
  }

  Widget _previewBar() {
    Widget? child;
    if (_preview.isNotEmpty) {
      child = Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF14B8A6),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Text(
          _preview,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      );
    } else if (_msg != null) {
      child = Text(
        _msg!,
        style: const TextStyle(fontSize: 18, color: Colors.amberAccent),
      );
    }
    return SizedBox(height: 52, child: Center(child: child));
  }
}

class LetterWheel extends StatefulWidget {
  final List<String> letters;
  final double size;
  final ValueChanged<String> onPreview;
  final ValueChanged<String> onSubmit;
  final VoidCallback onShuffle;

  const LetterWheel({
    super.key,
    required this.letters,
    required this.size,
    required this.onPreview,
    required this.onSubmit,
    required this.onShuffle,
  });

  @override
  State<LetterWheel> createState() => _LetterWheelState();
}

class _LetterWheelState extends State<LetterWheel> {
  final List<int> _sel = [];
  Offset? _finger;

  double get _r => widget.size * (widget.letters.length > 5 ? 0.105 : 0.12);

  Offset _center(int i) {
    final n = widget.letters.length;
    final a = -pi / 2 + 2 * pi * i / n;
    final radius = widget.size * 0.35;
    return Offset(
      widget.size / 2 + radius * cos(a),
      widget.size / 2 + radius * sin(a),
    );
  }

  String get _word => _sel.map((i) => widget.letters[i]).join();

  @override
  void didUpdateWidget(covariant LetterWheel old) {
    super.didUpdateWidget(old);
    if (!identical(old.letters, widget.letters)) {
      _sel.clear();
      _finger = null;
    }
  }

  void _touch(Offset p) {
    _finger = p;
    for (var i = 0; i < widget.letters.length; i++) {
      if ((p - _center(i)).distance <= _r * 1.15) {
        if (!_sel.contains(i)) {
          _sel.add(i);
          HapticFeedback.selectionClick();
          Sfx.play('tap${min(_sel.length - 1, 5)}');
        } else if (_sel.length >= 2 && _sel[_sel.length - 2] == i) {
          _sel.removeLast();
        }
        break;
      }
    }
    setState(() {});
    widget.onPreview(_word);
  }

  void _end() {
    final w = _word;
    setState(() {
      _sel.clear();
      _finger = null;
    });
    widget.onSubmit(w);
  }

  void _cancel() {
    setState(() {
      _sel.clear();
      _finger = null;
    });
    widget.onPreview('');
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return SizedBox(
      width: s,
      height: s,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) => _touch(e.localPosition),
        onPointerMove: (e) => _touch(e.localPosition),
        onPointerUp: (_) => _end(),
        onPointerCancel: (_) => _cancel(),
        child: Stack(
          children: [
            const Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0x26FFFFFF),
                ),
              ),
            ),
            Positioned.fill(
              child: CustomPaint(
                painter: _LinePainter([for (final i in _sel) _center(i)], _finger),
              ),
            ),
            for (var i = 0; i < widget.letters.length; i++)
              Positioned(
                left: _center(i).dx - _r,
                top: _center(i).dy - _r,
                child: _letter(i),
              ),
            Center(
              child: Material(
                color: const Color(0x33FFFFFF),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: widget.onShuffle,
                  child: Padding(
                    padding: EdgeInsets.all(s * 0.05),
                    child: Icon(Icons.shuffle, color: Colors.white, size: s * 0.1),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _letter(int i) {
    final on = _sel.contains(i);
    return IgnorePointer(
      child: Container(
        width: _r * 2,
        height: _r * 2,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? const Color(0xFF14B8A6) : Colors.white,
        ),
        child: Text(
          widget.letters[i],
          style: TextStyle(
            fontSize: _r * 1.15,
            fontWeight: FontWeight.bold,
            color: on ? Colors.white : const Color(0xFF1F2937),
          ),
        ),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  final List<Offset> points;
  final Offset? finger;
  _LinePainter(this.points, this.finger);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final paint = Paint()
      ..color = const Color(0xCC14B8A6)
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    if (finger != null) path.lineTo(finger!.dx, finger!.dy);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _LinePainter old) => true;
}
