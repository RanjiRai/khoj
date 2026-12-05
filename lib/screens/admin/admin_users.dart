import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../core/theme.dart';
import '../../models/models.dart';
import '../../services/admin_db.dart';
import '../../widgets/common.dart';
import 'admin_shell.dart';

String _initials(String name) {
  final w = name.trim().split(RegExp(r'\s+')).where((x) => x.isNotEmpty).toList();
  if (w.isEmpty) return 'U';
  if (w.length == 1) return w.first[0].toUpperCase();
  return (w[0][0] + w[1][0]).toUpperCase();
}

Widget roleTag(Role r) => switch (r) {
      Role.buyer => const AdminTag('Buyer', TagKind.blue),
      Role.supplier => const AdminTag('Supplier', TagKind.gold),
      Role.admin => const AdminTag('Admin', TagKind.crimson),
    };

/// Users: everyone with a Khoj account (buyers, suppliers, admins).
class AdminUsersScreen extends StatefulWidget {
  const AdminUsersScreen({super.key});

  @override
  State<AdminUsersScreen> createState() => _AdminUsersScreenState();
}

class _AdminUsersScreenState extends State<AdminUsersScreen> {
  String _role = 'all';
  String _q = '';

  void _open(AppUser u) => showDialog<void>(
        context: context,
        barrierColor: const Color(0x802A1E17),
        builder: (_) => _UserDialog(user: u),
      );

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<AppUser>>(
      stream: AdminDb.instance.allUsers(),
      builder: (context, snap) {
        final all = snap.data ?? const <AppUser>[];
        bool match(AppUser u, String r) => r == 'all' || u.role.name == r;
        int count(String r) => all.where((u) => match(u, r)).length;
        final q = _q.trim().toLowerCase();
        final shown = all
            .where((u) => match(u, _role))
            .where((u) => q.isEmpty || '${u.name} ${u.email} ${u.phone} ${u.city} ${u.area}'.toLowerCase().contains(q))
            .toList();

        return AdminPage(
          crumb: 'Users',
          title: 'Users',
          children: [
            Wrap(spacing: 12, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
              AdminSearch(hint: 'Search name, email, phone, city…', onChanged: (v) => setState(() => _q = v)),
              AdminFilterChips(
                value: _role,
                onChanged: (v) => setState(() => _role = v),
                options: [
                  ('all', 'All · ${count('all')}'),
                  ('buyer', 'Buyers · ${count('buyer')}'),
                  ('supplier', 'Suppliers · ${count('supplier')}'),
                  ('admin', 'Admins · ${count('admin')}'),
                ],
              ),
            ]),
            const SizedBox(height: 14),
            if (snap.hasError)
              AdminPanel(child: Text(firestoreError(snap.error), style: TextStyle(color: K.error)))
            else if (!snap.hasData)
              const AdminPanel(child: LoadingView())
            else
              AdminTable(
                columns: const [
                  AdminCol('Name', flex: 4),
                  AdminCol('Role', width: 110),
                  AdminCol('Phone', flex: 2),
                  AdminCol('Location', flex: 3),
                  AdminCol('Joined', flex: 2),
                  AdminCol('Action', width: 70, alignEnd: true),
                ],
                empty: 'No users match.',
                onTap: (i) => _open(shown[i]),
                rows: [
                  for (final u in shown)
                    [
                      Row(children: [
                        CircleAvatar(
                          radius: 17,
                          backgroundColor: K.chipBg,
                          child: Text(_initials(u.name),
                              style: TextStyle(color: K.ink, fontWeight: FontWeight.w800, fontSize: 12.5)),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(u.name, style: const TextStyle(fontWeight: FontWeight.w800), overflow: TextOverflow.ellipsis),
                            Text(u.email, style: T.tiny, overflow: TextOverflow.ellipsis),
                          ]),
                        ),
                      ]),
                      roleTag(u.role),
                      Text(u.phone.isEmpty ? '—' : u.phone),
                      Text([u.area, u.city].where((x) => x.isNotEmpty).join(', ').ifEmpty('—'), overflow: TextOverflow.ellipsis),
                      Text(u.createdAt == null ? '—' : DateFormat('d MMM yyyy').format(u.createdAt!)),
                      AdminLink('View →', onTap: () => _open(u)),
                    ],
                ],
              ),
            const SizedBox(height: 10),
            Text('Showing ${shown.length} of ${all.length}', style: T.small),
          ],
        );
      },
    );
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

class _UserDialog extends StatelessWidget {
  const _UserDialog({required this.user});
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final u = user;
    Widget fact(String label, String value) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 130, child: Text(label, style: T.small)),
            Expanded(child: SelectableText(value, style: const TextStyle(fontWeight: FontWeight.w600))),
          ]),
        );
    return Dialog(
      backgroundColor: K.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: K.chipBg,
                child: Text(_initials(u.name), style: TextStyle(color: K.ink, fontWeight: FontWeight.w800)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(u.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 4),
                  roleTag(u.role),
                ]),
              ),
              IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
            ]),
            const SizedBox(height: 18),
            fact('Email', u.email),
            fact('Phone', u.phone.isEmpty ? '—' : '+977 ${u.phone}'),
            fact('Location', [u.area, u.city].where((x) => x.isNotEmpty).join(', ').ifEmpty('—')),
            fact('Language', u.lang == 'ne' ? 'नेपाली' : 'English'),
            fact('Joined', u.createdAt == null ? '—' : DateFormat('d MMM yyyy, h:mm a').format(u.createdAt!)),
            fact('User ID', u.uid),
            if (u.role == Role.buyer)
              FutureBuilder<int>(
                future: AdminDb.instance.enquiryCountForBuyer(u.uid),
                builder: (_, s) => fact('Enquiries sent', s.hasData ? '${s.data}' : '…'),
              ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: K.blueSoft, borderRadius: K.r12),
              child: Text(
                'To block or delete a login, use Firebase console → Authentication. '
                'Roles can only be changed there or in Firestore, never from the app.',
                style: TextStyle(color: K.blue, fontSize: 13, fontWeight: FontWeight.w600, height: 1.4),
              ),
            ),
            if (u.role == Role.supplier && (u.supplierId ?? '').isNotEmpty) ...[
              const SizedBox(height: 14),
              AdminButton('Open business', icon: Icons.storefront_outlined, onPressed: () {
                Navigator.pop(context);
                context.go('/admin/suppliers/${u.supplierId}');
              }),
            ],
          ]),
        ),
      ),
    );
  }
}
