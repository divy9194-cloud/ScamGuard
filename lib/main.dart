import 'package:flutter/material.dart';
import 'gemini.dart';
import 'risk.dart';

const bg = Color(0xFF11151B), card = Color(0xFF1B212A), line = Color(0xFF333C48);
const green = Color(0xFF3DDC84), amber = Color(0xFFFFB84D), red = Color(0xFFFF5D5D);
const blue = Color(0xFF4BB3E6), dim = Color(0xFF9AA5B4);
Color tone(Level l) => [green, amber, red][l.index];
String label(Level l) => ['LOW RISK', 'CAUTION', 'HIGH RISK'][l.index];

BoxDecoration box([Color c = line]) => BoxDecoration(
    color: Color.alphaBlend(c == line ? Colors.transparent : c.withAlpha(30), card),
    border: Border.all(color: c == line ? line : c.withAlpha(120)),
    borderRadius: BorderRadius.circular(10));

typedef Tool = ({String title, String sub, String action, String hint, IconData icon, Color color, Result Function(String) check});

const List<Tool> tools = [
  (title: '1. URL SCANNER', sub: 'Phishing and lookalikes', action: 'Risk score', hint: 'Paste a link', icon: Icons.link, color: green, check: analyzeUrl),
  (title: '2. QR CODE VERIFY', sub: 'Inspect before opening', action: 'Check text', hint: 'Paste decoded QR text', icon: Icons.qr_code_2, color: red, check: analyzeQr),
  (title: '3. MESSAGE AUDIT', sub: 'Urgency and pressure', action: 'Paste message', hint: 'Paste the message text', icon: Icons.mail_outline, color: red, check: analyzeMessage),
  (title: '4. PAYMENT VALIDATE', sub: 'Sandbox references', action: 'Confirm ID', hint: 'Try SBX-MERCHANT-001', icon: Icons.credit_card, color: blue, check: validatePayment),
];

void main() => runApp(MaterialApp(
    title: 'ScamGuard Global',
    debugShowCheckedModeBanner: false,
    theme: ThemeData.dark(useMaterial3: true).copyWith(scaffoldBackgroundColor: bg),
    home: const Home()));

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final ai = Gemini();
  final search = TextEditingController();
  int tab = 0;
  // Sample data; history lives in memory only.
  final history = <Result>[
    Result('www.trustedbank.com', 5, ['Sample: verified domain']),
    Result('paypa1-login.xyz', 90, ['Sample: lookalike domain']),
  ];

  Future<void> run(String input, Result Function(String) check) async {
    if (input.trim().isEmpty) return;
    final local = check(input);
    setState(() => history.insert(0, local));
    // Payment input is never sent to the AI service.
    final Future<Result> pending =
        check == validatePayment ? Future.value(local) : ai.review(input, local);
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: card,
      builder: (_) => FutureBuilder<Result>(
        future: pending,
        initialData: local,
        builder: (_, snap) {
          final r = snap.data!;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text('${label(r.level)}  ${r.score}/100',
                  style: TextStyle(color: tone(r.level), fontSize: 22, fontWeight: FontWeight.bold)),
              for (final why in r.reasons)
                Padding(padding: const EdgeInsets.only(top: 8), child: Text('• $why')),
              if (snap.connectionState == ConnectionState.waiting)
                const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
              if (snap.connectionState == ConnectionState.done && ai.note.isNotEmpty)
                Padding(padding: const EdgeInsets.only(top: 12), child: Text(ai.note, style: const TextStyle(color: dim))),
            ]),
          );
        },
      ),
    );
    final done = await pending;
    final i = history.indexOf(local);
    if (mounted && i >= 0) setState(() => history[i] = done);
  }

  Future<void> ask(Tool t) async {
    final c = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t.title),
        content: TextField(controller: c, autofocus: true, minLines: 1, maxLines: 5,
            decoration: InputDecoration(hintText: t.hint)),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx, c.text), child: const Text('Check'))],
      ),
    );
    if (text != null && mounted) await run(text, t.check);
  }

  void quickScan() {
    final v = search.text;
    run(v, v.trim().contains(' ') ? analyzeMessage : v.toUpperCase().startsWith('SBX') ? validatePayment : analyzeQr);
  }

  Widget heading(String text, {bool all = false}) => Row(children: [
        Expanded(child: Text(text, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
        if (all) TextButton(onPressed: () => setState(() => tab = 1), child: const Text('View All', style: TextStyle(color: green))),
      ]);

  Widget row(Result r) => Container(
        margin: const EdgeInsets.only(bottom: 6),
        decoration: box(),
        child: ListTile(
          dense: true,
          leading: Icon(Icons.language, color: tone(r.level)),
          title: Text(r.subject, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text('${label(r.level)} · ${r.reasons.first}', maxLines: 2),
        ),
      );

  Widget tile(Tool t) => Expanded(
        child: InkWell(
          onTap: () => ask(t),
          child: Container(
            height: 112,
            padding: const EdgeInsets.all(10),
            decoration: box(t.color),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(t.icon, size: 22),
              const Spacer(),
              FittedBox(child: Text(t.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
              Text(t.sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: dim)),
              const SizedBox(height: 4),
              Text(t.action, style: TextStyle(fontSize: 10, color: t.color)),
            ]),
          ),
        ),
      );

  List<Widget> dashboard() => [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: box(green),
          child: const Row(children: [
            Icon(Icons.verified_user, color: green, size: 16),
            SizedBox(width: 6),
            Expanded(child: Text('REAL-TIME FRAUD PROTECTION ACTIVE', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
          ]),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(10),
          decoration: box(),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Row(children: [
              Expanded(child: Text('Global Threat Intelligence', style: TextStyle(fontWeight: FontWeight.bold))),
              Text('● Low Risk (demo)', style: TextStyle(color: green, fontSize: 11)),
            ]),
            SizedBox(height: 100, child: CustomPaint(painter: WorldMap())),
            heading('SECURE CHECK'),
            const SizedBox(height: 6),
            TextField(
              controller: search,
              onSubmitted: (_) => quickScan(),
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Paste URL, ID, or transaction hash...',
                hintStyle: const TextStyle(fontSize: 12),
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(onPressed: quickScan, icon: const Icon(Icons.search), tooltip: 'Scan'),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 8),
        Row(children: [tile(tools[0]), const SizedBox(width: 8), tile(tools[1])]),
        const SizedBox(height: 8),
        Row(children: [tile(tools[2]), const SizedBox(width: 8), tile(tools[3])]),
        heading('LAST SCAN RESULTS', all: true),
        row(history.first),
        heading('SCAN HISTORY', all: true),
        ...history.skip(1).take(3).map(row),
      ];

  @override
  Widget build(BuildContext context) {
    final pages = <List<Widget>>[
      dashboard(),
      [heading('SCAN HISTORY'), ...history.map(row)],
      [
        heading('SETTINGS'),
        TextFormField(
          initialValue: ai.key,
          obscureText: true,
          onChanged: (v) => ai.key = v.trim(),
          decoration: const InputDecoration(labelText: 'Gemini API key (this session only)'),
        ),
        const SizedBox(height: 8),
        const Text('With a key, URL, QR and message text is sent to Google for review.'),
      ],
      [
        heading('SUPPORT'),
        const Text('Think you were scammed? Contact your bank using the number on your card, then report it to local police.\n\nThis is a demo. Never enter real bank or card details. A low score does not guarantee safety.'),
      ],
    ];
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(children: [
              const Padding(
                padding: EdgeInsets.all(12),
                child: Row(children: [
                  Icon(Icons.shield_outlined, color: blue, size: 32),
                  SizedBox(width: 8),
                  Expanded(child: Text('SCAMGUARD\nGLOBAL', style: TextStyle(fontWeight: FontWeight.w900, height: 1.1))),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text('Alex Chen', style: TextStyle(fontSize: 12)),
                    Text('Version 2.1', style: TextStyle(fontSize: 10, color: dim)),
                  ]),
                  SizedBox(width: 8),
                  CircleAvatar(radius: 14, child: Text('AC', style: TextStyle(fontSize: 10))),
                ]),
              ),
              Expanded(child: ListView(padding: const EdgeInsets.fromLTRB(12, 0, 12, 12), children: pages[tab])),
              BottomNavigationBar(
                type: BottomNavigationBarType.fixed,
                backgroundColor: bg,
                selectedItemColor: green,
                currentIndex: tab,
                onTap: (i) => setState(() => tab = i),
                items: const [
                  BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: 'Dashboard'),
                  BottomNavigationBarItem(icon: Icon(Icons.history), label: 'History'),
                  BottomNavigationBarItem(icon: Icon(Icons.settings), label: 'Settings'),
                  BottomNavigationBarItem(icon: Icon(Icons.help_outline), label: 'Support'),
                ],
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Stylised, illustrative world map (not live data).
class WorldMap extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const land = [
      [5, 20, 18, 8, 32, 15, 27, 40, 20, 52, 12, 40], // N America
      [27, 55, 36, 62, 33, 80, 29, 95, 26, 70], // S America
      [46, 42, 57, 40, 63, 55, 56, 80, 51, 62, 45, 55], // Africa
      [46, 35, 48, 18, 60, 10, 92, 15, 85, 35, 77, 62, 70, 45, 58, 38], // Eurasia
      [80, 70, 92, 68, 93, 85, 81, 84], // Australia
    ];
    for (var i = 0; i < land.length; i++) {
      final p = land[i];
      final path = Path()..moveTo(p[0] * size.width / 100, p[1] * size.height / 100);
      for (var j = 2; j < p.length; j += 2) {
        path.lineTo(p[j] * size.width / 100, p[j + 1] * size.height / 100);
      }
      canvas.drawPath(path..close(), Paint()..color = i.isEven ? green.withAlpha(150) : line);
    }
  }

  @override
  bool shouldRepaint(WorldMap old) => false;
}
