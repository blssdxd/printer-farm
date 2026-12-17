import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'farm_models.dart';
import 'printer_sheet.dart';
import 'row_sector.dart';

void main() => runApp(const PrinterFarmApp());

class PrinterFarmApp extends StatelessWidget {
  const PrinterFarmApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Карта 3D-фермы',
      debugShowCheckedModeBanner: false,
      theme: ThemeData.dark().copyWith(scaffoldBackgroundColor: const Color(0xFF0E0E0E)),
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
            leftRack: [Printer(id: 11, name: 'Л-1'), Printer(id: 12, name: 'Л-2')],
            rightRack: [Printer(id: 13, name: 'П-1'), Printer(id: 14, name: 'П-2')],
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
                  final n = rows.length + 1;
                  rows.add(PrinterRow(
                    id: DateTime.now().millisecondsSinceEpoch,
                    title: 'Ряд $n',
                    leftRack: [Printer(id: DateTime.now().millisecondsSinceEpoch + 1, name: 'Л-1')],
                    rightRack: [Printer(id: DateTime.now().millisecondsSinceEpoch + 2, name: 'П-1')],
                  ));
                });
                _saveData();
              },
              child: const Text('+ Ряд', style: TextStyle(fontSize: 12, color: Colors.white)),
            ),
          ),
        ],
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(8),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 0.72,
        ),
        itemCount: rows.length,
        itemBuilder: (_, idx) => RowSectorWidget(
          row: rows[idx],
          pulse: _pulse,
          onDeleteRow: () { setState(() => rows.removeAt(idx)); _saveData(); },
          onChanged: () { setState(() {}); _saveData(); },
          onTapPrinter: (p, rack) => showPrinterSheet(
            context: context,
            p: p,
            parentList: rack,
            onUpdate: (addG) { setState(() => totalGrams += addG); _saveData(); },
          ),
        ),
      ),
    );
  }
}
