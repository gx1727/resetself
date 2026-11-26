/// 一条自拍记录：一张「此刻的样子」照片，配上当时写下的一句话。
///
/// 照片文件保存在应用文档目录的 `selfies/` 下，这里只记录文件名与文字。
/// 记这条记录的目的不是打分或打卡，而是让精神面貌有一个可以直观看回去的痕迹。
class SelfieRecord {
  const SelfieRecord({
    required this.id,
    required this.fileName,
    required this.note,
    required this.capturedAt,
  });

  final int id;

  /// 照片文件名（相对 `selfies/` 目录）。
  final String fileName;

  /// 当时写下的文字，可以为空。
  final String note;

  final DateTime capturedAt;

  bool get hasNote => note.trim().isNotEmpty;

  SelfieRecord copyWith({String? note}) {
    return SelfieRecord(
      id: id,
      fileName: fileName,
      note: note ?? this.note,
      capturedAt: capturedAt,
    );
  }

  factory SelfieRecord.fromMap(Map<String, Object?> map) {
    return SelfieRecord(
      id: map['id'] as int? ?? 0,
      fileName: map['file_name'] as String? ?? '',
      note: map['note'] as String? ?? '',
      capturedAt:
          DateTime.tryParse(map['captured_at'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}
