import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/backup.dart';

class BackupPage extends StatefulWidget {
  const BackupPage({super.key, required this.store});
  final BackupStore store;
  @override
  State<BackupPage> createState() => _BackupPageState();
}

class _BackupPageState extends State<BackupPage> {
  static const files = MethodChannel('daily_events/backup');
  bool busy = false;
  String status = '';

  Future<void> transfer(bool exporting) async {
    setState(() {
      busy = true;
      status = '';
    });
    try {
      if (exporting) {
        final saved = await files.invokeMethod<bool>(
          'save',
          await widget.store.exportBackup(),
        );
        if (saved == true) status = '备份已导出';
      } else {
        final source = await files.invokeMethod<String>('open');
        if (source == null || !mounted) return;
        final backup = EventBackup.parse(source);
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('合并到本机？'),
            content: Text(
              '备份包含 ${backup.events.length} 个事件、${backup.drafts.length} 份草稿。相同 ID 的事件或草稿保留本机版本，只添加缺少的记录。',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('确认导入'),
              ),
            ],
          ),
        );
        if (confirmed != true || !mounted) return;
        final (events, drafts) = await widget.store.restoreBackup(backup);
        status =
            '已导入 $events 个事件、$drafts 份草稿，跳过 ${backup.events.length + backup.drafts.length - events - drafts} 条重复记录';
      }
    } on PlatformException catch (error) {
      status = error.code == 'size' || error.message == '备份超过 32 MiB'
          ? '备份超过 32 MiB'
          : '文件读写失败，请重试';
    } catch (_) {
      status = exporting ? '导出失败，请重试' : '导入失败，请检查备份文件。本机记录已保留。';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(title: const Text('备份与恢复')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text('将事件和草稿保存为 JSON 文件，或从已有备份合并到本机。'),
          ListTile(
            leading: const Icon(Icons.file_upload_outlined),
            title: const Text('导出备份'),
            onTap: busy ? null : () => transfer(true),
          ),
          ListTile(
            leading: const Icon(Icons.file_download_outlined),
            title: const Text('导入备份'),
            onTap: busy ? null : () => transfer(false),
          ),

          if (status.isNotEmpty)
            Semantics(liveRegion: true, child: Text(status)),
        ],
      ),
    ),
  );
}
