import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const PrinterFarmApp());

class PrinterFarmApp extends StatelessWidget {
  const PrinterFarmApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ферма 3D-принтеров',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: const Color(0xFF121212),
        colorScheme: const ColorScheme.dark(primary: Color(0xFF2B5278)),
      ),
      home: const FarmScreen(),
    );
  }
}

class Printer {
  int id;
  String name;
  int? endTime;
  String comment;
  int grams;
  bool alerted;

  Printer({required this.id, required this.name, this.endTime, this.comment = '', this.grams = 0, this.alerted = false});

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'endTime': endTime, 'comment': comment, 'grams': grams, 'alerted': alerted};
  factory Printer.fromJson(Map<String, dynamic> j) => Printer(id: j['id'], name: j['name'], endTime: j['endTime'], comment: j['comment'] ?? '', grams: j['grams'] ?? 0, alerted: j['alerted'] ?? false);
}

class FarmScreen extends StatefulWidget {
  const FarmScreen({super.key});
  @override
  State<FarmScreen> createState() => _FarmScreenState();
}

class _FarmScreenState extends State<FarmScreen> with SingleTickerProviderStateMixin {
  List<Printer> printers = [];
  int totalGrams = 0;
  bool soundEnabled = true;
  Timer? _ticker;
  late AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..repeat(reverse: true);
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
    final raw = prefs.getString('printers_data');
    setState(() {
      totalGrams = prefs.getInt('total_plastic') ?? 0;
      soundEnabled = prefs.getBool('sound_enabled') ?? true;
      printers = raw != null
          ? (jsonDecode(raw) as List).map((e) => Printer.fromJson(e)).toList()
          : List.generate(4, (i) => Printer(id: i + 1, name: 'Принтер #${i + 1}'));
    });
  }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('printers_data', jsonEncode(printers.map((e) => e.toJson()).toList()));
    await prefs.setInt('total_plastic', totalGrams);
    await prefs.setBool('sound_enabled', soundEnabled);
  }

  void _onTick() {
    final now = DateTime.now().millisecondsSinceEpoch;
    bool needSave = false;
    for (var p in printers) {
      if (p.endTime != null && p.endTime! <= now && !p.alerted) {
        p.alerted = true;
        needSave = true;
        _triggerAlarm();
      }
    }
    if (needSave) _saveData();
    if (mounted) setState(() {});
  }

  Future<void> _triggerAlarm() async {
    for (int i = 0; i < 3; i++) {
      if (soundEnabled) await SystemSound.play(SystemSoundType.alert);
      await HapticFeedback.vibrate();
      await Future.delayed(const Duration(milliseconds: 400));
    }
  }

  String _formatDuration(int ms) {
    if (ms <= 0) return 'ГОТОВО!';
    final sec = ms ~/ 1000;
    return '${(sec ~/ 3600).toString().padLeft(2, '0')}:${((sec % 3600) ~/ 60).toString().padLeft(2, '0')}:${(sec % 60).toString().padLeft(2, '0')}';
  }

  void _showStartDialog(Printer printer) {
    final hCtrl = TextEditingController(text: '1'), mCtrl = TextEditingController(text: '30'), gCtrl = TextEditingController(text: '50');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF222222),
        title: Text('Запуск: ${printer.name}', style: const TextStyle(fontSize: 18)),
        content: Row(children: [_numInput(hCtrl, 'Часы'), const SizedBox(width: 8), _numInput(mCtrl, 'Мин'), const SizedBox(width: 8), _numInput(gCtrl, 'Граммы')]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Отмена', style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2E7D32)),
            onPressed: () {
              final ms = ((int.tryParse(hCtrl.text) ?? 0) * 3600 + (int.tryParse(mCtrl.text) ?? 0) * 60) * 1000;
              final g = int.tryParse(gCtrl.text) ?? 0;
              if (ms > 0) {
                setState(() { printer.endTime = DateTime.now().millisecondsSinceEpoch + ms; printer.grams = g; printer.alerted = false; totalGrams += g; });
                _saveData();
              }
              Navigator.pop(ctx);
            },
            child: const Text('Старт', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _numInput(TextEditingController ctrl, String label) => Expanded(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: ctrl, keyboardType: TextInputType.number, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold), decoration: InputDecoration(filled: true, fillColor: const Color(0xFF111111), border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)), contentPadding: const EdgeInsets.symmetric(vertical: 10))),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        ]),
      );

  void _editPrinter(Printer printer) {
    final nCtrl = TextEditingController(text: printer.name), cCtrl = TextEditingController(text: printer.comment);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF222222),
        title: const Text('Настройки', style: TextStyle(fontSize: 18)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: nCtrl, decoration: const InputDecoration(labelText: 'Название')),
          const SizedBox(height: 12),
          TextField(controller: cCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Комментарий')),
        ]),
        actions: [
          TextButton(onPressed: () { setState(() => printers.removeWhere((p) => p.id == printer.id)); _saveData(); Navigator.pop(ctx); }, child: const Text('Удалить', style: TextStyle(color: Colors.redAccent))),
          ElevatedButton(onPressed: () { setState(() { printer.name = nCtrl.text.isEmpty ? 'Принтер' : nCtrl.text; printer.comment = cCtrl.text; }); _saveData(); Navigator.pop(ctx); }, child: const Text('Сохранить')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final plasticStr = totalGrams >= 1000 ? '${(totalGrams / 1000).toStringAsFixed(2)} кг ($totalGrams г)' : '$totalGrams г';
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF121212),
        title: const Text('3D-Принтеры', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(icon: Icon(soundEnabled ? Icons.notifications_active : Icons.notifications_off, color: soundEnabled ? Colors.lightBlueAccent : Colors.grey), onPressed: () { setState(() => soundEnabled = !soundEnabled); _saveData(); if (soundEnabled) _triggerAlarm(); }),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2B5278)), onPressed: () { setState(() => printers.add(Printer(id: DateTime.now().millisecondsSinceEpoch, name: 'Принтер #${printers.length + 1}'))); _saveData(); }, child: const Text('+ Принтер', style: TextStyle(color: Colors.white))),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: const Color(0xFF1E1E1E), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFF333333))),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('Израсходовано: $plasticStr', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF81C784))),
              TextButton(style: TextButton.styleFrom(backgroundColor: const Color(0xFF333333), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4), minimumSize: Size.zero), onPressed: () { setState(() => totalGrams = 0); _saveData(); }, child: const Text('Сбросить', style: TextStyle(color: Colors.grey, fontSize: 12))),
            ]),
          ),
          const SizedBox(height: 12),
          Expanded(child: GridView.builder(gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 0.85), itemCount: printers.length, itemBuilder: (_, i) => _buildCard(printers[i]))),
        ]),
      ),
    );
  }

  Widget _buildCard(Printer p) {
    final diff = p.endTime != null ? p.endTime! - DateTime.now().millisecondsSinceEpoch : 0;
    final isRun = p.endTime != null && diff > 0, isDone = p.endTime != null && diff <= 0;
    return AnimatedBuilder(
      animation: _pulse,
      builder: (_, __) => Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isRun ? const Color(0xFF162618) : (isDone ? Color.lerp(const Color(0xFF4A1212), const Color(0xFF7A1818), _pulse.value)! : const Color(0xFF1E1E1E)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isRun ? const Color(0xFF2E7D32) : (isDone ? const Color(0xFFD32F2F) : const Color(0xFF333333)), width: 2),
),
child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
Expanded(child: Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15), overflow: TextOverflow.ellipsis)),
InkWell(onTap: () => _editPrinter(p), child: const Icon(Icons.edit, size: 18, color: Colors.grey)),
]),
Column(children: [
Text(p.endTime != null ? _formatDuration(diff) : '00:00:00', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: isDone ? const Color(0xFFFF8A80) : Colors.white, fontFeatures: const [FontFeature.tabularFigures()])),
Text(p.grams > 0 ? 'Деталь: ${p.grams} г' : '', style: const TextStyle(fontSize: 11, color: Colors.grey)),
]),
GestureDetector(
onTap: () => _editPrinter(p),
child: Container(width: double.infinity, padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(6), border: Border.all(color: Colors.white12)), child: Text(p.comment.isEmpty ? 'Заметка...' : p.comment, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: p.comment.isEmpty ? Colors.grey : Colors.white70))),
),
SizedBox(
width: double.infinity,
height: 36,
child: ElevatedButton(
style: ElevatedButton.styleFrom(backgroundColor: p.endTime == null ? const Color(0xFF2E7D32) : (isDone ? const Color(0xFFD32F2F) : const Color(0xFF424242)), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6))),
onPressed: () {
if (p.endTime == null) { _showStartDialog(p); } else { setState(() { p.endTime = null; p.grams = 0; p.alerted = false; }); _saveData(); }
},
child: Text(p.endTime == null ? 'Запуск' : 'Сброс', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
),
),
]),
),
);
}
}
