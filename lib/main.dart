import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'clue_game.dart';
import 'clues.dart';
import 'sfx.dart';
import 'store.dart';
import 'word_game.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await Store.init();
  Sfx.init();
  runApp(const WaslaApp());
}

class WaslaApp extends StatelessWidget {
  const WaslaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'وصلة',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF14B8A6),
          brightness: Brightness.dark,
        ),
      ),
      builder: (context, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Sfx.startMusic();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Sfx.resumeMusic();
    } else if (state == AppLifecycleState.paused) {
      Sfx.pauseMusic();
    }
  }

  void _settings() {
    showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('الإعدادات', textAlign: TextAlign.center),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SwitchListTile(
                title: const Text('المؤثرات الصوتية'),
                value: Sfx.sound,
                onChanged: (v) => setS(() => Sfx.setSound(v)),
              ),
              SwitchListTile(
                title: const Text('الموسيقى'),
                value: Sfx.music,
                onChanged: (v) => setS(() => Sfx.setMusic(v)),
              ),
            ],
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('تم'),
            ),
          ],
        ),
      ),
    );
  }

  bool get _canSpin => Store.getString('wheelDay') != Store.today();

  Future<void> _open(Widget screen) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => screen));
    if (mounted) setState(() {});
  }

  Future<void> _spin() async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const LuckyWheelDialog(),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0F2027), Color(0xFF203A43), Color(0xFF2C5364)],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.settings),
                      onPressed: _settings,
                    ),
                    const Spacer(),
                    Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0x26FFFFFF),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.monetization_on,
                            color: Color(0xFFFBBF24), size: 22),
                        const SizedBox(width: 6),
                        ValueListenableBuilder<int>(
                          valueListenable: Store.coins,
                          builder: (_, v, __) =>
                              Text('$v', style: const TextStyle(fontSize: 18)),
                        ),
                      ],
                    ),
                    ),
                  ],
                ),
                const Spacer(),
                ClipRRect(
                  borderRadius: BorderRadius.circular(28),
                  child: Image.asset('assets/images/logo.png',
                      width: 110, height: 110),
                ),
                const SizedBox(height: 10),
                const Text(
                  'وصلة',
                  style: TextStyle(
                    fontSize: 52,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFFBBF24),
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'لعبة كلمات متقاطعة',
                  style: TextStyle(fontSize: 18, color: Colors.white70),
                ),
                const Spacer(),
                _menuButton(
                  icon: Icons.blur_circular,
                  title: 'وصلة الحروف',
                  sub: 'المستوى ${Store.getInt('level', 0) + 1}',
                  color: const Color(0xFF14B8A6),
                  onTap: () => _open(const WordGameScreen()),
                ),
                const SizedBox(height: 14),
                _menuButton(
                  icon: Icons.quiz,
                  title: 'وصلة الأسئلة',
                  sub: '${kCats.length} أقسام: كرة قدم، ديني، أفلام، صور، أعلام...',
                  color: const Color(0xFF8B5CF6),
                  onTap: () => _open(const CategoriesScreen()),
                ),
                const SizedBox(height: 14),
                _menuButton(
                  icon: Icons.casino,
                  title: 'عجلة الحظ اليومية',
                  sub: _canSpin ? 'لفة مجانية اليوم' : 'عد غدا للفة جديدة',
                  color: _canSpin ? const Color(0xFFF59E0B) : Colors.grey,
                  onTap: _canSpin ? _spin : null,
                ),
                const Spacer(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _menuButton({
    required IconData icon,
    required String title,
    required String sub,
    required Color color,
    required VoidCallback? onTap,
  }) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Row(
            children: [
              Icon(icon, size: 34, color: Colors.white),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      sub,
                      style:
                          const TextStyle(fontSize: 14, color: Colors.white70),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_left, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

class CategoriesScreen extends StatefulWidget {
  const CategoriesScreen({super.key});

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  String _key(ClueCat c) => c.id == 'general' ? 'stage' : 'stage_${c.id}';

  Future<void> _open(ClueCat c) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => ClueGameScreen(cat: c)),
    );
    if (mounted) setState(() {});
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
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.arrow_back),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const Text(
                      'اختر القسم',
                      style:
                          TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: GridView.count(
                  crossAxisCount: 2,
                  padding: const EdgeInsets.all(16),
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: 1.05,
                  children: [
                    for (final c in kCats)
                      Material(
                        color: const Color(0x26FFFFFF),
                        borderRadius: BorderRadius.circular(20),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () => _open(c),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(c.emoji, style: const TextStyle(fontSize: 46)),
                              const SizedBox(height: 8),
                              Text(
                                c.title,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                'المرحلة ${Store.getInt(_key(c), 0) + 1}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.white70,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const List<int> _prizes = [5, 10, 15, 20, 30, 50];
const List<int> _weights = [30, 25, 20, 15, 7, 3];

class LuckyWheelDialog extends StatefulWidget {
  const LuckyWheelDialog({super.key});

  @override
  State<LuckyWheelDialog> createState() => _LuckyWheelDialogState();
}

class _LuckyWheelDialogState extends State<LuckyWheelDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );
  double _target = 0;
  int? _prize;
  bool _spinning = false;

  @override
  void initState() {
    super.initState();
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed && _prize != null) {
        Store.addCoins(_prize!);
        Sfx.play('win');
        HapticFeedback.heavyImpact();
        if (mounted) setState(() => _spinning = false);
      }
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _start() {
    final rnd = Random();
    var roll = rnd.nextInt(_weights.reduce((a, b) => a + b));
    var idx = 0;
    for (var i = 0; i < _weights.length; i++) {
      if (roll < _weights[i]) {
        idx = i;
        break;
      }
      roll -= _weights[i];
    }
    final seg = 2 * pi / _prizes.length;
    _target = 2 * pi * 5 - (idx + 0.5) * seg;
    Store.setString('wheelDay', Store.today());
    setState(() {
      _prize = _prizes[idx];
      _spinning = true;
    });
    _c.forward();
  }

  @override
  Widget build(BuildContext context) {
    final done = _prize != null && !_spinning;
    return Dialog(
      backgroundColor: const Color(0xFF1F2937),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'عجلة الحظ',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: 240,
              height: 260,
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  Positioned(
                    top: 20,
                    child: AnimatedBuilder(
                      animation: _c,
                      builder: (_, __) => Transform.rotate(
                        angle:
                            Curves.easeOutCubic.transform(_c.value) * _target,
                        child: const SizedBox(
                          width: 240,
                          height: 240,
                          child: CustomPaint(painter: _WheelPainter()),
                        ),
                      ),
                    ),
                  ),
                  const Positioned(
                    top: 0,
                    child: Icon(Icons.arrow_drop_down,
                        size: 44, color: Colors.redAccent),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            if (done)
              Text(
                'ربحت $_prize عملة! 🎉',
                style: const TextStyle(fontSize: 20, color: Colors.amberAccent),
              ),
            const SizedBox(height: 8),
            if (_prize == null)
              FilledButton(onPressed: _start, child: const Text('لف العجلة'))
            else if (done)
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('تم'),
              ),
          ],
        ),
      ),
    );
  }
}

class _WheelPainter extends CustomPainter {
  const _WheelPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final seg = 2 * pi / _prizes.length;
    const colors = [
      Color(0xFF14B8A6),
      Color(0xFF8B5CF6),
      Color(0xFFF59E0B),
      Color(0xFFEF4444),
      Color(0xFF3B82F6),
      Color(0xFF10B981),
    ];
    for (var i = 0; i < _prizes.length; i++) {
      canvas.drawArc(
        rect,
        -pi / 2 + i * seg,
        seg,
        true,
        Paint()..color = colors[i % colors.length],
      );
      final a = -pi / 2 + (i + 0.5) * seg;
      final tp = TextPainter(
        text: TextSpan(
          text: '${_prizes[i]}',
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      final pos = center + Offset(cos(a), sin(a)) * (radius * 0.66);
      tp.paint(canvas, pos - Offset(tp.width / 2, tp.height / 2));
    }
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
