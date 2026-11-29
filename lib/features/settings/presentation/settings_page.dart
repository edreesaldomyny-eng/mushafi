import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsPage extends StatefulWidget {
  final bool isDark;
  final ValueChanged<bool> onDarkChanged;
  const SettingsPage({super.key, required this.isDark, required this.onDarkChanged});
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  double _fontScale = 1.0;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _fontScale = p.getDouble('fontScale') ?? 1.0);
    });
  }

  Future<void> _exportBackup() async {
    final p = await SharedPreferences.getInstance();
    final data = json.encode({
      'lastPage': p.getInt('lastPage') ?? 1,
      'lastSurah': p.getString('lastSurah') ?? 'الفاتحة',
      'fontScale': p.getDouble('fontScale') ?? 1.0,
      'bookmarks': p.getStringList('bookmarks') ?? [],
    });
    await Clipboard.setData(ClipboardData(text: data));
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ النسخة الاحتياطية إلى الحافظة')));
  }

  Future<void> _importBackup() async {
    final clip = await Clipboard.getData('text/plain');
    if (clip?.text == null) return;
    try {
      final data = json.decode(clip!.text!) as Map;
      final p = await SharedPreferences.getInstance();
      await p.setInt('lastPage', data['lastPage'] ?? 1);
      await p.setString('lastSurah', data['lastSurah'] ?? 'الفاتحة');
      await p.setDouble('fontScale', (data['fontScale'] ?? 1.0).toDouble());
      final bms = (data['bookmarks'] as List?)?.map((e) => e.toString()).toList() ?? [];
      await p.setStringList('bookmarks', bms);
      setState(() => _fontScale = (data['fontScale'] ?? 1.0).toDouble());
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تمت استعادة النسخة الاحتياطية بنجاح')));
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('بيانات النسخة الاحتياطية غير صالحة')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SwitchListTile(
          title: const Text('الوضع الداكن (الليلي)'),
          subtitle: const Text('مريح للقراءة الطويلة في الإضاءة المنخفضة'),
          value: widget.isDark,
          onChanged: widget.onDarkChanged,
        ),
        const Divider(),
        ListTile(
          title: Text('حجم عرض المصحف (${(_fontScale * 100).round()}%)'),
          subtitle: Slider(
            value: _fontScale,
            min: 0.8,
            max: 1.5,
            divisions: 7,
            onChanged: (v) async {
              final p = await SharedPreferences.getInstance();
              await p.setDouble('fontScale', v);
              setState(() => _fontScale = v);
            },
          ),
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.backup_outlined),
          title: const Text('إنشاء نسخة احتياطية محلية'),
          subtitle: const Text('نسخ العلامات المرجعية والإعدادات وآخر موضع'),
          onTap: _exportBackup,
        ),
        ListTile(
          leading: const Icon(Icons.restore_outlined),
          title: const Text('استعادة نسخة احتياطية'),
          subtitle: const Text('استيراد البيانات المحفوظة من الحافظة'),
          onTap: _importBackup,
        ),
        const Divider(),
        const Padding(
          padding: EdgeInsets.all(12),
          child: Text(
            'مصادر البيانات والتراخيص:\n'
            '• نص القرآن الكريم بالرسم العثماني: مشروع تنزيل (https://tanzil.net - Version 1.1) مرخص بموجب CC BY 3.0.\n'
            '• تخطيط الصفحات (604 صفحات، 15 سطراً): وفق مصحف المدينة النبوية برواية حفص عن عاصم.',
            style: TextStyle(fontSize: 12, color: Colors.grey, height: 1.6),
          ),
        ),
      ],
    );
  }
}
