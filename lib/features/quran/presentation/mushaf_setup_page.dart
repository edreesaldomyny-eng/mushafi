import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../data/mushaf_package_manager.dart';

class MushafSetupPage extends StatefulWidget {
  final VoidCallback onInstalled;

  const MushafSetupPage({
    super.key,
    required this.onInstalled,
  });

  @override
  State<MushafSetupPage> createState() => _MushafSetupPageState();
}

class _MushafSetupPageState extends State<MushafSetupPage> {
  final MushafPackageManager _manager = MushafPackageManager();

  CancelToken? _cancelToken;

  double _progress = 0;
  bool _downloading = false;
  bool _installed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _checkInstallation();
  }

  Future<void> _checkInstallation() async {
    try {
      final installed = await _manager.isInstalled();

      if (!mounted) return;

      setState(() {
        _installed = installed;
      });

      if (installed) {
        widget.onInstalled();
      }
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _error = 'تعذر التحقق من ملفات المصحف.';
      });
    }
  }

  Future<void> _startDownload() async {
    if (_downloading || _installed) return;

    setState(() {
      _downloading = true;
      _progress = 0;
      _error = null;
    });

    _cancelToken = CancelToken();

    try {
      await _manager.downloadAndInstall(
        cancelToken: _cancelToken,
        onProgress: (value) {
          if (!mounted) return;

          setState(() {
            _progress = value.clamp(0.0, 1.0).toDouble();
          });
        },
      );

      if (!mounted) return;

      setState(() {
        _downloading = false;
        _installed = true;
        _progress = 1;
      });

      widget.onInstalled();
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _downloading = false;

        final isCancelled =
    e is DioException && e.type == DioExceptionType.cancel;

_error = isCancelled
    ? 'تم إيقاف التنزيل. يمكنك استكماله لاحقًا.'
    : 'تعذر تثبيت حزمة المصحف. تحقق من الإنترنت وحاول مجددًا.';
      });
    }
  }

  void _cancelDownload() {
    if (_cancelToken != null && !_cancelToken!.isCancelled) {
      _cancelToken!.cancel('User cancelled download');
    }
  }

  @override
  Widget build(BuildContext context) {
    const darkGreen = Color(0xFF103D32);
    const gold = Color(0xFFD6B56D);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F6F0),
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        color: darkGreen,
                        borderRadius: BorderRadius.circular(32),
                      ),
                      child: const Icon(
                        Icons.menu_book_rounded,
                        color: gold,
                        size: 62,
                      ),
                    ),
                    const SizedBox(height: 28),
                    const Text(
                      'مرحبًا بك في مصحفي',
                      style: TextStyle(
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                        color: darkGreen,
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'للاستمتاع بمصحف المدينة النبوية '
                      'بصفحاته الأصلية، نحتاج إلى تنزيل '
                      'حزمة المصحف مرة واحدة.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.9,
                        color: Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 30),
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFFE8E3D5),
                        ),
                      ),
                      child: Column(
                        children: [
                          _infoRow(
                            Icons.auto_stories,
                            '604 صفحة من مصحف المدينة',
                          ),
                          const SizedBox(height: 14),
                          _infoRow(
                            Icons.text_fields,
                            'خطوط المصحف المخصصة',
                          ),
                          const SizedBox(height: 14),
                          _infoRow(
                            Icons.wifi_off,
                            'القراءة دون إنترنت بعد التثبيت',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 28),
                    if (_downloading) ...[
                      LinearProgressIndicator(
                        value: _progress,
                        minHeight: 9,
                        borderRadius: BorderRadius.circular(20),
                        backgroundColor: Colors.black12,
                        color: darkGreen,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'جاري تنزيل وتجهيز المصحف '
                        '${(_progress * 100).toStringAsFixed(0)}٪',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: darkGreen,
                        ),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton(
                        onPressed: _cancelDownload,
                        child: const Text('إيقاف التنزيل'),
                      ),
                    ] else if (_error != null) ...[
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.red,
                          height: 1.7,
                        ),
                      ),
                      const SizedBox(height: 16),
                      _mainButton(
                        darkGreen,
                        gold,
                        'إعادة المحاولة',
                        _startDownload,
                      ),
                    ] else if (!_installed) ...[
                      _mainButton(
                        darkGreen,
                        gold,
                        'تنزيل حزمة المصحف',
                        _startDownload,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'التنزيل مطلوب عند الاستخدام الأول فقط.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String title) {
    return Row(
      children: [
        const SizedBox(width: 4),
        Icon(icon, color: const Color(0xFFB18B43), size: 23),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 14),
          ),
        ),
      ],
    );
  }

  Widget _mainButton(
    Color green,
    Color gold,
    String title,
    VoidCallback onPressed,
  ) {
    return SizedBox(
      width: double.infinity,
      height: 54,
      child: ElevatedButton(
        onPressed: onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: green,
          foregroundColor: gold,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
