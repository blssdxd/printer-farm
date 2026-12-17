import 'package:flutter/material.dart';
import 'farm_models.dart';

void showPrinterSheet({
  required BuildContext context,
  required Printer p,
  required List<Printer> parentList,
  required void Function(int addGrams) onUpdate,
}) {
  final hCtrl = TextEditingController(text: '1');
  final mCtrl = TextEditingController(text: '30');
  final gCtrl = TextEditingController(text: '50');
  final nameCtrl = TextEditingController(text: p.name);
  final commCtrl = TextEditingController(text: p.comment);
  final isRunning = p.endTime != null;

  Widget miniNum(TextEditingController ctrl, String label) => Expanded(
        child: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder(), isDense: true),
        ),
      );

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: const Color(0xFF1C1C1C),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(left: 16, right: 16, top: 16, bottom: MediaQuery.of(ctx).viewInsets.bottom + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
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
                  parentList.removeWhere((item) => item.id == p.id);
                  onUpdate(0);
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
            decoration: const InputDecoration(labelText: 'Заметка (деталь, цвет пластика)', border: OutlineInputBorder(), isDense: true),
          ),
          const SizedBox(height: 12),
          if (!isRunning) ...[
            Row(children: [miniNum(hCtrl, 'Часы'), const SizedBox(width: 8), miniNum(mCtrl, 'Мин'), const SizedBox(width: 8), miniNum(gCtrl, 'Пластик (г)')]),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    p.name = nameCtrl.text.isEmpty ? 'Принтер' : nameCtrl.text;
                    p.comment = commCtrl.text;
                    onUpdate(0);
                    Navigator.pop(ctx);
                  },
                  child: const Text('Сохранить заметку'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(backgroundColor: isRunning ? const Color(0xFFD32F2F) : const Color(0xFF2E7D32)),
                  onPressed: () {
                    p.name = nameCtrl.text.isEmpty ? 'Принтер' : nameCtrl.text;
                    p.comment = commCtrl.text;
                    int added = 0;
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
                        added = g;
                      }
                    }
                    onUpdate(added);
                    Navigator.pop(ctx);
                  },
                  child: Text(isRunning ? 'Сбросить' : 'Запуск', style: const TextStyle(color: Colors.white)),
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
