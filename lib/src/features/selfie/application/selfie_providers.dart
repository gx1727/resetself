import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/database/database_providers.dart';
import '../../../data/models/selfie_record.dart';

/// 全部自拍记录，按时间倒序，最新的排在最前面。供历史页回看。
final recentSelfiesProvider = FutureProvider.autoDispose<List<SelfieRecord>>((
  ref,
) {
  return ref.watch(userProfileRepositoryProvider).getSelfieRecords();
});

/// 最近一张自拍，供首页「此刻状态」卡片引用；还没拍过返回 null。
final latestSelfieProvider = FutureProvider.autoDispose<SelfieRecord?>((ref) {
  return ref.watch(userProfileRepositoryProvider).getLatestSelfie();
});

/// 今天已经拍了几张自拍，用于首页提示与校验后的引导文案。
final todaySelfieCountProvider = FutureProvider.autoDispose<int>((ref) {
  return ref
      .watch(userProfileRepositoryProvider)
      .countSelfiesOn(DateTime.now());
});

/// 自拍照片目录路径，供历史页拼出每个文件的位置。
final selfieDirectoryPathProvider = FutureProvider<String>((ref) {
  return ref.watch(userProfileRepositoryProvider).getSelfieDirectoryPath();
});
