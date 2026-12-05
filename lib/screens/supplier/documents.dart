import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/tx.dart';
import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/db.dart';
import '../../widgets/common.dart';
import 'supplier_shell.dart';

/// Business documents a supplier gives Khoj for verification.
/// (key, title, hint, required)
final supplierDocTypes = [
  ('registration', tx('Firm / company registration certificate'), tx('From the ward office, Office of Company Registrar or Department of Commerce'), true),
  ('panVat', tx('PAN / VAT certificate'), tx('Issued by the Inland Revenue Department'), true),
  ('other', tx('Other document (optional)'), tx('Trade licence, ward recommendation letter, etc.'), false),
];

String supplierDocTitle(String key) =>
    supplierDocTypes.where((d) => d.$1 == key).map((d) => d.$2).firstOrNull ?? key;

/// Photo of a document from camera or gallery. Kept sharp enough to read
/// (max 1600 px) but small enough for Firestore on the free plan.
Future<Uint8List?> pickDocumentPhoto(BuildContext context) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    backgroundColor: K.cream,
    showDragHandle: true,
    builder: (s) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(tx('Lay the document flat in good light so every word is readable.'), style: T.small),
        ),
        ListTile(
          leading: Icon(Icons.photo_camera_outlined, color: K.crimson),
          title: Text(tx('Take a photo'), style: T.h3),
          onTap: () => Navigator.pop(s, ImageSource.camera),
        ),
        ListTile(
          leading: Icon(Icons.photo_library_outlined, color: K.crimson),
          title: Text(tx('Choose from gallery'), style: T.h3),
          onTap: () => Navigator.pop(s, ImageSource.gallery),
        ),
        const SizedBox(height: 8),
      ]),
    ),
  );
  if (source == null) return null;
  try {
    final file = await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 70);
    if (file == null) return null;
    var bytes = await file.readAsBytes();
    if (bytes.length > 850000) {
      // Very detailed photo: try once more, smaller.
      final again = await ImagePicker().pickImage(source: source, maxWidth: 1200, maxHeight: 1200, imageQuality: 55);
      if (again == null) return null;
      bytes = await again.readAsBytes();
    }
    if (bytes.length > 850000) {
      if (context.mounted) context.toast(tx('This photo is too large. Try again closer to the document.'), error: true);
      return null;
    }
    return bytes;
  } catch (e) {
    debugPrint('KHOJ document picker error: $e');
    if (context.mounted) context.toast('Could not open the camera or gallery: $e', error: true);
    return null;
  }
}

/// One document row: title, hint, and either "Add" or a thumbnail with Replace / Remove.
class DocumentTile extends StatelessWidget {
  const DocumentTile({
    super.key,
    required this.title,
    required this.hint,
    required this.required,
    required this.bytes,
    required this.onAdd,
    this.onRemove,
    this.saved = false,
  });

  final String title;
  final String hint;
  final bool required;
  final Uint8List? bytes;
  final VoidCallback onAdd;
  final VoidCallback? onRemove;

  /// Already stored on Khoj (shown with a green tick).
  final bool saved;

  @override
  Widget build(BuildContext context) {
    final has = bytes != null;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: K.surface,
        borderRadius: K.r14,
        border: Border.all(color: has ? K.green : (required ? K.line2 : K.line), width: has ? 1.5 : 1),
      ),
      child: Row(children: [
        GestureDetector(
          onTap: has ? () => showDocumentPreview(context, title, bytes!) : onAdd,
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: K.chipBg, borderRadius: K.r12),
            clipBehavior: Clip.antiAlias,
            child: has
                ? Image.memory(bytes!, fit: BoxFit.cover)
                : Icon(Icons.description_outlined, color: K.muted, size: 28),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800))),
              if (required && !has) Text(' *', style: TextStyle(color: K.error, fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 2),
            Text(
              has ? (saved ? 'Uploaded ✓ · tap the picture to view' : 'Added ✓ · tap the picture to view') : hint,
              style: TextStyle(fontSize: 12.5, color: has ? K.green : K.muted, fontWeight: has ? FontWeight.w700 : FontWeight.w400),
            ),
            const SizedBox(height: 6),
            Row(children: [
              _SmallButton(label: has ? tx('Replace') : tx('Add photo'), icon: has ? Icons.sync : Icons.add_a_photo_outlined, onTap: onAdd),
              if (has && onRemove != null) ...[
                const SizedBox(width: 8),
                _SmallButton(label: tx('Remove'), icon: Icons.close, onTap: onRemove!, danger: true),
              ],
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({required this.label, required this.icon, required this.onTap, this.danger = false});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = danger ? K.error : K.crimson;
    return InkWell(
      onTap: onTap,
      borderRadius: K.r12,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(borderRadius: K.r12, border: Border.all(color: c.withValues(alpha: 0.5))),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: c),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: c)),
        ]),
      ),
    );
  }
}

/// Full-screen view of a document photo (pinch to zoom).
void showDocumentPreview(BuildContext context, String title, Uint8List bytes) {
  Navigator.of(context).push(MaterialPageRoute<void>(
    fullscreenDialog: true,
    builder: (_) => Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(title, style: const TextStyle(fontSize: 16, color: Colors.white)),
      ),
      body: InteractiveViewer(maxScale: 5, child: Center(child: Image.memory(bytes))),
    ),
  ));
}

// =================================================================== Business → Documents
/// See, add or replace verification documents after sign-up.
class SupplierDocumentsScreen extends StatefulWidget {
  const SupplierDocumentsScreen({super.key});

  @override
  State<SupplierDocumentsScreen> createState() => _SupplierDocumentsScreenState();
}

class _SupplierDocumentsScreenState extends State<SupplierDocumentsScreen> {
  final Map<String, Uint8List> _saved = {};
  final Map<String, Uint8List> _changed = {};
  bool _loading = true;
  bool _busy = false;
  String? _verification;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final sid = mySupplierId(context, listen: false);
    try {
      final s = await Db.instance.supplier(sid).first;
      final files = await Db.instance.supplierDocuments(sid);
      if (!mounted) return;
      setState(() {
        _verification = s?.verification;
        _saved.addAll(files);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      context.toast(firestoreError(e), error: true);
    }
  }

  Future<void> _add(String key) async {
    final b = await pickDocumentPhoto(context);
    if (b != null) setState(() => _changed[key] = b);
  }

  Future<void> _save() async {
    if (_changed.isEmpty) return;
    setState(() => _busy = true);
    try {
      await Db.instance.saveSupplierDocuments(mySupplierId(context, listen: false), _changed);
      if (!mounted) return;
      setState(() {
        _saved.addAll(_changed);
        _changed.clear();
        _busy = false;
      });
      context.toast(tx('Documents sent to Khoj for checking'));
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      context.toast(firestoreError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final missing = supplierDocTypes.where((d) => d.$4 && _saved[d.$1] == null && _changed[d.$1] == null).length;
    return Scaffold(
      backgroundColor: K.cream,
      appBar: KAppBar(title: tx('Documents'), subtitle: tx('Private · only you and Khoj admins can see them')),
      body: _loading
          ? const LoadingView()
          : ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
              if (missing > 0)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(color: K.ochreSoft, borderRadius: K.r14),
                  child: Text(
                    missing == 1
                        ? tx('1 required document is missing. Khoj can’t verify your business without it.')
                        : '$missing ${tx('required documents are missing. Khoj can’t verify your business without them.')}',
                    style: TextStyle(color: K.ochreText, fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                ),
              if (_verification == 'verified')
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(color: K.greenSoft, borderRadius: K.r14),
                  child: Text(
                    tx('Your business is verified. Upload a new document only if something changed (e.g. renewed licence).'),
                    style: TextStyle(color: K.green, fontWeight: FontWeight.w700, fontSize: 13.5),
                  ),
                ),
              for (final (key, title, hint, req) in supplierDocTypes) ...[
                DocumentTile(
                  title: title,
                  hint: hint,
                  required: req,
                  bytes: _changed[key] ?? _saved[key],
                  saved: _changed[key] == null && _saved[key] != null,
                  onAdd: () => _add(key),
                  onRemove: _changed[key] != null ? () => setState(() => _changed.remove(key)) : null,
                ),
                const SizedBox(height: 10),
              ],
              const SizedBox(height: 10),
              KButton(
                label: _busy ? tx('Uploading…') : tx('Send documents'),
                icon: Icons.upload_outlined,
                loading: _busy,
                onPressed: _changed.isEmpty ? null : _save,
              ),
            ]),
    );
  }
}

/// True when both required documents are on file for [s].
bool hasRequiredDocs(Supplier s) =>
    supplierDocTypes.where((d) => d.$4).every((d) => s.documents.contains(d.$1));
