/// The kind of line in the day log. Used only for styling and grouping.
enum LogKind {
  system,
  morning,
  mission,
  speech,
  vote,
  banish,
  night,
  murder,
  breakfast,
  recruit,
  finale,
  player,
}

class LogEntry {
  LogEntry({
    required this.kind,
    required this.text,
    this.speakerId,
    this.speakerName,
    this.day = 1,
    this.reason,
    this.targetId,
  });

  final LogKind kind;
  final String text;
  final String? speakerId;
  final String? speakerName;
  final int day;
  final String? reason;
  final String? targetId;

  Map<String, dynamic> toJson() => {
        'kind': kind.name,
        'text': text,
        if (speakerId != null) 'speakerId': speakerId,
        if (speakerName != null) 'speakerName': speakerName,
        'day': day,
        if (reason != null) 'reason': reason,
        if (targetId != null) 'targetId': targetId,
      };

  factory LogEntry.fromJson(Map<String, dynamic> json) => LogEntry(
        kind: LogKind.values.firstWhere(
          (k) => k.name == json['kind'],
          orElse: () => LogKind.system,
        ),
        text: json['text'] as String? ?? '',
        speakerId: json['speakerId'] as String?,
        speakerName: json['speakerName'] as String?,
        day: json['day'] as int? ?? 1,
        reason: json['reason'] as String?,
        targetId: json['targetId'] as String?,
      );
}
