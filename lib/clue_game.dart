import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'clues.dart';
import 'generator.dart';
import 'sfx.dart';
import 'store.dart';

const List<String> _kbRows = [
  'ابتثجحخدذر',
  'زسشصضطظعغف',
  'قكلمنهوي',
];

class ClueGameScreen extends StatefulWidget {
  final ClueCat cat;
  final int levelNumber;
  final int index;
  final VoidCallback onComplete;
  const ClueGameScreen({
    super.key,
    required this.cat,
    required this.levelNumber,
    required this.index,
    required this.onComplete,
  });

  @override
  State<ClueGameScreen> createState() => _ClueGameScreenState();
}

class _ClueGameScreenState extends State<ClueGameScreen> {
  static const int hintCost = 10;

  late final int _stage = widget.index;
  late ClueStage _st;
  final Map<int, String> _typed = {};
  final Set<int> _hinted = {};
  final Set<String> _solved = {};
  int _sel = 0;
  bool _won = false;
  String? _msg;
  Timer? _msgTimer;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _msgTimer?.cancel();
    super.dispose();
  }

  void _start() {
    _st = buildClueStage(widget.cat.data, _stage, 5 + min(_stage ~/ 5, 2));
    _typed.clear();
    _hinted.clear();
    _solved.clear();
    _sel = 0;
    _won = false;
    _msg = null;
  }

  PlacedWord get _cur => _st.placed[_sel];

  Set<int> get _locked {
    final s = <int>{..._hinted};
    for (final p in _st.placed) {
      if (_solved.contains(p.word)) s.addAll(p.cells);
    }
    return s;
  }

  void _say(String m) {
    _msgTimer?.cancel();
    setState(() => _msg = m);
    _msgTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _msg = null);
    });
  }

  void _tapCell(int k) {
    final idxs = <int>[];
    for (var i = 0; i < _st.placed.length; i++) {
      if (_st.placed[i].cells.contains(k)) idxs.add(i);
    }
    if (idxs.isEmpty) return;
    setState(() {
      if (idxs.length > 1 && idxs.contains(_sel)) {
        _sel = idxs.firstWhere((i) => i != _sel);
      } else {
        _sel = idxs.first;
      }
    });
  }

  void _move(int d) {
    final n = _st.placed.length;
    setState(() => _sel = (_sel + d + n) % n);
  }

  void _type(String ch) {
    if (_won || _solved.contains(_cur.word)) return;
    final locked = _locked;
    int? target;
    for (final c in _cur.cells) {
      if (!locked.contains(c) && !_typed.containsKey(c)) {
        target = c;
        break;
      }
    }
    if (target == null) return;
    Sfx.play('key');
    setState(() => _typed[target!] = ch);
    _checkWord(_sel);
  }

  void _back() {
    if (_won || _solved.contains(_cur.word)) return;
    final locked = _locked;
    for (final c in _cur.cells.reversed) {
      if (!locked.contains(c) && _typed.containsKey(c)) {
        setState(() => _typed.remove(c));
        return;
      }
    }
  }

  String _letterAtCell(int c) => _st.letterAt[c] ?? '';

  void _checkWord(int i) {
    final p = _st.placed[i];
    if (_solved.contains(p.word)) return;
    final locked = _locked;
    final cells = p.cells;
    if (!cells.every((c) => locked.contains(c) || _typed.containsKey(c))) {
      return;
    }
    final guess = cells
        .map((c) => locked.contains(c) ? _letterAtCell(c) : _typed[c]!)
        .join();
    if (guess == p.word) {
      HapticFeedback.mediumImpact();
      Sfx.play('correct');
      setState(() {
        _solved.add(p.word);
        for (final c in cells) {
          _typed.remove(c);
        }
      });
      Store.addCoins(3);
      _afterSolve();
    } else {
      HapticFeedback.heavyImpact();
      Sfx.play('wrong');
      setState(() {
        for (final c in cells) {
          if (!locked.contains(c)) _typed.remove(c);
        }
      });
      _say('إجابة خاطئة');
    }
  }

  void _afterSolve() {
    var changed = true;
    while (changed) {
      changed = false;
      final locked = _locked;
      for (final p in _st.placed) {
        if (!_solved.contains(p.word) && p.cells.every(locked.contains)) {
          setState(() => _solved.add(p.word));
          changed = true;
        }
      }
    }
    if (_st.placed.every((p) => _solved.contains(p.word))) {
      if (!_won) {
        _won = true;
        Future.delayed(const Duration(milliseconds: 500), _showWin);
      }
      return;
    }
    if (_solved.contains(_cur.word)) {
      final n = _st.placed.length;
      for (var d = 1; d <= n; d++) {
        final j = (_sel + d) % n;
        if (!_solved.contains(_st.placed[j].word)) {
          setState(() => _sel = j);
          break;
        }
      }
    }
  }

  void _hint() {
    if (_won || _solved.contains(_cur.word)) return;
    if (Store.coins.value < hintCost) {
      _say('العملات لا تكفي');
      return;
    }
    final locked = _locked;
    int? target;
    for (final c in _cur.cells) {
      if (!locked.contains(c)) {
        target = c;
        break;
      }
    }
    if (target == null) return;
    Store.addCoins(-hintCost);
    Sfx.play('hint');
    setState(() {
      _hinted.add(target!);
      _typed.remove(target);
    });
    _afterSolveOrCheck();
  }

  void _afterSolveOrCheck() {
    for (var i = 0; i < _st.placed.length; i++) {
      _checkWord(i);
    }
    _afterSolve();
  }

  Future<void> _showWin() async {
    if (!mounted) return;
    Store.addCoins(15);
    Sfx.play('win');
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('أحسنت! 🎉', textAlign: TextAlign.center),
        content: const Text(
          'أنهيت المرحلة وربحت 15 عملة',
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
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1B1030), Color(0xFF2D1B4E), Color(0xFF3B2A6B)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              _topBar(),
              Expanded(child: _grid()),
              _clueBar(),
              _keyboard(),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          Text(
            'المرحلة ${widget.levelNumber} • ${widget.cat.title}',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const Spacer(),
          const Icon(Icons.monetization_on, color: Color(0xFFFBBF24), size: 22),
          const SizedBox(width: 4),
          ValueListenableBuilder<int>(
            valueListenable: Store.coins,
            builder: (_, v, __) =>
                Text('$v', style: const TextStyle(fontSize: 18)),
          ),
        ],
      ),
    );
  }

  Widget _grid() {
    final locked = _locked;
    final selCells = _cur.cells.toSet();
    return LayoutBuilder(builder: (ctx, cons) {
      final cs = max(
        20.0,
        min(
          min((cons.maxWidth - 32) / _st.cols, (cons.maxHeight - 16) / _st.rows),
          52.0,
        ),
      );
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var r = 0; r < _st.rows; r++)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var c = 0; c < _st.cols; c++)
                    _cell(cellKey(r, c), cs, locked, selCells),
                ],
              ),
          ],
        ),
      );
    });
  }

  Widget _cell(int k, double s, Set<int> locked, Set<int> selCells) {
    final ans = _st.letterAt[k];
    if (ans == null) return SizedBox(width: s, height: s);
    final isLocked = locked.contains(k);
    final inSel = selCells.contains(k);
    final text = isLocked ? ans : (_typed[k] ?? '');
    Color bg = const Color(0x1FFFFFFF);
    if (isLocked) {
      bg = const Color(0xFFFBBF24);
    } else if (inSel) {
      bg = const Color(0x6614B8A6);
    }
    return GestureDetector(
      onTap: () => _tapCell(k),
      child: Padding(
        padding: const EdgeInsets.all(2),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: s - 4,
          height: s - 4,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: inSel ? const Color(0xFF14B8A6) : const Color(0x3DFFFFFF),
              width: inSel ? 2 : 1,
            ),
          ),
          child: Text(
            text,
            style: TextStyle(
              fontSize: (s - 4) * 0.6,
              fontWeight: FontWeight.bold,
              color: isLocked ? const Color(0xFF1F2937) : Colors.white,
            ),
          ),
        ),
      ),
    );
  }

  Widget _clueBar() {
    final p = _cur;
    final clue = _st.clues[p.word] ?? '';
    final isPic = clue.startsWith('@');
    final prompt = widget.cat.id == 'flags' ? 'علم أي دولة؟' : 'ما هذا؟';
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0x26FFFFFF),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.chevron_right),
            onPressed: () => _move(-1),
          ),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isPic)
                  Text(
                    clue.substring(1),
                    style: const TextStyle(fontSize: 46, height: 1.15),
                  ),
                Text(
                  _msg ?? (isPic ? prompt : clue),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: _msg != null ? Colors.amberAccent : Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${p.horizontal ? 'أفقي' : 'عمودي'} • ${p.word.length} حروف'
                  '${_solved.contains(p.word) ? ' • ✓' : ''}',
                  style: const TextStyle(fontSize: 12, color: Colors.white60),
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.lightbulb),
            tooltip: 'تلميح ($hintCost)',
            color: const Color(0xFFFBBF24),
            onPressed: _hint,
          ),
          IconButton(
            icon: const Icon(Icons.chevron_left),
            onPressed: () => _move(1),
          ),
        ],
      ),
    );
  }

  Widget _keyboard() {
    final w = MediaQuery.of(context).size.width;
    final kw = min((w - 16) / 10 - 4, 44.0);
    Widget key(String label, VoidCallback onTap, {IconData? icon}) {
      return Padding(
        padding: const EdgeInsets.all(2),
        child: Material(
          color: const Color(0x33FFFFFF),
          borderRadius: BorderRadius.circular(8),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: onTap,
            child: SizedBox(
              width: kw,
              height: kw * 1.15,
              child: Center(
                child: icon != null
                    ? Icon(icon, size: kw * 0.5, color: Colors.white)
                    : Text(
                        label,
                        style: TextStyle(
                          fontSize: kw * 0.5,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < _kbRows.length; r++)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final ch in _kbRows[r].split(''))
                key(ch, () => _type(ch)),
              if (r == _kbRows.length - 1)
                key('', _back, icon: Icons.backspace_outlined),
            ],
          ),
      ],
    );
  }
}
