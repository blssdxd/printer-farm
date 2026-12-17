import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'farm_models.dart';

void main() => runApp(const PrinterFarmApp());

class PrinterFarmApp extends StatelessWidget {
  const PrinterFarmApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Карта 3D-фермы',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF0E0E0E),
        colorScheme: const ColorScheme.dark(primary: Color(0xFF2B5278)),
      ),
      home: const MapScreen(),
    );
  }
}

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});
  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with SingleTickerProviderStateMixin {
  List<PrinterRow> rows = [];
  int totalGrams = 0;
  bool soundEnabled = true;
  Timer? _ticker;
  late AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 750))..repeat(reverse: true);
    _loadData();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('farm_map_v1');
    setState(() {
      totalGrams = prefs.getInt('total_plastic') ?? 0;
      soundEnabled = prefs.getBool('sound_enabled') ?? true;
      if (raw != null) {
        rows = (jsonDecode(raw) as List).map((e) => PrinterRow.fromJson(e)).toList();
      } else {
        rows = [
          PrinterRow(
            id: 1,
            title: 'Ряд 1',
            leftRack: [Printer(id: 11, name: 'П-1'), Printer(id: 12, name: 'П-2')],
            rightRack: [Printer(id: 13, name: 'П-3'), Printer(id: 14, name: 'П-4')],
          ),
        ];
      }
    });
  }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('farm_map_v1', jsonEncode(rows.map((e) => e.toJson()).toList()));
    await prefs.setInt('total_plastic', totalGrams);
    await prefs.setBool('sound_enabled', soundEnabled);
  }

  void _onTick() {
    final now = DateTime.now().millisecondsSinceEpoch;
    bool needSave = false;
    for (var r in rows) {
      for (var p in [...r.leftRack, ...r.rightRack]) {
        if (p.endTime != null && p.endTime! <= now && !p.alerted) {
          p.alerted = true;
          needSave = true;
          _triggerAlarm();
        }
      }
    }
    if (needSave) _saveData();
    if (mounted) setState(() {});
  }

  Future<void> _triggerAlarm() async {
    for (int i = 0; i < 3; i++) {
      if (soundEnabled) await SystemSound.play(SystemSoundType.alert);
      await HapticFeedback.vibrate();
      await Future.delayed(const Duration(milliseconds: 350));
    }
  }

  String _formatShort(int ms) {
    if (ms <= 0) return 'ГОТОВО';
    final sec = ms ~/ 1000;
    final h = (sec ~/ 3600).toString().padLeft(2, '0');
    final m = ((sec % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  void _openPrinterSheet(Printer p, List<Printer> parentList) {
    final hCtrl = TextEditingController(text: '1');
    final mCtrl = TextEditingController(text: '30');
    final gCtrl = TextEditingController(text: '50');
    final nameCtrl = TextEditingController(text: p.name);
    final commCtrl = TextEditingController(text: p.comment);
    final isRunning = p.endTime != null;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1C1C1C),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(left: 16, right: 16, top: 16, bottom: MediaQuery.of(ctx).viewInsets.bottom + 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: nameCtrl,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    decoration: const InputDecoration(labelText: 'Имя принтера', isDense: true),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                  onPressed: () {
                    setState(() => parentList.removeWhere((item) => item.id == p.id));
                    _saveData();
                    Navigator.pop(ctx);
                  },
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: commCtrl,
              maxLines: 2,
              style: const TextStyle(fontSize: 13),
              decoration: const InputDecoration(
                labelText: 'Заметка (деталь, цвет пластика)',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 12),
            if (!isRunning) ...[
              Row(
                children: [
                  _miniNum(hCtrl, 'Часы'),
                  const SizedBox(width: 8),
                  _miniNum(mCtrl, 'Мин'),
                  const SizedBox(width: 8),
                  _miniNum(gCtrl, 'Пластик (г)'),
                ],
              ),
              const SizedBox(height: 12),
            ],
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      setState(() {
                        p.name = nameCtrl.text.isEmpty ? 'Принтер' : nameCtrl.text;
                        p.comment = commCtrl.text;
                      });
                      _saveData();
                      Navigator.pop(ctx);
                    },
                    child: const Text('Сохранить заметку'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isRunning ? const Color(0xFFD32F2F) : const Color(0xFF2E7D32),
                    ),
                    onPressed: () {
                      setState(() {
                        p.name = nameCtrl.text.isEmpty ? 'Принтер' : nameCtrl.text;
                        p.comment = commCtrl.text;
                        if (isRunning) {
                          p.endTime = null;
                          p.grams = 0;
                          p.alerted = false;
                        } else {
                          final ms = ((int.tryParse(hCtrl.text) ?? 0) * 3600 + (int.tryParse(mCtrl.text) ?? 0) * 60) * 1000;
                          final g = int.tryParse(gCtrl.text) ?? 0;
                          if (ms > 0) {
                            p.endTime = DateTime.now().millisecondsSinceEpoch + ms;
                            p.grams = g;
                            p.alerted = false;
                            totalGrams += g;
                          }
                        }
                      });
                      _saveData();
                      Navigator.pop(ctx);
                    },
                    child: Text(isRunning ? 'Сбросить таймер' : 'Запустить печать', style: const TextStyle(color: Colors.white)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniNum(TextEditingController ctrl, String label) => Expanded(
        child: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final plasticStr = totalGrams >= 1000 ? '${(totalGrams / 1000).toStringAsFixed(2)} кг' : '$totalGrams г';
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0E0E0E),
        toolbarHeight: 46,
        title: Row(
          children: [
            const Text('Карта цеха', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () { setState(() => totalGrams = 0); _saveData(); },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(6)),
                child: Text('Пластик: $plasticStr ↺', style: const TextStyle(fontSize: 11, color: Color(0xFF81C784))),
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            iconSize: 20,
            icon: Icon(soundEnabled ? Icons.notifications_active : Icons.notifications_off, color: soundEnabled ? Colors.lightBlueAccent : Colors.grey),
            onPressed: () { setState(() => soundEnabled = !soundEnabled); _saveData(); if (soundEnabled) _triggerAlarm(); },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8, top: 6, bottom: 6),
            child: ElevatedButton(
style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2B5278), padding: const EdgeInsets.symmetric(horizontal: 10)),
onPressed: () {
setState(() {
final nextIdx = rows.length + 1;
rows.add(PrinterRow(
id: DateTime.now().millisecondsSinceEpoch,
title: 'Ряд $nextIdx',
leftRack: [Printer(id: DateTime.now().millisecondsSinceEpoch + 1, name: 'П-${nextIdx}1')],
rightRack: [Printer(id: DateTime.now().millisecondsSinceEpoch + 2, name: 'П-${nextIdx}2')],
));
});
saveData();
},
child: const Text('+ Ряд', style: TextStyle(fontSize: 12, color: Colors.white)),
),
),
],
),
body: GridView.builder(
padding: const EdgeInsets.all(8),
gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
crossAxisCount: 2, // 2 ряда по ширине экрана -> 4 ряда сразу на одном экране!
crossAxisSpacing: 8,
mainAxisSpacing: 8,
childAspectRatio: 0.72,
),
itemCount: rows.length,
itemBuilder: (, idx) => _buildRowSector(rows[idx]),
),
);
}
Widget _buildRowSector(PrinterRow row) {
return Container(
padding: const EdgeInsets.all(6),
decoration: BoxDecoration(
color: const Color(0xFF161616),
borderRadius: BorderRadius.circular(10),
border: Border.all(color: const Color(0xFF2C2C2C)),
),
child: Column(
children: [
// Заголовок ряда
Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
Text(row.title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white70)),
InkWell(
onTap: () { setState(() => rows.removeWhere((r) => r.id == row.id)); _saveData(); },
child: const Icon(Icons.close, size: 14, color: Colors.grey),
),
],
),
const SizedBox(height: 4),
// 2 линии стеллажей внутри ряда + проход между ними
Expanded(
child: Row(
children: [
Expanded(child: _buildRackColumn(row.leftRack, 'Л')),
Container(
width: 14,
alignment: Alignment.center,
child: RotatedBox(
quarterTurns: 3,
child: Text('ПРОХОД', style: TextStyle(fontSize: 8, letterSpacing: 1.5, color: Colors.white.withOpacity(0.18))),
),
),
Expanded(child: _buildRackColumn(row.rightRack, 'П')),
],
),
),
],
),
);
}
Widget buildRackColumn(List rack, String side) {
return Container(
padding: const EdgeInsets.all(3),
decoration: BoxDecoration(color: const Color(0xFF111111), borderRadius: BorderRadius.circular(6)),
child: Column(
children: [
Expanded(
child: ListView.separated(
itemCount: rack.length,
separatorBuilder: (, __) => const SizedBox(height: 4),
itemBuilder: (_, i) => _buildMiniPrinterTile(rack[i], rack),
),
),
const SizedBox(height: 3),
InkWell(
onTap: () {
setState(() => rack.add(Printer(id: DateTime.now().millisecondsSinceEpoch, name: '$side-${rack.length + 1}')));
_saveData();
},
child: Container(
width: double.infinity,
padding: const EdgeInsets.symmetric(vertical: 2),
decoration: BoxDecoration(color: const Color(0xFF222222), borderRadius: BorderRadius.circular(4)),
child: const Icon(Icons.add, size: 13, color: Colors.grey),
),
),
],
),
);
}
Widget _buildMiniPrinterTile(Printer p, List parentList) {
final diff = p.endTime != null ? p.endTime! - DateTime.now().millisecondsSinceEpoch : 0;
final isRun = p.endTime != null && diff > 0;
final isDone = p.endTime != null && diff <= 0;
return AnimatedBuilder(
animation: pulse,
builder: (, __) => GestureDetector(
onTap: () => _openPrinterSheet(p, parentList),
child: Container(
padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
decoration: BoxDecoration(
color: isRun
? const Color(0xFF172E1A)
: (isDone ? Color.lerp(const Color(0xFF5C1313), const Color(0xFF9E1B1B), _pulse.value)! : const Color(0xFF202020)),
borderRadius: BorderRadius.circular(5),
border: Border.all(
color: isRun ? const Color(0xFF388E3C) : (isDone ? const Color(0xFFFF5252) : const Color(0xFF383838)),
width: 1.2,
),
),
child: Column(
crossAxisAlignment: CrossAxisAlignment.start,
children: [
Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
Expanded(
child: Text(p.name, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
),
if (p.comment.isNotEmpty) const Icon(Icons.sticky_note_2, size: 10, color: Colors.amberAccent),
],
),
const SizedBox(height: 2),
Text(
p.endTime != null ? _formatShort(diff) : 'Свободен',
style: TextStyle(
fontSize: 11,
fontWeight: FontWeight.bold,
color: isDone ? Colors.white : (isRun ? const Color(0xFFA5D6A7) : Colors.grey),
fontFeatures: const [FontFeature.tabularFigures()],
),
),
if (p.comment.isNotEmpty)
Text(
p.comment,
maxLines: 1,
overflow: TextOverflow.ellipsis,
style: const TextStyle(fontSize: 8.5, color: Colors.white60),
),
],
),
),
),
);
}
}
