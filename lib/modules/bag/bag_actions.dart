
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app/theme.dart';
import '../../offline/trip_repository.dart';
import '../../trips/models.dart';
import '../../widgets/common.dart';
import 'bag_page.dart';

const _mimes = {
  'pdf': 'application/pdf',
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'webp': 'image/webp',
  'gif': 'image/gif',
  'heic': 'image/heic',
  'heif': 'image/heif',
};

String mimeFor(String fileName) => _mimes[fileName.split('.').last.toLowerCase()] ?? 'application/octet-stream';

/// "Add to Mei": scan with the camera, a PDF or photo, a link or a note.
Future<void> showAddSheet(BagController c, BagGroup group) {
  Widget option(IconData icon, String title, String sub, Color bg, Color fg, Future<void> Function() onTap) => Material(
    color: bg,
    borderRadius: BorderRadius.circular(22),
    child: InkWell(
      borderRadius: BorderRadius.circular(22),
      onTap: () {
        Get.back();
        onTap();
      },
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(13)),
              child: Icon(icon, color: fg),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: heading(15, weight: FontWeight.w800)),
                Text(sub, style: body(12, color: AppColors.muted)),
              ],
            ),
          ],
        ),
      ),
    ),
  );

  return Get.bottomSheet(
      backgroundColor: AppColors.card,
    isScrollControlled: true,
    SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(width: 44, height: 5, decoration: BoxDecoration(color: AppColors.line, borderRadius: BorderRadius.circular(9)))),
            const SizedBox(height: 10),
            Row(
              children: [
                const Nestiy(NestiyPose.travel, size: 68),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Add to ${group.name}', style: heading(22)),
                      Text('What would you like to pack?', style: body(13, color: AppColors.muted)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.45,
              children: [
                option(Icons.photo_camera_outlined, 'Scan with camera', 'Tickets, passport, visa', AppColors.skyTint, AppColors.chimney, () => _scan(c, group)),
                option(Icons.upload_file_rounded, 'PDF or photo', 'From files or gallery', AppColors.peach, AppColors.roof, () => _pickFile(c, group)),
                option(Icons.link_rounded, 'Link', 'Bookings, e-tickets', AppColors.lavender, AppColors.wing, () => _addLink(c, group)),
                option(Icons.sticky_note_2_outlined, 'Note', 'Booking refs, addresses', AppColors.mint, AppColors.mintText, () => _addNote(c, group)),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Photos are made smaller to save space. Largest file ${formatBytes(c.bag.value?.maxFileBytes ?? 10485760)}. Uses your Nestiy account’s storage, shared with Smart Office.',
              textAlign: TextAlign.center,
              style: body(12, color: AppColors.muted),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _scan(BagController c, BagGroup group) async {
  final XFile? shot;
  try {
    // Kept sharp enough to read, but much smaller than the camera's original.
    shot = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 2400, maxHeight: 2400, imageQuality: 85);
  } on PlatformException {
    showMessage('My Holiday can’t use the camera. Allow it in your phone’s settings.', error: true);
    return;
  }
  if (shot == null) return;
  final name = await textInputDialog('Name this document', initial: 'Scan ${DateFormat('d MMM HH.mm').format(DateTime.now())}', action: 'Add', maxLength: 160);
  if (name == null) return;
  await _addFile(c, group, await shot.readAsBytes(), 'scan.jpg', name);
}

Future<void> _pickFile(BagController c, BagGroup group) async {
  final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: _mimes.keys.toList());
  for (final f in files) {
    var bytes = await f.readAsBytes();
    var name = f.name;
    // Big photos are made smaller first (still sharp enough to read), like the website does.
    if (mimeFor(name).startsWith('image/') && mimeFor(name) != 'image/gif' && bytes.length > 1500000) {
      try {
        bytes = await FlutterImageCompress.compressWithList(bytes, minWidth: 2400, minHeight: 2400, quality: 85);
        name = '${name.replaceFirst(RegExp(r'\.[A-Za-z0-9]+$'), '')}.jpg';
      } catch (_) {
        // Keep the original if the phone can't shrink it.
      }
    }
    await _addFile(c, group, bytes, name, '');
  }
}

Future<void> _addFile(BagController c, BagGroup group, Uint8List bytes, String fileName, String name) async {
  final max = c.bag.value?.maxFileBytes ?? 10485760;
  if (bytes.length > max) {
    showMessage('“$fileName” is too big. The largest file is ${formatBytes(max)}.', error: true);
    return;
  }
  await busy(
    () => c.run((r) => r.addItem(c.tripId, group.id, BagKind.file, name: name, bytes: bytes, fileName: fileName, mime: mimeFor(fileName)), done: 'Added to ${group.name}.'),
    label: 'Packing…',
  );
}

Future<void> _addLink(BagController c, BagGroup group) async {
  final r = await _twoFields('Add a link to ${group.name}', 'Web link (https://…)', 'Name (optional)', keyboard: TextInputType.url);
  if (r == null) return;
  if (!RegExp(r'^https?://\S+$', caseSensitive: false).hasMatch(r.$1)) {
    showMessage('Enter a web link that starts with http:// or https://', error: true);
    return;
  }
  await c.run((repo) => repo.addItem(c.tripId, group.id, BagKind.link, url: r.$1, name: r.$2), done: 'Link added.');
}

Future<void> _addNote(BagController c, BagGroup group) async {
  final r = await _twoFields('Add a note to ${group.name}', 'Booking references, addresses, phone numbers, insurance policy…', 'Name (optional)', multiline: true);
  if (r == null) return;
  await c.run((repo) => repo.addItem(c.tripId, group.id, BagKind.text, text: r.$1, name: r.$2), done: 'Note added.');
}

/// A dialog with the main field first and a name below.
Future<(String, String)?> _twoFields(String title, String mainLabel, String nameLabel, {String main = '', String name = '', bool multiline = false, TextInputType? keyboard}) {
  final a = TextEditingController(text: main), b = TextEditingController(text: name);
  return Get.dialog<(String, String)>(
    barrierColor: kDialogBarrier,
    AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: a,
              autofocus: true,
              keyboardType: multiline ? TextInputType.multiline : keyboard,
              minLines: multiline ? 4 : 1,
              maxLines: multiline ? 8 : 1,
              maxLength: multiline ? 20000 : 2000,
              decoration: InputDecoration(labelText: multiline ? null : mainLabel, hintText: multiline ? mainLabel : null, counterText: ''),
            ),
            const SizedBox(height: 12),
            TextField(controller: b, maxLength: 160, decoration: InputDecoration(labelText: nameLabel, counterText: '')),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: Get.back, child: const Text('Cancel')),
        TextButton(
          onPressed: () {
            if (a.text.trim().isEmpty) return;
            Get.back(result: (a.text.trim(), b.text.trim()));
          },
          child: const Text('Save'),
        ),
      ],
    ),
  );
}

/// A PDF, link or note in a list.
class BagItemRow extends StatelessWidget {
  const BagItemRow({super.key, required this.controller, required this.item, this.groupName, this.trailing});
  final BagController controller;
  final BagItem item;
  final String? groupName;

  /// Replaces the "…" menu (e.g. "remove from this day").
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final (icon, bg, fg) = switch (item.kind) {
      BagKind.link => (Icons.link_rounded, AppColors.lavender, AppColors.wing),
      BagKind.text => (Icons.sticky_note_2_outlined, AppColors.mint, AppColors.mintText),
      BagKind.file => item.isImage ? (Icons.image_outlined, AppColors.skyTint, AppColors.chimney) : (Icons.picture_as_pdf_outlined, AppColors.peach, AppColors.roof),
    };
    final error = item.json['error'] as String?;
    final sub = switch (item.kind) {
      BagKind.link => 'Link · ${Uri.tryParse(item.url)?.host ?? item.url}',
      BagKind.text => 'Note · ${item.text.replaceAll('\n', ' ')}',
      BagKind.file => '${item.isPdf ? 'PDF' : 'Photo'} · ${formatBytes(item.size)}',
    };
    return InkWell(
      onTap: () => openItem(controller, item),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Row(
          children: [
            IconTile(icon, color: fg, background: bg, size: 42),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(item.name, style: body(15, weight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(
                    error != null ? 'Not uploaded: $error' : [?groupName, sub, if (item.pending) 'waiting to sync'].join(' · '),
                    style: body(12, color: error != null ? AppColors.danger : AppColors.muted),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            trailing ?? IconButton(tooltip: 'Rename or move ${item.name}', icon: Icon(Icons.more_horiz_rounded, color: AppColors.muted), onPressed: () => itemMenu(controller, item)),
          ],
        ),
      ),
    );
  }
}

/// A photo in the group's grid.
class PhotoTile extends StatefulWidget {
  const PhotoTile({super.key, required this.controller, required this.item});
  final BagController controller;
  final BagItem item;

  @override
  State<PhotoTile> createState() => _PhotoTileState();
}

class _PhotoTileState extends State<PhotoTile> {
  final _repo = Get.find<TripRepository>();
  String? _rel;
  Future<Uint8List?>? _thumb;

  // The phone's copy is encrypted: it is decrypted in memory once for the thumbnail.
  Future<Uint8List?>? _thumbFor(String? rel) {
    if (rel != _rel) {
      _rel = rel;
      _thumb = rel == null ? null : _repo.store.readFile(widget.controller.tripId, rel);
    }
    return _thumb;
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller, item = widget.item;
    final rel = item.localFile;
    final canShow = rel != null && item.mime != 'image/heic' && item.mime != 'image/heif';
    return AppCard(
      padding: const EdgeInsets.all(8),
      onTap: () => openItem(controller, item),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox.expand(
                child: canShow
                    ? FutureBuilder<Uint8List?>(
                        future: _thumbFor(rel),
                        builder: (_, snap) => snap.data == null
                            ? _placeholder()
                            : Image.memory(snap.data!, fit: BoxFit.cover, cacheWidth: 400, gaplessPlayback: true, errorBuilder: (_, _, _) => _placeholder()),
                      )
                    : _placeholder(),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.name, style: body(14, weight: FontWeight.w800), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text('Photo · ${formatBytes(item.size)}${item.pending ? ' · to sync' : ''}', style: body(12, color: AppColors.muted)),
                  ],
                ),
              ),
              SizedBox(
                width: 32,
                child: IconButton(padding: EdgeInsets.zero, tooltip: 'Rename or move ${item.name}', icon: Icon(Icons.more_vert_rounded, color: AppColors.muted), onPressed: () => itemMenu(controller, item)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _placeholder() => ColoredBox(color: AppColors.skyTint, child: Icon(Icons.image_outlined, size: 40, color: AppColors.chimney));
}

/// Opens a document: photos in the app, PDFs in the phone's viewer, links in the browser.
Future<void> openItem(BagController c, BagItem item) async {
  final repo = Get.find<TripRepository>();
  switch (item.kind) {
    case BagKind.link:
      await launchUrl(Uri.parse(item.url), mode: LaunchMode.externalApplication);
    case BagKind.text:
      await Get.to(() => _NotePage(controller: c, item: item));
    case BagKind.file:
      try {
        if (item.isImage && item.mime != 'image/heic' && item.mime != 'image/heif') {
          // Photos are shown straight from memory: no plain copy is written.
          final data = await busy(() => repo.bytes(c.tripId, item), label: 'Opening…');
          await Get.to(() => _PhotoPage(bytes: data, title: item.name));
        } else {
          final f = await busy(() => repo.file(c.tripId, item), label: 'Opening…');
          final r = await OpenFilex.open(f.path, type: item.mime);
          if (r.type != ResultType.done) await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: item.mime)]));
        }
      } on TripException catch (e) {
        showMessage(e.offline ? 'This document isn’t on your phone. Connect to the internet, or make the trip available offline.' : e.message, error: true);
      }
  }
}

/// Rename, move, edit, share or delete a document.
Future<void> itemMenu(BagController c, BagItem item) async {
  final groups = c.bag.value?.groups ?? [];
  final choice = await Get.bottomSheet<String>(
      backgroundColor: AppColors.card,
    SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          ListTile(title: Text(item.name, style: heading(17)), subtitle: Text(DateFormat('d MMM yyyy').format(item.updatedAt))),
          ListTile(leading: const Icon(Icons.drive_file_rename_outline), title: const Text('Rename'), onTap: () => Get.back(result: 'rename')),
          if (groups.length > 1) ListTile(leading: const Icon(Icons.drive_file_move_outline), title: const Text('Move to another group'), onTap: () => Get.back(result: 'move')),
          if (item.kind == BagKind.link) ListTile(leading: const Icon(Icons.edit_outlined), title: const Text('Edit link'), onTap: () => Get.back(result: 'edit')),
          if (item.kind == BagKind.text) ListTile(leading: const Icon(Icons.copy_rounded), title: const Text('Copy text'), onTap: () => Get.back(result: 'copy')),
          if (item.kind == BagKind.file) ListTile(leading: const Icon(Icons.ios_share_rounded), title: const Text('Share or save'), onTap: () => Get.back(result: 'share')),
          ListTile(leading: Icon(Icons.delete_outline, color: AppColors.danger), title: Text('Delete', style: TextStyle(color: AppColors.danger)), onTap: () => Get.back(result: 'delete')),
          const SizedBox(height: 8),
        ],
      ),
    ),
  );
  switch (choice) {
    case 'rename':
      final name = await textInputDialog('Rename', initial: item.name, maxLength: 160);
      if (name != null && name.isNotEmpty) await c.run((r) => r.updateItem(c.tripId, item.id, name: name), done: 'Saved.');
    case 'move':
      final g = await Get.bottomSheet<BagGroup>(
      backgroundColor: AppColors.card,
        SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(title: Text('Move “${item.name}” to', style: heading(17))),
              for (final g in groups.where((g) => g.id != item.groupId)) ListTile(leading: const Icon(Icons.folder_open_outlined), title: Text(g.name), onTap: () => Get.back(result: g)),
            ],
          ),
        ),
      );
      if (g != null) await c.run((r) => r.updateItem(c.tripId, item.id, groupId: g.id), done: 'Moved to ${g.name}.');
    case 'edit':
      final r = await _twoFields('Edit link', 'Web link (https://…)', 'Name', main: item.url, name: item.name, keyboard: TextInputType.url);
      if (r != null) await c.run((repo) => repo.updateItem(c.tripId, item.id, url: r.$1, name: r.$2.isEmpty ? null : r.$2), done: 'Saved.');
    case 'copy':
      await Clipboard.setData(ClipboardData(text: item.text));
      showMessage('Copied.');
    case 'share':
      try {
        final f = await busy(() => Get.find<TripRepository>().file(c.tripId, item), label: 'Preparing…');
        await SharePlus.instance.share(ShareParams(files: [XFile(f.path, mimeType: item.mime)], subject: item.name));
      } on TripException catch (e) {
        showMessage(e.message, error: true);
      }
    case 'delete':
      if (await confirmDialog('Delete “${item.name}”?', 'It will be deleted from the Travel Bag, on the website too.')) {
        await c.run((r) => r.deleteItem(c.tripId, item.id), done: 'Deleted.');
      }
  }
}

class _PhotoPage extends StatelessWidget {
  const _PhotoPage({required this.bytes, required this.title});
  final Uint8List bytes;
  final String title;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.black,
    appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: Text(title, style: heading(18, color: Colors.white))),
    body: InteractiveViewer(maxScale: 6, child: Center(child: Image.memory(bytes))),
  );
}

class _NotePage extends StatelessWidget {
  const _NotePage({required this.controller, required this.item});
  final BagController controller;
  final BagItem item;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(item.name),
      actions: [
        IconButton(
          tooltip: 'Edit note',
          icon: const Icon(Icons.edit_outlined),
          onPressed: () async {
            final r = await _twoFields('Edit note', 'Note', 'Name', main: item.text, name: item.name, multiline: true);
            if (r != null && await controller.run((repo) => repo.updateItem(controller.tripId, item.id, text: r.$1, name: r.$2.isEmpty ? null : r.$2), done: 'Saved.')) Get.back();
          },
        ),
        IconButton(
          tooltip: 'Copy text',
          icon: const Icon(Icons.copy_rounded),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: item.text));
            showMessage('Copied.');
          },
        ),
      ],
    ),
    body: SingleChildScrollView(
      padding: const EdgeInsets.all(18),
      child: AppCard(child: SelectableText(item.text, style: body(16, weight: FontWeight.w600))),
    ),
  );
}
