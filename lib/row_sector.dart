import 'package:flutter/material.dart';
import 'farm_models.dart';

class RowSectorWidget extends StatelessWidget {
  final PrinterRow row;
  final Animation<double> pulse;
  final VoidCallback onDeleteRow;
  final VoidCallback onChanged;
  final void Function(Printer p, List<Printer> rack) onTapPrinter;

  const RowSectorWidget({
    super.key,
    required this.row,
    required this.pulse,
    required this.onDeleteRow,
    required this.onChanged,
    required this.onTapPrinter,
  });

  String _formatShort(int ms) {
    if (ms <= 0) return 'ГОТОВО';
    final sec = ms ~/ 1000;
    final h = (sec ~/ 3600).toString().padLeft(2, '0');
    final m = ((sec % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: const Color(0xFF161616),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF2C2C2C)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(row.title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white70)),
              InkWell(onTap: onDeleteRow, child: const Icon(Icons.close, size: 14, color: Colors.grey)),
            ],
          ),
          const SizedBox(height: 5),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _buildRack(row.leftRack, 'Л')),
                Container(
                  width: 14,
                  alignment: Alignment.center,
                  child: RotatedBox(
                    quarterTurns: 3,
                    child: Text('ПРОХОД', style: TextStyle(fontSize: 8, letterSpacing: 1.5, color: Colors.white.withOpacity(0.18))),
                  ),
                ),
                Expanded(child: _buildRack(row.rightRack, 'П')),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRack(List<Printer> rack, String side) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: const Color(0xFF111111), borderRadius: BorderRadius.circular(6)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < rack.length; i++) ...[
            if (i > 0) const SizedBox(height: 4),
            _buildTile(rack[i], rack),
          ],
          const SizedBox(height: 4),
          InkWell(
            onTap: () {
              rack.add(Printer(id: DateTime.now().millisecondsSinceEpoch, name: '$side-${rack.length + 1}'));
              onChanged();
            },
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 3),
              decoration: BoxDecoration(color: const Color(0xFF222222), borderRadius: BorderRadius.circular(4)),
              child: const Icon(Icons.add, size: 13, color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTile(Printer p, List<Printer> rack) {
    final diff = p.endTime != null ? p.endTime! - DateTime.now().millisecondsSinceEpoch : 0;
    final isRun = p.endTime != null && diff > 0;
    final isDone = p.endTime != null && diff <= 0;

    return AnimatedBuilder(
      animation: pulse,
      builder: (_, __) => GestureDetector(
        onTap: () => onTapPrinter(p, rack),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          decoration: BoxDecoration(
            color: isRun ? const Color(0xFF172E1A) : (isDone ? Color.lerp(const Color(0xFF5C1313), const Color(0xFF9E1B1B), pulse.value)! : const Color(0xFF202020)),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: isRun ? const Color(0xFF388E3C) : (isDone ? const Color(0xFFFF5252) : const Color(0xFF383838)), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(child: Text(p.name, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis)),
                  if (p.comment.isNotEmpty) const Icon(Icons.sticky_note_2, size: 10, color: Colors.amberAccent),
                ],
              ),
              const SizedBox(height: 1),
              Text(
                p.endTime != null ? _formatShort(diff) : 'Свободен',
                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: isDone ? Colors.white : (isRun ? const Color(0xFFA5D6A7) : Colors.grey), fontFeatures: const [FontFeature.tabularFigures()]),
              ),
              if (p.comment.isNotEmpty)
                Text(p.comment, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 8.5, color: Colors.white60)),
            ],
          ),
        ),
      ),
    );
  }
}
