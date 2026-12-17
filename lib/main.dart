import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';
import 'package:vibration/vibration.dart';

void main() {
  runApp(const PrinterFarmApp());
}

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
  int? endTime; // Время окончания в миллисекундах
  String comment;
  int grams;
  bool alerted;

  Printer({
    required this.id,
    required this.name,
    this.endTime,
    this.comment = '',
    this.grams = 0,
    this.alerted = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'endTime': endTime,
        'comment': comment,
        'grams': grams,
        'alerted': alerted,
      };

  factory Printer.fromJson(Map<String, dynamic> json) => Printer(
        id: json['id'],
        name: json['name'],
        endTime: json['endTime'],
        comment: json['comment'] ?? '',
        grams: json['grams'] ?? 0,
        alerted: json['alerted'] ?? false,
      );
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
  late AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..repeat(reverse: true);

    _loadData();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final String? rawPrinters = prefs.getString('printers_data');
    setState(() {
      totalGrams = prefs.getInt('total_plastic') ?? 0;
      soundEnabled = prefs.getBool('sound_enabled') ?? true;

      if (rawPrinters != null) {
        final List decoded = jsonDecode(rawPrinters);
        printers = decoded.map((e) => Printer.fromJson(e)).toList();
      } else {
        printers = List.generate(
          4,
          (i) => Printer(id: i + 1, name: 'Принтер #${i + 1}'),
        );
      }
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
    if (soundEnabled) {
      FlutterRingtonePlayer().playNotification();
    }
    if (await Vibration.hasVibrator() ?? false) {
      Vibration.vibrate(pattern: [0, 500, 200, 500, 200, 800]);
    }
  }

  String _formatDuration(int ms) {
    if (ms <= 0) return 'ГОТОВО!';
    final totalSec = ms ~/ 1000;
    final h = (totalSec ~/ 3600).toString().padLeft(2, '0');
    final m = ((totalSec % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (totalSec % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  void _showStartDialog(Printer printer) {
    final hoursCtrl = TextEditingController(text: '1');
    final minsCtrl = TextEditingController(text: '30');
    final gramsCtrl = TextEditingController(text: '50');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF222222),
        title: Text('Запуск: ${printer.name}', style: const TextStyle(fontSize: 18)),
        content: Row(
          children: [
            _buildNumInput(hoursCtrl, 'Часы'),
            const SizedBox(width: 8),
            _buildNumInput(minsCtrl, 'Мин'),
            const SizedBox(width: 8),
            _buildNumInput(gramsCtrl, 'Граммы'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Отмена', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2E7D32)),
            onPressed: () {
              final h = int.tryParse(hoursCtrl.text) ?? 0;
              final m = int.tryParse(minsCtrl.text) ?? 0;
              final g = int.tryParse(gramsCtrl.text) ?? 0;
              final totalMs = (h * 3600 + m * 60) * 1000;

              if (totalMs > 0) {
                setState(() {
                  printer.endTime = DateTime.now().millisecondsSinceEpoch + totalMs;
                  printer.grams = g;
                  printer.alerted = false;
                  totalGrams += g;
                });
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

  Widget _buildNumInput(TextEditingController ctrl, String label) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            decoration: InputDecoration(
              filled: true,
              fillColor: const Color(0xFF111111),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
            ),
          ),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
        ],
      ),
    );
  }

  void _editPrinterInfo(Printer printer) {
    final nameCtrl = TextEditingController(text: printer.name);
    final commentCtrl = TextEditingController(text: printer.comment);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF222222),
        title: const Text('Настройки принтера', style: TextStyle(fontSize: 18)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Название принтера'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: commentCtrl,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Комментарий (пластик, деталь)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() => printers.removeWhere((p) => p.id == printer.id));
              _saveData();
              Navigator.pop(ctx);
            },
            child: const Text('Удалить', style: TextStyle(color: Colors.redAccent)),
          ),
          ElevatedButton(
            onPressed: () {
              setState(() {
                printer.name = nameCtrl.text.isEmpty ? 'Принтер' : nameCtrl.text;
                printer.comment = commentCtrl.text;
              });
              _saveData();
              Navigator.pop(ctx);
            },
            child: const Text('Сохранить'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final plasticDisplay = totalGrams >= 1000
        ? '${(totalGrams / 1000).toStringAsFixed(2)} кг ($totalGrams г)'
        : '$totalGrams г';

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF121212),
        elevation: 0,
        title: const Text('3D-Принтеры', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: Icon(soundEnabled ? Icons.notifications_active : Icons.notifications_off,
                color: soundEnabled ? Colors.lightBlueAccent : Colors.grey),
            onPressed: () {
              setState(() => soundEnabled = !soundEnabled);
              _saveData();
              if (soundEnabled) _triggerAlarm();
            },
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF2B5278)),
              onPressed: () {
                setState(() {
                  printers.add(Printer(
                    id: DateTime.now().millisecondsSinceEpoch,
                    name: 'Принтер #${printers.length + 1}',
                  ));
                });
                _saveData();
              },
              child: const Text('+ Принтер', style: TextStyle(color: Colors.white)),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
// Панель учета пластика
Container(
padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
decoration: BoxDecoration(
color: const Color(0xFF1E1E1E),
borderRadius: BorderRadius.circular(10),
border: Border.all(color: const Color(0xFF333333)),
),
child: Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
RichText(
text: TextSpan(
style: const TextStyle(fontSize: 14, color: Colors.white),
children: [
const TextSpan(text: 'Израсходовано: '),
TextSpan(
text: plasticDisplay,
style: const TextStyle(color: Color(0xFF81C784), fontWeight: FontWeight.bold),
),
],
),
),
TextButton(
style: TextButton.styleFrom(
backgroundColor: const Color(0xFF333333),
padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
minimumSize: Size.zero,
),
onPressed: () {
setState(() => totalGrams = 0);
_saveData();
},
child: const Text('Сбросить', style: TextStyle(color: Colors.grey, fontSize: 12)),
),
],
),
),
const SizedBox(height: 12),
// Сетка принтеров
Expanded(
child: GridView.builder(
gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
crossAxisCount: 2,
crossAxisSpacing: 10,
mainAxisSpacing: 10,
childAspectRatio: 0.85,
),
itemCount: printers.length,
itemBuilder: (context, index) => _buildPrinterCard(printers[index]),
),
),
],
),
),
);
}
Widget _buildPrinterCard(Printer printer) {
final now = DateTime.now().millisecondsSinceEpoch;
final bool hasTimer = printer.endTime != null;
final int diff = hasTimer ? printer.endTime! - now : 0;
final bool isRunning = hasTimer && diff > 0;
final bool isFinished = hasTimer && diff <= 0;
return AnimatedBuilder(
animation: _pulseController,
builder: (context, child) {
Color bgColor = const Color(0xFF1E1E1E);
Color borderColor = const Color(0xFF333333);
if (isRunning) {
bgColor = const Color(0xFF162618);
borderColor = const Color(0xFF2E7D32);
} else if (isFinished) {
bgColor = Color.lerp(const Color(0xFF4A1212), const Color(0xFF7A1818), _pulseController.value)!;
borderColor = const Color(0xFFD32F2F);
}
return Container(
padding: const EdgeInsets.all(10),
decoration: BoxDecoration(
color: bgColor,
borderRadius: BorderRadius.circular(12),
border: Border.all(color: borderColor, width: 2),
),
child: Column(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
// Заголовок карточки
Row(
mainAxisAlignment: MainAxisAlignment.spaceBetween,
children: [
Expanded(
child: Text(
printer.name,
style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
overflow: TextOverflow.ellipsis,
),
),
InkWell(
onTap: () => _editPrinterInfo(printer),
child: const Icon(Icons.edit, size: 18, color: Colors.grey),
),
],
),
// Таймер и вес
Column(
children: [
Text(
hasTimer ? _formatDuration(diff) : '00:00:00',
style: TextStyle(
fontSize: 22,
fontWeight: FontWeight.bold,
color: isFinished ? const Color(0xFFFF8A80) : Colors.white,
fontFeatures: const [FontFeature.tabularFigures()],
),
),
Text(
printer.grams > 0 ? 'Деталь: ${printer.grams} г' : '',
style: const TextStyle(fontSize: 11, color: Colors.grey),
),
],
),
// Комментарий (нажмите, чтобы изменить)
GestureDetector(
onTap: () => _editPrinterInfo(printer),
child: Container(
width: double.infinity,
padding: const EdgeInsets.all(6),
decoration: BoxDecoration(
color: Colors.black26,
borderRadius: BorderRadius.circular(6),
border: Border.all(color: Colors.white12),
),
child: Text(
printer.comment.isEmpty ? 'Нажмите для заметки...' : printer.comment,
maxLines: 2,
overflow: TextOverflow.ellipsis,
style: TextStyle(
fontSize: 12,
color: printer.comment.isEmpty ? Colors.grey : Colors.white70,
),
),
),
),
// Кнопка действия
SizedBox(
width: double.infinity,
height: 36,
child: ElevatedButton(
style: ElevatedButton.styleFrom(
backgroundColor: !hasTimer
? const Color(0xFF2E7D32)
: (isFinished ? const Color(0xFFD32F2F) : const Color(0xFF424242)),
shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
),
onPressed: () {
if (!hasTimer) {
_showStartDialog(printer);
} else {
setState(() {
printer.endTime = null;
printer.grams = 0;
printer.alerted = false;
});
_saveData();
}
},
child: Text(
!hasTimer ? 'Запуск' : 'Сброс',
style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
),
),
),
],
),
);
},
);
}
}