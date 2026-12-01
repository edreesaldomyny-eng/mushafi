import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';

class ReciterInfo {
  final String id;
  final String name;
  final String baseUrl;

  const ReciterInfo({
    required this.id,
    required this.name,
    required this.baseUrl,
  });
}

const List<ReciterInfo> kRecitersList = [
  ReciterInfo(
    id: 'sds',
    name: 'عبدالرحمن السديس',
    baseUrl: 'https://server11.mp3quran.net/sds/',
  ),
  ReciterInfo(
    id: 'maher',
    name: 'ماهر المعيقلي',
    baseUrl: 'https://server12.mp3quran.net/maher/',
  ),
  ReciterInfo(
    id: 'afs',
    name: 'مشاري راشد العفاسي',
    baseUrl: 'https://server8.mp3quran.net/afs/',
  ),
  ReciterInfo(
    id: 'basit',
    name: 'عبدالباسط عبدالصمد',
    baseUrl: 'https://server7.mp3quran.net/basit/',
  ),
  ReciterInfo(
    id: 'husr',
    name: 'محمود خليل الحصري',
    baseUrl: 'https://server13.mp3quran.net/husr/',
  ),
  ReciterInfo(
    id: 'minsh',
    name: 'محمد صديق المنشاوي',
    baseUrl: 'https://server10.mp3quran.net/minsh/',
  ),
];

class CentralAudioState {
  final int selectedReciterIndex;
  final int? activeReciterIndex;
  final int? playingSurahNumber;
  final String playingSurahName;
  final bool isPlaying;
  final bool isLoading;
  final double volume;
  final Duration position;
  final Duration duration;
  final Map<String, double> downloadProgress;
  final bool isBulkDownloading;
  final String? errorMessage;

  const CentralAudioState({
    this.selectedReciterIndex = 0,
    this.activeReciterIndex,
    this.playingSurahNumber,
    this.playingSurahName = '',
    this.isPlaying = false,
    this.isLoading = false,
    this.volume = 1.0,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    this.downloadProgress = const {},
    this.isBulkDownloading = false,
    this.errorMessage,
  });

  ReciterInfo get selectedReciter => kRecitersList[selectedReciterIndex];

  ReciterInfo? get activeReciter =>
      activeReciterIndex != null ? kRecitersList[activeReciterIndex!] : null;

  CentralAudioState copyWith({
    int? selectedReciterIndex,
    int? activeReciterIndex,
    bool clearActiveReciter = false,
    int? playingSurahNumber,
    bool clearPlayingSurah = false,
    String? playingSurahName,
    bool? isPlaying,
    bool? isLoading,
    double? volume,
    Duration? position,
    Duration? duration,
    Map<String, double>? downloadProgress,
    bool? isBulkDownloading,
    String? errorMessage,
    bool clearError = false,
  }) {
    return CentralAudioState(
      selectedReciterIndex: selectedReciterIndex ?? this.selectedReciterIndex,
      activeReciterIndex: clearActiveReciter
          ? null
          : (activeReciterIndex ?? this.activeReciterIndex),
      playingSurahNumber: clearPlayingSurah
          ? null
          : (playingSurahNumber ?? this.playingSurahNumber),
      playingSurahName: playingSurahName ?? this.playingSurahName,
      isPlaying: isPlaying ?? this.isPlaying,
      isLoading: isLoading ?? this.isLoading,
      volume: volume ?? this.volume,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      downloadProgress: downloadProgress ?? this.downloadProgress,
      isBulkDownloading: isBulkDownloading ?? this.isBulkDownloading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class CentralAudioController extends StateNotifier<CentralAudioState> {
  static const MethodChannel _lifecycleChannel =
      MethodChannel('com.mushafi/app_lifecycle');

  final AudioPlayer _player = AudioPlayer();
  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 25),
      receiveTimeout: const Duration(minutes: 10),
    ),
  );

  CancelToken? _bulkCancelToken;
  int _playRequestId = 0;

  late final StreamSubscription<PlayerState> _playerStateSub;
  late final StreamSubscription<Duration> _positionSub;
  late final StreamSubscription<Duration?> _durationSub;

  CentralAudioController() : super(const CentralAudioState()) {
    _initStreams();
    _initPlatformLifecycleHandler();
  }

  void _initStreams() {
    _playerStateSub = _player.playerStateStream.listen((playerState) {
      final completed =
          playerState.processingState == ProcessingState.completed;
      if (completed) {
        _player.stop();
        state = state.copyWith(
          isPlaying: false,
          isLoading: false,
          position: Duration.zero,
        );
      } else {
        state = state.copyWith(
          isPlaying: playerState.playing,
          isLoading: playerState.processingState == ProcessingState.loading ||
              playerState.processingState == ProcessingState.buffering,
        );
      }
    });

    _positionSub = _player.positionStream.listen((pos) {
      state = state.copyWith(position: pos);
    });

    _durationSub = _player.durationStream.listen((dur) {
      if (dur != null) {
        state = state.copyWith(duration: dur);
      }
    });
  }

  void _initPlatformLifecycleHandler() {
    _lifecycleChannel.setMethodCallHandler((call) async {
      if (call.method == 'onAppBackgroundedWithScreenOn') {
        if (_player.playing) {
          await _player.pause();
        }
      }
    });
  }

  void selectReciter(int index) {
    if (index < 0 || index >= kRecitersList.length) return;
    state = state.copyWith(selectedReciterIndex: index, clearError: true);
  }

  Future<File> getSurahFile(String reciterId, int surahNumber) async {
    final dir = await getApplicationDocumentsDirectory();
    final audioDir = Directory('${dir.path}/recitations/$reciterId');
    if (!await audioDir.exists()) {
      await audioDir.create(recursive: true);
    }
    final pad = surahNumber.toString().padLeft(3, '0');
    return File('${audioDir.path}/$pad.mp3');
  }

  Future<bool> isSurahDownloaded(String reciterId, int surahNumber) async {
    final file = await getSurahFile(reciterId, surahNumber);
    if (!await file.exists()) return false;
    return (await file.length()) > 1024;
  }

  Future<void> playSurah({
    required int surahNumber,
    required String surahName,
    int? reciterIndex,
  }) async {
    final targetReciterIdx = reciterIndex ?? state.selectedReciterIndex;
    final reciter = kRecitersList[targetReciterIdx];

    // إذا كانت نفس السورة لنفس القارئ قيد التشغيل، نبدّل بين الإيقاف المؤقت والاستئناف
    if (state.playingSurahNumber == surahNumber &&
        state.activeReciterIndex == targetReciterIdx) {
      if (state.isPlaying) {
        await pause();
        return;
      } else if (state.position > Duration.zero) {
        await resume();
        return;
      }
    }

    final currentRequestId = ++_playRequestId;

    try {
      // إيقاف أي تسجيل سابق تمامًا قبل بدء الجديد لمنع تداخل الأصوات
      await _player.stop();

      if (currentRequestId != _playRequestId) return;

      state = state.copyWith(
        selectedReciterIndex: targetReciterIdx,
        activeReciterIndex: targetReciterIdx,
        playingSurahNumber: surahNumber,
        playingSurahName: surahName,
        isLoading: true,
        position: Duration.zero,
        duration: Duration.zero,
        clearError: true,
      );

      final localFile = await getSurahFile(reciter.id, surahNumber);
      final isLocal = await localFile.exists() && (await localFile.length()) > 1024;

      if (currentRequestId != _playRequestId) return;

      if (isLocal) {
        await _player.setFilePath(localFile.path);
      } else {
        final pad = surahNumber.toString().padLeft(3, '0');
        final url = '${reciter.baseUrl}$pad.mp3';
        await _player.setUrl(url);
      }

      if (currentRequestId != _playRequestId) return;

      await _player.setVolume(state.volume);
      await _player.play();
    } catch (e) {
      if (currentRequestId != _playRequestId) return;
      state = state.copyWith(
        isLoading: false,
        isPlaying: false,
        errorMessage: 'تعذر تشغيل السورة. تأكد من الاتصال بالإنترنت أو نزّل السورة.',
      );
    }
  }

  Future<void> pause() async {
    await _player.pause();
  }

  Future<void> resume() async {
    await _player.play();
  }

  Future<void> stop() async {
    _playRequestId++;
    await _player.stop();
    state = state.copyWith(
      isPlaying: false,
      isLoading: false,
      clearPlayingSurah: true,
      clearActiveReciter: true,
      playingSurahName: '',
      position: Duration.zero,
      duration: Duration.zero,
    );
  }

  Future<void> seek(Duration position) async {
    await _player.seek(position);
  }

  Future<void> setVolume(double volume) async {
    final clamped = volume.clamp(0.0, 1.0);
    await _player.setVolume(clamped);
    state = state.copyWith(volume: clamped);
  }

  Future<void> downloadSurah(
    int surahNumber, {
    int? reciterIndex,
    CancelToken? cancelToken,
  }) async {
    final targetReciterIdx = reciterIndex ?? state.selectedReciterIndex;
    final reciter = kRecitersList[targetReciterIdx];
    final key = '${reciter.id}_$surahNumber';

    if (state.downloadProgress.containsKey(key)) return;

    final file = await getSurahFile(reciter.id, surahNumber);
    final tempFile = File('${file.path}.part');
    final pad = surahNumber.toString().padLeft(3, '0');
    final url = '${reciter.baseUrl}$pad.mp3';

    final updatedProgress = Map<String, double>.from(state.downloadProgress);
    updatedProgress[key] = 0.0;
    state = state.copyWith(downloadProgress: updatedProgress, clearError: true);

    try {
      await _dio.download(
        url,
        tempFile.path,
        cancelToken: cancelToken,
        onReceiveProgress: (received, total) {
          if (total > 0) {
            final map = Map<String, double>.from(state.downloadProgress);
            map[key] = (received / total).clamp(0.0, 1.0);
            state = state.copyWith(downloadProgress: map);
          }
        },
      );

      if (await file.exists()) {
        await file.delete();
      }
      await tempFile.rename(file.path);
    } catch (e) {
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
      if (e is! DioException || e.type != DioExceptionType.cancel) {
        state = state.copyWith(
          errorMessage: 'فشل تنزيل السورة رقم $surahNumber.',
        );
      }
    } finally {
      final map = Map<String, double>.from(state.downloadProgress);
      map.remove(key);
      state = state.copyWith(downloadProgress: map);
    }
  }

  Future<void> downloadFullQuranForSelectedReciter() async {
    if (state.isBulkDownloading) return;
    final targetReciterIdx = state.selectedReciterIndex;
    final reciter = kRecitersList[targetReciterIdx];

    _bulkCancelToken = CancelToken();
    state = state.copyWith(isBulkDownloading: true, clearError: true);

    try {
      for (int s = 1; s <= 114; s++) {
        if (_bulkCancelToken?.isCancelled ?? true) break;
        final alreadyDownloaded = await isSurahDownloaded(reciter.id, s);
        if (alreadyDownloaded) continue;

        await downloadSurah(
          s,
          reciterIndex: targetReciterIdx,
          cancelToken: _bulkCancelToken,
        );
      }
    } finally {
      state = state.copyWith(isBulkDownloading: false);
    }
  }

  void cancelBulkDownload() {
    if (_bulkCancelToken != null && !_bulkCancelToken!.isCancelled) {
      _bulkCancelToken!.cancel('User cancelled bulk download');
    }
    state = state.copyWith(isBulkDownloading: false);
  }

  Future<void> deleteSurahAudio(String reciterId, int surahNumber) async {
    final file = await getSurahFile(reciterId, surahNumber);
    if (await file.exists()) {
      await file.delete();
    }
    // تحديث الحالة لإعادة رسم القائمة
    state = state.copyWith();
  }

  @override
  void dispose() {
    _bulkCancelToken?.cancel();
    _playerStateSub.cancel();
    _positionSub.cancel();
    _durationSub.cancel();
    _player.dispose();
    _dio.close();
    super.dispose();
  }
}

final centralAudioProvider =
    StateNotifierProvider<CentralAudioController, CentralAudioState>(
  (ref) => CentralAudioController(),
);
