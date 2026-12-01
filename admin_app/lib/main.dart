import 'dart:async';
import 'package:flutter/material.dart';
import 'alani_fcm_pilot.dart';
import 'alani_design_system.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'admin_api.dart';
import 'admin_mfa_page.dart';
import 'admin_deletion_review_page.dart';
import 'admin_pro_features.dart';
import 'admin_ranks_levels_page.dart';
import 'alani_store_admin_page.dart';
import 'alani_campaign_admin_page.dart';
import 'alani_support_chat.dart';
import 'alani_wallet_review_page.dart';
import 'alani_release_readiness_page.dart';
import 'alani_delivery_admin_page.dart';
import 'alani_returns_review_page.dart';
import 'alani_business_admin_page.dart';
import 'alani_legacy_customers_import_page.dart';

const purple = Color(0xFF17583D);
const orange = Color(0xFFC49B45);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AdminApi.initialize();
  await AlAniFcmPilot.initialize();
  runApp(const ShitreedAdminApp());
}

class ShitreedAdminApp extends StatelessWidget {
  const ShitreedAdminApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'السيد إبراهيم العاني - الإدارة',
    debugShowCheckedModeBanner: false,
    locale: const Locale('ar'),
    builder: (_, child) => Directionality(
      textDirection: TextDirection.rtl,
      child: child ?? const SizedBox.shrink(),
    ),
    theme: AlAniDesignSystem.theme(),
    darkTheme: AlAniDesignSystem.theme(brightness: Brightness.dark),
    themeMode: ThemeMode.system,
    home: const AdminGate(),
  );
}

class AdminGate extends StatefulWidget {
  const AdminGate({super.key});
  @override
  State<AdminGate> createState() => _AdminGateState();
}

class _AdminGateState extends State<AdminGate> {
  StreamSubscription<AuthState>? _subscription;
  bool loading = true;
  String? role;
  String? error;

  @override
  void initState() {
    super.initState();
    if (AdminApi.configured) {
      _subscription = AdminApi.client.auth.onAuthStateChange.listen((state) {
        // Keep the one-time enrollment key in memory during normal token refresh.
        if (state.event == AuthChangeEvent.tokenRefreshed &&
            role != null && AdminMfaPolicy.requiresSetupOrChallenge) {
          return;
        }
        unawaited(checkAccess());
      });
      unawaited(checkAccess());
    } else {
      loading = false;
    }
  }

  int _accessSequence = 0;

  Future<void> checkAccess() async {
    if (!mounted) return;
    final seq = ++_accessSequence;
    final actor = AdminApi.client.auth.currentUser?.id;
    setState(() { loading = true; role = null; error = null; });
    if (actor == null) {
      if (mounted && seq == _accessSequence) {
        setState(() { loading = false; });
      }
      return;
    }
    try {
      final result = await AdminApi.currentRole();
      if (!mounted || seq != _accessSequence ||
          AdminApi.client.auth.currentUser?.id != actor) return;
      setState(() {
        role = AdminAccess.roleLabels.containsKey(result) ? result : null;
        loading = false;
      });
    } catch (_) {
      if (!mounted || seq != _accessSequence ||
          AdminApi.client.auth.currentUser?.id != actor) return;
      setState(() {
        role = null;
        loading = false;
        error = 'تعذر التحقق من صلاحية المدير. تحقق من اتصال الخادم والترحيل.';
      });
    }
  }

  @override
  void dispose() {
    _accessSequence++;
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!AdminApi.configured) {
      return const Scaffold(body: Center(child: Padding(
        padding: EdgeInsets.all(24),
        child: Text('يجب ربط APK بمشروع Supabase الخاص بشتريد '
            'باستخدام المفتاح العلني فقط.', textAlign: TextAlign.center),
      )));
    }
    if (loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (AdminApi.client.auth.currentUser == null) {
      return AdminLogin(onSuccess: checkAccess);
    }
    if (role == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('صلاحيات الإدارة')),
        body: Center(child: Column(
          mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.lock_outline, size: 60, color: purple),
            const SizedBox(height: 12),
            Padding(padding: const EdgeInsets.all(18),
              child: Text(error ?? 'هذا الحساب غير مفوض للإدارة.',
                textAlign: TextAlign.center)),
            TextButton(onPressed: checkAccess,
              child: const Text('إعادة التحقق')),
            TextButton(onPressed: () => AdminApi.client.auth.signOut(),
              child: const Text('تسجيل الخروج')),
          ],
        )),
      );
    }
    if (AdminMfaPolicy.requiresSetupOrChallenge) {
      return AdminMfaPage(
        key: ValueKey(AdminApi.client.auth.currentUser!.id),
        onVerified: checkAccess,
      );
    }
    return AdminHome(key: ValueKey('${AdminApi.client.auth.currentUser?.id}:$role'), role: role!);
  }
}

class AdminLogin extends StatefulWidget {
  final VoidCallback onSuccess;
  const AdminLogin({super.key, required this.onSuccess});
  @override
  State<AdminLogin> createState() => _AdminLoginState();
}

class _AdminLoginState extends State<AdminLogin> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  String? message;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> login() async {
    if (email.text.trim().isEmpty || password.text.isEmpty || busy) return;
    setState(() { busy = true; message = null; });
    try {
      await AdminApi.client.auth.signInWithPassword(
        email: email.text.trim(), password: password.text,
      );
      if (mounted) widget.onSuccess();
    } on AuthException catch (e) {
      if (mounted) setState(() => message = e.message);
    } catch (_) {
      if (mounted) setState(() => message = 'تعذر الاتصال بالخادم.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: Center(child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 450),
      child: ListView(shrinkWrap: true, padding: const EdgeInsets.all(25),
        children: [
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF141B2E), purple]),
              borderRadius: BorderRadius.circular(22)),
            child: const Column(children: [
              Icon(Icons.admin_panel_settings_rounded,
                size: 72, color: orange),
              Text('السيد إبراهيم العاني | الإدارة', style: TextStyle(
                fontSize: 27, color: Colors.white,
                fontWeight: FontWeight.bold)),
              Text('تحكم آمن في متاجر وطلبات شتريد',
                style: TextStyle(color: Colors.white70)),
            ]),
          ),
          const SizedBox(height: 25),
          TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              labelText: 'البريد الإلكتروني'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: password,
            obscureText: true,
            decoration: const InputDecoration(
              border: OutlineInputBorder(), labelText: 'كلمة المرور'),
          ),
          if (message != null) Padding(
            padding: const EdgeInsets.all(12),
            child: Text(message!, style: const TextStyle(color: Colors.red)),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(onPressed: busy ? null : login,
            icon: const Icon(Icons.login),
            label: Text(busy ? 'جارٍ الدخول...' : 'تسجيل دخول المدير')),
          const SizedBox(height: 10),
          const Text('لا يمكن إنشاء حساب مدير من داخل التطبيق. '
            'تمنح الصلاحيات من المدير العام فقط.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54, fontSize: 12)),
        ],
      ),
    ))),
  );
}

class AdminHome extends StatefulWidget {
  final String role;
  const AdminHome({super.key, required this.role});
  @override
  State<AdminHome> createState() => _AdminHomeState();
}

class _AdminHomeState extends State<AdminHome> {
  String section = 'overview';
  int offset = 0;
  bool loading = true;
  bool working = false;
  String? error;
  Map<String, dynamic> summary = {};
  List<Map<String, dynamic>> items = [];
  List<Map<String, dynamic>> trends = [];
  final searchInput = TextEditingController();
  String filter = '';
  int total = 0;
  int loadSequence = 0;

  @override
  void dispose() {
    searchInput.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  Future<void> load() async {
    if (!mounted) return;
    final seq = ++loadSequence;
    final currentSection = section;
    final currentOffset = offset;
    final currentFilter = filter;
    final currentSearch = searchInput.text.trim();
    setState(() { loading = true; error = null; });
    try {
      if (currentSection == 'overview') {
        final result = await AdminApi.dashboard();
        final weekly = await AdminApi.insights();
        if (mounted && seq == loadSequence) {
          setState(() { summary = result; trends = weekly; });
        }
      } else {
        final result = await AdminApi.searchPage(currentSection,
          query: currentSearch, filter: currentFilter, offset: currentOffset);
        if (mounted && seq == loadSequence) {
          setState(() { items = result.items; total = result.total; });
        }
      }
    } catch (e) {
      if (mounted && seq == loadSequence) setState(() => error =
        'تعذر تحميل البيانات: ' + e.toString());
    } finally {
      if (mounted && seq == loadSequence) setState(() => loading = false);
    }
  }

  void changeSection(String next) {
    if (next == section) return;
    searchInput.clear();
    setState(() { section = next; offset = 0; filter = ''; items = []; total = 0; });
    unawaited(load());
  }

  void notify(String value) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(value)));
    }
  }

  String short(Object? value) {
    final s = value?.toString() ?? '';
    return s.length > 8 ? s.substring(0, 8) : s;
  }

  String title(Map<String, dynamic> row) {
    if (section == 'stores' || section == 'products') {
      return row['name']?.toString() ?? 'غير معروف';
    }
    if (section == 'orders') return 'الطلب ' + short(row['id']);
    if (section == 'customers') {
      return row['display_name']?.toString() ?? 'مستخدم';
    }
    if (section == 'staff') {
      return AdminAccess.roleLabels[row['staff_role']] ?? 'موظف';
    }
    return (row['section'] ?? '') .toString() +
        ' — ' + (row['action'] ?? '').toString();
  }

  String details(Map<String, dynamic> row) {
    switch (section) {
      case 'stores':
        return 'المنطقة: ' + (row['area'] ?? '').toString() +
            ' | التصنيف: ' + (row['category'] ?? '').toString() +
            '\nالحالة: ' + (row['status'] ?? '').toString() +
            '\nالعنوان: ' + (row['address'] ?? '').toString() +
            '\nالهاتف: ' + (row['phone'] ?? '-').toString();
      case 'products':
        return 'السعر: ' + (row['price_iqd'] ?? '').toString() +
            ' د.ع | المخزون: ' + (row['stock_quantity'] ?? '').toString() +
            ' | ظاهر: ' + (row['is_active'] == true ? 'نعم' : 'لا') +
            '\nمعرّف المتجر: ' + short(row['store_id']);
      case 'orders':
        return 'الحالة: ' + (row['status'] ?? '').toString() +
            ' | المبلغ: ' + (row['total_iqd'] ?? '').toString() +
            ' د.ع\nالهاتف: ' + (row['phone'] ?? '').toString() +
            '\nالعنوان: ' + (row['delivery_address'] ?? '').toString();
      case 'customers':
        return 'معرّف الحساب: ' + (row['id'] ?? '').toString() +
            '\nتاريخ التسجيل: ' + (row['created_at'] ?? '').toString();
      case 'staff':
        return 'المعرف: ' + (row['user_id'] ?? '').toString() +
            '\nالحالة: ' + (row['enabled'] == true ? 'نشط' : 'معطل');
      case 'audit':
        return 'العملية: ' + (row['action'] ?? '').toString() +
            '\nالسابق: ' + (row['before_state'] ?? '-').toString() +
            ' | الجديد: ' + (row['after_state'] ?? '-').toString() +
            '\nالسبب: ' + (row['reason'] ?? '').toString() +
            '\nالمدير: ' + short(row['actor_id']) +
            ' | الوقت: ' + (row['created_at'] ?? '').toString();
      default: return '';
    }
  }

  Map<String, String> actions(Map<String, dynamic> row) {
    if (!AdminAccess.canChange(widget.role, section)) return {};
    final state = row['status']?.toString();
    if (section == 'stores') {
      if (state == 'pending') return {
        'approve': 'اعتماد المتجر', 'reject': 'رفض المتجر'};
      if (state == 'approved') return {'suspend': 'إيقاف المتجر'};
      if (state == 'suspended') return {'reopen': 'إعادة للمراجعة'};
    }
    if (section == 'products') {
      return row['is_active'] == true
          ? {'disable': 'إخفاء المنتج'} : {'enable': 'نشر المنتج'};
    }
    if (section == 'orders') {
      if (state == 'placed') return {
        'accept': 'قبول', 'reject': 'رفض', 'cancel': 'إلغاء'};
      if (state == 'accepted') return {
        'prepare': 'بدء التحضير', 'cancel': 'إلغاء'};
      if (state == 'preparing') return {
        'ready': 'جاهز للتسليم', 'cancel': 'إلغاء'};
    }
    return {};
  }

  Future<String?> askReason(String action) async {
    final controller = TextEditingController();
    final minimum = section == 'stores' ? 20 : 12;
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, update) =>
        AlertDialog(
          title: Text(action),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('هذا الإجراء يؤثر على سجلات حقيقية. '
              'تحقق من التفاصيل قبل المتابعة.'),
            const SizedBox(height: 10),
            TextField(
              controller: controller, maxLength: 1000, maxLines: 3,
              onChanged: (_) => update(() {}),
              decoration: const InputDecoration(
                labelText: 'سبب موثق للتغيير',
                border: OutlineInputBorder()),
            ),
          ]),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('رجوع')),
            FilledButton(
              onPressed: controller.text.trim().length < minimum
                  ? null : () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('تأكيد')),
          ],
        )),
    );
    controller.dispose();
    return result;
  }

  Future<void> runAction(
    Map<String, dynamic> row, String action, String label) async {
    if (working) return;
    final reason = await askReason(label);
    if (reason == null || !mounted) return;
    setState(() => working = true);
    try {
      await AdminApi.action(section, row['id'].toString(), action, reason);
      notify('تم تنفيذ العملية وحفظها في السجل');
      await load();
    } catch (e) {
      notify('فشل التنفيذ: ' + e.toString());
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> editStaff([Map<String, dynamic>? current]) async {
    final id = TextEditingController(
      text: current?['user_id']?.toString() ?? '');
    final reason = TextEditingController();
    final staffEmail = TextEditingController();
    String? userLookup;
    final form = GlobalKey<FormState>();
    String role = current?['staff_role']?.toString() ?? 'viewer';
    bool enabled = current?['enabled'] != false;
    bool busy = false;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, redraw) =>
        AlertDialog(
          title: Text(current == null ? 'منح دور لموظف' : 'تعديل دور موظف'),
          content: SizedBox(width: 400,
            child: SingleChildScrollView(child: Form(key: form,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (current == null) ...[
                  TextField(controller: staffEmail,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'البريد الإلكتروني للمستخدم الموجود',
                      border: OutlineInputBorder())),
                  TextButton.icon(
                    onPressed: busy ? null : () async {
                      redraw(() { busy = true; userLookup = null; });
                      try {
                        final person = await AdminApi.findUser(staffEmail.text);
                        if (!ctx.mounted) return;
                        redraw(() {
                          if (person == null) {
                            userLookup = 'لا يوجد مستخدم مسجل بهذا البريد.';
                          } else {
                            id.text = person['id'].toString();
                            userLookup = 'تم العثور على الحساب.';
                          }
                        });
                      } catch (e) {
                        if (ctx.mounted) redraw(() =>
                          userLookup = 'تعذر البحث: ' + e.toString());
                      } finally {
                        if (ctx.mounted) redraw(() => busy = false);
                      }
                    },
                    icon: const Icon(Icons.person_search),
                    label: const Text('البحث عن الحساب')),
                  if (userLookup != null) Text(userLookup!),
                  const SizedBox(height: 8),
                ],
                TextFormField(
                  controller: id, readOnly: current != null,
                  decoration: const InputDecoration(
                    labelText: 'معرف المستخدم UUID'),
                  validator: (v) => AdminAccess.isUuid((v ?? '').trim())
                      ? null : 'معرّف المستخدم غير صحيح'),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: role,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'الدور'),
                  items: AdminAccess.roleLabels.entries
                    .where((e) => e.key != 'super_admin')
                    .map((e) => DropdownMenuItem<String>(
                      value: e.key, child: Text(e.value))).toList(),
                  onChanged: busy ? null : (v) {
                    if (v != null) redraw(() => role = v);
                  }),
                CheckboxListTile(
                  title: const Text('الموظف مفعل'),
                  value: enabled, contentPadding: EdgeInsets.zero,
                  onChanged: busy ? null : (v) =>
                      redraw(() => enabled = v ?? false)),
                TextFormField(
                  controller: reason, maxLines: 2, maxLength: 1000,
                  decoration: const InputDecoration(labelText: 'سبب التغيير'),
                  validator: (v) => (v ?? '').trim().length >= 12
                      ? null : 'اكتب سبباً من 12 حرفاً'),
              ])))),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(ctx),
              child: const Text('إلغاء')),
            FilledButton(
              onPressed: busy ? null : () async {
                if (!form.currentState!.validate()) return;
                redraw(() => busy = true);
                try {
                  await AdminApi.setStaff(
                    userId: id.text.trim(), role: role,
                    enabled: enabled, reason: reason.text.trim());
                  if (!ctx.mounted) return;
                  Navigator.pop(ctx);
                  notify('تم حفظ صلاحية الموظف');
                  await load();
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      SnackBar(content: Text('تعذر الحفظ: ' + e.toString())));
                    redraw(() => busy = false);
                  }
                }
              },
              child: Text(busy ? 'جارٍ الحفظ...' : 'حفظ')),
          ],
        )),
    );
    id.dispose();
    reason.dispose();
    staffEmail.dispose();
  }

  Widget overviewBody() {
    final widgets = <(String, String, IconData)>[
      ('جميع المتاجر', 'stores', Icons.storefront),
      ('بانتظار الاعتماد', 'pending_stores', Icons.pending_actions),
      ('المتاجر المعتمدة', 'approved_stores', Icons.verified),
      ('المنتجات', 'products', Icons.inventory_2_outlined),
      ('المنتجات المنشورة', 'active_products', Icons.visibility_outlined),
      ('جميع الطلبات', 'orders', Icons.receipt_long),
      ('الطلبات المفتوحة', 'open_orders', Icons.timer_outlined),
      ('الزبائن', 'customers', Icons.people_outline),
      ('قيمة الطلبات غير الملغاة (د.ع)',
        'order_value_iqd', Icons.paid_outlined),
    ];
    return RefreshIndicator(onRefresh: load,
      child: ListView(padding: const EdgeInsets.all(14), children: [
      Container(padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(17),
          gradient: const LinearGradient(colors: [
            Color(0xFF141B2E), Color(0xFF595FCB)])),
        child: const Column(crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('مركز عمليات شتريد', style: TextStyle(
              fontSize: 23, fontWeight: FontWeight.w900, color: Colors.white)),
            SizedBox(height: 6),
            Text('إدارة المتاجر والطلبات والمنتجات والصلاحيات من مكان واحد',
              style: TextStyle(color: Colors.white70)),
          ])),
      if (AdminAccess.canOpenAlAni(widget.role))
        Card(
          color: const Color(0xFFE8F8ED),
          child: ListTile(
            leading: const Icon(Icons.spa_outlined,
              size: 36,color:Color(0xFF16884B)),
            title: const Text('إدارة متجر السيد إبراهيم العاني',
              style: TextStyle(fontWeight:FontWeight.w900)),
            subtitle: const Text('المنتجات والطلبات والفيديوهات '
              'والوصفات والاسترجاع — داخل تطبيق Admin نفسه'),
            trailing: const Icon(Icons.chevron_left),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const AlAniStoreAdminPage(),
              ),
            ),
          ),
        ),
      const SizedBox(height: 15),
      Text('نظرة عامة', style: Theme.of(context).textTheme.headlineSmall),
      const Text('قيمة الطلبات ليست أرباحاً أو مدفوعات محصلة.',
        style: TextStyle(color: Colors.black54)),
      const SizedBox(height: 12),
      LayoutBuilder(builder: (ctx, constraints) {
        final width = constraints.maxWidth < 600
            ? (constraints.maxWidth - 12) / 2 : 210.0;
        return Wrap(spacing: 8, runSpacing: 8,
          children: widgets.map((record) => SizedBox(
            width: width, child: Card(child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(record.$3, color: purple),
                  const SizedBox(height: 8),
                  Text((summary[record.$2] ?? '—').toString(),
                    style: const TextStyle(
                      fontSize: 23, fontWeight: FontWeight.bold)),
                  Text(record.$1),
                ]),
            )))).toList());
      }),
      const SizedBox(height: 14),
      WeeklyOrdersChart(daily: trends),
    ]));
  }

  Widget itemsBody() {
    if (items.isEmpty) {
      return const Center(child: Text('لا توجد سجلات بهذه الصفحة.'));
    }
    return RefreshIndicator(onRefresh: load,
      child: ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final row = items[index];
        return Card(child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title(row), style: const TextStyle(
                color: purple, fontSize: 17, fontWeight: FontWeight.bold)),
              const SizedBox(height: 7),
              SelectableText(details(row)),
              if (section == 'orders')
                TextButton.icon(
                  onPressed: () async {
                    await AdminProDialogs.showOrder(context, row['id'].toString());
                    if (mounted && section == 'orders') await load();
                  },
                  icon: const Icon(Icons.receipt_long),
                  label: const Text('تفاصيل الطلب والمنتجات وسجل الحالة')),
              if (section == 'products' &&
                  AdminAccess.canChange(widget.role, 'products'))
                Wrap(spacing: 8, children: [
                  OutlinedButton.icon(
                    onPressed: working ? null : () async {
                      if (await AdminProDialogs.editProduct(context, row,
                          price: false)) { await load(); }
                    },
                    icon: const Icon(Icons.inventory),
                    label: const Text('تسوية المخزون')),
                  OutlinedButton.icon(
                    onPressed: working ? null : () async {
                      if (await AdminProDialogs.editProduct(context, row,
                          price: true)) { await load(); }
                    },
                    icon: const Icon(Icons.price_change),
                    label: const Text('تعديل السعر')),
                ]),
              if (actions(row).isNotEmpty) Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Wrap(spacing: 8, runSpacing: 5,
                  children: actions(row).entries.map((a) =>
                    OutlinedButton(
                      onPressed: working
                        ? null : () => runAction(row, a.key, a.value),
                      child: Text(a.value))).toList())),
              if (section == 'staff' && widget.role == 'super_admin')
                TextButton.icon(
                  onPressed: () => editStaff(row),
                  icon: const Icon(Icons.manage_accounts),
                  label: const Text('تعديل الصلاحية')),
            ]),
        ));
      },
    ));
  }

  Widget searchBar() {
    final filters = <String, Map<String, String>>{
      'stores': {'': 'جميع المتاجر', 'pending': 'بانتظار المراجعة',
        'approved': 'معتمد', 'suspended': 'موقوف'},
      'products': {'': 'جميع المنتجات',
        'active': 'منشور', 'inactive': 'مخفي'},
      'orders': {'': 'جميع الطلبات', 'placed': 'جديد',
        'accepted': 'مقبول', 'preparing': 'قيد التجهيز',
        'ready': 'جاهز', 'rejected': 'مرفوض', 'cancelled': 'ملغى'},
      'staff': {'': 'كل الموظفين',
        'enabled': 'مفعل', 'disabled': 'معطل'},
      'audit': {'': 'كل العمليات', 'stores': 'متاجر',
        'products': 'منتجات', 'orders': 'طلبات', 'staff': 'موظفون',
        'inventory': 'مخزون', 'pricing': 'أسعار'},
    };
    final options = filters[section];
    return Container(color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(children: [
        Row(children: [
          Expanded(child: TextField(controller: searchInput,
            maxLength: 80, textInputAction: TextInputAction.search,
            onSubmitted: (_) {
              setState(() => offset = 0);
              unawaited(load());
            },
            decoration: const InputDecoration(
              border: OutlineInputBorder(), counterText: '',
              prefixIcon: Icon(Icons.search), hintText: 'بحث بالاسم أو المعرف',
              isDense: true))),
          const SizedBox(width: 6),
          IconButton.filled(onPressed: loading ? null : () {
            setState(() => offset = 0);
            unawaited(load());
          }, icon: const Icon(Icons.search), tooltip: 'بحث'),
        ]),
        if (options != null)
          Row(children: [
            const Icon(Icons.filter_list, size: 20),
            const SizedBox(width: 10),
            Expanded(child: DropdownButton<String>(
              isExpanded: true, value: filter,
              items: options.entries.map((a) => DropdownMenuItem<String>(
                value: a.key, child: Text(a.value))).toList(),
              onChanged: loading ? null : (value) {
                if (value == null) return;
                setState(() { filter = value; offset = 0; });
                unawaited(load());
              },
            )),
          ]),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sections = AdminAccess.sectionsFor(widget.role);
    final narrow = MediaQuery.sizeOf(context).width < 760;
    final menuIcons = <String, IconData>{
      'overview': Icons.dashboard_outlined,
      'stores': Icons.storefront,
      'products': Icons.inventory_2_outlined,
      'orders': Icons.receipt_long,
      'customers': Icons.groups_2_outlined,
      'staff': Icons.admin_panel_settings_outlined,
      'audit': Icons.history,
    };
    return Scaffold(
      drawer: narrow ? Drawer(backgroundColor: const Color(0xFF17372B),
        child: SafeArea(child: Column(children: [
          const Padding(padding: EdgeInsets.all(24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('السيد إبراهيم العاني | الإدارة', style: TextStyle(
                  color: Colors.white, fontSize: 24,
                  fontWeight: FontWeight.w900)),
                Text('مركز العمليات', style: TextStyle(
                  color: Colors.white70, fontSize: 13)),
              ])),
          Expanded(child: ListView(children: [
            for(final key in sections) Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              child: ListTile(
                selected:key==section,
                selectedTileColor:const Color(0xFF245E42),
                shape:RoundedRectangleBorder(
                  borderRadius:BorderRadius.circular(11)),
                leading:Icon(menuIcons[key],color:Colors.white70),
                title:Text(AdminAccess.sectionLabels[key]??key,
                  style:const TextStyle(color:Colors.white)),
                onTap:(){
                  Navigator.pop(context);
                  changeSection(key);
                },
              )),
            if(widget.role=='support' && AlAniSupportFeature.liveProduction)
              ListTile(
                leading:const Icon(Icons.support_agent,color:Colors.white70),
                title:const Text('صندوق فريق الدعم',style:TextStyle(color:Colors.white)),
                onTap:(){
                  Navigator.pop(context);
                  Navigator.push(context,MaterialPageRoute<void>(
                    builder:(_)=>const AlAniSupportInboxPage()));
                },
              ),
            if(AdminAccess.canOpenAlAni(widget.role)) ...[
              const Divider(color:Colors.white24),
              ListTile(
                leading:const Icon(Icons.spa_outlined,color:Colors.white70),
                title:const Text('إدارة السيد إبراهيم العاني',
                  style:TextStyle(color:Colors.white)),
                onTap:(){
                  Navigator.pop(context);
                  Navigator.push(context,MaterialPageRoute<void>(
                    builder:(_)=>const AlAniStoreAdminPage()));
                },
              ),
              ListTile(
                leading:const Icon(Icons.video_library_outlined,
                  color:Colors.white70),
                title:const Text('الفيديوهات والمقالات',
                  style:TextStyle(color:Colors.white)),
                onTap:(){
                  Navigator.pop(context);
                  Navigator.push(context,MaterialPageRoute<void>(
                    builder:(_)=>const AlAniStoreAdminPage(initialTab:3)));
                },
              ),
              if(widget.role=='super_admin' &&
                  AlAniDeliveryAdminFeature.enabled)
                ListTile(
                  leading:const Icon(Icons.delivery_dining,
                    color:Colors.white70),
                  title:const Text('إدارة المندوبين والتوصيل',
                    style:TextStyle(color:Colors.white)),
                  onTap:(){
                    Navigator.pop(context);
                    Navigator.push(context,MaterialPageRoute<void>(
                      builder:(_)=>const AlAniDeliveryAdminPage()));
                  },
                ),
              ListTile(
                leading:const Icon(Icons.assignment_return_outlined,
                  color:Colors.white70),
                title:const Text('الاسترجاع والتعويض',
                  style:TextStyle(color:Colors.white)),
                onTap:(){
                  Navigator.pop(context);
                  Navigator.push(context,MaterialPageRoute<void>(
                    builder:(_)=>const AlAniReturnsReviewPage()));
                },
              ),
              if(AlAniSupportFeature.enabled)
                ListTile(
                  leading:const Icon(Icons.chat_bubble_outline,
                    color:Colors.white70),
                  title:const Text('مراسلات زبائن العاني',
                    style:TextStyle(color:Colors.white)),
                  onTap:(){
                    Navigator.pop(context);
                    Navigator.push(context,MaterialPageRoute<void>(
                      builder:(_)=>const AlAniSupportInboxPage()));
                  },
                ),
              ListTile(
                leading:const Icon(Icons.campaign_outlined,
                  color:Colors.white70),
                title:const Text('العروض والإعلانات',
                  style:TextStyle(color:Colors.white)),
                onTap:(){
                  Navigator.pop(context);
                  Navigator.push(context,MaterialPageRoute<void>(
                    builder:(_)=>const AlAniCampaignAdminPage()));
                },
              ),
            ],
            if(widget.role=='super_admin') ...[
              if (AdminApi.url == AdminMfaPolicy.productionUrl)
                ListTile(
                  leading:const Icon(Icons.person_remove_outlined,color:Colors.white70),
                  title:const Text('طلبات حذف الحساب',style:TextStyle(color:Colors.white)),
                  onTap:(){
                    Navigator.pop(context);
                    Navigator.push(context,MaterialPageRoute<void>(
                      builder:(_)=>const AdminDeletionReviewPage()));
                  },
                ),
              ListTile(
                leading:const Icon(Icons.fact_check_outlined,color:Colors.white70),
                title:const Text('جاهزية أنظمة الإنتاج',style:TextStyle(color:Colors.white)),
                onTap:(){
                  Navigator.pop(context);
                  Navigator.push(context,MaterialPageRoute<void>(
                    builder:(_)=>const AlAniReleaseReadinessPage()));
                },
              ),
              ListTile(
                leading:const Icon(Icons.account_balance_wallet_outlined,color:Colors.white70),
                title:const Text('إثباتات التحويل والمحفظة',style:TextStyle(color:Colors.white)),
                onTap:(){
                  Navigator.pop(context);
                  Navigator.push(context,MaterialPageRoute<void>(
                    builder:(_)=>const AlAniWalletReviewPage()));
                },
              ),
              if(AlAniBusinessAdminPage.enabled) ListTile(leading:const Icon(Icons.receipt_long_outlined,color:Colors.white70),title:const Text('التقارير التجارية — TEST',style:TextStyle(color:Colors.white)),onTap:(){Navigator.pop(context);Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>const AlAniBusinessAdminPage()));}),
              ListTile(
                leading:const Icon(Icons.people_alt_outlined,
                  color:Colors.white70),
                title:const Text('الزبائن القدامى — استيراد ومراجعة',
                  style:TextStyle(color:Colors.white)),
                onTap:(){
                  Navigator.pop(context);
                  Navigator.push(context,MaterialPageRoute<void>(
                    builder:(_)=>const AlAniLegacyCustomersImportPage()));
                },
              ),
              ListTile(
                leading:const Icon(Icons.military_tech_outlined,
                  color:Colors.white70),
                title:const Text('إدارة الرتب والمستويات',
                  style:TextStyle(color:Colors.white)),
                onTap:(){
                  Navigator.pop(context);
                  Navigator.push(context,MaterialPageRoute<void>(
                    builder:(_)=>const AdminRanksAndLevelsPage()));
                },
              ),
            ],
          ])),
          const Divider(color: Colors.white24),
          ListTile(leading:const Icon(Icons.notifications_outlined,color:Colors.white70),
            title:const Text('إشعارات Firebase',style:TextStyle(color:Colors.white)),
            onTap:(){Navigator.pop(context);Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>const AlAniFcmSettingsPage()));}),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.white70),
            title: const Text('تسجيل الخروج',
              style: TextStyle(color: Colors.white)),
            onTap: () => AdminApi.client.auth.signOut()),
          const SizedBox(height: 12),
        ])),
      ) : null,
      appBar: AppBar(
        title: const Text('السيد إبراهيم العاني | الإدارة', maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          if (!narrow && widget.role=='super_admin' && AdminApi.url == AdminMfaPolicy.productionUrl)
            IconButton(tooltip:'طلبات حذف الحساب',icon:const Icon(Icons.person_remove_outlined),
              onPressed:()=>Navigator.of(context).push<void>(MaterialPageRoute(builder:(_)=>const AdminDeletionReviewPage()))),
          if (!narrow && widget.role=='super_admin' && AlAniBusinessAdminPage.enabled)
            IconButton(tooltip:'التقارير التجارية — TEST',icon:const Icon(Icons.receipt_long_outlined),onPressed:()=>Navigator.of(context).push<void>(MaterialPageRoute(builder:(_)=>const AlAniBusinessAdminPage()))),
          if (!narrow && widget.role=='super_admin' &&
              AlAniDeliveryAdminFeature.enabled)
            IconButton(
              tooltip:'إدارة المندوبين والتوصيل',
              icon:const Icon(Icons.delivery_dining),
              onPressed:()=>Navigator.of(context).push<void>(
                MaterialPageRoute(builder:(_)=>
                  const AlAniDeliveryAdminPage())),
            ),
          if (!narrow && AdminAccess.canOpenAlAni(widget.role))
            IconButton(
              tooltip: 'العروض المحدودة',
              icon: const Icon(Icons.local_offer_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AlAniCampaignAdminPage())),
            ),
          if (!narrow && AdminAccess.canOpenAlAni(widget.role))
            IconButton(
              tooltip: 'المقالات والفيديوهات',
              icon: const Icon(Icons.video_library_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AlAniStoreAdminPage(initialTab: 3))),
            ),
          if (!narrow && AdminAccess.canOpenAlAni(widget.role))
            IconButton(
              tooltip: 'متجر السيد إبراهيم العاني',
              icon: const Icon(Icons.spa_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const AlAniStoreAdminPage(),
                ),
              ),
            ),
          if (!narrow && widget.role == 'super_admin')
            IconButton(
              tooltip: 'إدارة الرتب والتوثيق والمستويات',
              icon: const Icon(Icons.military_tech_outlined),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) =>
                  const AdminRanksAndLevelsPage())),
            ),
          IconButton(onPressed: loading ? null : load,
            tooltip: 'تحديث', icon: const Icon(Icons.refresh)),
          IconButton(onPressed: () => AdminApi.client.auth.signOut(),
            tooltip: 'تسجيل الخروج', icon: const Icon(Icons.logout)),
        ]),
      body: SafeArea(child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1100),
        child: Column(children: [
          Container(width: double.infinity,
            padding: const EdgeInsets.all(12),
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Text('الصلاحية: ' +
              (AdminAccess.roleLabels[widget.role] ?? widget.role),
              style: TextStyle(color: Theme.of(context).colorScheme.onPrimaryContainer))),
          if (narrow && section == 'overview') Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              if (sections.contains('orders')) OutlinedButton.icon(onPressed: () => changeSection('orders'), icon: const Icon(Icons.receipt_long), label: const Text('الطلبات')),
              if (sections.contains('products')) OutlinedButton.icon(onPressed: () => changeSection('products'), icon: const Icon(Icons.inventory_2_outlined), label: const Text('المنتجات')),
              if (widget.role=='super_admin' && AlAniBusinessAdminPage.enabled) OutlinedButton.icon(onPressed:()=>Navigator.of(context).push<void>(MaterialPageRoute(builder:(_)=>const AlAniBusinessAdminPage())), icon:const Icon(Icons.assessment_outlined),label:const Text('التقارير')),
            ]),
          ),
          if (!narrow) SizedBox(height: 55, child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
            scrollDirection: Axis.horizontal,
            children: sections.map((key) => Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: ChoiceChip(
                label: Text(AdminAccess.sectionLabels[key] ?? key),
                selected: key == section,
                selectedColor: const Color(0xFFE0F7E9),
                onSelected: (_) => changeSection(key)))).toList())),
          if (section != 'overview') searchBar(),
          if (section == 'staff' && widget.role == 'super_admin')
            Align(alignment: Alignment.centerRight,
              child: Padding(padding: const EdgeInsets.all(8),
                child: FilledButton.icon(
                  onPressed: () => editStaff(),
                  icon: const Icon(Icons.person_add),
                  label: const Text('إضافة موظف')))),
          Expanded(child: loading
            ? const Center(child: CircularProgressIndicator())
            : error != null
              ? Center(child: Column(
                  mainAxisSize: MainAxisSize.min, children: [
                    Text(error!, textAlign: TextAlign.center),
                    TextButton(onPressed: load,
                      child: const Text('إعادة المحاولة')),
                  ]))
              : section == 'overview' ? overviewBody() : itemsBody()),
          if (section != 'overview') Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, runSpacing: 4, children: [
            OutlinedButton(onPressed: loading || offset == 0 ? null : () {
              setState(() => offset -= 25);
              unawaited(load());
            }, child: const Text('السابق')),
            Text(total == 0 ? 'لا توجد نتائج' :
              ((offset + 1).toString() + '–' +
              (offset + items.length).toString() + ' من ' + total.toString())),
            OutlinedButton(
              onPressed: loading || offset + items.length >= total ? null : () {
                setState(() => offset += 25);
                unawaited(load());
              }, child: const Text('التالي')),
          ]),
        ]),
      ))),
    );
  }
}
