import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/navigation/app_routes.dart';
import '../../../core/copy/neutral_copy_engine.dart';
import '../../../data/database/database_providers.dart';
import '../../home/application/home_providers.dart';
import '../application/selfie_providers.dart';

/// 应用内相机拍照页：对准此刻的自己，按下快门，再写一句当时的话。
///
/// 照片只保存在应用私有目录，不上传、不评分，只是留下一张可以回看的「此刻」。
class SelfieCapturePage extends ConsumerStatefulWidget {
  const SelfieCapturePage({super.key});

  @override
  ConsumerState<SelfieCapturePage> createState() => _SelfieCapturePageState();
}

class _SelfieCapturePageState extends ConsumerState<SelfieCapturePage>
    with WidgetsBindingObserver {
  final _noteController = TextEditingController();

  CameraController? _controller;
  List<CameraDescription> _cameras = const [];
  int _cameraIndex = 0;

  bool _isInitializing = true;
  bool _permissionDenied = false;
  String? _errorMessage;
  XFile? _captured;
  bool _isSaving = false;
  bool _saved = false;

  SelfieCopy get _copy => CopyStrategy.selfie();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _noteController.dispose();
    _controller?.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 相机资源在后台会被系统回收，回到前台时重新打开，避免出现黑屏取景。
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _controller?.dispose();
      _controller = null;
    } else if (state == AppLifecycleState.resumed &&
        _controller == null &&
        _captured == null &&
        !_saved) {
      _initCamera();
    }
  }

  Future<void> _initCamera() async {
    setState(() {
      _isInitializing = true;
      _permissionDenied = false;
      _errorMessage = null;
    });

    try {
      final cameras = await availableCameras();
      if (!mounted) {
        return;
      }
      if (cameras.isEmpty) {
        setState(() {
          _isInitializing = false;
          _errorMessage = _copy.cameraErrorBody;
        });
        return;
      }

      _cameras = cameras;
      final frontIndex = cameras.indexWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
      );
      _cameraIndex = frontIndex >= 0 ? frontIndex : 0;

      await _startController(_cameras[_cameraIndex]);
    } on CameraException catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isInitializing = false;
        if (_isPermissionError(error)) {
          _permissionDenied = true;
        } else {
          _errorMessage = _copy.cameraErrorBody;
        }
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isInitializing = false;
        _errorMessage = _copy.cameraErrorBody;
      });
    }
  }

  Future<void> _startController(CameraDescription description) async {
    final previous = _controller;
    _controller = null;
    await previous?.dispose();

    final controller = CameraController(
      description,
      ResolutionPreset.high,
      enableAudio: false,
    );

    try {
      await controller.initialize();
    } on CameraException {
      await controller.dispose();
      rethrow;
    }

    if (!mounted) {
      await controller.dispose();
      return;
    }

    setState(() {
      _controller = controller;
      _isInitializing = false;
    });
  }

  bool _isPermissionError(CameraException error) {
    return error.code == 'CameraAccessDenied' ||
        error.code == 'CameraAccessDeniedWithoutPrompt' ||
        error.code == 'CameraAccessRestricted' ||
        error.code == 'AudioAccessDenied';
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2 || _isInitializing) {
      return;
    }

    final nextIndex = (_cameraIndex + 1) % _cameras.length;
    setState(() {
      _isInitializing = true;
      _errorMessage = null;
      _permissionDenied = false;
    });

    try {
      _cameraIndex = nextIndex;
      await _startController(_cameras[nextIndex]);
    } on CameraException {
      if (!mounted) {
        return;
      }
      setState(() {
        _isInitializing = false;
        _errorMessage = _copy.cameraErrorBody;
      });
    }
  }

  Future<void> _takePicture() async {
    final controller = _controller;
    if (controller == null || _captured != null) {
      return;
    }

    try {
      final file = await controller.takePicture();
      if (!mounted) {
        return;
      }
      setState(() {
        _captured = file;
        _errorMessage = null;
      });
    } on CameraException {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = _copy.cameraErrorBody;
      });
    }
  }

  void _retake() {
    setState(() {
      _captured = null;
      _errorMessage = null;
    });
    if (_controller == null) {
      _initCamera();
    }
  }

  Future<void> _save() async {
    final captured = _captured;
    if (captured == null || _isSaving) {
      return;
    }

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await ref
          .read(userProfileRepositoryProvider)
          .saveSelfie(photo: File(captured.path), note: _noteController.text);
      invalidateHomeSurface(ref);
      ref.invalidate(recentSelfiesProvider);
      if (!mounted) {
        return;
      }
      setState(() {
        _saved = true;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorMessage = _copy.cameraErrorBody;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1C1C1E),
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(child: _buildBody(context)),
            Positioned(
              top: 8,
              left: 8,
              child: IconButton(
                onPressed: () => context.pop(),
                icon: const Icon(
                  Icons.close_rounded,
                  color: Color(0xFF8E8E93),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_saved) {
      return _SelfieSavedView(
        copy: _copy,
        onOpenHistory: () => context.pushReplacement(AppRoutes.selfies),
        onBackHome: () => context.go(AppRoutes.home),
      );
    }

    if (_captured != null) {
      return _buildReview(context, _captured!);
    }

    if (_isInitializing) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFF819B8E)),
      );
    }

    if (_permissionDenied) {
      return _SelfieMessageView(
        icon: Icons.photo_camera_back_outlined,
        title: _copy.permissionTitle,
        body: _copy.permissionBody,
        actionLabel: _copy.permissionAction,
        onAction: _initCamera,
      );
    }

    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return _SelfieMessageView(
        icon: Icons.photo_camera_outlined,
        title: _copy.cameraErrorTitle,
        body: _errorMessage ?? _copy.cameraErrorBody,
        actionLabel: _copy.permissionAction,
        onAction: _initCamera,
      );
    }

    return _buildCamera(context, controller);
  }

  Widget _buildCamera(BuildContext context, CameraController controller) {
    return Column(
      children: [
        Expanded(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 56, 24, 8),
              // 预览的比例、旋转与镜像由 CameraPreview 内部按设备方向处理，
              // 这里不要再套一层横向 AspectRatio，否则竖屏预览会被压扁。
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: CameraPreview(controller),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(28, 8, 28, 28),
          child: Column(
            children: [
              Text(
                _copy.captureTitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: const Color(0xFFE5E5EA),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _copy.captureSubtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF8E8E93),
                  height: 1.6,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 56,
                    child: _cameras.length > 1
                        ? IconButton(
                            onPressed: _switchCamera,
                            tooltip: _copy.switchCameraLabel,
                            icon: const Icon(
                              Icons.cameraswitch_outlined,
                              color: Color(0xFF8E8E93),
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  _ShutterButton(
                    label: _copy.shutterLabel,
                    onTap: _takePicture,
                  ),
                  const SizedBox(width: 68),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReview(BuildContext context, XFile captured) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 56, 24, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Image.file(
              File(captured.path),
              fit: BoxFit.cover,
              height: 360,
            ),
          ),
          const SizedBox(height: 20),
          Text(
            _copy.noteLabel,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: const Color(0xFF819B8E),
              fontWeight: FontWeight.w700,
              letterSpacing: 1.2,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _noteController,
            maxLines: 4,
            minLines: 3,
            style: const TextStyle(color: Color(0xFFE5E5EA)),
            decoration: InputDecoration(
              hintText: _copy.noteHint,
              hintStyle: const TextStyle(color: Color(0xFF8E8E93)),
              filled: true,
              fillColor: const Color(0xFF2C2C2E),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 12),
            Text(
              _errorMessage!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: const Color(0xFF8E8E93),
              ),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _isSaving ? null : _save,
            child: Text(_isSaving ? '保存中……' : _copy.saveLabel),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: _isSaving ? null : _retake,
            child: Text(_copy.retakeLabel),
          ),
        ],
      ),
    );
  }
}

class _ShutterButton extends StatelessWidget {
  const _ShutterButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
            color: Colors.transparent,
          ),
          alignment: Alignment.center,
          child: Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFFE5E5EA),
            ),
          ),
        ),
      ),
    );
  }
}

class _SelfieMessageView extends StatelessWidget {
  const _SelfieMessageView({
    required this.icon,
    required this.title,
    required this.body,
    required this.actionLabel,
    required this.onAction,
  });

  final IconData icon;
  final String title;
  final String body;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 48, color: const Color(0xFF819B8E)),
              const SizedBox(height: 24),
              Text(
                title,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: const Color(0xFFE5E5EA),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                body,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF8E8E93),
                  height: 1.7,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(onPressed: onAction, child: Text(actionLabel)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SelfieSavedView extends StatelessWidget {
  const _SelfieSavedView({
    required this.copy,
    required this.onOpenHistory,
    required this.onBackHome,
  });

  final SelfieCopy copy;
  final VoidCallback onOpenHistory;
  final VoidCallback onBackHome;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: const BoxDecoration(
                  color: Color(0xFF2C2C2E),
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.sentiment_satisfied_alt_rounded,
                  size: 34,
                  color: Color(0xFF819B8E),
                ),
              ),
              const SizedBox(height: 28),
              Text(
                copy.savedTitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: const Color(0xFFE5E5EA),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                copy.savedBody,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF8E8E93),
                  height: 1.7,
                ),
              ),
              const SizedBox(height: 28),
              FilledButton(
                onPressed: onOpenHistory,
                child: Text(copy.historyTitle),
              ),
              const SizedBox(height: 8),
              TextButton(onPressed: onBackHome, child: const Text('回首页')),
            ],
          ),
        ),
      ),
    );
  }
}
