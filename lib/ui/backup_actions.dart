import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/backup.dart';
import '../data/database.dart';
import '../providers.dart';
import '../theme.dart';
import 'appearance_settings.dart';
import 'sync_actions.dart';

final backupServiceProvider = Provider<BackupService>((ref) => BackupService(ref.watch(repositoryProvider)));

String _stamp() {
  final n = DateTime.now();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${n.year}${two(n.month)}${two(n.day)}';
}

// The messenger is captured before any await, so no BuildContext is used afterwards.
void _toast(ScaffoldMessengerState m, String msg) {
  m
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

Future<void> saveTextFile(ScaffoldMessengerState m, String fileName, String text, String ext, String mime) async {
  try {
    final uri = await FilePicker.saveFile(
      dialogTitle: 'บันทึกไฟล์',
      fileName: fileName,
      bytes: utf8.encode(text),
      mimeType: mime,
      type: FileType.custom,
      allowedExtensions: [ext],
    );
    _toast(m, uri == null ? 'ยกเลิกการส่งออก' : 'ส่งออกแล้ว');
  } catch (e) {
    _toast(m, 'ส่งออกไม่สำเร็จ: $e');
  }
}

Future<void> exportWorldJson(BuildContext context, WidgetRef ref) async {
  final m = ScaffoldMessenger.of(context);
  final world = ref.read(activeWorldProvider);
  if (world == null) return;
  final svc = ref.read(backupServiceProvider);
  final text = svc.encode(await svc.exportWorld(world));
  await saveTextFile(m, '${safeFileName(world.name)}_${_stamp()}.nsl.json', text, 'json', 'application/json');
}

Future<void> exportWorldMarkdown(BuildContext context, WidgetRef ref) async {
  final m = ScaffoldMessenger.of(context);
  final world = ref.read(activeWorldProvider);
  if (world == null) return;
  final text = await ref.read(backupServiceProvider).worldMarkdown(world);
  await saveTextFile(m, '${safeFileName(world.name)}.md', text, 'md', 'text/markdown');
}

Future<void> exportEntryMarkdown(BuildContext context, WidgetRef ref, Entry e) async {
  final m = ScaffoldMessenger.of(context);
  final text = await ref.read(backupServiceProvider).entryMarkdown(e);
  await saveTextFile(m, '${safeFileName(e.title)}.md', text, 'md', 'text/markdown');
}

/// Picks a backup file and imports it as a new world, then switches to it.
Future<void> importWorldJson(BuildContext context, WidgetRef ref) async {
  final m = ScaffoldMessenger.of(context);
  final String text;
  try {
    final file = await FilePicker.pickFile(
      dialogTitle: 'เลือกไฟล์สำรอง',
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (file == null) return;
    text = utf8.decode(await file.readAsBytes());
  } catch (e) {
    _toast(m, 'เปิดไฟล์ไม่สำเร็จ: $e');
    return;
  }
  try {
    final r = await ref.read(backupServiceProvider).importWorld(text);
    ref.read(worldChoiceProvider.notifier).set(r.world.id);
    ref.read(selectedIdProvider.notifier).set(null);
    ref.read(typeFilterProvider.notifier).set(null);
    ref.read(statusFilterProvider.notifier).set(null);
    ref.read(tagFilterProvider.notifier).set(null);
    ref.read(queryProvider.notifier).set('');
    final skipped = r.skipped == 0 ? '' : ' (ข้ามความสัมพันธ์ที่ไม่สมบูรณ์ ${r.skipped})';
    _toast(m, 'นำเข้า “${r.world.name}” แล้ว: ${r.entries} รายการ, ${r.relations} ความสัมพันธ์$skipped');
  } on BackupException catch (e) {
    _toast(m, e.message);
  } catch (e) {
    _toast(m, 'นำเข้าไม่สำเร็จ: $e');
  }
}

/// Writes the automatic backups right now and says where they are.
Future<void> backupNow(BuildContext context, WidgetRef ref) async {
  final m = ScaffoldMessenger.of(context);
  final auto = ref.read(autoBackupProvider);
  final files = await auto.run();
  final dir = await auto.folder().then<String>((d) => d.path, onError: (_) => '');
  _toast(m, files.isEmpty ? 'ไม่มีอะไรเปลี่ยนจากสำเนาล่าสุด\n$dir' : 'สำรองแล้ว ${files.length} โลก\n$dir');
}

/// The groups of settings. On PC the dialog shows one at a time; Android shows them all in one list.
enum SettingsSection {
  theme('ธีมและสีเน้น', Icons.palette_outlined),
  backup('สำรองข้อมูล', Icons.history),
  sync('ซิงก์ระหว่างเครื่อง', Icons.sync),
  publish('ส่งออกเพื่อเผยแพร่', Icons.description_outlined),
  about('เกี่ยวกับ', Icons.info_outline);

  const SettingsSection(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Backup / export actions. Shown as a page on Android and a dialog on PC.
/// With [section] set, only that group is built.
class SettingsPanel extends ConsumerWidget {
  const SettingsPanel({super.key, this.section});
  final SettingsSection? section;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final world = ref.watch(activeWorldProvider);
    final count = ref.watch(allEntriesProvider).length;

    Widget tile(IconData icon, String title, String sub, VoidCallback? onTap) => ListTile(
          leading: Icon(icon, color: C.accent),
          title: Text(title, style: T.ui(15, w: FontWeight.w500)),
          subtitle: Text(sub, style: T.ui(12, color: C.inkSoft)),
          onTap: onTap,
        );
    Widget heading(String s) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
          child: Text(s, style: T.ui(12, w: FontWeight.w600, color: C.inkFaint)),
        );

    final mode = ref.watch(themeModeProvider);
    final themes = ref.watch(themeControllerProvider);
    bool show(SettingsSection x) => section == null || section == x;
    return ListView(shrinkWrap: true, children: [
      if (show(SettingsSection.theme)) ...[
      heading(themes == null ? 'ธีม' : 'ธีมและสีเน้น'),
      if (themes != null)
        AppearanceSettings(controller: themes)
      else
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: SegmentedButton<ThemeMode>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: ThemeMode.system, icon: const Icon(Icons.brightness_auto, size: 18), label: Text('ตามระบบ', style: T.ui(13))),
            ButtonSegment(value: ThemeMode.light, icon: const Icon(Icons.light_mode_outlined, size: 18), label: Text('สว่าง', style: T.ui(13))),
            ButtonSegment(value: ThemeMode.dark, icon: const Icon(Icons.dark_mode_outlined, size: 18), label: Text('กลางคืน', style: T.ui(13))),
          ],
          selected: {mode},
          onSelectionChanged: (s) => ref.read(themeModeProvider.notifier).set(s.first),
        ),
      ),
      ],
      if (show(SettingsSection.about)) ...[
      heading('โลกปัจจุบัน'),
      ListTile(
        title: Text(world?.name ?? '…', style: T.serif(18, w: FontWeight.w700)),
        subtitle: Text('$count รายการ', style: T.ui(12, color: C.inkSoft)),
      ),
      if (section == SettingsSection.about)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Text('NSL Lyra — สมุดโลกนิยายสำหรับนักเขียน ข้อมูลทั้งหมดอยู่ในเครื่องของคุณ สำรองและซิงก์ได้จากเมนูด้านซ้าย', style: T.ui(13, color: C.inkSoft, h: 1.6)),
        ),
      ],
      if (show(SettingsSection.backup)) ...[
      heading('สำรองข้อมูล'),
      tile(Icons.upload_file, 'ส่งออกโลกนี้เป็น JSON', 'ไฟล์สำรองครบทุกรายการ ความสัมพันธ์ และลิงก์ — ย้ายระหว่าง PC กับ Android ได้',
          world == null ? null : () => exportWorldJson(context, ref)),
      tile(Icons.download, 'นำเข้าจากไฟล์ JSON', 'สร้างเป็นโลกใหม่ ไม่ทับข้อมูลเดิม', () => importWorldJson(context, ref)),
      tile(Icons.history, 'สำรองอัตโนมัติ', 'สำเนาล่าสุด 10 ครั้งต่อโลก เก็บในโฟลเดอร์ของแอปทุกครั้งที่เปิด — กดเพื่อสำรองตอนนี้และดูตำแหน่งไฟล์',
          () => backupNow(context, ref)),
      ],
      if (show(SettingsSection.sync)) ...[
      heading('ซิงก์ระหว่างเครื่อง (PC ↔ Android)'),
      tile(Icons.wifi_tethering, 'รับซิงก์ผ่าน Wi-Fi', 'เครื่องนี้รอให้อีกเครื่องเชื่อมต่อ — แสดงที่อยู่และรหัส', () => showHostDialog(context)),
      tile(Icons.sync, 'ซิงก์กับอีกเครื่อง', 'ใส่ที่อยู่และรหัสจากเครื่องที่กด “รับซิงก์” — รวมข้อมูลทุกโลกสองทาง', () => showConnectDialog(context)),
      tile(Icons.drive_file_move_outline, 'ส่งออกไฟล์ซิงก์', 'ทุกโลกในไฟล์เดียว ส่งต่อด้วย Drive, OneDrive หรือ USB ก็ได้', () => exportSyncFile(context, ref)),
      tile(Icons.merge_type, 'รวมจากไฟล์ซิงก์', 'เอาไฟล์ซิงก์จากอีกเครื่องมารวม (ไม่ทับ — รวมตามที่แก้ล่าสุด)', () => mergeSyncFile(context, ref)),
      ],
      if (show(SettingsSection.publish)) ...[
      heading('ส่งออกเพื่ออ่านหรือเผยแพร่'),
      tile(Icons.description_outlined, 'ส่งออกทั้งโลกเป็น Markdown', 'ไฟล์เดียว จัดกลุ่มตามประเภท',
          world == null ? null : () => exportWorldMarkdown(context, ref)),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Text('ส่งออกรายการเดียวเป็น Markdown ได้จากเมนูในหน้ารายการนั้น', style: T.ui(12, color: C.inkFaint)),
      ),
      ],
    ]);
  }
}

Future<void> showSettingsDialog(BuildContext context) => showDialog<void>(
      context: context,
      builder: (_) => const _SettingsDialog(),
    );

/// PC: title bar, a list of groups on the left and the chosen group on the right.
class _SettingsDialog extends StatefulWidget {
  const _SettingsDialog();

  @override
  State<_SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<_SettingsDialog> {
  SettingsSection _section = SettingsSection.theme;

  @override
  Widget build(BuildContext context) {
    final box = MediaQuery.sizeOf(context);
    final wide = box.width >= 760;
    final nav = [
      for (final x in SettingsSection.values)
        Material(
          key: ValueKey('settings-${x.name}'),
          color: x == _section ? C.selected : Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: R.c(10)),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(() => _section = x),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(mainAxisSize: wide ? MainAxisSize.max : MainAxisSize.min, children: [
                Icon(x.icon, size: 20, color: x == _section ? C.accent : C.inkSoft),
                const SizedBox(width: 10),
                Text(x.label, style: T.ui(14, w: x == _section ? FontWeight.w600 : FontWeight.w500, color: x == _section ? C.ink : C.inkSoft)),
              ]),
            ),
          ),
        ),
    ];
    return Dialog(
      backgroundColor: C.bg,
      insetPadding: const EdgeInsets.all(24),
      shape: RoundedRectangleBorder(borderRadius: R.c(16), side: BorderSide(color: C.line)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 1100, maxHeight: box.height < 800 ? box.height - 48 : 760),
        child: Column(children: [
          Container(
            height: 64,
            padding: const EdgeInsets.only(left: 24, right: 12),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: C.line))),
            child: Row(children: [
              Expanded(child: Text('ตั้งค่า', style: T.ui(20, w: FontWeight.w700))),
              IconButton(tooltip: 'ปิด', icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
            ]),
          ),
          Expanded(
            child: wide
                ? Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Container(
                      width: 240,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: C.bgPanel, border: Border(right: BorderSide(color: C.line))),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final n in nav) ...[n, const SizedBox(height: 4)]]),
                    ),
                    Expanded(child: _content()),
                  ])
                : Column(children: [
                    SingleChildScrollView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.all(8), child: Row(children: nav)),
                    Expanded(child: _content()),
                  ]),
          ),
        ]),
      ),
    );
  }

  Widget _content() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        child: SettingsPanel(key: ValueKey(_section), section: _section),
      );
}

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: C.bg,
          surfaceTintColor: Colors.transparent,
          title: Text('ตั้งค่า', style: T.ui(16, w: FontWeight.w600)),
        ),
        body: const SettingsPanel(),
      );
}

