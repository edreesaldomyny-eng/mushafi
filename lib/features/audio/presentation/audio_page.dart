import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../quran/domain/quran_entities.dart';
import '../data/central_audio_controller.dart';

class AudioPage extends ConsumerStatefulWidget {
  final List<SurahEntity> surahs;

  const AudioPage({super.key, required this.surahs});

  @override
  ConsumerState<AudioPage> createState() => _AudioPageState();
}

class _AudioPageState extends ConsumerState<AudioPage> {
  String _searchQuery = '';

  String _formatDuration(Duration d) {
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    if (hours > 0) {
      return '$hours:$minutes:$seconds';
    }
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    final audioState = ref.watch(centralAudioProvider);
    final controller = ref.read(centralAudioProvider.notifier);
    final selectedReciter = audioState.selectedReciter;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final filteredSurahs = widget.surahs.where((s) {
      if (_searchQuery.isEmpty) return true;
      return s.name.contains(_searchQuery) ||
          s.number.toString() == _searchQuery;
    }).toList();

    return Column(
      children: [
        // بطاقة اختيار القارئ والتحكم في المشغل المركزي
        Container(
          margin: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: isDark
                ? const Color(0xFF13221E)
                : const Color(0xFF0D4F3C).withOpacity(0.06),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: const Color(0xFFC9A227).withOpacity(0.45),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: audioState.selectedReciterIndex,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'اختر القارئ',
                        prefixIcon: const Icon(
                          Icons.record_voice_over_outlined,
                          color: Color(0xFFC9A227),
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                      items: List.generate(
                        kRecitersList.length,
                        (i) => DropdownMenuItem(
                          value: i,
                          child: Text(
                            kRecitersList[i].name,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      onChanged: (v) {
                        if (v != null) controller.selectReciter(v);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (audioState.isBulkDownloading)
                    IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.red.shade700,
                      ),
                      icon: const Icon(Icons.stop, color: Colors.white),
                      tooltip: 'إيقاف تنزيل المصحف كاملًا',
                      onPressed: controller.cancelBulkDownload,
                    )
                  else
                    IconButton.outlined(
                      icon: const Icon(Icons.cloud_download_outlined),
                      tooltip: 'تنزيل القرآن كاملًا لهذا القارئ',
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: const Text('تنزيل المصحف كاملًا'),
                            content: Text(
                              'سيتم تنزيل جميع السور الـ 114 بصوت القارئ ${selectedReciter.name} للاستماع دون إنترنت. هل تريد المتابعة؟',
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx),
                                child: const Text('إلغاء'),
                              ),
                              ElevatedButton(
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  controller.downloadFullQuranForSelectedReciter();
                                },
                                child: const Text('بدء التنزيل'),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                ],
              ),
              if (audioState.isBulkDownloading) ...[
                const SizedBox(height: 8),
                const LinearProgressIndicator(color: Color(0xFFC9A227)),
                const SizedBox(height: 4),
                Text(
                  'جاري تنزيل تلاوات ${selectedReciter.name} في الخلفية...',
                  style: const TextStyle(fontSize: 12),
                ),
              ],
              if (audioState.errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  audioState.errorMessage!,
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                ),
              ],
              if (audioState.playingSurahNumber != null) ...[
                const Divider(height: 18),
                Row(
                  children: [
                    const Icon(
                      Icons.graphic_eq,
                      color: Color(0xFFC9A227),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'سورة ${audioState.playingSurahName} • ${audioState.activeReciter?.name ?? ''}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (audioState.isLoading)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                  ],
                ),
                Slider(
                  value: audioState.position.inSeconds
                      .toDouble()
                      .clamp(
                        0,
                        audioState.duration.inSeconds > 0
                            ? audioState.duration.inSeconds.toDouble()
                            : 1,
                      ),
                  max: audioState.duration.inSeconds > 0
                      ? audioState.duration.inSeconds.toDouble()
                      : 1,
                  activeColor: const Color(0xFF0D4F3C),
                  onChanged: (v) =>
                      controller.seek(Duration(seconds: v.toInt())),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatDuration(audioState.position),
                        style: const TextStyle(fontSize: 11),
                      ),
                      Text(
                        _formatDuration(audioState.duration),
                        style: const TextStyle(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.skip_next),
                      tooltip: 'السورة السابقة',
                      onPressed: audioState.playingSurahNumber! > 1
                          ? () {
                              final prevNum = audioState.playingSurahNumber! - 1;
                              final prevSurah = widget.surahs[prevNum - 1];
                              controller.playSurah(
                                surahNumber: prevSurah.number,
                                surahName: prevSurah.name,
                                reciterIndex: audioState.activeReciterIndex,
                              );
                            }
                          : null,
                    ),
                    IconButton(
                      icon: Icon(
                        audioState.isPlaying
                            ? Icons.pause_circle_filled
                            : Icons.play_circle_fill,
                        size: 42,
                        color: const Color(0xFF0D4F3C),
                      ),
                      onPressed: () => audioState.isPlaying
                          ? controller.pause()
                          : controller.resume(),
                    ),
                    IconButton(
                      icon: const Icon(Icons.stop_circle_outlined, size: 30),
                      tooltip: 'إيقاف التلاوة',
                      onPressed: controller.stop,
                    ),
                    IconButton(
                      icon: const Icon(Icons.skip_previous),
                      tooltip: 'السورة التالية',
                      onPressed: audioState.playingSurahNumber! < 114
                          ? () {
                              final nextNum = audioState.playingSurahNumber! + 1;
                              final nextSurah = widget.surahs[nextNum - 1];
                              controller.playSurah(
                                surahNumber: nextSurah.number,
                                surahName: nextSurah.name,
                                reciterIndex: audioState.activeReciterIndex,
                              );
                            }
                          : null,
                    ),
                    const SizedBox(width: 6),
                    const Icon(Icons.volume_up, size: 18),
                    SizedBox(
                      width: 72,
                      child: Slider(
                        value: audioState.volume,
                        onChanged: controller.setVolume,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        // شريط البحث عن سورة
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: TextField(
            decoration: InputDecoration(
              hintText: 'ابحث عن سورة للتلاوة أو التنزيل...',
              prefixIcon: const Icon(Icons.search),
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onChanged: (v) => setState(() => _searchQuery = v.trim()),
          ),
        ),
        // قائمة السور
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.only(bottom: 16),
            itemCount: filteredSurahs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (ctx, i) {
              final s = filteredSurahs[i];
              final dlKey = '${selectedReciter.id}_${s.number}';
              final dlProgress = audioState.downloadProgress[dlKey];
              final isThisSurahActive =
                  audioState.playingSurahNumber == s.number &&
                      audioState.activeReciterIndex ==
                          audioState.selectedReciterIndex;

              return FutureBuilder<File>(
                future: controller.getSurahFile(selectedReciter.id, s.number),
                builder: (_, snap) {
                  final file = snap.data;
                  final downloaded =
                      file != null && file.existsSync() && file.lengthSync() > 1024;

                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: isThisSurahActive
                          ? const Color(0xFFC9A227)
                          : const Color(0xFF0D4F3C),
                      foregroundColor: isThisSurahActive
                          ? Colors.black
                          : const Color(0xFFC9A227),
                      child: Text('${s.number}'),
                    ),
                    title: Text(
                      'سورة ${s.name}',
                      style: const TextStyle(
                        fontFamily: 'Amiri',
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    subtitle: Text(
                      downloaded
                          ? 'محفوظة للاستماع دون إنترنت'
                          : selectedReciter.name,
                      style: TextStyle(
                        color: downloaded ? const Color(0xFF1B755B) : null,
                        fontSize: 12,
                      ),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (dlProgress != null)
                          SizedBox(
                            width: 28,
                            height: 28,
                            child: CircularProgressIndicator(
                              value: dlProgress > 0 ? dlProgress : null,
                              strokeWidth: 2.5,
                            ),
                          )
                        else if (downloaded)
                          IconButton(
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                            tooltip: 'حذف الملف المحفوظ',
                            onPressed: () async {
                              await controller.deleteSurahAudio(
                                selectedReciter.id,
                                s.number,
                              );
                              if (mounted) setState(() {});
                            },
                          )
                        else
                          IconButton(
                            icon: const Icon(Icons.download_for_offline_outlined),
                            tooltip: 'تنزيل السورة',
                            onPressed: () async {
                              await controller.downloadSurah(s.number);
                              if (mounted) setState(() {});
                            },
                          ),
                        IconButton(
                          icon: Icon(
                            isThisSurahActive && audioState.isPlaying
                                ? Icons.pause_circle
                                : Icons.play_circle,
                            color: const Color(0xFF0D4F3C),
                            size: 34,
                          ),
                          onPressed: () => controller.playSurah(
                            surahNumber: s.number,
                            surahName: s.name,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

/// شريط مشغل مصغر يظهر في جميع الشاشات عند وجود تلاوة نشطة
class MiniAudioPlayerBar extends ConsumerWidget {
  final VoidCallback? onTapOpenAudio;

  const MiniAudioPlayerBar({super.key, this.onTapOpenAudio});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final audioState = ref.watch(centralAudioProvider);
    final controller = ref.read(centralAudioProvider.notifier);

    if (audioState.playingSurahNumber == null) {
      return const SizedBox.shrink();
    }

    return Material(
      elevation: 6,
      color: const Color(0xFF0D4F3C),
      child: InkWell(
        onTap: onTapOpenAudio,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Row(
            children: [
              const Icon(Icons.graphic_eq, color: Color(0xFFC9A227), size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'سورة ${audioState.playingSurahName}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      audioState.activeReciter?.name ?? '',
                      style: const TextStyle(
                        color: Color(0xFFC9A227),
                        fontSize: 11,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: Icon(
                  audioState.isPlaying ? Icons.pause : Icons.play_arrow,
                  color: Colors.white,
                ),
                onPressed: () => audioState.isPlaying
                    ? controller.pause()
                    : controller.resume(),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white70, size: 20),
                onPressed: controller.stop,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
