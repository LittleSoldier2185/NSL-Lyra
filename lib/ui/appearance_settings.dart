import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:nsl_ui/nsl_ui.dart' as nsl;

import '../theme.dart';
import 'backup_actions.dart';

/// Settings → ธีมและสีเน้น: light/night mode + accent (preset / custom) from the shared UI core,
/// the theme list (built-in, user files), import / export of `.nslt` files and "reset everything".
/// Only shown when the shared theme controller is available (not in safe mode).
class AppearanceSettings extends StatelessWidget {
  const AppearanceSettings({super.key, required this.controller});

  final nsl.NslThemeController controller;

  /// Theme files are small (the core refuses > 64 KB); stop before decoding anything bigger.
  static const maxThemeBytes = 64 * 1024;

  void _say(ScaffoldMessengerState m, String msg) => m
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));

  Future<void> _import(BuildContext context) async {
    final m = ScaffoldMessenger.of(context);
    try {
      // Any file type: Android has no registered type for `.nslt`; the parser decides what is acceptable.
      final file = await FilePicker.pickFile(dialogTitle: 'เลือกไฟล์ธีม (.nslt)', type: FileType.any);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > maxThemeBytes) {
        _say(m, 'ไฟล์ธีมใหญ่เกินไป (เกิน 64 KB)');
        return;
      }
      final r = await controller.importThemeText(utf8.decode(bytes, allowMalformed: true));
      if (!r.ok) {
        _say(m, 'นำเข้าไม่สำเร็จ: ${r.errors.isEmpty ? 'ไฟล์ไม่ถูกต้อง' : r.errors.first}');
        return;
      }
      await controller.select(r.id);
      _say(m, r.warnings.isEmpty ? 'นำเข้าและใช้ธีมแล้ว' : 'นำเข้าและใช้ธีมแล้ว (${r.warnings.first})');
    } catch (e) {
      _say(m, 'เปิดไฟล์ไม่สำเร็จ: $e');
    }
  }

  Future<void> _export(BuildContext context, nsl.NslThemeSpec spec) async {
    final m = ScaffoldMessenger.of(context);
    final text = controller.exportThemeText(spec.id);
    if (text == null) return;
    await saveTextFile(m, '${spec.id}.nslt', text, 'nslt', 'application/json');
  }

  Future<void> _delete(BuildContext context, nsl.NslThemeSpec spec) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('ลบธีม “${spec.name}” ?', style: T.ui(16, w: FontWeight.w600)),
        content: Text('ลบไฟล์ธีมออกจากเครื่องนี้ (แอป NSL อื่นที่ใช้ธีมนี้จะกลับไปใช้ธีมในตัว)', style: T.ui(14)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('ยกเลิก')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text('ลบ', style: TextStyle(color: C.danger))),
        ],
      ),
    );
    if (ok == true) await controller.deleteTheme(spec.id);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: controller,
        builder: (context, _) {
          final active = controller.settings.activeThemeId;
          Widget row({required Key key, required String title, String? sub, required bool selected, required VoidCallback onTap, Widget? trailing}) =>
              ListTile(
                key: key,
                dense: true,
                leading: Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: selected ? C.accent : C.inkFaint, size: 22),
                title: Text(title, style: T.ui(15, w: selected ? FontWeight.w600 : FontWeight.w400)),
                subtitle: sub == null ? null : Text(sub, style: T.ui(12, color: C.inkSoft)),
                trailing: trailing,
                onTap: onTap,
              );
          final users = controller.userThemes;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: nsl.NslAppearancePanel(value: controller.appearance, onChanged: controller.setAppearance),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Text('ธีม', style: T.ui(12, w: FontWeight.w600, color: C.inkFaint)),
            ),
            row(
              key: const ValueKey('theme-paper'),
              title: 'กระดาษอุ่น',
              sub: 'ค่าเริ่มต้นของ Lyra',
              selected: active == null,
              onTap: () => controller.select(null),
            ),
            row(
              key: const ValueKey('theme-default'),
              title: 'NSL Default',
              sub: 'ธีมกลางของแอป NSL',
              selected: active == nsl.kBuiltinDefaultId,
              onTap: () => controller.select(nsl.kBuiltinDefaultId),
            ),
            for (final t in users)
              row(
                key: ValueKey('theme-${t.id}'),
                title: t.name,
                sub: 'ไฟล์ธีมของคุณ',
                selected: active == t.id,
                onTap: () => controller.select(t.id),
                trailing: PopupMenuButton<String>(
                  tooltip: 'จัดการธีม',
                  icon: Icon(Icons.more_vert, color: C.inkSoft, size: 20),
                  onSelected: (v) => v == 'export' ? _export(context, t) : _delete(context, t),
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'export', child: Text('ส่งออกเป็นไฟล์ .nslt', style: T.ui(14))),
                    PopupMenuItem(value: 'delete', child: Text('ลบธีมนี้', style: T.ui(14, color: C.danger))),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                OutlinedButton.icon(
                  key: const ValueKey('theme-import'),
                  onPressed: () => _import(context),
                  icon: const Icon(Icons.file_open_outlined, size: 18),
                  label: Text('นำเข้าธีม (.nslt)', style: T.ui(13)),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('theme-reset'),
                  onPressed: () async {
                    await controller.select(null);
                    await controller.setAppearance(nsl.NslAppearance.none);
                  },
                  icon: const Icon(Icons.restart_alt, size: 18),
                  label: Text('คืนค่าเริ่มต้นทั้งหมด', style: T.ui(13)),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                'สร้างธีมเองได้ที่ NSL Palette แล้วนำเข้าไฟล์ .nslt ที่นี่ — บน Windows วางไฟล์ในโฟลเดอร์ Documents\\NSL\\Themes ก็ใช้ได้ทันที',
                style: T.ui(12, color: C.inkFaint),
              ),
            ),
          ]);
        },
      );
}
