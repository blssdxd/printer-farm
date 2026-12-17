class Printer {
  int id;
  String name;
  int? endTime;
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

  factory Printer.fromJson(Map<String, dynamic> j) => Printer(
        id: j['id'],
        name: j['name'],
        endTime: j['endTime'],
        comment: j['comment'] ?? '',
        grams: j['grams'] ?? 0,
        alerted: j['alerted'] ?? false,
      );
}

class PrinterRow {
  int id;
  String title;
  List<Printer> leftRack;
  List<Printer> rightRack;

  PrinterRow({
    required this.id,
    required this.title,
    required this.leftRack,
    required this.rightRack,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'leftRack': leftRack.map((e) => e.toJson()).toList(),
        'rightRack': rightRack.map((e) => e.toJson()).toList(),
      };

  factory PrinterRow.fromJson(Map<String, dynamic> j) => PrinterRow(
        id: j['id'],
        title: j['title'],
        leftRack: (j['leftRack'] as List).map((e) => Printer.fromJson(e)).toList(),
        rightRack: (j['rightRack'] as List).map((e) => Printer.fromJson(e)).toList(),
      );
}
