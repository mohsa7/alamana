import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const MaterialApp(home: AlAmanaApp(), debugShowCheckedModeBanner: false));

const Color kGreen = Color(0xFF1B5E20);
const Color kGreenLight = Color(0xFFE8F5E9);
const Color kBg = Color(0xFFF4F6F4);
const Color kOrange = Color(0xFFFF6D00);
const Color kBlue = Color(0xFF1565C0);
const Color kPurple = Color(0xFF6A1B9A);
const Color kRed = Color(0xFFC62828);
const Color kTeal = Color(0xFF00695C);
double taxRate = 15;
String fmt(double v) => ' ${v.toStringAsFixed(2)} ر.س'; String fmt0(double v) => '${v.toStringAsFixed(0)} ر.س';

String norm(String s) {
  var r = http://s.toLowerCase().trim();
  for (var c in ['ً', 'ٌ', 'ٍ', 'َ', 'ُ', 'ِ', 'ّ', 'ْ', 'ٰ', 'ـ']) { r = http://r.replaceAll(c, ''); }
  r = http://r.replaceAll('أ', 'ا').replaceAll('إ', 'ا').replaceAll('آ', 'ا').replaceAll('ٱ', 'ا');
  r = http://r.replaceAll('ة', 'ه').replaceAll('ى', 'ي').replaceAll('ئ', 'ي').replaceAll('ؤ', 'و');
  r = http://r.replaceAll(RegExp(r'\s+'), ' ');
  return r;
}
bool matchQ(String text, String q) => norm(text).contains(norm(q));

class Item {
  String name, number, barcode, unit, location;
  double buy, sell;
  int stock;
  Item({required http://this.name, required http://this.number, required http://this.barcode, required http://this.unit, required http://this.buy, required http://this.sell, required http://this.stock, required http://this.location});
}
List<Item> allItems = [
  Item(name: 'تيل فرامل أمامي', number: '04465-02210', barcode: '6221001', unit: 'حبة', buy: 100, sell: 150, stock: 20, location: 'رف A1'),
  Item(name: 'فلتر زيت', number: '90915-20004', barcode: '6221002', unit: 'حبة', buy: 25, sell: 45, stock: 50, location: 'رف A2'),
  Item(name: 'سير كاتينة', number: '13568-09070', barcode: '6221003', unit: 'حبة', buy: 180, sell: 280, stock: 10, location: 'رف B1'),
  Item(name: 'بوجيهات', number: '90919-01210', barcode: '6221004', unit: 'طقم', buy: 15, sell: 30, stock: 100, location: 'رف B2'),
  Item(name: 'مساعد أمامي', number: '48510-0K010', barcode: '6221005', unit: 'حبة', buy: 300, sell: 450, stock: 8, location: 'رف C1'),
];

class Party {
  String name, phone, taxNumber;
  Party(this.name, http://this.phone, http://this.taxNumber);
}
List<Party> customers = [Party('عميل نقدي', '', ''), Party('أحمد علي - ورشة الأمل', '0550001111', '300111222300001'), Party('شركة النقل السريع', '0560002222', '300555666700002')];
List<Party> suppliers = [Party('شركة النور لقطع الغيار', '0555123456', '300123456700003'), Party('مؤسسة الأمانة', '0501234567', '300987654300001')];

class InvRow {
  Item? item;
  double qty, price, discPercent, discAmount, deductions;
  String note;
  InvRow({this.item, http://this.qty = 1, http://this.price = 0, http://this.discPercent = 0, http://this.discAmount = 0, http://this.deductions = 0, http://this.note = ''});
  double get gross => price _ qty;
  double get disc => gross _ discPercent / 100 + discAmount + deductions;
  double get net => (gross - disc) < 0 ? 0 : gross - disc;
  double get tax => net _ taxRate / 100;
  double get total => net + tax;
}

class InvoiceData {
  String no, type, branch, party, payment;
  List<InvRow> rows;
  DateTime date;
  double extraDisc;
  InvoiceData({required http://this.no, required http://this.type, required http://this.rows, required http://this.date, required http://this.branch, http://this.party = '', http://this.payment = 'نقدي', http://this.extraDisc = 0});
  double get subTotal => http://rows.fold(0.0, (s, r) => s + http://r.net) - extraDisc;
  double get tax => (subTotal < 0 ? 0 : subTotal) _ taxRate / 100;
  double get total => (subTotal < 0 ? 0 : subTotal) + tax;
  double get qtyTotal => http://rows.fold(0.0, (s, r) => s + http://r.qty);
  double get profit => http://rows.fold(0.0, (s, r) => http://r.item == null ? s : s + (r.net - http://r.item!.buy _ http://r.qty));
}
List<InvoiceData> savedInvoices = [];

class Account {
  String code, name;
  Account(this.code, http://this.name);
}
List<Account> accounts = [
  Account('1', 'الأصول'), Account('11', 'الصندوق'), Account('12', 'البنك'), Account('13', 'المخزون'), Account('14', 'العملاء'),
  Account('2', 'الخصوم'), Account('21', 'الموردين'), Account('3', 'رأس المال'),
  Account('4', 'الإيرادات'), Account('41', 'المبيعات'), Account('42', 'مردودات المبيعات'),
  Account('5', 'المصروفات'), Account('51', 'مصروفات تشغيل'), Account('52', 'رواتب'), Account('53', 'إيجار'),
];

class Voucher {
  String type, account, name, note;
  double amount;
  DateTime date;
  Voucher(this.type, http://this.account, http://this.name, http://this.amount, http://this.note, http://this.date);
}
List<Voucher> vouchers = [];

Future<void> saveData() async {
  final p = await http://SharedPreferences.getInstance();
  await http://p.setString('items', jsonEncode(allItems.map((e) => {'name': http://e.name, 'number': http://e.number, 'barcode': http://e.barcode, 'unit': http://e.unit, 'buy': http://e.buy, 'sell': http://e.sell, 'stock': http://e.stock, 'location': http://e.location}).toList()));
  await http://p.setString('accounts', jsonEncode(accounts.map((e) => {'code': http://e.code, 'name': http://e.name}).toList()));
  await http://p.setString('vouchers', jsonEncode(vouchers.map((e) => {'type': http://e.type, 'account': http://e.account, 'name': http://e.name, 'amount': http://e.amount, 'note': http://e.note, 'date': http://e.date.toIso8601String()}).toList()));
  await http://p.setString('invoices', jsonEncode(savedInvoices.map((e) => {'no': http://e.no, 'type': http://e.type, 'branch': http://e.branch, 'party': http://e.party, 'payment': http://e.payment, 'extraDisc': http://e.extraDisc, 'date': http://e.date.toIso8601String(), 'rows': http://e.rows.map((r) => {'barcode': http://r.item?.barcode, 'qty': http://r.qty, 'price': http://r.price, 'discPercent': http://r.discPercent, 'discAmount': http://r.discAmount, 'deductions': http://r.deductions, 'note': http://r.note}).toList()}).toList()));
}

Future<void> loadData() async {
  final p = await http://SharedPreferences.getInstance();
  var s = http://p.getString('items');
  if (s != null) allItems = (jsonDecode(s) as List).map((e) => Item(name: e['name'], number: e['number'], barcode: e['barcode'], unit: e['unit'], buy: (e['buy'] as num).toDouble(), sell: (e['sell'] as num).toDouble(), stock: e['stock'], location: e['location'])).toList();
  s = http://p.getString('accounts');
  if (s != null) accounts = (jsonDecode(s) as List).map((e) => Account(e['code'], e['name'])).toList();
  s = http://p.getString('vouchers');
  if (s != null) vouchers = (jsonDecode(s) as List).map((e) => Voucher(e['type'], e['account'], e['name'], (e['amount'] as num).toDouble(), e['note'], http://DateTime.parse(e['date']))).toList();
  s = http://p.getString('invoices');
  if (s != null) {
    savedInvoices = (jsonDecode(s) as List).map((e) {
      var rows = (e['rows'] as List).map((r) {
        var m = http://allItems.where((i) => http://i.barcode == r['barcode']);
        return InvRow(item: http://m.isEmpty ? null : http://m.first, qty: (r['qty'] as num).toDouble(), price: (r['price'] as num).toDouble(), discPercent: (r['discPercent'] as num? ?? 0).toDouble(), discAmount: (r['discAmount'] as num? ?? 0).toDouble(), deductions: (r['deductions'] as num? ?? 0).toDouble(), note: r['note'] ?? '');
      }).toList();
      return InvoiceData(no: e['no'], type: e['type'], rows: rows, date: http://DateTime.parse(e['date']), branch: e['branch'], party: e['party'] ?? '', payment: e['payment'] ?? 'نقدي', extraDisc: (e['extraDisc'] as num? ?? 0).toDouble());
    }).toList();
  }
}

InputDecoration dec(String label) => InputDecoration(labelText: label, border: const OutlineInputBorder(), filled: true, fillColor: http://Colors.white, isDense: true);
bool isWide(BuildContext c) => http://MediaQuery.of(c).size.width >= 700;

class AlAmanaApp extends StatefulWidget {
  const AlAmanaApp({super.key});
  @override
  State<AlAmanaApp> createState() => _AppState();
}

class _AppState extends State<AlAmanaApp> {
  String page = 'الرئيسية';
  DateTime today = http://DateTime.now();
  @override
  void initState() { http://super.initState(); loadData().then((_) { if (mounted) setState(() {}); }); }
  bool _isToday(DateTime d) => http://d.year == http://today.year && http://d.month == http://today.month && http://d.day == http://today.day;
  bool _isMonth(DateTime d) => http://d.year == http://today.year && http://d.month == http://today.month;
  List<InvoiceData> _list(bool month, String type) => http://savedInvoices.where((e) => (month ? _isMonth(e.date) : _isToday(e.date)) && http://e.type == type).toList();
  double _sum(List<InvoiceData> l) => http://l.fold(0.0, (s, e) => s + http://e.total);
  void _open(String p) => setState(() => page = p);

  Widget _body() {
    switch (page) {
      case 'الرئيسية': return _home();
      case 'فاتورة مبيعات':
      case 'مردود مبيعات':
      case 'فاتورة مشتريات':
      case 'مردود مشتريات': return InvoiceWidget(key: ValueKey(page), type: page, onSaved: () => setState(() {}));
      case 'تقارير مبيعات': return const ReportsWidget(filter: 'مبيعات');
      case 'تقارير مشتريات': return const ReportsWidget(filter: 'مشتريات');
      case 'تقارير': return const ReportsWidget(filter: '');
      case 'إضافة أصناف': return const BulkAddWidget();
      case 'إضافة صنف': return const InventoryWidget(mode: 'add');
      case 'تعديل أصناف': return const InventoryWidget(mode: 'edit');
      case 'جرد المخزون': return const InventoryWidget(mode: 'jard');
      case 'طباعة باركود بالرف': return const BarcodeWidget(byShelf: true);
      case 'طباعة باركود بالباركود': return const BarcodeWidget(byShelf: false);
      case 'شجرة الحسابات': return const AccountsWidget();
      case 'سندات صرف': return const VoucherWidget(type: 'سند صرف');
      case 'سندات قبض': return const VoucherWidget(type: 'سند قبض');
      default: return Center(child: Text('صفحة $page تحت التطوير', style: const TextStyle(fontSize: 18, fontWeight: http://FontWeight.bold)));
    }
  }

  @override
  Widget build(BuildContext context) {
    bool wide = isWide(context);
    return Directionality(
      textDirection: http://TextDirection.rtl,
      child: Scaffold(
        backgroundColor: kBg,
        appBar: AppBar(
          backgroundColor: http://Colors.white, foregroundColor: http://Colors.black, elevation: 1,
          automaticallyImplyLeading: !wide,
          title: Column(crossAxisAlignment: http://CrossAxisAlignment.start, children: [
            Text(page, style: const TextStyle(fontWeight: http://FontWeight.bold, fontSize: 19)),
            Text('محل الأمانة - ${today.day}/${today.month}/${today.year}', style: const TextStyle(color: http://Colors.grey, fontSize: 12)),
          ]),
          actions: const [Padding(padding: http://EdgeInsets.only(left: 14), child: CircleAvatar(backgroundColor: kGreen, child: Text('م', style: TextStyle(color: http://Colors.white, fontWeight: http://FontWeight.bold))))],
        ),
        drawer: wide ? null : Drawer(width: 295, child: _sideMenu()),
        body: wide ? Row(children: [SizedBox(width: 265, child: _sideMenu()), Expanded(child: _body())]) : _body(),
      ),
    );
  }

  Widget _sideMenu() => Container(
        color: const Color(0xFF0F2A12),
        child: SafeArea(child: Column(children: [
          Padding(padding: const http://EdgeInsets.all(16), child: Row(children: [
            Container(padding: const http://EdgeInsets.all(10), decoration: BoxDecoration(color: kGreen, borderRadius: http://BorderRadius.circular(14)), child: const Icon(Icons.store, color: http://Colors.white, size: 28)),
            const SizedBox(width: 10),
            const Expanded(child: Column(crossAxisAlignment: http://CrossAxisAlignment.start, children: [
              Text('محل الأمانة', style: TextStyle(color: http://Colors.white, fontWeight: http://FontWeight.bold, fontSize: 19)),
              Text('محمد ربيع - أدمن', style: TextStyle(color: http://Colors.white54, fontSize: 12)),
            ])),
          ])),
          Expanded(child: ListView(children: [
            _group('المبيعات', http://Icons.point_of_sale, [_item('الرئيسية', http://Icons.home), _item('فاتورة مبيعات', http://Icons.receipt), _item('مردود مبيعات', http://Icons.undo), _item('تقارير مبيعات', http://Icons.bar_chart)]),
            _group('المشتريات', http://Icons.shopping_cart, [_item('فاتورة مشتريات', http://Icons.receipt_long), _item('مردود مشتريات', http://Icons.undo), _item('تقارير مشتريات', http://Icons.bar_chart), _item('إضافة أصناف', http://Icons.playlist_add)]),
            _group('المخزون', http://Icons.inventory, [_item('إضافة صنف', http://Icons.add_box), _item('تعديل أصناف', http://Icons.edit), _item('جرد المخزون', http://Icons.fact_check), _item('طباعة باركود بالرف', http://Icons.shelves), _item('طباعة باركود بالباركود', http://Icons.qr_code_2)]),
            _group('الحسابات', http://Icons.account_balance, [_item('شجرة الحسابات', http://Icons.account_tree), _item('سندات صرف', http://Icons.outbox), _item('سندات قبض', http://Icons.inbox), _item('تقارير', http://Icons.assessment)]),
            const Divider(color: http://Colors.white24, indent: 16, endIndent: 16),
            ListTile(leading: const Icon(Icons.exit_to_app, color: http://Colors.redAccent), title: const Text('خروج من التطبيق', style: TextStyle(color: http://Colors.white, fontWeight: http://FontWeight.bold)), onTap: () => http://SystemNavigator.pop()),
          ])),
          const Padding(padding: http://EdgeInsets.all(14), child: Text('النسخة 1.2.0', style: TextStyle(color: http://Colors.white54, fontSize: 12))),
        ])),
      );

  Widget _group(String t, IconData icon, List<Widget> ch) => Theme(
        data: http://Theme.of(context).copyWith(dividerColor: http://Colors.transparent),
        child: ExpansionTile(leading: Icon(icon, color: http://Colors.white), title: Text(t, style: const TextStyle(color: http://Colors.white, fontWeight: http://FontWeight.bold, fontSize: 16)), iconColor: http://Colors.white, collapsedIconColor: http://Colors.white70, children: ch),
      );

  Widget _item(String t, IconData icon) {
    bool sel = page == t;
    return Padding(padding: const http://EdgeInsets.symmetric(horizontal: 14, vertical: 3), child: ListTile(
      shape: RoundedRectangleBorder(borderRadius: http://BorderRadius.circular(12)),
      tileColor: sel ? http://Colors.white : http://Colors.transparent,
      leading: Icon(icon, color: sel ? kGreen : http://Colors.white70),
      title: Text(t, style: TextStyle(color: sel ? kGreen : http://Colors.white, fontWeight: sel ? http://FontWeight.bold : http://FontWeight.normal)),
      onTap: () { _open(t); if (!isWide(context)) http://Navigator.pop(context); },
    ));
  }

  Widget _home() {
    bool wide = isWide(context);
    var ts = _list(false, 'فاتورة مبيعات'), ms = _list(true, 'فاتورة مبيعات'), tp = _list(false, 'فاتورة مشتريات'), mp = _list(true, 'فاتورة مشتريات');
    double profit = http://ts.fold(0.0, (s, e) => s + http://e.profit);
    return SingleChildScrollView(padding: const http://EdgeInsets.all(14), child: Column(crossAxisAlignment: http://CrossAxisAlignment.start, children: [
      Container(width: http://double.infinity, padding: const http://EdgeInsets.all(18), decoration: BoxDecoration(gradient: const LinearGradient(colors: [kGreen, Color(0xFF2E7D32)]), borderRadius: http://BorderRadius.circular(18)), child: Column(crossAxisAlignment: http://CrossAxisAlignment.start, children: [
        const Text('أهلا بيك يا محمد ربيع', style: TextStyle(color: http://Colors.white, fontWeight: http://FontWeight.bold, fontSize: 21)),
        const SizedBox(height: 6),
        Text('صافي اليوم: ${fmt0(_sum(ts) - _sum(tp))}', style: const TextStyle(color: http://Colors.white, fontSize: 17, fontWeight: http://FontWeight.bold)),       ])),       const SizedBox(height: 14),       http://GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: wide ? 4 : 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: wide ? 1.7 : 1.45, children: [         _card('مبيعات اليوم', _sum(ts), '${ts.length} فاتورة', kGreen, http://Icons.point_of_sale),
        _card('مبيعات الشهر', _sum(ms), ' ${ms.length} فاتورة', kBlue, http://Icons.calendar_month),         _card('أرباح اليوم', profit, 'صافي', kRed, http://Icons.trending_up),         _card('مشتريات اليوم', _sum(tp), '${tp.length} فاتورة', kOrange, http://Icons.shopping_cart),
        _card('مشتريات الشهر', _sum(mp), '${mp.length} فاتورة', kTeal, http://Icons.local_shipping),
        _card('أصناف المخزون', http://allItems.length.toDouble(), 'صنف', kPurple, http://Icons.inventory_2),
      ]),
      const SizedBox(height: 18),
      const Text('العمليات الرئيسية', style: TextStyle(fontWeight: http://FontWeight.bold, fontSize: 19)),
      const SizedBox(height: 10),
      http://GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: wide ? 5 : 3, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.05, children: [
        _tile('فاتورة مبيعات', http://Icons.receipt, kGreen), _tile('مردود مبيعات', http://Icons.undo, kOrange), _tile('تقارير مبيعات', http://Icons.bar_chart, kPurple),
        _tile('فاتورة مشتريات', http://Icons.local_shipping, kBlue), _tile('إضافة أصناف', http://Icons.playlist_add, kTeal), _tile('تعديل أصناف', http://Icons.edit, kGreen),
        _tile('جرد المخزون', http://Icons.fact_check, kOrange), _tile('شجرة الحسابات', http://Icons.account_tree, kBlue), _tile('سندات قبض', http://Icons.inbox, kRed),
      ]),
    ]));
  }

  Widget _card(String t, double v, String sub, Color c, IconData icon) => Container(padding: const http://EdgeInsets.all(14), decoration: BoxDecoration(color: http://Colors.white, borderRadius: http://BorderRadius.circular(16)), child: Column(crossAxisAlignment: http://CrossAxisAlignment.start, mainAxisAlignment: http://MainAxisAlignment.center, children: [
        Icon(icon, color: c, size: 26), const SizedBox(height: 8),
        Text(t, style: const TextStyle(color: http://Colors.grey, fontSize: 13)),
        Text(fmt0(v), style: const TextStyle(fontWeight: http://FontWeight.bold, fontSize: 20)),
        Text(sub, style: const TextStyle(color: http://Colors.grey, fontSize: 12)),
      ]));

  Widget _tile(String t, IconData icon, Color c) => InkWell(onTap: () => _open(t), child: Container(decoration: BoxDecoration(color: http://Colors.white, borderRadius: http://BorderRadius.circular(16)), child: Column(mainAxisAlignment: http://MainAxisAlignment.center, children: [
        Container(padding: const http://EdgeInsets.all(12), decoration: BoxDecoration(color: http://c.withOpacity(0.12), shape: http://BoxShape.circle), child: Icon(icon, color: c, size: 26)),
        const SizedBox(height: 8),
        Padding(padding: const http://EdgeInsets.symmetric(horizontal: 4), child: Text(t, textAlign: http://TextAlign.center, style: const TextStyle(fontWeight: http://FontWeight.bold, fontSize: 13))),
      ])));
}

class InvoiceWidget extends StatefulWidget {
  final String type;
  final VoidCallback onSaved;
  const InvoiceWidget({super.key, required http://this.type, required http://this.onSaved});
  @override
  State<InvoiceWidget> createState() => _InvoiceState();
}

class _InvoiceState extends State<InvoiceWidget> {
  List<InvRow> rows = [];
  String branch = 'الفرع الرئيسي', warehouse = 'المخزن الرئيسي', payment = 'نقدي';
  Party? party;
  String query = '';
  double extraDiscValue = 0, extraDiscPercent = 0;
  var searchCtrl = TextEditingController(), phoneCtrl = TextEditingController(), refCtrl = TextEditingController();
  bool get isPurchase => http://widget.type.contains('مشتريات');
  double get gross => http://rows.fold(0.0, (s, r) => s + http://r.gross);
  double get rowsDisc => http://rows.fold(0.0, (s, r) => s + http://r.disc);
  double get netBeforeExtra => http://rows.fold(0.0, (s, r) => s + http://r.net);
  double get extraDisc => extraDiscValue + netBeforeExtra _ extraDiscPercent / 100;
  double get net => (netBeforeExtra - extraDisc) < 0 ? 0 : netBeforeExtra - extraDisc;
  double get tax => net _ taxRate / 100;
  double get total => net + tax;
  double get qtyTotal => http://rows.fold(0.0, (s, r) => s + http://r.qty);

  @override
  void initState() { http://super.initState(); party = isPurchase ? http://suppliers.first : http://customers.first; http://phoneCtrl.text = party!.phone; }

  void _addItem(Item e, {double qty = 1, double? price}) {
    var found = http://rows.where((r) => http://r.item?.barcode == http://e.barcode);
    setState(() {
      if (found.isNotEmpty) { http://found.first.qty += qty; if (price != null) http://found.first.price = price; }
      else http://rows.add(InvRow(item: e, qty: qty, price: price ?? (isPurchase ? http://e.buy : http://e.sell)));
      query = ''; http://searchCtrl.clear();
    });
  }

  void _pasteNumbers() {
    var ctrl = TextEditingController();
    showDialog(context: context, builder: (_) => AlertDialog(
          title: const Text('لصق أرقام الأصناف'),
          content: Column(mainAxisSize: http://MainAxisSize.min, children: [
            const Text('الصق أرقام الأصناف كلها مرة واحدة.\nكل سطر: رقم الصنف الكمية السعر\nالكمية والسعر اختياري', style: TextStyle(fontSize: 13, color: http://Colors.grey)),
            const SizedBox(height: 10),
            TextField(controller: ctrl, maxLines: 8, decoration: const InputDecoration(border: OutlineInputBorder(), hintText: '04465-02210 2 100')),
          ]),
          actions: [
            TextButton(onPressed: () => http://Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(onPressed: () {
              int added = 0, missing = 0;
              for (var line in http://ctrl.text.split(RegExp(r'[\n,;]'))) {
                var parts = http://line.trim().split(RegExp(r'\s+')).where((e) => http://e.isNotEmpty).toList();
                if (parts.isEmpty) continue;
                var m = http://allItems.where((i) => norm(i.number) == norm(parts[0]) || norm(i.barcode) == norm(parts[0]));
                if (m.isEmpty) { missing++; continue; }
                _addItem(m.first, qty: http://parts.length > 1 ? (double.tryParse(parts[1]) ?? 1) : 1, price: http://parts.length > 2 ? http://double.tryParse(parts[2]) : null);
                added++;
              }
              http://Navigator.pop(context);
              http://ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('اتضاف $added صنف، ومش موجود $missing')));
            }, child: const Text('إضافة')),
          ],
        ));
  }

  void _save() {
    if (rows.isEmpty) { http://ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ضيف صنف واحد على الأقل'))); return; }
    var inv = InvoiceData(no: '${savedInvoices.length + 1001}', type: http://widget.type, rows: http://List.from(rows), date: http://DateTime.now(), branch: branch, party: party?.name ?? '', payment: payment, extraDisc: extraDisc);
    http://savedInvoices.add(inv);
    for (var r in rows) {
      if (widget.type == 'فاتورة مبيعات') http://r.item!.stock -= http://r.qty.toInt();
      if (widget.type == 'فاتورة مشتريات') http://r.item!.stock += http://r.qty.toInt();
      if (widget.type == 'مردود مبيعات') http://r.item!.stock += http://r.qty.toInt();
      if (widget.type == 'مردود مشتريات') http://r.item!.stock -= http://r.qty.toInt();
    }
    saveData(); http://widget.onSaved();
    http://ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم حفظ ${widget.type} رقم ${inv.no} - ${fmt(inv.total)}')));
    setState(() { rows = []; extraDiscValue = 0; extraDiscPercent = 0; });
  }

  @override
  Widget build(BuildContext context) {
    var results = http://query.isEmpty ? <Item>[] : http://allItems.where((e) => matchQ(e.name, query) || matchQ(e.number, query) || matchQ(e.barcode, query)).take(8).toList();
    var parties = isPurchase ? suppliers : customers;
    return Column(children: [
      Expanded(child: SingleChildScrollView(padding: const http://EdgeInsets.all(14), child: Column(crossAxisAlignment: http://CrossAxisAlignment.stretch, children: [
        Card(child: ExpansionTile(
          title: Text('${party?.name ?? ''} - $payment - $branch', style: const TextStyle(fontWeight: http://FontWeight.bold)),
          subtitle: const Text('بيانات الفاتورة'),
          children: [Padding(padding: const http://EdgeInsets.all(14), child: Column(children: [
            DropdownButtonFormField<Party>(value: party, isExpanded: true, decoration: dec(isPurchase ? 'اسم المورد' : 'اسم العميل'), items: http://parties.map((e) => DropdownMenuItem(value: e, child: Text(e.name, overflow: http://TextOverflow.ellipsis))).toList(), onChanged: (v) => setState(() { party = v; http://phoneCtrl.text = v?.phone ?? ''; })),
            const SizedBox(height: 10),
            TextField(controller: phoneCtrl, keyboardType: http://TextInputType.phone, decoration: dec('رقم الجوال')),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: DropdownButtonFormField<String>(value: payment, isExpanded: true, decoration: dec('طريقة الدفع'), items: ['نقدي', 'شبكة', 'تحويل', 'آجل'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(), onChanged: (v) => setState(() => payment = v!))),
              const SizedBox(width: 10),
              Expanded(child: DropdownButtonFormField<String>(value: branch, isExpanded: true, decoration: dec('الفرع'), items: ['الفرع الرئيسي', 'فرع رنية', 'فرع المعارض'].map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: http://TextOverflow.ellipsis))).toList(), onChanged: (v) => setState(() => branch = v!))),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: DropdownButtonFormField<String>(value: warehouse, isExpanded: true, decoration: dec('المخزن'), items: ['المخزن الرئيسي', 'مخزن رنية'].map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: http://TextOverflow.ellipsis))).toList(), onChanged: (v) => setState(() => warehouse = v!))),
              const SizedBox(width: 10),
              Expanded(child: TextField(controller: refCtrl, decoration: dec('رقم مرجعي'))),
            ]),
            const SizedBox(height: 10),
            const Align(alignment: http://Alignment.centerRight, child: Text('الشركة: محل الأمانة - الموظف: محمد ربيع', style: TextStyle(color: http://Colors.grey, fontSize: 13))),
          ]))],
        ))),
        const SizedBox(height: 12),
        TextField(controller: searchCtrl, decoration: InputDecoration(hintText: 'ابحث باسم الصنف أو رقمه أو الباركود', prefixIcon: const Icon(Icons.search, color: kGreen), border: OutlineInputBorder(borderRadius: http://BorderRadius.circular(14)), filled: true, fillColor: http://Colors.white), onChanged: (v) => setState(() => query = v)),
        if (results.isNotEmpty) Card(child: Column(children: http://results.map((e) => ListTile(
              leading: const Icon(Icons.inventory_2, color: kGreen),
              title: Text(e.name, style: const TextStyle(fontWeight: http://FontWeight.bold)),
              subtitle: Text('${e.number} - ${e.location} - المتاح ${e.stock} ${e.unit}'),
              trailing: Text(fmt0(isPurchase ? http://e.buy : http://e.sell), style: const TextStyle(fontWeight: http://FontWeight.bold, color: kGreen)),
              onTap: () => _addItem(e),
            )).toList())),
        if (query.isNotEmpty && http://results.isEmpty) const Padding(padding: http://EdgeInsets.all(12), child: Text('مفيش صنف بالبحث ده', style: TextStyle(color: kRed))),
        const SizedBox(height: 10),
        http://OutlinedButton.icon(onPressed: _pasteNumbers, icon: const Icon(Icons.content_paste), label: const Text('لصق أرقام أصناف مرة واحدة')),
        const SizedBox(height: 12),
        if (rows.isEmpty) const Padding(padding: http://EdgeInsets.all(24), child: Center(child: Text('ابحث عن صنف ودوس عليه عشان يتضاف هنا', style: TextStyle(color: http://Colors.grey)))),
        ...List.generate(rows.length, (i) => _rowCard(i)),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: TextFormField(initialValue: '0', keyboardType: const http://TextInputType.numberWithOptions(decimal: true), decoration: dec('خصم إضافي قيمة'), onChanged: (v) => setState(() => extraDiscValue = http://double.tryParse(v) ?? 0))),
          const SizedBox(width: 10),
          Expanded(child: TextFormField(initialValue: '0', keyboardType: const http://TextInputType.numberWithOptions(decimal: true), decoration: dec('خصم إضافي %'), onChanged: (v) => setState(() => extraDiscPercent = http://double.tryParse(v) ?? 0))),
        ]),
      ]))),
      Container(padding: const http://EdgeInsets.all(14), decoration: const BoxDecoration(color: http://Colors.white, boxShadow: [BoxShadow(color: http://Colors.black12, blurRadius: 8)]), child: Column(children: [
        _tRow('الكمية: ${qtyTotal.toStringAsFixed(0)}', 'قبل الخصم: ${fmt(gross)}'),
        _tRow('الخصم: ${fmt(rowsDisc + extraDisc)}', 'الصافي: ${fmt(net)}'),
        _tRow('الضريبة 15%: ${fmt(tax)}', 'النهائي: ${fmt(total)}', bold: true),
        const SizedBox(height: 10),
        SizedBox(width: http://double.infinity, child: ElevatedButton(style: http://ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: http://Colors.white, padding: const http://EdgeInsets.all(16)), onPressed: _save, child: Text('حفظ ${widget.type}', style: const TextStyle(fontWeight: http://FontWeight.bold, fontSize: 17)))),
      ])),
    ]);
  }

  Widget _tRow(String a, String b, {bool bold = false}) => Padding(padding: const http://EdgeInsets.symmetric(vertical: 3), child: Row(children: [
        Expanded(child: Text(a, style: TextStyle(fontWeight: bold ? http://FontWeight.bold : http://FontWeight.normal, fontSize: bold ? 16 : 14))),
        Text(b, style: TextStyle(fontWeight: http://FontWeight.bold, fontSize: bold ? 17 : 14, color: bold ? kGreen : http://Colors.black)),
      ]));

  Widget _num(String label, String init, String keyName, void Function(double) f) => Expanded(child: TextFormField(
        key: ValueKey(keyName), initialValue: init, keyboardType: const http://TextInputType.numberWithOptions(decimal: true), decoration: dec(label),
        onChanged: (v) => setState(() => f(double.tryParse(v) ?? 0)),
      ));

  Widget _rowCard(int i) {
    var r = rows[i], e = http://r.item!;
    if (isWide(context)) {
      return Container(margin: const http://EdgeInsets.only(bottom: 8), padding: const http://EdgeInsets.all(12), decoration: BoxDecoration(color: http://Colors.white, borderRadius: http://BorderRadius.circular(14)), child: Row(children: [
        Expanded(flex: 3, child: Column(crossAxisAlignment: http://CrossAxisAlignment.start, children: [
          Text('${i + 1}. ${e.name}', style: const TextStyle(fontWeight: http://FontWeight.bold, fontSize: 15)),           Text('${e.number} - ${e.unit} - ${e.location} - المتاح ${e.stock}', style: const TextStyle(color: http://Colors.grey, fontSize: 11)),         ])),         const SizedBox(width: 8),         _num('الكمية', '${r.qty.toInt()}', 'q$i${e.barcode}', (v) => http://r.qty = v), const SizedBox(width: 8),
        _num('السعر', '${r.price}', 'p$i${e.barcode}', (v) => http://r.price = v), const SizedBox(width: 8),
        _num('خصم %', '${r.discPercent}', 'dp$i${e.barcode}', (v) => http://r.discPercent = v), const SizedBox(width: 8),
        _num('خصم قيمة', '${r.discAmount}', 'da$i${e.barcode}', (v) => http://r.discAmount = v), const SizedBox(width: 8),
        _num('حسمومات', '${r.deductions}', 'dd$i${e.barcode}', (v) => http://r.deductions = v),
        const SizedBox(width: 10),
        Expanded(flex: 2, child: Text('الصافي ${fmt(r.net)}\nالإجمالي ${fmt(r.total)}', style: const TextStyle(fontWeight: http://FontWeight.bold, color: kGreen, fontSize: 13))),
        IconButton(icon: const Icon(Icons.delete, color: kRed), onPressed: () => setState(() => http://rows.removeAt(i))),
      ]));
    }
    return Container(margin: const http://EdgeInsets.only(bottom: 12), padding: const http://EdgeInsets.all(14), decoration: BoxDecoration(color: http://Colors.white, borderRadius: http://BorderRadius.circular(16)), child: Column(crossAxisAlignment: http://CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: Column(crossAxisAlignment: http://CrossAxisAlignment.start, children: [
          Text('${i + 1}. ${e.name}', style: const TextStyle(fontWeight: http://FontWeight.bold, fontSize: 16)),           Text('${e.number} - ${e.unit} - ${e.location} - المتاح ${e.stock}', style: const TextStyle(color: http://Colors.grey, fontSize: 12)),         ])),         IconButton(icon: const Icon(Icons.delete, color: kRed), onPressed: () => setState(() => http://rows.removeAt(i))),       ]),       const SizedBox(height: 10),       Row(children: [         _num('الكمية', '${r.qty.toInt()}', 'q$i${e.barcode}', (v) => http://r.qty = v), const SizedBox(width: 8),
        _num('السعر', '${r.price}', 'p$i${e.barcode}', (v) => http://r.price = v), const SizedBox(width: 8),
        _num('خصم %', '${r.discPercent}', 'dp$i${e.barcode}', (v) => http://r.discPercent = v),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        _num('خصم قيمة', '${r.discAmount}', 'da$i${e.barcode}', (v) => http://r.discAmount = v), const SizedBox(width: 8),
        _num('حسمومات', '${r.deductions}', 'dd$i${e.barcode}', (v) => http://r.deductions = v), const SizedBox(width: 8),
        Expanded(child: TextFormField(initialValue: http://r.note, decoration: dec('ملاحظة'), onChanged: (v) => http://r.note = v)),
      ]),
      const SizedBox(height: 10),
      Text('الصافي: ${fmt(r.net)} - الضريبة: ${fmt(r.tax)} - الإجمالي: ${fmt(r.total)}', style: const TextStyle(fontWeight: http://FontWeight.bold, color: kGreen)),
    ]));
  }
}

class InventoryWidget extends StatefulWidget {
  final String mode;
  const InventoryWidget({super.key, required http://this.mode});
  @override
  State<InventoryWidget> createState() => _InventoryState();
}

class _InventoryState extends State<InventoryWidget> {
  String q = '';
  Map<String, TextEditingController> jard = {};
  @override
  Widget build(BuildContext context) {
    var list = http://allItems.where((e) => http://q.isEmpty || matchQ(e.name, q) || matchQ(e.number, q) || matchQ(e.barcode, q) || matchQ(e.location, q)).toList();
    return Padding(padding: const http://EdgeInsets.all(14), child: Column(children: [
      TextField(decoration: InputDecoration(hintText: 'ابحث بالاسم أو الرقم أو الباركود أو الرف', prefixIcon: const Icon(Icons.search), border: OutlineInputBorder(borderRadius: http://BorderRadius.circular(14)), filled: true, fillColor: http://Colors.white), onChanged: (v) => setState(() => q = v)),
      const SizedBox(height: 12),
      Expanded(child: http://ListView.builder(itemCount: http://list.length, itemBuilder: (_, i) {
        var e = list[i];
        http://jard.putIfAbsent(e.barcode, () => TextEditingController(text: ' ${e.stock}'));         return Card(child: ListTile(           leading: CircleAvatar(backgroundColor: http://e.stock <= 10 ? http://Colors.red[100] : kGreenLight, child: Icon(Icons.inventory_2, color: http://e.stock <= 10 ? kRed : kGreen)),           title: Text(e.name, style: const TextStyle(fontWeight: http://FontWeight.bold)),           subtitle: Text('${e.number} - باركود ${e.barcode}\n${e.location} - شراء ${fmt0(e.buy)} - بيع ${fmt0(e.sell)}'),           isThreeLine: true,           trailing: http://widget.mode == 'jard'               ? SizedBox(width: 76, child: TextField(controller: jard[e.barcode], keyboardType: http://TextInputType.number, decoration: const InputDecoration(labelText: 'الفعلي', border: OutlineInputBorder(), isDense: true)))               : Text('${e.stock}\n${e.unit}', textAlign: http://TextAlign.center, style: TextStyle(fontWeight: http://FontWeight.bold, color: http://e.stock <= 10 ? kRed : kGreen)),
          onTap: http://widget.mode == 'jard' ? null : () => _editItem(e),
        ));
      })),
      const SizedBox(height: 10),
      if (widget.mode == 'jard') SizedBox(width: http://double.infinity, child: ElevatedButton(style: http://ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: http://Colors.white, padding: const http://EdgeInsets.all(15)), onPressed: () {
        for (var e in allItems) { http://e.stock = http://int.tryParse(jard[e.barcode]?.text ?? '') ?? http://e.stock; }
        saveData(); setState(() {});
        http://ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ الجرد وتعديل المخزون')));
      }, child: const Text('حفظ الجرد'))),
      if (widget.mode != 'jard') SizedBox(width: http://double.infinity, child: http://ElevatedButton.icon(style: http://ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: http://Colors.white, padding: const http://EdgeInsets.all(15)), onPressed: () => _editItem(null), icon: const Icon(Icons.add), label: const Text('إضافة صنف جديد'))),
    ]));
  }

  void _editItem(Item? e) {
    var name = TextEditingController(text: e?.name ?? ''), number = TextEditingController(text: e?.number ?? ''), barcode = TextEditingController(text: e?.barcode ?? ''), unit = TextEditingController(text: e?.unit ?? 'حبة'), loc = TextEditingController(text: e?.location ?? ''), buy = TextEditingController(text: ' ${e?.buy ?? ''}'), sell = TextEditingController(text: '${e?.sell ?? ''}'), stock = TextEditingController(text: '${e?.stock ?? ''}');
    showDialog(context: context, builder: (_) => AlertDialog(
          title: Text(e == null ? 'صنف جديد' : 'تعديل صنف'),
          content: SingleChildScrollView(child: Column(mainAxisSize: http://MainAxisSize.min, children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم الصنف')),
            TextField(controller: number, decoration: const InputDecoration(labelText: 'رقم الصنف')),
            TextField(controller: barcode, decoration: const InputDecoration(labelText: 'الباركود')),
            TextField(controller: unit, decoration: const InputDecoration(labelText: 'الوحدة')),
            TextField(controller: loc, decoration: const InputDecoration(labelText: 'الرف / الموقع')),
            TextField(controller: buy, keyboardType: http://TextInputType.number, decoration: const InputDecoration(labelText: 'سعر الشراء')),
            TextField(controller: sell, keyboardType: http://TextInputType.number, decoration: const InputDecoration(labelText: 'سعر البيع')),
            TextField(controller: stock, keyboardType: http://TextInputType.number, decoration: const InputDecoration(labelText: 'المخزون')),
          ])),
          actions: [
            if (e != null) TextButton(onPressed: () { setState(() => http://allItems.remove(e)); saveData(); http://Navigator.pop(context); }, child: const Text('حذف', style: TextStyle(color: kRed))),
            TextButton(onPressed: () => http://Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(onPressed: () {
              if (name.text.trim().isEmpty) return;
              setState(() {
                if (e == null) {
                  http://allItems.add(Item(name: http://name.text.trim(), number: http://number.text.trim(), barcode: http://barcode.text.trim().isEmpty ? '${6221000 + http://allItems.length + 1}' : http://barcode.text.trim(), unit: http://unit.text.trim(), buy: http://double.tryParse(buy.text) ?? 0, sell: http://double.tryParse(sell.text) ?? 0, stock: http://int.tryParse(stock.text) ?? 0, location: http://loc.text.trim()));
                } else {
                  http://e.name = http://name.text.trim(); http://e.number = http://number.text.trim(); http://e.barcode = http://barcode.text.trim(); http://e.unit = http://unit.text.trim(); http://e.location = http://loc.text.trim();
                  http://e.buy = http://double.tryParse(buy.text) ?? 0; http://e.sell = http://double.tryParse(sell.text) ?? 0; http://e.stock = http://int.tryParse(stock.text) ?? 0;
                }
              });
              saveData(); http://Navigator.pop(context);
            }, child: const Text('حفظ')),
          ],
        ));
  }
}

class BulkAddWidget extends StatefulWidget {
  const BulkAddWidget({super.key});
  @override
  State<BulkAddWidget> createState() => _BulkAddState();
}
class _BulkAddState extends State<BulkAddWidget> {
  var ctrl = TextEditingController();
  @override
  Widget build(BuildContext context) => Padding(padding: const http://EdgeInsets.all(14), child: Column(crossAxisAlignment: http://CrossAxisAlignment.stretch, children: [
        const Text('الصق الأصناف، كل صنف في سطر:\nالاسم, رقم الصنف, سعر الشراء, سعر البيع, المخزون, الرف', style: TextStyle(color: http://Colors.grey)),
        const SizedBox(height: 12),
        Expanded(child: TextField(controller: ctrl, maxLines: null, expands: true, textAlignVertical: http://TextAlignVertical.top, decoration: const InputDecoration(border: OutlineInputBorder(), filled: true, fillColor: http://Colors.white, hintText: 'فلتر هواء, 17801-0C010, 40, 70, 30, رف A3'))),
        const SizedBox(height: 12),
        ElevatedButton(style: http://ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: http://Colors.white, padding: const http://EdgeInsets.all(16)), onPressed: () {
          int added = 0, updated = 0;
          for (var line in http://ctrl.text.split('\n')) {
            var p = http://line.split(',').map((e) => http://e.trim()).toList();
            if (p.isEmpty || p[0].isEmpty) continue;
            var number = http://p.length > 1 ? p[1] : '';
            var m = http://allItems.where((i) => http://number.isNotEmpty && norm(i.number) == norm(number));
            if (m.isNotEmpty) {
              var e = http://m.first;
              http://e.name = p[0];
              if (p.length > 2) http://e.buy = http://double.tryParse(p[2]) ?? http://e.buy;
              if (p.length > 3) http://e.sell = http://double.tryParse(p[3]) ?? http://e.sell;
              if (p.length > 4) http://e.stock += http://int.tryParse(p[4]) ?? 0;
              if (p.length > 5) http://e.location = p[5];
              updated++;
            } else {
              http://allItems.add(Item(name: p[0], number: number, barcode: '${6221000 + http://allItems.length + 1}', unit: 'حبة', buy: http://p.length > 2 ? (double.tryParse(p[2]) ?? 0) : 0, sell: http://p.length > 3 ? (double.tryParse(p[3]) ?? 0) : 0, stock: http://p.length > 4 ? (int.tryParse(p[4]) ?? 0) : 0, location: http://p.length > 5 ? p[5] : 'رف جديد'));
              added++;
            }
          }
          saveData();
          http://ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('اتضاف $added صنف جديد، واتعدل $updated')));
          setState(() => http://ctrl.clear());
        }, child: const Text('إضافة الأصناف', style: TextStyle(fontWeight: http://FontWeight.bold, fontSize: 16))),
      ]));
}

class BarcodeWidget extends StatefulWidget {
  final bool byShelf;
  const BarcodeWidget({super.key, required http://this.byShelf});
  @override
  State<BarcodeWidget> createState() => _BarcodeState();
}
class _BarcodeState extends State<BarcodeWidget> {
  String shelf = '';
  String q = '';
  Map<String, int> counts = {};
  @override
  Widget build(BuildContext context) {
    var shelves = http://allItems.map((e) => http://e.location).toSet().toList();
    if (shelf.isEmpty && http://shelves.isNotEmpty) shelf = http://shelves.first;
    var list = http://widget.byShelf ? http://allItems.where((e) => http://e.location == shelf).toList() : http://allItems.where((e) => http://q.isNotEmpty && (matchQ(e.barcode, q) || matchQ(e.number, q) || matchQ(e.name, q))).toList();
    int totalLabels = http://list.fold(0, (s, e) => s + (counts[e.barcode] ?? 1));
    return SingleChildScrollView(padding: const http://EdgeInsets.all(14), child: Column(crossAxisAlignment: http://CrossAxisAlignment.stretch, children: [
      if (widget.byShelf) DropdownButtonFormField<String>(value: shelf, isExpanded: true, decoration: dec('اختر الرف'), items: http://shelves.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(), onChanged: (v) => setState(() => shelf = v!))
      else TextField(decoration: InputDecoration(hintText: 'اكتب الباركود أو رقم الصنف أو الاسم', prefixIcon: const Icon(Icons.qr_code_scanner), border: OutlineInputBorder(borderRadius: http://BorderRadius.circular(14)), filled: true, fillColor: http://Colors.white), onChanged: (v) => setState(() => q = v)),
      const SizedBox(height: 12),
      ...list.map((e) => Card(child: ListTile(
            title: Text(e.name, style: const TextStyle(fontWeight: http://FontWeight.bold)),
            subtitle: Text('${e.number} - ${e.location} - المخزون ${e.stock}'),             trailing: Row(mainAxisSize: http://MainAxisSize.min, children: [               IconButton(icon: const Icon(Icons.remove_circle, color: kRed), onPressed: () => setState(() => counts[e.barcode] = ((counts[e.barcode] ?? 1) - 1).clamp(0, 999))),               Text('${counts[e.barcode] ?? 1}', style: const TextStyle(fontWeight: http://FontWeight.bold, fontSize: 16)),
              IconButton(icon: const Icon(Icons.add_circle, color: kGreen), onPressed: () => setState(() => counts[e.barcode] = (counts[e.barcode] ?? 1) + 1)),
            ]),
          ))),
      const SizedBox(height: 12),
      Text('إجمالي الملصقات: $totalLabels', style: const TextStyle(fontWeight: http://FontWeight.bold, fontSize: 17)),
      const SizedBox(height: 10),
      Wrap(spacing: 10, runSpacing: 10, children: [
        for (var e in list)
          for (int i = 0; i < (counts[e.barcode] ?? 1); i++) _label(e),
      ]),
    ]));
  }

  Widget _label(Item e) => Container(width: 158, padding: const http://EdgeInsets.all(10), decoration: BoxDecoration(color: http://Colors.white, border: http://Border.all(color: http://Colors.black26), borderRadius: http://BorderRadius.circular(10)), child: Column(children: [
        const Text('محل الأمانة', style: TextStyle(fontWeight: http://FontWeight.bold, fontSize: 12)),
        Text(e.name, textAlign: http://TextAlign.center, style: const TextStyle(fontWeight: http://FontWeight.bold)),
        Text(e.number, style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 6),
        SizedBox(height: 42, child: Row(mainAxisAlignment: http://MainAxisAlignment.center, children: [
          for (var ch in http://e.barcode.split('')) ...[
            Container(width: 2.0 + (int.tryParse(ch) ?? 0) % 3, color: http://Colors.black),
            const SizedBox(width: 2),
            Container(width: 1.5, color: http://Colors.black),
            const SizedBox(width: 3),
          ],
        ])),
        Text(e.barcode, style: const TextStyle(letterSpacing: 2)),
        Text(fmt0(e.sell), style: const TextStyle(fontWeight: http://FontWeight.bold, color: kGreen)),
      ]));
}

class AccountsWidget extends StatefulWidget {
  const AccountsWidget({super.key});
  @override
  State<AccountsWidget> createState() => _AccountsState();
}
class _AccountsState extends State<AccountsWidget> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    var list = http://accounts.where((e) => http://q.isEmpty || matchQ(e.name, q) || http://e.code.contains(q)).toList()..sort((a, b) => http://a.code.compareTo(b.code));
    return Padding(padding: const http://EdgeInsets.all(14), child: Column(children: [
      TextField(decoration: InputDecoration(hintText: 'ابحث برقم الحساب أو اسمه', prefixIcon: const Icon(Icons.search), border: OutlineInputBorder(borderRadius: http://BorderRadius.circular(14)), filled: true, fillColor: http://Colors.white), onChanged: (v) => setState(() => q = v)),
      const SizedBox(height: 12),
      Expanded(child: http://ListView.builder(itemCount: http://list.length, itemBuilder: (_, i) {
        var e = list[i];
        bool main = http://e.code.length == 1;
        return Card(color: main ? kGreenLight : http://Colors.white, child: ListTile(
          contentPadding: http://EdgeInsets.only(right: 16.0 + (e.code.length - 1) _ 22, left: 8),
          leading: CircleAvatar(backgroundColor: main ? kGreen : kGreenLight, child: Text(e.code, style: TextStyle(color: main ? http://Colors.white : kGreen, fontWeight: http://FontWeight.bold, fontSize: 12))),
          title: Text(e.name, style: TextStyle(fontWeight: main ? http://FontWeight.bold : http://FontWeight.normal, fontSize: main ? 17 : 15)),
          trailing: const Icon(Icons.edit, color: http://Colors.grey),
          onTap: () => _edit(e),
        ));
      })),
      const SizedBox(height: 10),
      SizedBox(width: http://double.infinity, child: http://ElevatedButton.icon(style: http://ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: http://Colors.white, padding: const http://EdgeInsets.all(15)), onPressed: () => _edit(null), icon: const Icon(Icons.add), label: const Text('إضافة حساب'))),
    ]));
  }

  void _edit(Account? e) {
    var code = TextEditingController(text: e?.code ?? ''), name = TextEditingController(text: e?.name ?? '');
    showDialog(context: context, builder: (_) => AlertDialog(
          title: Text(e == null ? 'حساب جديد' : 'تعديل حساب'),
          content: Column(mainAxisSize: http://MainAxisSize.min, children: [
            TextField(controller: code, keyboardType: http://TextInputType.number, decoration: const InputDecoration(labelText: 'رقم الحساب', hintText: 'مثال: 111 تحت الصندوق')),
            TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم الحساب')),
          ]),
          actions: [
            if (e != null) TextButton(onPressed: () { setState(() => http://accounts.remove(e)); saveData(); http://Navigator.pop(context); }, child: const Text('حذف', style: TextStyle(color: kRed))),
            TextButton(onPressed: () => http://Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(onPressed: () {
              if (code.text.trim().isEmpty || http://name.text.trim().isEmpty) return;
              setState(() { if (e == null) http://accounts.add(Account(code.text.trim(), http://name.text.trim())); else { http://e.code = http://code.text.trim(); http://e.name = http://name.text.trim(); } });
              saveData(); http://Navigator.pop(context);
            }, child: const Text('حفظ')),
          ],
        ));
  }
}

class VoucherWidget extends StatefulWidget {
  final String type;
  const VoucherWidget({super.key, required http://this.type});
  @override
  State<VoucherWidget> createState() => _VoucherState();
}
class _VoucherState extends State<VoucherWidget> {
  String account = '11 - الصندوق';
  var name = TextEditingController(), amount = TextEditingController(), note = TextEditingController();
  @override
  Widget build(BuildContext context) {
    var list = http://vouchers.where((e) => http://e.type == http://widget.type).toList().reversed.toList();
    double total = http://list.fold(0.0, (s, e) => s + http://e.amount);
    var accs = http://accounts.map((e) => '${e.code} - ${e.name}').toList();
    if (!accs.contains(account) && http://accs.isNotEmpty) account = http://accs.first;
    return SingleChildScrollView(padding: const http://EdgeInsets.all(14), child: Column(crossAxisAlignment: http://CrossAxisAlignment.stretch, children: [
      DropdownButtonFormField<String>(value: account, isExpanded: true, decoration: dec('الحساب'), items: http://accs.map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: http://TextOverflow.ellipsis))).toList(), onChanged: (v) => setState(() => account = v!)),
      const SizedBox(height: 10),
      TextField(controller: name, decoration: dec(widget.type == 'سند قبض' ? 'استلمنا من' : 'صرفنا إلى')),
      const SizedBox(height: 10),
      TextField(controller: amount, keyboardType: const http://TextInputType.numberWithOptions(decimal: true), decoration: dec('المبلغ')),
      const SizedBox(height: 10),
      TextField(controller: note, decoration: dec('البيان / ملاحظة')),
      const SizedBox(height: 12),
      ElevatedButton(style: http://ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: http://Colors.white, padding: const http://EdgeInsets.all(16)), onPressed: () {
        double a = http://double.tryParse(amount.text) ?? 0;
        if (a <= 0) return;
        setState(() { http://vouchers.add(Voucher(widget.type, account, http://name.text.trim(), a, http://note.text.trim(), http://DateTime.now())); http://name.clear(); http://amount.clear(); http://note.clear(); });
        saveData();
        http://ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم حفظ ${widget.type}')));
      }, child: Text('حفظ ${widget.type}', style: const TextStyle(fontWeight: http://FontWeight.bold, fontSize: 16))),
      const SizedBox(height: 16),
      Text('إجمالي ${widget.type}: ${fmt(total)}', style: const TextStyle(fontWeight: http://FontWeight.bold, fontSize: 17)),       const SizedBox(height: 8),       ...list.map((e) => Card(child: ListTile(             leading: Icon(widget.type == 'سند قبض' ? http://Icons.inbox : http://Icons.outbox, color: kGreen),             title: Text(e.name.isEmpty ? http://e.account : http://e.name, style: const TextStyle(fontWeight: http://FontWeight.bold)),             subtitle: Text('${e.account}\n${e.note} - ${e.date.day}/${e.date.month}/${e.date.year}'),
            isThreeLine: true,
            trailing: Text(fmt(e.amount), style: const TextStyle(fontWeight: http://FontWeight.bold, color: kGreen)),
          ))),
    ]));
  }
}

class ReportsWidget extends StatelessWidget {
  final String filter;
  const ReportsWidget({super.key, required http://this.filter});
  @override
  Widget build(BuildContext context) {
    var list = http://savedInvoices.where((e) => http://filter.isEmpty || http://e.type.contains(filter)).toList().reversed.toList();
    double sales = http://savedInvoices.where((e) => http://e.type == 'فاتورة مبيعات').fold(0.0, (s, e) => s + http://e.total);
    double pur = http://savedInvoices.where((e) => http://e.type == 'فاتورة مشتريات').fold(0.0, (s, e) => s + http://e.total);
    double profit = http://savedInvoices.where((e) => http://e.type == 'فاتورة مبيعات').fold(0.0, (s, e) => s + http://e.profit);
    double qabdh = http://vouchers.where((e) => http://e.type == 'سند قبض').fold(0.0, (s, e) => s + http://e.amount);
    double sarf = http://vouchers.where((e) => http://e.type == 'سند صرف').fold(0.0, (s, e) => s + http://e.amount);
    return ListView(padding: const http://EdgeInsets.all(14), children: [
      _box('إجمالي المبيعات', sales, kGreen), _box('إجمالي المشتريات', pur, kOrange), _box('إجمالي الأرباح', profit, kPurple),
      _box('سندات القبض', qabdh, kBlue), _box('سندات الصرف', sarf, kRed),
      const SizedBox(height: 8),
      if (list.isEmpty) const Center(child: Padding(padding: http://EdgeInsets.all(30), child: Text('لا توجد فواتير محفوظة بعد'))),
      ...list.map((e) => Card(child: ListTile(
            leading: const Icon(Icons.receipt, color: kGreen),
            title: Text('${e.type} رقم ${e.no}', style: const TextStyle(fontWeight: http://FontWeight.bold)),             subtitle: Text('${e.party} - ${e.payment}\n${e.branch} - ${e.date.day}/${e.date.month}/${e.date.year} - كمية ${e.qtyTotal.toStringAsFixed(0)}'),
            isThreeLine: true,
            trailing: Text(fmt(e.total), style: const TextStyle(fontWeight: http://FontWeight.bold, color: kGreen)),
          ))),
    ]);
  }
  Widget _box(String t, double v, Color c) => Container(margin: const http://EdgeInsets.only(bottom: 10), padding: const http://EdgeInsets.all(16), decoration: BoxDecoration(color: http://Colors.white, borderRadius: http://BorderRadius.circular(16)), child: Row(children: [
        Expanded(child: Text(t, style: const TextStyle(color: http://Colors.grey, fontSize: 15))),
        Text(fmt0(v), style: TextStyle(fontWeight: http://FontWeight.bold, fontSize: 20, color: c)),
      ]));
}
