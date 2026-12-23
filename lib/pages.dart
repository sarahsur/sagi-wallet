import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'main.dart';

final sb = Supabase.instance.client;
final tick = ValueNotifier(0); // bump to refresh all screens
String rp(num n) => 'Rp ${NumberFormat('#,##0', 'id_ID').format(n)}';
num num_(String s) => num.tryParse(s.replaceAll('.', '').replaceAll(',', '')) ?? 0;
void snack(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m), behavior: SnackBarBehavior.floating));

Widget live(Future Function() load, Widget Function(dynamic) build) => ValueListenableBuilder(
      valueListenable: tick,
      builder: (_, __, ___) => FutureBuilder(
        future: load(),
        builder: (_, s) => s.hasData ? build(s.data) : s.hasError ? Center(child: Text('${s.error}')) : const Center(child: CircularProgressIndicator(color: P.lavender)),
      ),
    );

Future<List<Map<String, dynamic>>> loadAccounts() async => List<Map<String, dynamic>>.from(await sb.from('accounts').select().order('created_at'));

// ---------- Auth ----------
class AuthPage extends StatefulWidget { const AuthPage({super.key}); @override State<AuthPage> createState() => _AuthState(); }
class _AuthState extends State<AuthPage> {
  final e = TextEditingController(), p = TextEditingController();
  bool busy = false;
  Future<void> go(bool signUp) async {
    setState(() => busy = true);
    try {
      signUp ? await sb.auth.signUp(email: e.text.trim(), password: p.text) : await sb.auth.signInWithPassword(email: e.text.trim(), password: p.text);
    } on AuthException catch (x) { if (mounted) snack(context, x.message); }
    if (mounted) setState(() => busy = false);
  }
  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [P.lavender, P.pink, P.peach])),
          child: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(28), child: Column(children: [
            const Text('♐', style: TextStyle(fontSize: 72)),
            Text('Sagi Wallet', style: Theme.of(context).textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w800)),
            const Text('Aim high, spend wise ✦'),
            const SizedBox(height: 28),
            TextField(controller: e, decoration: const InputDecoration(hintText: 'Email'), keyboardType: TextInputType.emailAddress),
            const SizedBox(height: 12),
            TextField(controller: p, decoration: const InputDecoration(hintText: 'Password'), obscureText: true),
            const SizedBox(height: 20),
            SizedBox(width: double.infinity, child: FilledButton(onPressed: busy ? null : () => go(false), child: const Text('Sign in'))),
            TextButton(onPressed: busy ? null : () => go(true), child: const Text('Create account', style: TextStyle(color: P.plum))),
          ]))),
        ),
      );
}

// ---------- Shell ----------
class Shell extends StatefulWidget { const Shell({super.key}); @override State<Shell> createState() => _ShellState(); }
class _ShellState extends State<Shell> {
  int i = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: P.cream, elevation: 0,
          title: const Text('♐ Sagi Wallet', style: TextStyle(fontWeight: FontWeight.w800)),
          actions: [IconButton(icon: const Icon(Icons.logout_rounded), onPressed: () => sb.auth.signOut())],
        ),
        body: [const Dashboard(), const Wallets(), const SplitBill()][i],
        floatingActionButton: i == 2 ? null : FloatingActionButton.extended(
          backgroundColor: P.peach, foregroundColor: P.plum,
          onPressed: () => showModalBottomSheet(context: context, isScrollControlled: true, backgroundColor: P.cream, builder: (_) => const ExpenseSheet()),
          icon: const Icon(Icons.north_east_rounded), label: const Text('Spend'),
        ),
        bottomNavigationBar: NavigationBar(selectedIndex: i, onDestinationSelected: (v) => setState(() => i = v), destinations: const [
          NavigationDestination(icon: Icon(Icons.auto_awesome_outlined), label: 'Dashboard'),
          NavigationDestination(icon: Icon(Icons.account_balance_wallet_outlined), label: 'Wallets'),
          NavigationDestination(icon: Icon(Icons.groups_2_outlined), label: 'Split Bill'),
        ]),
      );
}

// ---------- Dashboard ----------
class Donut extends CustomPainter {
  final double f; Donut(this.f);
  @override
  void paint(Canvas c, Size s) {
    final r = Rect.fromLTWH(8, 8, s.width - 16, s.height - 16);
    final base = Paint()..style = PaintingStyle.stroke..strokeWidth = 16..strokeCap = StrokeCap.round;
    c.drawArc(r, 0, 2 * math.pi, false, base..color = P.lavender.withOpacity(.35));
    c.drawArc(r, -math.pi / 2, 2 * math.pi * f.clamp(0, 1), false, base..color = P.peach);
  }
  @override
  bool shouldRepaint(Donut o) => o.f != f;
}

class Dashboard extends StatelessWidget {
  const Dashboard({super.key});
  @override
  Widget build(BuildContext context) => live(() async {
        final acc = await loadAccounts();
        final now = DateTime.now();
        final monthStart = DateTime(now.year, now.month, 1);
        final tx = List<Map<String, dynamic>>.from(await sb.from('transactions').select().eq('kind', 'expense').gte('created_at', monthStart.toUtc().toIso8601String()).order('created_at', ascending: false));
        return {'acc': acc, 'tx': tx};
      }, (d) {
        final acc = d['acc'] as List<Map<String, dynamic>>, tx = d['tx'] as List<Map<String, dynamic>>;
        num sum(Iterable<Map<String, dynamic>> l, [String k = 'amount']) => l.fold<num>(0, (a, b) => a + ((b[k] as num?) ?? 0));
        final total = sum(acc, 'balance'), savings = sum(acc.where((a) => a['is_savings'] == true), 'balance'), spendable = total - savings;
        final now = DateTime.now(), day0 = DateTime(now.year, now.month, now.day), wk0 = day0.subtract(Duration(days: now.weekday - 1));
        bool since(Map t, DateTime d) => DateTime.parse(t['created_at']).toLocal().isAfter(d);
        final today = sum(tx.where((t) => since(t, day0))), week = sum(tx.where((t) => since(t, wk0))), month = sum(tx);
        final frac = (total + month) == 0 ? 0.0 : month / (total + month);
        return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 100), children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(28), gradient: const LinearGradient(colors: [P.lavender, P.pink])),
            child: Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Total balance ✦'), Text(rp(total), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8), Text('Spendable ${rp(spendable)}'), Text('Savings ${rp(savings)}'),
              ])),
              SizedBox(width: 96, height: 96, child: CustomPaint(painter: Donut(frac), child: Center(child: Text('${(frac * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w800))))),
            ]),
          ),
          const SizedBox(height: 14),
          Row(children: [for (final e in {'Today': today, 'Week': week, 'Month': month}.entries) Expanded(child: Card(color: P.gold.withOpacity(.6), child: Padding(padding: const EdgeInsets.all(14), child: Column(children: [Text(e.key), const SizedBox(height: 4), Text(rp(e.value), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12))]))))]),
          const SizedBox(height: 10),
          Text('Recent spending', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          if (tx.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No spending yet — your arrow is still in the quiver ➶'))),
          for (final t in tx.take(15)) Card(child: ListTile(
            leading: CircleAvatar(backgroundColor: P.pink, child: Text(catIcon[t['category']] ?? '✦')),
            title: Text(t['category'] ?? ''), subtitle: Text(t['note'] ?? ''),
            trailing: Text('-${rp(t['amount'])}', style: const TextStyle(fontWeight: FontWeight.w700)))),
        ]);
      });
}

const catIcon = {'Food': '🍜', 'Transport': '🚌', 'Shopping': '🛍️', 'Bills': '🧾'};

// ---------- Wallets ----------
class Wallets extends StatelessWidget {
  const Wallets({super.key});
  Future<void> addWallet(BuildContext c) async {
    final n = TextEditingController(), b = TextEditingController();
    String type = 'bank'; bool sav = false;
    await showDialog(context: c, builder: (_) => StatefulBuilder(builder: (ctx, set) => AlertDialog(
      backgroundColor: P.cream, title: const Text('New portal ✦'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: n, decoration: const InputDecoration(hintText: 'Name (BCA, GoPay, Cash…)')), const SizedBox(height: 8),
        TextField(controller: b, decoration: const InputDecoration(hintText: 'Initial balance'), keyboardType: TextInputType.number), const SizedBox(height: 8),
        DropdownButtonFormField(value: type, items: const [DropdownMenuItem(value: 'bank', child: Text('Bank')), DropdownMenuItem(value: 'ewallet', child: Text('E-Wallet')), DropdownMenuItem(value: 'cash', child: Text('Cash'))], onChanged: (v) => type = v!),
        SwitchListTile(value: sav, onChanged: (v) => set(() => sav = v), title: const Text('Savings')),
      ]),
      actions: [FilledButton(onPressed: () async {
        await sb.from('accounts').insert({'name': n.text.trim(), 'type': type, 'balance': num_(b.text), 'is_savings': sav});
        tick.value++; if (ctx.mounted) Navigator.pop(ctx);
      }, child: const Text('Save'))],
    )));
  }

  Future<void> topUp(BuildContext c, Map a) async {
    final t = TextEditingController();
    await showDialog(context: c, builder: (ctx) => AlertDialog(
      backgroundColor: P.cream, title: Text('Top-up ${a['name']}'),
      content: TextField(controller: t, decoration: const InputDecoration(hintText: 'Amount'), keyboardType: TextInputType.number),
      actions: [FilledButton(onPressed: () async {
        await sb.rpc('top_up', params: {'p_account': a['id'], 'p_amount': num_(t.text), 'p_note': 'Manual top-up'});
        tick.value++; if (ctx.mounted) Navigator.pop(ctx);
      }, child: const Text('Add'))]));
  }

  Future<void> transfer(BuildContext c, List<Map<String, dynamic>> acc) async {
    if (acc.length < 2) return snack(c, 'Add at least two portals first');
    String from = acc[0]['id'], to = acc[1]['id']; final t = TextEditingController();
    List<DropdownMenuItem<String>> items() => [for (final a in acc) DropdownMenuItem(value: a['id'] as String, child: Text(a['name']))];
    await showDialog(context: c, builder: (ctx) => AlertDialog(
      backgroundColor: P.cream, title: const Text('Transfer ➶'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        DropdownButtonFormField(value: from, items: items(), onChanged: (v) => from = v!), const SizedBox(height: 8),
        DropdownButtonFormField(value: to, items: items(), onChanged: (v) => to = v!), const SizedBox(height: 8),
        TextField(controller: t, decoration: const InputDecoration(hintText: 'Amount'), keyboardType: TextInputType.number),
      ]),
      actions: [FilledButton(onPressed: () async {
        if (from == to) return snack(ctx, 'Choose two different portals');
        await sb.rpc('transfer_funds', params: {'p_from': from, 'p_to': to, 'p_amount': num_(t.text)});
        tick.value++; if (ctx.mounted) Navigator.pop(ctx);
      }, child: const Text('Send'))]));
  }

  @override
  Widget build(BuildContext context) => live(loadAccounts, (d) {
        final acc = d as List<Map<String, dynamic>>;
        return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 100), children: [
          Row(children: [
            Expanded(child: FilledButton.icon(onPressed: () => addWallet(context), icon: const Icon(Icons.add), label: const Text('Add portal'))), const SizedBox(width: 10),
            Expanded(child: FilledButton.tonalIcon(onPressed: () => transfer(context, acc), icon: const Icon(Icons.swap_horiz), label: const Text('Transfer'))),
          ]),
          const SizedBox(height: 10),
          for (final a in acc) Card(color: a['is_savings'] == true ? P.gold.withOpacity(.6) : Colors.white, child: ListTile(
            leading: CircleAvatar(backgroundColor: P.lavender, child: Icon(a['type'] == 'cash' ? Icons.payments_outlined : a['type'] == 'ewallet' ? Icons.phone_android : Icons.account_balance, color: P.plum)),
            title: Text(a['name'], style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(rp(a['balance']), style: TextStyle(color: (a['balance'] as num) < 0 ? Colors.red : P.plum)),
            trailing: IconButton(icon: const Icon(Icons.add_circle_outline), onPressed: () => topUp(context, a)))),
        ]);
      });
}

// ---------- Expense sheet (max 3 steps: portal+amount, category, save) ----------
class ExpenseSheet extends StatefulWidget { const ExpenseSheet({super.key}); @override State<ExpenseSheet> createState() => _ExpenseState(); }
class _ExpenseState extends State<ExpenseSheet> {
  final amt = TextEditingController(), note = TextEditingController();
  List<Map<String, dynamic>> acc = [];
  String? sel; String cat = 'Food';
  @override
  void initState() { super.initState(); loadAccounts().then((a) => setState(() { acc = a; sel = a.isEmpty ? null : a.first['id']; })); }

  Future<void> save() async {
    final a = acc.firstWhere((x) => x['id'] == sel), v = num_(amt.text);
    if (v <= 0) return;
    if (v > (a['balance'] as num)) {
      final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
        backgroundColor: P.cream, title: const Text('Low balance ⚠️'),
        content: Text('${a['name']} only has ${rp(a['balance'])}. Record this anyway?'),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Continue'))]));
      if (ok != true) return;
    }
    await sb.rpc('add_expense', params: {'p_account': sel, 'p_amount': v, 'p_category': cat, 'p_note': note.text.trim()});
    tick.value++; if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
        child: acc.isEmpty ? const SizedBox(height: 120, child: Center(child: Text('Add a portal first in Wallets ✦'))) : Column(mainAxisSize: MainAxisSize.min, children: [
          Text('New spending ➶', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          DropdownButtonFormField(value: sel, items: [for (final a in acc) DropdownMenuItem(value: a['id'] as String, child: Text('${a['name']} · ${rp(a['balance'])}'))], onChanged: (v) => sel = v),
          const SizedBox(height: 10),
          TextField(controller: amt, autofocus: true, keyboardType: TextInputType.number, decoration: const InputDecoration(hintText: 'Amount (Rp)')),
          const SizedBox(height: 10),
          Wrap(spacing: 8, children: [for (final c in catIcon.keys) ChoiceChip(label: Text('${catIcon[c]} $c'), selected: cat == c, selectedColor: P.peach, onSelected: (_) => setState(() => cat = c))]),
          const SizedBox(height: 10),
          TextField(controller: note, decoration: const InputDecoration(hintText: 'Note (optional)')),
          const SizedBox(height: 14),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: save, child: const Text('Save'))),
        ]),
      );
}

// ---------- Split bill ----------
class Person { String name; List<num> items = []; Person(this.name); num get sub => items.fold(0, (a, b) => a + b); }

class SplitBill extends StatefulWidget { const SplitBill({super.key}); @override State<SplitBill> createState() => _SplitState(); }
class _SplitState extends State<SplitBill> {
  final people = [Person('Me'), Person('Friend')];
  final ship = TextEditingController(), svc = TextEditingController(), disc = TextEditingController();
  final received = <int>{};

  Future<String?> ask(String title, String hint, {bool number = false}) async {
    final t = TextEditingController();
    return showDialog<String>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: P.cream, title: Text(title),
      content: TextField(controller: t, autofocus: true, decoration: InputDecoration(hintText: hint), keyboardType: number ? TextInputType.number : null),
      actions: [FilledButton(onPressed: () => Navigator.pop(ctx, t.text), child: const Text('OK'))]));
  }

  Future<void> receive(int i, num amount) async {
    final acc = await loadAccounts();
    if (acc.isEmpty || !mounted) return;
    String sel = acc.first['id'];
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: P.cream, title: Text('${people[i].name} paid ${rp(amount)}'),
      content: DropdownButtonFormField(value: sel, items: [for (final a in acc) DropdownMenuItem(value: a['id'] as String, child: Text(a['name']))], onChanged: (v) => sel = v!),
      actions: [FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add to portal'))]));
    if (ok == true) {
      await sb.rpc('top_up', params: {'p_account': sel, 'p_amount': amount, 'p_note': 'Split bill: ${people[i].name}'});
      tick.value++; setState(() => received.add(i));
    }
  }

  @override
  Widget build(BuildContext context) {
    final sub = people.fold<num>(0, (a, p) => a + p.sub);
    final extra = num_(ship.text) + num_(svc.text) - num_(disc.text);
    num share(Person p) => sub == 0 ? 0 : (p.sub + extra * p.sub / sub).roundToDouble();
    Widget money(TextEditingController c, String h) => Expanded(child: Padding(padding: const EdgeInsets.all(3), child: TextField(controller: c, onChanged: (_) => setState(() {}), keyboardType: TextInputType.number, decoration: InputDecoration(hintText: h))));
    return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 40), children: [
      Row(children: [money(ship, 'Shipping'), money(svc, 'Service fee'), money(disc, 'Discount')]),
      for (var i = 0; i < people.length; i++) Card(color: i.isEven ? P.pink.withOpacity(.6) : P.lavender.withOpacity(.5), child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [Text(people[i].name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)), const Spacer(),
          IconButton(icon: const Icon(Icons.add_shopping_cart), onPressed: () async { final v = await ask('Item price', 'Price', number: true); if (v != null) setState(() => people[i].items.add(num_(v))); }),
          if (people.length > 1) IconButton(icon: const Icon(Icons.close), onPressed: () => setState(() => people.removeAt(i)))]),
        Text('Items ${people[i].items.map(rp).join(' + ')}'),
        const SizedBox(height: 6),
        Row(children: [Text('Pays ${rp(share(people[i]))}', style: const TextStyle(fontWeight: FontWeight.w800)), const Spacer(),
          if (i > 0) TextButton.icon(onPressed: received.contains(i) || share(people[i]) == 0 ? null : () => receive(i, share(people[i])), icon: Icon(received.contains(i) ? Icons.check_circle : Icons.download_rounded), label: Text(received.contains(i) ? 'Received' : 'Received?'))]),
      ]))),
      OutlinedButton.icon(onPressed: () async { final n = await ask('Friend name', 'Name'); if (n != null && n.isNotEmpty) setState(() => people.add(Person(n))); }, icon: const Icon(Icons.person_add_alt), label: const Text('Add person')),
      const SizedBox(height: 10),
      Text('Shipping + fees − discount are split proportionally to each person\'s item total. ✦', textAlign: TextAlign.center, style: TextStyle(color: P.plum.withOpacity(.7), fontSize: 12)),
    ]);
  }
}