import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;

import '../../../app/navigation/app_routes.dart';
import '../../../core/copy/neutral_copy_engine.dart';
import '../../../core/widgets/app_page_scaffold.dart';
import '../../../data/database/database_providers.dart';
import '../../../data/models/selfie_record.dart';
import '../application/selfie_providers.dart';

/// 自拍记录历史页：按时间倒序回看每一张「此刻的样子」。
class SelfieHistoryPage extends ConsumerWidget {
  const SelfieHistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final copy = CopyStrategy.selfie();
    final recordsAsync = ref.watch(recentSelfiesProvider);
    final directoryPath = ref.watch(selfieDirectoryPathProvider).valueOrNull;
    void openCapture() => context.push(AppRoutes.selfieCapture);

    return AppPageScaffold(
      title: copy.historyTitle,
      subtitle: copy.historySubtitle,
      actions: [
        IconButton(
          onPressed: openCapture,
          tooltip: copy.captureCta,
          icon: const Icon(Icons.add_a_photo_outlined),
        ),
      ],
      child: recordsAsync.when(
        data: (records) {
          if (records.isEmpty) {
            return _SelfieEmptyView(copy: copy, onCapture: openCapture);
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                onPressed: openCapture,
                icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                label: Text(copy.captureCta),
              ),
              const SizedBox(height: 20),
              for (final record in records) ...[
                _SelfieTile(
                  record: record,
                  directoryPath: directoryPath,
                  copy: copy,
                ),
                const SizedBox(height: 16),
              ],
            ],
          );
        },
        loading: () => const Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (error, stackTrace) => Text(
          '暂时读不到自拍记录。',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: const Color(0xFF8E8E93),
          ),
        ),
      ),
    );
  }
}

class _SelfieEmptyView extends StatelessWidget {
  const _SelfieEmptyView({required this.copy, required this.onCapture});

  final SelfieCopy copy;
  final VoidCallback onCapture;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          const Icon(
            Icons.sentiment_satisfied_alt_outlined,
            size: 48,
            color: Color(0xFF819B8E),
          ),
          const SizedBox(height: 20),
          Text(
            copy.historyEmpty,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: const Color(0xFF8E8E93),
              height: 1.6,
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: onCapture,
            icon: const Icon(Icons.add_a_photo_outlined, size: 18),
            label: Text(copy.captureCta),
          ),
        ],
      ),
    );
  }
}

class _SelfieTile extends ConsumerWidget {
  const _SelfieTile({
    required this.record,
    required this.directoryPath,
    required this.copy,
  });

  final SelfieRecord record;
  final String? directoryPath;
  final SelfieCopy copy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0xFFF0F0F0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SelfieThumbnail(
            record: record,
            directoryPath: directoryPath,
            copy: copy,
            onTap: () => _openViewer(context, record, directoryPath, copy),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.hasNote ? record.note : copy.emptyNoteValue,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: record.hasNote
                        ? const Color(0xFF2D2D2D)
                        : const Color(0xFFB0B0B5),
                    height: 1.5,
                    fontStyle: record.hasNote
                        ? FontStyle.normal
                        : FontStyle.italic,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _formatSelfieTime(record.capturedAt),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF8E8E93),
                  ),
                ),
              ],
            ),
          ),
          PopupMenuButton<_SelfieAction>(
            icon: const Icon(
              Icons.more_horiz_rounded,
              color: Color(0xFF8E8E93),
            ),
            onSelected: (action) {
              switch (action) {
                case _SelfieAction.editNote:
                  _editSelfieNote(context, ref, record, copy);
                case _SelfieAction.delete:
                  _deleteSelfie(context, ref, record, copy);
              }
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: _SelfieAction.editNote,
                child: Text(copy.editNoteLabel),
              ),
              PopupMenuItem(
                value: _SelfieAction.delete,
                child: Text(copy.deleteLabel),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _SelfieAction { editNote, delete }

void _openViewer(
  BuildContext context,
  SelfieRecord record,
  String? directoryPath,
  SelfieCopy copy,
) {
  if (directoryPath == null || record.fileName.isEmpty) {
    return;
  }
  final file = File(p.join(directoryPath, record.fileName));
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => _SelfieViewerPage(file: file, record: record, copy: copy),
    ),
  );
}

/// 全屏查看页：可双指放大、拖动，看清照片本来的样子。
class _SelfieViewerPage extends StatelessWidget {
  const _SelfieViewerPage({
    required this.file,
    required this.record,
    required this.copy,
  });

  final File file;
  final SelfieRecord record;
  final SelfieCopy copy;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFF000000),
      body: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              child: Center(
                child: Image.file(
                  file,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => const Icon(
                    Icons.image_not_supported_outlined,
                    color: Color(0xFF8E8E93),
                    size: 48,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: media.padding.top + 8,
            left: 8,
            child: IconButton(
              onPressed: () => Navigator.of(context).pop(),
              tooltip: copy.cancelLabel,
              icon: const Icon(Icons.close_rounded, color: Color(0xFFE5E5EA)),
            ),
          ),
          Positioned(
            top: media.padding.top + 20,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Text(
                copy.viewerHint,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF8E8E93),
                  fontSize: 12.5,
                ),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: media.padding.bottom + 24,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  record.hasNote ? record.note : copy.emptyNoteValue,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFFE5E5EA), height: 1.5),
                ),
                const SizedBox(height: 6),
                Text(
                  _formatSelfieTime(record.capturedAt),
                  style: const TextStyle(
                    color: Color(0xFF8E8E93),
                    fontSize: 12.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SelfieThumbnail extends StatelessWidget {
  const _SelfieThumbnail({
    required this.record,
    required this.directoryPath,
    required this.copy,
    required this.onTap,
  });

  final SelfieRecord record;
  final String? directoryPath;
  final SelfieCopy copy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const size = 76.0;

    final placeholder = Container(
      width: size,
      height: size,
      color: const Color(0xFFF0F2F0),
      alignment: Alignment.center,
      child: const Icon(
        Icons.image_not_supported_outlined,
        color: Color(0xFF8E8E93),
      ),
    );

    final file = directoryPath == null || record.fileName.isEmpty
        ? null
        : File(p.join(directoryPath!, record.fileName));

    return Semantics(
      button: file != null,
      label: file != null ? copy.viewPhotoLabel : null,
      child: GestureDetector(
        onTap: file != null ? onTap : null,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: file == null
              ? placeholder
              : Image.file(
                  file,
                  width: size,
                  height: size,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => placeholder,
                ),
        ),
      ),
    );
  }
}

Future<void> _editSelfieNote(
  BuildContext context,
  WidgetRef ref,
  SelfieRecord record,
  SelfieCopy copy,
) async {
  final controller = TextEditingController(text: record.note);
  final updated = await showDialog<String>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(copy.editNoteLabel),
      content: TextField(
        controller: controller,
        maxLines: 4,
        minLines: 3,
        autofocus: true,
        decoration: InputDecoration(
          hintText: copy.noteHint,
          border: const OutlineInputBorder(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: Text(copy.cancelLabel),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.of(dialogContext).pop(controller.text.trim()),
          child: const Text('保存'),
        ),
      ],
    ),
  );
  controller.dispose();

  if (updated == null) {
    return;
  }

  await ref
      .read(userProfileRepositoryProvider)
      .updateSelfieNote(record.id, updated);
  ref.invalidate(recentSelfiesProvider);
  ref.invalidate(latestSelfieProvider);
}

Future<void> _deleteSelfie(
  BuildContext context,
  WidgetRef ref,
  SelfieRecord record,
  SelfieCopy copy,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(copy.deleteConfirmTitle),
      content: Text(copy.deleteConfirmBody),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(copy.cancelLabel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(copy.deleteLabel),
        ),
      ],
    ),
  );

  if (confirmed != true) {
    return;
  }

  await ref.read(userProfileRepositoryProvider).deleteSelfie(record);
  ref.invalidate(recentSelfiesProvider);
  ref.invalidate(latestSelfieProvider);
  ref.invalidate(todaySelfieCountProvider);
}

String _formatSelfieTime(DateTime time) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(time.year, time.month, time.day);
  final clock =
      '${time.hour.toString().padLeft(2, '0')}:'
      '${time.minute.toString().padLeft(2, '0')}';

  final difference = today.difference(day).inDays;
  if (difference == 0) {
    return '今天 $clock';
  }
  if (difference == 1) {
    return '昨天 $clock';
  }
  if (time.year == now.year) {
    return '${time.month}月${time.day}日 $clock';
  }
  return '${time.year}年${time.month}月${time.day}日 $clock';
}
