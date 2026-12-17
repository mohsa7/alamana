import 'dart:convert';
import 'package:flutter/material.dart';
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
String curSymbol = 'ر.س';
String fmt(double v) => '${v.toStringAsFixed(2)} $curSymbol'; String fmt0(double v) => '${v.toStringAsFixed(0)} $curSymbol';

class Item {
  String name, number, barcode, unit, location;
  double buy, sell;
  int stock;
  Item({required http://this.name, required http://this.number, required http://this.barcode, required http://this.unit, required http://this.buy, required http://this.sell, required http://this.stock, required http://this.location});
}

List<Item> allItems = [
  Item(name: 'تيل فرامل', number: '04465-02210', barcode: '6221001', unit: 'حبة', buy: 100, sell: 150, stock: 20, location: 'رف A1'),
  Item(name: 'فلتر زيت', number: '90915-20004', barcode: '6221002', unit: 'حبة', buy: 25, sell: 45, stock: 50, location: 'رف A2'),
  Item(name: 'سير كاتينة', number: '13568-09070', barcode: '6221003', unit: 'حبة', buy: 180, sell: 280, stock: 10, location: 'رف B1'),
  Item(name: 'بوجيهات', number: '90919-01210', barcode: '6221004', unit: 'طقم', buy: 15, sell: 30, stock: 100, location: 'رف B2'),
  Item(name: 'مساعد أمامي', number: '48510-0K010', barcode: '6221005', unit: 'حبة', buy: 300, sell: 450, stock: 8, location: 'رف C1'),
];

class Supplier {
  String name, taxNumber, crNumber, phone, address, city;
  Supplier({required http://this.name, required http://this.taxNumber, required http://this.crNumber, required http://this.phone, required http://this.address, required http://this.city});
}

List<Supplier> suppliers = [
  Supplier(name: 'شركة النور لقطع الغيار', taxNumber: '300123456700003', crNumber: '1010123456', phone: '0555123456', address: 'الصناعية - شارع 10', city: 'الرياض'),
  Supplier(name: 'مؤسسة الأمانة', taxNumber: '300987654300001', crNumber: '1010987654', phone: '0501234567', address: 'الصناعية - شارع 20', city: 'جدة'),
];

class Customer {
  String name, taxNumber, phone, address;
  Customer({required http://this.name, required http://this.taxNumber, required http://this.phone, required http://this.address});
}

List<Customer> customers = [
  Customer(name: 'عميل نقدي', taxNumber: '', phone: '', address: ''),
  Customer(name: 'أحمد علي - ورشة الأمل', taxNumber: '300111222300001', phone: '0550001111', address: 'الرياض'),
  Customer(name: 'شركة النقل السريع', taxNumber: '300555666700002', phone: '0560002222', address: 'جدة'),
];

class InvRow {
  Item? item;
  String itemNumber, unit, link, location, note;
  double qty, price, discPercent, discAmount, deductions;
  InvRow({this.item, http://this.itemNumber = '', http://this.unit = 'حبة', http://this.link = '', http://this.location = '', http://this.qty = 1, http://this.price = 0, http://this.discPercent = 0, http://this.discAmount = 0, http://this.deductions = 0, http://this.note = ''});
  double get gross => item == null ? 0 : price _ qty;
  double get totalDisc => gross _ discPercent / 100 + discAmount + deductions;
  double get net => (gross - totalDisc) < 0 ? 0 : gross - totalDisc;
  double get tax => net _ taxRate / 100;
  double get total => net + tax;
  bool get isFilled => item != null || http://itemNumber.isNotEmpty;
}

class InvoiceData {
  String no, type, branch, returnReason, origInv;
  List<InvRow> rows;
  DateTime date;
  Customer? customer;
  Supplier? supplier;
  InvoiceData({required http://this.no, required http://this.type, required http://this.rows, required http://this.date, required http://this.branch, http://this.customer, http://this.supplier, http://this.returnReason = '', http://this.origInv = ''});
  double get subTotal => http://rows.fold(0.0, (s, r) => s + http://r.net);
  double get tax => subTotal _ taxRate / 100;
  double get total => subTotal + tax;
  double get profit => http://rows.fold(0.0, (s, r) => http://r.item == null ? s : s + (r.net - http://r.item!.buy _ http://r.qty));
  double get qtyTotal => http://rows.fold(0.0, (s, r) => http://r.isFilled ? s + http://r.qty : s);
  int get filledCount => http://rows.where((r) => http://r.isFilled).length;
}

List<InvoiceData> savedInvoices = [];

Future<void> saveData() async {
  final p = await http://SharedPreferences.getInstance();
  await http://p.setString('items', jsonEncode(allItems.map((e) => {'name': http://e.name, 'number': http://e.number, 'barcode': http://e.barcode, 'unit': http://e.unit, 'buy': http://e.buy, 'sell': http://e.sell, 'stock': http://e.stock, 'location': http://e.location}).toList()));
  await http://p.setString('invoices', jsonEncode(savedInvoices.map((e) => {'no': http://e.no, 'type': http://e.type, 'branch': http://e.branch, 'date': http://e.date.toIso8601String(), 'rows': http://e.rows.map((r) => {'barcode': http://r.item?.barcode, 'qty': http://r.qty, 'price': http://r.price, 'discPercent': http://r.discPercent}).toList()}).toList()));
}

Future<void> loadData() async {
  final p = await http://SharedPreferences.getInstance();
  final itemsJson = http://p.getString('items');
  if (itemsJson != null) {
    allItems = (jsonDecode(itemsJson) as List).map((e) => Item(name: e['name'], number: e['number'], barcode: e['barcode'], unit: e['unit'], buy: (e['buy'] as num).toDouble(), sell: (e['sell'] as num).toDouble(), stock: e['stock'], location: e['location'])).toList();
  }
  final invJson = http://p.getString('invoices');
  if (invJson != null) {
    savedInvoices = (jsonDecode(invJson) as List).map((e) {
      var rows = (e['rows'] as List).map((r) {
        var matches = http://allItems.where((i) => http://i.barcode == r['barcode']);
        var item = http://matches.isEmpty ? null : http://matches.first;
        return InvRow(item: item, itemNumber: item?.number ?? '', unit: item?.unit ?? 'حبة', location: item?.location ?? '', qty: (r['qty'] as num).toDouble(), price: (r['price'] as num).toDouble(), discPercent: (r['discPercent'] as num).toDouble());
      }).toList();
      return InvoiceData(no: e['no'], type: e['type'], rows: rows, date: http://DateTime.parse(e['date']), branch: e['branch']);
    }).toList();
  }
}

class AlAmanaApp extends StatefulWidget {
  const AlAmanaApp({super.key});
  @override
  State<AlAmanaApp> createState() => _AppState();
}

class _AppState extends State<AlAmanaApp> {
  String page = 'الرئيسية';
  bool sideOpen = true;
  DateTime today = http://DateTime.now();

  @override
  void initState() {
    http://super.initState();
    loadData().then((_) { if (mounted) setState(() {}); });
  }

  bool _isToday(DateTime d) => http://d.year == http://today.year && http://d.month == http://today.month && http://d.day == http://today.day;
  bool _isMonth(DateTime d) => http://d.year == http://today.year && http://d.month == http://today.month;
  List<InvoiceData> get todaySales => http://savedInvoices.where((e) => _isToday(e.date) && http://e.type == 'فاتورة مبيعات').toList();
  List<InvoiceData> get monthSales => http://savedInvoices.where((e) => _isMonth(e.date) && http://e.type == 'فاتورة مبيعات').toList();
  List<InvoiceData> get todayPur => http://savedInvoices.where((e) => _isToday(e.date) && http://e.type == 'فاتورة مشتريات').toList();
  List<InvoiceData> get monthPur => http://savedInvoices.where((e) => _isMonth(e.date) && http://e.type == 'فاتورة مشتريات').toList();
  double get todaySalesTotal => http://todaySales.fold(0.0, (s, e) => s + http://e.total);
  double get monthSalesTotal => http://monthSales.fold(0.0, (s, e) => s + http://e.total);
  double get todayPurTotal => http://todayPur.fold(0.0, (s, e) => s + http://e.total);
  double get monthPurTotal => http://monthPur.fold(0.0, (s, e) => s + http://e.total);
  double get todayProfit => http://todaySales.fold(0.0, (s, e) => s + http://e.profit);
  double get monthProfit => http://monthSales.fold(0.0, (s, e) => s + http://e.profit);

  void _open(String p) => setState(() => page = p);

  Widget _body() {
    switch (page) {
      case 'الرئيسية': return _home();
      case 'التقارير': return ReportsWidget(all: savedInvoices);
      case 'الموردين': return const SuppliersWidget();
      case 'المخزون':
      case 'الجرد المخزني': return const InventoryWidget();
      case 'فاتورة مبيعات':
      case 'مردود مبيعات':
      case 'عرض أسعار':
      case 'فاتورة مشتريات':
      case 'مردود مشتريات':
      case 'طلب شراء':
        return InvoiceWidget(key: ValueKey(page), type: page, onSaved: () => setState(() {}));
      default:
        return Center(child: Text('صفحة "$page" تحت التطوير', style: const TextStyle(fontSize: 18, fontWeight: http://FontWeight.bold)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(textDirection: http://TextDirection.rtl, child: Scaffold(backgroundColor: kBg, body: SafeArea(child: Row(children: [if (sideOpen) _sideMenu(), Expanded(child: Column(children: [_topBar(), Expanded(child: _body())]))]))));
  }

  Widget _topBar() => Container(padding: const http://EdgeInsets.symmetric(horizontal: 16, vertical: 12), decoration: const BoxDecoration(color: http://Colors.white, boxShadow: [BoxShadow(color: http://Colors.black12, blurRadius: 6)]), child: Row(children: [
        InkWell(onTap: () => setState(() => sideOpen = !sideOpen), child: Container(padding: const http://EdgeInsets.all(8), decoration: BoxDecoration(color: kGreenLight, borderRadius: http://BorderRadius.circular(10)), child: const Icon(Icons.menu, color: kGreen))),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: http://CrossAxisAlignment.start, children: [Text(page, style: const TextStyle(fontWeight: http://FontWeight.bold, fontSize: 20)), Text('محل الأمانة • ${today.day}/${today.month}/${today.year}', style: const TextStyle(color: http://Colors.grey, fontSize: 12))])),
        Container(padding: const http://EdgeInsets.symmetric(horizontal: 12, vertical: 8), decoration: BoxDecoration(color: kGreenLight, borderRadius: http://BorderRadius.circular(20)), child: const Row(children: [Icon(Icons.circle, size: 8, color: http://Colors.green), SizedBox(width: 6), Text('متصل ✅', style: TextStyle(fontWeight: http://FontWeight.bold, color: kGreen, fontSize: 12))])),
        const SizedBox(width: 10),
        const CircleAvatar(backgroundColor: kGreen, child: Text('م', style: TextStyle(color: http://Colors.white, fontWeight: http://FontWeight.bold))),
        const SizedBox(width: 8),
        const Column(crossAxisAlignment: http://CrossAxisAlignment.start, children: [Text('محمد ربيع', style: TextStyle(fontWeight: http://FontWeight.bold, fontSize: 13)), Text('أدمن 👑', style: TextStyle(color: http://Colors.grey, fontSize: 11))]),
      ]));

  Widget _sideMenu() => Container(width: 260, decoration: const BoxDecoration(color: Color(0xFF0F2A12)), child: Column(children: [
        Container(padding: const http://EdgeInsets.all(16), child: Row(children: [
          Container(padding: const http://EdgeInsets.all(10), decoration: BoxDecoration(color: kGreen, borderRadius: http://BorderRadius.circular(14)), child: const Icon(Icons.store, color: http://Colors.white, size: 28)),
          const SizedBox(width: 10),
          const Expanded(child: Column(crossAxisAlignment: http://CrossAxisAlignment.start, children: [Text('محل الأمانة', style: TextStyle(color: http://Colors.white, fontWeight: http://FontWeight.bold, fontSize: 18)), Text('Al Amana ERP', style: TextStyle(color: http://Colors.white54, fontSize: 11))])),
          InkWell(onTap: () => setState(() => sideOpen = false), child: const Icon(Icons.arrow_forward, color: http://Colors.white54)),
        ])),
        Expanded(child: ListView(children: [
          _sideGroup('إدارة المبيعات', http://Icons.account_balance_wallet, [_sideItem('الرئيسية', http://Icons.home), _sideItem('فاتورة مبيعات', http://Icons.receipt), _sideItem('مردود مبيعات', http://Icons.undo), _sideItem('عرض أسعار', http://Icons.request_quote), _sideItem('التقارير', http://Icons.bar_chart)]),
          _sideGroup('إدارة المشتريات', http://Icons.shopping_cart, [_sideItem('فاتورة مشتريات', http://Icons.receipt_long), _sideItem('مردود مشتريات', http://Icons.undo), _sideItem('طلب شراء', http://Icons.directions_boat), _sideItem('الموردين', http://Icons.local_shipping)]),
          _sideGroup('إدارة المخزون', http://Icons.inventory, [_sideItem('المخزون', http://Icons.inventory_2), _sideItem('الجرد المخزني', http://Icons.qr_code_scanner)]),
          _sideGroup('إدارة المالية', http://Icons.attach_money, [_sideItem('شجرة الحسابات', http://Icons.account_tree), _sideItem('سندات القبض', http://Icons.receipt), _sideItem('سندات الصرف', http://Icons.edit_note)]),
          _sideGroup('إعدادات النظام', http://Icons.settings, [_sideItem('الفروع', http://Icons.store), _sideItem('المستخدمين', http://Icons.people)]),
          const Divider(color: http://Colors.white24, indent: 16, endIndent: 16),
          _sideSingle('تسجيل خروج', http://Icons.logout, http://Colors.orange),
          _sideSingle('إيقاف النظام', http://Icons.power_settings_new, http://Colors.red),
        ])),
        Container(margin: const http://EdgeInsets.all(12), padding: const http://EdgeInsets.all(12), decoration: BoxDecoration(color: http://Colors.white.withOpacity(0.08), borderRadius: http://BorderRadius.circular(14)), child: const Row(children: [Icon(Icons.verified, color: http://Colors.green, size: 20), SizedBox(width: 8), Expanded(child: Text('النسخة: 1.0.0\nعند الصيانة ساري ✅', style: TextStyle(color: http://Colors.white70, fontSize: 11)))])),
      ]));

  Widget _sideGroup(String title, IconData icon, List<Widget> children) => Theme(data: http://Theme.of(context).copyWith(dividerColor: http://Colors.transparent), child: ExpansionTile(leading: Container(padding: const http://EdgeInsets.all(8), decoration: BoxDecoration(color: http://Colors.white.withOpacity(0.12), borderRadius: http://BorderRadius.circular(10)), child: Icon(icon, color: http://Colors.white, size: 20)), title: Text(title, style: const TextStyle(color: http://Colors.white, fontWeight: http://FontWeight.bold, fontSize: 14)), iconColor: http://Colors.white, collapsedIconColor: http://Colors.white70, children: children));

  Widget _sideItem(String title, IconData icon) {
    bool sel = page == title;
    return InkWell(onTap: () => _open(title), child: Container(margin: const http://EdgeInsets.only(left: 16, right: 16, bottom: 4), padding: const http://EdgeInsets.symmetric(horizontal: 12, vertical: 10), decoration: BoxDecoration(color: sel ? http://Colors.white : http://Colors.transparent, borderRadius: http://BorderRadius.circular(10)), child: Row(children: [Icon(icon, size: 18, color: sel ? kGreen : http://Colors.white70), const SizedBox(width: 8), Text(title, style: TextStyle(color: sel ? kGreen : http://Colors.white, fontWeight: sel ? http://FontWeight.bold : http://FontWeight.normal))])));
  }

  Widget _sideSingle(String title, IconData icon, Color c) => InkWell(onTap: () => http://ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$title ✅'))), child: Container(padding: const http://EdgeInsets.symmetric(horizontal: 20, vertical: 12), child: Row(children: [Icon(icon, color: c, size: 22), const SizedBox(width: 10), Text(title, style: const TextStyle(color: http://Colors.white, fontWeight: http://FontWeight.bold))])));

  Widget _home() => SingleChildScrollView(padding: const http://EdgeInsets.all(14), child: Column(crossAxisAlignment: http://CrossAxisAlignment.start, children: [
        Container(padding: const http://EdgeInsets.all(16), decoration: BoxDecoration(gradient: const LinearGradient(colors: [kGreen, Color(0xFF2E7D32)]), borderRadius: http://BorderRadius.circular(18)), child: Row(children: [
          Expanded(child: Column(crossAxisAlignment: http://CrossAxisAlignment.start, children: [const Text('أهلا بيك يا محمد ربيع 👋', style: TextStyle(color: http://Colors.white, fontWeight: http://FontWeight.bold, fontSize: 20)), const SizedBox(height: 4), Text('محل الأمانة • اليوم: ${today.day} / ${today.month} / ${today.year} • كل الفروع', style: const TextStyle(color: http://Colors.white70))])),
          Container(padding: const http://EdgeInsets.symmetric(horizontal: 14, vertical: 10), decoration: BoxDecoration(color: http://Colors.white, borderRadius: http://BorderRadius.circular(20)), child: Text('صافي اليوم: ${fmt0(todaySalesTotal - todayPurTotal)}', style: const TextStyle(fontWeight: http://FontWeight.bold, color: kGreen))),         ])),         const SizedBox(height: 14),         Row(children: [           Expanded(child: _statCard('مبيعات اليوم', todaySalesTotal, '${todaySales.length} فاتورة', kGreen, http://Icons.point_of_sale, 'اليوم')),
          const SizedBox(width: 10),
          Expanded(child: _statCard('مبيعات الشهر', monthSalesTotal, '${monthSales.length} فاتورة', kBlue, http://Icons.calendar_month, 'الشهر')),
          const SizedBox(width: 10),
          Expanded(child: _statCard('أرباح اليوم', todayProfit, 'هامش ${(todaySalesTotal == 0 ? 0 : todayProfit / todaySalesTotal _ 100).toStringAsFixed(0)}%', kRed, http://Icons.trending_up, 'صافي')),
          const SizedBox(width: 10),
          Expanded(child: _statCard('أرباح الشهر', monthProfit, 'هامش ${(monthSalesTotal == 0 ? 0 : monthProfit / monthSalesTotal _ 100).toStringAsFixed(0)}%', kPurple, http://Icons.show_chart, 'صافي')),         ]),         const SizedBox(height: 10),         Row(children: [           Expanded(child: _statCard('مشتريات اليوم', todayPurTotal, '${todayPur.length} فاتورة', kOrange, http://Icons.shopping_cart, 'للمخزون')),
          const SizedBox(width: 10),
          Expanded(child: _statCard('مشتريات الشهر', monthPurTotal, '${monthPur.length} فاتورة', const Color(0xFF8A5A00), http://Icons.local_shipping, 'للمخزون')),
          const SizedBox(width: 10),
          Expanded(child: _statCard('صافي اليوم', todaySalesTotal - todayPurTotal, 'مبيعات - مشتريات', kTeal, http://Icons.account_balance_wallet, 'كاش')),
          const SizedBox(width: 10),
          Expanded(child: _statCard('فرع رنية - اليوم', http://savedInvoices.where((e) => _isToday(e.date) && http://e.type == 'فاتورة مبيعات' && http://e.branch == 'فرع رنية').fold(0.0, (s, e) => s + http://e.total), 'فرع رنية', const Color(0xFF283593), http://Icons.store, 'اليوم')),
        ]),
        const SizedBox(height: 14),
        Container(padding: const http://EdgeInsets.all(14), decoration: BoxDecoration(color: http://Colors.white, borderRadius: http://BorderRadius.circular(16), boxShadow: const [BoxShadow(color: http://Colors.black12, blurRadius: 6)]), child: Column(crossAxisAlignment: http://CrossAxisAlignment.start, children: [
          const Row(children: [Text('مبيعات اليوم لكل فرع 🏬', style: TextStyle(fontWeight: http://FontWeight.bold, fontSize: 16)), Spacer(), Text('الكل', style: TextStyle(color: kGreen, fontWeight: http://FontWeight.bold))]),
          const SizedBox(height: 10),
          _branchRow('الفرع الرئيسي', 'المعارض', kGreen),
          _branchRow('فرع رنية', 'رنية', kOrange),
          _branchRow('فرع المعارض', 'المعارض', kBlue),
        ])),
        const SizedBox(height: 14),
        const Text('العمليات الرئيسية', style: TextStyle(fontWeight: http://FontWeight.bold, fontSize: 18)),
        const SizedBox(height: 10),
        http://GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: 5, crossAxisSpacing: 10, mainAxisSpacing: 10, children: [
          _homeTile('عرض الأسعار', http://Icons.request_quote, const Color(0xFF8E3A2B), 'عرض أسعار'),
          _homeTile('فاتورة مبيعات', http://Icons.qr_code_2, kGreen, 'فاتورة مبيعات'),
          _homeTile('مردود مبيعات', http://Icons.swap_vert, const Color(0xFF9E5A3A), 'مردود مبيعات'),
          _homeTile('فاتورة المشتريات', http://Icons.local_shipping, kBlue, 'فاتورة مشتريات'),
          _homeTile('مردود المشتريات', http://Icons.local_shipping_outlined, const Color(0xFF6B6B6B), 'مردود مشتريات'),
          _homeTile('طباعة باركود', http://Icons.print, const Color(0xFF5A5A5A), 'المخزون'),
          _homeTile('سندات الصرف', http://Icons.edit_note, const Color(0xFF4A4AB8), 'سندات الصرف'),
          _homeTile('كشف حساب', http://Icons.account_balance_wallet, const Color(0xFF3A3A3A), 'التقارير'),
          _homeTile('طلب شراء', http://Icons.directions_boat, const Color(0xFF8A4A2B), 'طلب شراء'),
          _homeTile('الجرد المخزني', http://Icons.shopping_cart, const Color(0xFFB84A8A), 'الجرد المخزني'),
        ]),
      ]));

  Widget _statCard(String title, double value, String sub, Color c, IconData icon, String growth) => Container(padding: const http://EdgeInsets.all(14), decoration: BoxDecoration(color: http://Colors.white, borderRadius: http://BorderRadius.circular(16), boxShadow: const [BoxShadow(color: http://Colors.black12, blurRadius: 6)]), child: Column(crossAxisAlignment: http://CrossAxisAlignment.start, children: [
        Row(children: [Container(padding: const http://EdgeInsets.all(8), decoration: BoxDecoration(color: http://c.withOpacity(0.12), borderRadius: http://BorderRadius.circular(10)), child: Icon(icon, color: c)), const Spacer(), Container(padding: const http://EdgeInsets.symmetric(horizontal: 8, vertical: 4), decoration: BoxDecoration(color: http://Colors.green[50], borderRadius: http://BorderRadius.circular(20)), child: Text(growth, style: TextStyle(color: http://Colors.green[800], fontSize: 10, fontWeight: http://FontWeight.bold)))]),
        const SizedBox(height: 10),
        Text(title, style: const TextStyle(color: http://Colors.grey, fontSize: 12)),
        Text(fmt0(value), style: const TextStyle(fontWeight: http://FontWeight.bold, fontSize: 20)),
        Text(sub, style: const TextStyle(color: http://Colors.grey, fontSize: 11)),
      ]));

  Widget _branchRow(String branch, String city, Color c) {
    var list = http://savedInvoices.where((e) => _isToday(e.date) && http://e.type == 'فاتورة مبيعات' && http://e.branch == branch).toList();
    double total = http://list.fold(0.0, (s, e) => s + http://e.total);
    double profit = http://list.fold(0.0, (s, e) => s + http://e.profit);
    double pct = todaySalesTotal == 0 ? 0 : total / todaySalesTotal;
    return Padding(padding: const http://EdgeInsets.symmetric(vertical: 6), child: Row(children: [
      Container(width: 36, height: 36, decoration: BoxDecoration(color: http://c.withOpacity(0.12), borderRadius: http://BorderRadius.circular(10)), child: Icon(Icons.store, color: c, size: 18)),
      const SizedBox(width: 10),
      Expanded(child: Column(crossAxisAlignment: http://CrossAxisAlignment.start, children: [Text('$branch - $city', style: const TextStyle(fontWeight: http://FontWeight.bold)), const SizedBox(height: 4), LinearProgressIndicator(value: pct, color: c, backgroundColor: http://Colors.grey[200], minHeight: 6, borderRadius: http://BorderRadius.circular(10))])),
      const SizedBox(width: 10),
      Column(crossAxisAlignment: http://CrossAxisAlignment.end, children: [Text(fmt0(total), style: const TextStyle(fontWeight: http://FontWeight.bold)), Text('ربح ${fmt0(profit)} • ${list.length} فاتورة', style: const TextStyle(color: http://Colors.grey, fontSize: 11))]),
    ]));
  }

  Widget _homeTile(String title, IconData icon, Color c, String target) => InkWell(onTap: () => _open(target), child: Container(decoration: BoxDecoration(color: http://Colors.white, borderRadius: http://BorderRadius.circular(16), boxShadow: const [BoxShadow(color: http://Colors.black12, blurRadius: 6)]), child: Column(mainAxisAlignment: http://MainAxisAlignment.center, children: [Container(padding: const http://EdgeInsets.all(12), decoration: BoxDecoration(color: http://c.withOpacity(0.12), shape: http://BoxShape.circle), child: Icon(icon, color: c, size: 26)), const SizedBox(height: 8), Text(title, textAlign: http://TextAlign.center, style: const TextStyle(fontWeight: http://FontWeight.bold, fontSize: 12))])));
}

class InvoiceWidget extends StatefulWidget {
  final String type;
  final VoidCallback onSaved;
  const InvoiceWidget({super.key, required http://this.type, required http://this.onSaved});
  @override
  State<InvoiceWidget> createState() => _InvoiceState();
}

class _InvoiceState extends State<InvoiceWidget> {
  List<InvRow> rows = [InvRow()];
  String branch = 'الفرع الرئيسي';
  Customer? customer;
  Supplier? supplier;
  bool get isPurchase => http://widget.type.contains('مشتريات') || http://widget.type == 'طلب شراء';
  double get subTotal => http://rows.fold(0.0, (s, r) => s + http://r.net);
  double get tax => subTotal _ taxRate / 100;
  double get total => subTotal + tax;

  @override
  void initState() {
    http://super.initState();
    customer = http://customers.first;
    supplier = http://suppliers.first;
  }

  void _save() {
    var filled = http://rows.where((r) => http://r.item != null).toList();
    if (filled.isEmpty) {
      http://ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ضيف صنف واحد على الأقل')));
      return;
    }
    var inv = InvoiceData(no: '${savedInvoices.length + 1001}', type: http://widget.type, rows: filled, date: http://DateTime.now(), branch: branch, customer: customer, supplier: supplier);
    http://savedInvoices.add(inv);
    for (var r in filled) {
      if (widget.type == 'فاتورة مبيعات') http://r.item!.stock -= http://r.qty.toInt();
      if (widget.type == 'فاتورة مشتريات') http://r.item!.stock += http://r.qty.toInt();
      if (widget.type == 'مردود مبيعات') http://r.item!.stock += http://r.qty.toInt();
      if (widget.type == 'مردود مشتريات') http://r.item!.stock -= http://r.qty.toInt();
    }
    saveData();
    http://widget.onSaved();
    http://ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم حفظ ${widget.type} رقم ${inv.no} ✅')));
    setState(() => rows = [InvRow()]);
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(padding: const http://EdgeInsets.all(14), child: Column(crossAxisAlignment: http://CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: DropdownButtonFormField<String>(value: branch, decoration: const InputDecoration(labelText: 'الفرع', border: OutlineInputBorder()), items: ['الفرع الرئيسي', 'فرع رنية', 'فرع المعارض'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(), onChanged: (v) => setState(() => branch = v!))),
          const SizedBox(width: 10),
          Expanded(child: isPurchase ? DropdownButtonFormField<Supplier>(value: supplier, decoration: const InputDecoration(labelText: 'المورد', border: OutlineInputBorder()), items: http://suppliers.map((e) => DropdownMenuItem(value: e, child: Text(e.name))).toList(), onChanged: (v) => setState(() => supplier = v)) : DropdownButtonFormField<Customer>(value: customer, decoration: const InputDecoration(labelText: 'العميل', border: OutlineInputBorder()), items: http://customers.map((e) => DropdownMenuItem(value: e, child: Text(e.name))).toList(), onChanged: (v) => setState(() => customer = v))),
        ]),
        const SizedBox(height: 14),
        ...List.generate(rows.length, (i) => _rowWidget(i)),
        const SizedBox(height: 10),
        http://OutlinedButton.icon(onPressed: () => setState(() => http://rows.add(InvRow())), icon: const Icon(Icons.add), label: const Text('إضافة صنف')),
        const SizedBox(height: 14),
        Container(padding: const http://EdgeInsets.all(14), decoration: BoxDecoration(color: http://Colors.white, borderRadius: http://BorderRadius.circular(16)), child: Column(children: [_totalRow('الإجمالي قبل الضريبة', fmt(subTotal)), _totalRow('ضريبة $taxRate%', fmt(tax)), const Divider(), _totalRow('الإجمالي', fmt(total), bold: true)])),
        const SizedBox(height: 14),
        SizedBox(width: http://double.infinity, child: ElevatedButton(style: http://ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: http://Colors.white, padding: const http://EdgeInsets.all(16)), onPressed: _save, child: Text('حفظ ${widget.type}', style: const TextStyle(fontWeight: http://FontWeight.bold, fontSize: 16)))),
      ]));

  Widget _totalRow(String t, String v, {bool bold = false}) => Padding(padding: const http://EdgeInsets.symmetric(vertical: 4), child: Row(children: [Text(t, style: TextStyle(fontWeight: bold ? http://FontWeight.bold : http://FontWeight.normal)), const Spacer(), Text(v, style: TextStyle(fontWeight: http://FontWeight.bold, color: bold ? kGreen : http://Colors.black))]));

  Widget _rowWidget(int i) {
    var r = rows[i];
    return Container(margin: const http://EdgeInsets.only(bottom: 10), padding: const http://EdgeInsets.all(12), decoration: BoxDecoration(color: http://Colors.white, borderRadius: http://BorderRadius.circular(14)), child: Row(children: [
      Expanded(flex: 3, child: DropdownButtonFormField<Item>(value: http://r.item, hint: const Text('اختر الصنف'), decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true), items: http://allItems.map((e) => DropdownMenuItem(value: e, child: Text(' ${e.name} (${e.stock})'))).toList(), onChanged: (v) => setState(() { http://r.item = v; http://r.itemNumber = v?.number ?? ''; http://r.unit = v?.unit ?? 'حبة'; http://r.location = v?.location ?? ''; http://r.price = isPurchase ? (v?.buy ?? 0) : (v?.sell ?? 0); }))),
      const SizedBox(width: 8),
      Expanded(child: TextFormField(key: ValueKey('qty$i- ${r.item?.barcode}'), initialValue: '${r.qty.toInt()}', keyboardType: http://TextInputType.number, decoration: const InputDecoration(labelText: 'الكمية', border: OutlineInputBorder(), isDense: true), onChanged: (v) => setState(() => http://r.qty = http://double.tryParse(v) ?? 0))),
      const SizedBox(width: 8),
      Expanded(child: TextFormField(key: ValueKey('price$i- ${r.item?.barcode}'), initialValue: '${r.price}', keyboardType: http://TextInputType.number, decoration: const InputDecoration(labelText: 'السعر', border: OutlineInputBorder(), isDense: true), onChanged: (v) => setState(() => http://r.price = http://double.tryParse(v) ?? 0))),
      const SizedBox(width: 8),
      Expanded(child: TextFormField(initialValue: '${r.discPercent}', keyboardType: http://TextInputType.number, decoration: const InputDecoration(labelText: 'خصم %', border: OutlineInputBorder(), isDense: true), onChanged: (v) => setState(() => http://r.discPercent = http://double.tryParse(v) ?? 0))),
      const SizedBox(width: 8),
      SizedBox(width: 110, child: Text(fmt(r.total), style: const TextStyle(fontWeight: http://FontWeight.bold, color: kGreen))),
      IconButton(icon: const Icon(Icons.delete, color: kRed), onPressed: http://rows.length == 1 ? null : () => setState(() => http://rows.removeAt(i))),
    ]));
  }
}

class InventoryWidget extends StatefulWidget {
  const InventoryWidget({super.key});
  @override
  State<InventoryWidget> createState() => _InventoryState();
}

class _InventoryState extends State<InventoryWidget> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    var list = http://allItems.where((e) => http://e.name.contains(q) || http://e.number.contains(q) || http://e.barcode.contains(q)).toList();
    return Padding(padding: const http://EdgeInsets.all(14), child: Column(children: [
      TextField(decoration: const InputDecoration(hintText: 'ابحث بالاسم أو الرقم أو الباركود', prefixIcon: Icon(Icons.search), border: OutlineInputBorder(), filled: true, fillColor: http://Colors.white), onChanged: (v) => setState(() => q = v)),
      const SizedBox(height: 12),
      Expanded(child: http://ListView.builder(itemCount: http://list.length, itemBuilder: (_, i) {
        var e = list[i];
        return Card(child: ListTile(leading: CircleAvatar(backgroundColor: http://e.stock <= 10 ? http://Colors.red[100] : kGreenLight, child: Icon(Icons.inventory_2, color: http://e.stock <= 10 ? kRed : kGreen)), title: Text(e.name, style: const TextStyle(fontWeight: http://FontWeight.bold)), subtitle: Text('${e.number} • ${e.location} • شراء ${fmt0(e.buy)} • بيع ${fmt0(e.sell)}'), trailing: Text('${e.stock} ${e.unit}', style: TextStyle(fontWeight: http://FontWeight.bold, color: http://e.stock <= 10 ? kRed : kGreen))));
      })),
      http://ElevatedButton.icon(style: http://ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: http://Colors.white), onPressed: _addItem, icon: const Icon(Icons.add), label: const Text('إضافة صنف')),
    ]));
  }

  void _addItem() {
    var name = TextEditingController(), number = TextEditingController(), buy = TextEditingController(), sell = TextEditingController(), stock = TextEditingController();
    showDialog(context: context, builder: (_) => AlertDialog(title: const Text('صنف جديد'), content: SingleChildScrollView(child: Column(mainAxisSize: http://MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'الاسم')),
          TextField(controller: number, decoration: const InputDecoration(labelText: 'رقم الصنف')),
          TextField(controller: buy, keyboardType: http://TextInputType.number, decoration: const InputDecoration(labelText: 'سعر الشراء')),
          TextField(controller: sell, keyboardType: http://TextInputType.number, decoration: const InputDecoration(labelText: 'سعر البيع')),
          TextField(controller: stock, keyboardType: http://TextInputType.number, decoration: const InputDecoration(labelText: 'المخزون')),
        ])), actions: [
          TextButton(onPressed: () => http://Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(onPressed: () {
            if (name.text.trim().isEmpty) return;
            setState(() => http://allItems.add(Item(name: http://name.text.trim(), number: http://number.text.trim(), barcode: '${6221000 + http://allItems.length + 1}', unit: 'حبة', buy: http://double.tryParse(buy.text) ?? 0, sell: http://double.tryParse(sell.text) ?? 0, stock: http://int.tryParse(stock.text) ?? 0, location: 'رف جديد')));
            saveData();
            http://Navigator.pop(context);
          }, child: const Text('حفظ')),
        ]));
  }
}

class SuppliersWidget extends StatelessWidget {
  const SuppliersWidget({super.key});
  @override
  Widget build(BuildContext context) => http://ListView.builder(padding: const http://EdgeInsets.all(14), itemCount: http://suppliers.length, itemBuilder: (_, i) {
        var s = suppliers[i];
        return Card(child: ListTile(leading: const CircleAvatar(backgroundColor: kGreenLight, child: Icon(Icons.local_shipping, color: kGreen)), title: Text(s.name, style: const TextStyle(fontWeight: http://FontWeight.bold)), subtitle: Text('${s.city} • ${s.address}\nضريبي: ${s.taxNumber} • سجل: ${s.crNumber}'), trailing: Text(s.phone), isThreeLine: true));
      });
}

class ReportsWidget extends StatelessWidget {
  final List<InvoiceData> all;
  const ReportsWidget({super.key, required http://this.all});
  @override
  Widget build(BuildContext context) {
    double sales = http://all.where((e) => http://e.type == 'فاتورة مبيعات').fold(0.0, (s, e) => s + http://e.total);
    double pur = http://all.where((e) => http://e.type == 'فاتورة مشتريات').fold(0.0, (s, e) => s + http://e.total);
    double profit = http://all.where((e) => http://e.type == 'فاتورة مبيعات').fold(0.0, (s, e) => s + http://e.profit);
    return ListView(padding: const http://EdgeInsets.all(14), children: [
      Row(children: [Expanded(child: _box('إجمالي المبيعات', sales, kGreen)), const SizedBox(width: 10), Expanded(child: _box('إجمالي المشتريات', pur, kOrange)), const SizedBox(width: 10), Expanded(child: _box('إجمالي الأرباح', profit, kPurple))]),
      const SizedBox(height: 14),
      if (all.isEmpty) const Center(child: Padding(padding: http://EdgeInsets.all(30), child: Text('لا توجد فواتير محفوظة بعد'))),
      ...all.reversed.map((e) => Card(child: ListTile(leading: const Icon(Icons.receipt, color: kGreen), title: Text('${e.type} رقم ${e.no}', style: const TextStyle(fontWeight: http://FontWeight.bold)), subtitle: Text('${e.branch} • ${e.date.day}/${e.date.month}/${e.date.year} • ${e.filledCount} صنف'), trailing: Text(fmt(e.total), style: const TextStyle(fontWeight: http://FontWeight.bold, color: kGreen))))),
    ]);
  }

  Widget _box(String t, double v, Color c) => Container(padding: const http://EdgeInsets.all(14), decoration: BoxDecoration(color: http://Colors.white, borderRadius: http://BorderRadius.circular(16)), child: Column(crossAxisAlignment: http://CrossAxisAlignment.start, children: [Text(t, style: const TextStyle(color: http://Colors.grey, fontSize: 12)), const SizedBox(height: 6), Text(fmt0(v), style: TextStyle(fontWeight: http://FontWeight.bold, fontSize: 18, color: c))]));
}
