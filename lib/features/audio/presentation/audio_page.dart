import 'dart:io';
import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:dio/dio.dart';
import '../../quran/domain/quran_entities.dart';

const List kReciters = [
  {'id': 'sds', 'name': 'عبدالرحمن السديس', 'url': 'https://server11.mp3quran.net/sds/'},
  {'id': 'maher', 'name': 'ماهر المعيقلي', 'url': 'https://server12.mp3quran.net/maher/'},
  {'id': 'afs', 'name': 'مشاري راشد العفاسي', 'url': 'https://server8.mp3quran.net/afs/'},
  {'id': 'basit', 'name': 'عبدالباسط عبدالصمد', 'url': 'https://server7.mp3quran.net/basit/'},
  {'id': 'husr', 'name': 'محمود خليل الحصري', 'url': 'https://server13.mp3quran.net/husr/'},
  {'id': 'minsh', 'name': 'محمد صديق المنشاوي', 'url': 'https://server10.mp3quran.net/minsh/'},
];

class AudioPage extends StatefulWidget {
  final List<SurahEntity> surahs;
  const AudioPage({super.key, required this.surahs});
  @override
  State<AudioPage> createState() => _AudioPageState();
}

class _AudioPageState extends State<AudioPage> {
  final AudioPlayer _player = AudioPlayer();
  int _reciterIdx = 0;
  int _playingSurah = 0;
  bool _isPlaying = false;
  double _volume = 1.0;
  Duration _pos = Duration.zero;
  Duration _dur = Duration.zero;
  final Set<String> _downloading = {};

  @override
  void initState() {
    super.initState();
    _player.playerStateStream.listen((st) {
      if (mounted) setState(() => _isPlaying = st.playing);
    });
    _player.positionStream.listen((p) {
      if (mounted) setState(() => _pos = p);
    });
    _player.durationStream.listen((d) {
      if (mounted && d != null) setState(() => _dur = d);
    });
  }

  Future<File> _audioFile(String rId, int sNum) async {
    final dir = await getApplicationDocumentsDirectory();
    final pad = sNum.toString().padLeft(3, '0');
    return File('${dir.path}/rec_$rId\_$pad.mp3');
  }

  Future<void> _playSurah(int sNum) async {
    final r = kReciters[_reciterIdx] as Map;
    final f = await _audioFile(r['id'], sNum);
    setState(() => _playingSurah = sNum);
    if (await f.exists()) {
      await _player.setFilePath(f.path);
    } else {
      final pad = sNum.toString().padLeft(3, '0');
      await _player.setUrl('${r['url']}$pad.mp3');
    }
    await _player.play();
  }

  @override
  Widget build(BuildContext context) {
    final reciter = kReciters[_reciterIdx] as Map;
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          color: const Color(0xFF0D4F3C).withOpacity(0.08),
          child: Column(
            children: [
              DropdownButtonFormField<int>(
                value: _reciterIdx,
                decoration: const InputDecoration(labelText: 'اختر القارئ', border: OutlineInputBorder()),
                items: List.generate(kReciters.length, (i) => DropdownMenuItem(value: i, child: Text((kReciters[i] as Map)['name']))),
                onChanged: (v) {
                  if (v != null) {
                    _player.stop();
                    setState(() { _reciterIdx = v; _playingSurah = 0; });
                  }
                },
              ),
              if (_playingSurah > 0) ...[
                Slider(
                  value: _pos.inSeconds.toDouble().clamp(0, _dur.inSeconds > 0 ? _dur.inSeconds.toDouble() : 1),
                  max: _dur.inSeconds > 0 ? _dur.inSeconds.toDouble() : 1,
                  onChanged: (v) => _player.seek(Duration(seconds: v.toInt())),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton(icon: const Icon(Icons.skip_next), onPressed: _playingSurah > 1 ? () => _playSurah(_playingSurah - 1) : null),
                    IconButton(
                      icon: Icon(_isPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill, size: 38, color: const Color(0xFF0D4F3C)),
                      onPressed: () => _isPlaying ? _player.pause() : _player.play(),
                    ),
                    IconButton(icon: const Icon(Icons.stop_circle_outlined), onPressed: () { _player.stop(); setState(() => _playingSurah = 0); }),
                    IconButton(icon: const Icon(Icons.skip_previous), onPressed: _playingSurah < 114 ? () => _playSurah(_playingSurah + 1) : null),
                    const Icon(Icons.volume_up, size: 18),
                    SizedBox(
                      width: 80,
                      child: Slider(value: _volume, onChanged: (v) { setState(() => _volume = v); _player.setVolume(v); }),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            itemCount: widget.surahs.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (ctx, i) {
              final s = widget.surahs[i];
              final key = '${reciter['id']}_${s.number}';
              final isDl = _downloading.contains(key);
              return FutureBuilder<File>(
                future: _audioFile(reciter['id'], s.number),
                builder: (_, snap) {
                  final downloaded = snap.data?.existsSync() ?? false;
                  return ListTile(
                    title: Text('سورة ${s.name}', style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(downloaded ? 'محفوظة للاستماع دون إنترنت' : reciter['name']),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (isDl)
                          const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                        else if (downloaded)
                          IconButton(
                            icon: const Icon(Icons.delete_forever, color: Colors.red),
                            tooltip: 'حذف الملف المحفوظ',
                            onPressed: () async {
                              await snap.data!.delete();
                              setState(() {});
                            },
                          )
                        else
                          IconButton(
                            icon: const Icon(Icons.download_for_offline_outlined),
                            tooltip: 'تنزيل السورة',
                            onPressed: () async {
                              setState(() => _downloading.add(key));
                              try {
                                final f = await _audioFile(reciter['id'], s.number);
                                final pad = s.number.toString().padLeft(3, '0');
                                await Dio().download('${reciter['url']}$pad.mp3', f.path);
                              } finally {
                                if (mounted) setState(() => _downloading.remove(key));
                              }
                            },
                          ),
                        IconButton(
                          icon: Icon(_playingSurah == s.number && _isPlaying ? Icons.pause_circle : Icons.play_circle, color: const Color(0xFF0D4F3C), size: 32),
                          onPressed: () => (_playingSurah == s.number && _isPlaying) ? _player.pause() : _playSurah(s.number),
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
