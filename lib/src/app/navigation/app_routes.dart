class AppRoutes {
  static const bootstrap = '/bootstrap';
  static const onboarding = '/welcome';
  static const vacuumMode = '/vacuum';
  static const vacuumFocus = '/vacuum/focus';
  static const restructureMorning = '/restructure/morning';
  static const restructureSetup = '/restructure/setup';

  /// 带"修改上一次回答"标记的重构向导入口。
  static const restructureSetupEdit = '/restructure/setup?mode=edit';
  static const home = '/home';
  static const restructureHub = '/restructure';
  static const insights = '/insights';
  static const settings = '/settings';
  static const dailyCheckin = '/checkin';
  static const daytimeInterrupt = '/interrupt';
  static const actionFeedback = '/feedback';
  static const sos = '/sos';

  /// 自拍记录历史页。
  static const selfies = '/selfies';

  /// 应用内相机拍照页。
  static const selfieCapture = '/selfies/capture';
}
