import 'dart:convert';import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
Future<pw.Font> loadArabicFont() async { final d = await rootBundle.load('assets/fonts/Zain-Regular.ttf'); return pw.Font.ttf(d); }
const _c128 = '212222 222122 222221 121223 121322 131222 122213 122312 132212 221213 221312 231212 112232 122132 122231 113222 123122 123221 223211 221132 221231 213212 223112 312131 311222 321122 321221 312212 322112 322211 212123 212321 232121 111323 131123 131321 112313 132113 132311 211313 231113 231311 112133 112331 132131 113123 113321 133121 313121 211331 231131 213113 213311 213131 311123 311321 331121 312113 312311 332111 314111 221411 431111 111224 111422 121124 121421 141122 141221 112214 112412 122114 122411 142112 142211 241211 221114 413111 241112 134111 111242 121142 121241 114212 124112 124211 411212 421112 421211 212141 214121 412121 111143 111341 131141 114113 114311 411113 411311 113141 114131 311141 411131 211412 211214 211232 2331112';
List<int> code128Widths(String data) { var codes = <int>[104]; var sum = 104; for (int i = 0; i < data.length; i++) { int c = data.codeUnitAt(i) - 32; if (c < 0 || c > 94) c = 0; codes.add(c); sum += c * (i + 1); } codes.add(sum % 103); codes.add(106); var pats = _c128.split(' '); return [for (var c in codes) ...pats[c].split('').map(int.parse)]; }
Widget barcode128(String data, {double height = 46, double unit = 1.6}) { var w = code128Widths(data); return Column(mainAxisSize: MainAxisSize.min, children: [SizedBox(height: height, child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (int i = 0; i < w.length; i++) Container(width: w[i] * unit, color: i.isEven ? Colors.black : Colors.white)])), Text(data, style: const TextStyle(letterSpacing: 2, fontSize: 12))]); }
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
String companyName = 'محل الأمانة';
String companyPhone = '';
String companyAddress = '';
String companyTax = '';
String userName = 'محمد ربيع';
String fmt(double v) => '${v.toStringAsFixed(2)} ر.س';
String fmt0(double v) => '${v.toStringAsFixed(0)} ر.س';

String norm(String s) {
  var r = s.toLowerCase().trim();
  for (var c in ['ً', 'ٌ', 'ٍ', 'َ', 'ُ', 'ِ', 'ّ', 'ْ', 'ٰ', 'ـ']) { r = r.replaceAll(c, ''); }
  r = r.replaceAll('أ', 'ا').replaceAll('إ', 'ا').replaceAll('آ', 'ا').replaceAll('ٱ', 'ا');
  r = r.replaceAll('ة', 'ه').replaceAll('ى', 'ي').replaceAll('ئ', 'ي').replaceAll('ؤ', 'و');
  r = r.replaceAll(RegExp(r'\s+'), ' ');
  return r;
}
String normNum(String s) => norm(s).replaceAll(RegExp(r'[^a-z0-9]'), '');
bool matchQ(String text, String q) => norm(text).contains(norm(q)) || (normNum(q).isNotEmpty && normNum(text).contains(normNum(q)));

class Item {
  String name, nameEn, number, 
  
  barcode, unit, location, altNumbers;
  List<String> altBarcodes;
  double buy, sell, avgCost, lastBuy, lastSell;
  int stock;
  String lastSupplier, lastPurchaseDate, lastSaleDate;
  Item({required this.name, this.nameEn = '', required this.number, required this.barcode, required this.unit, required this.buy, required this.sell, required this.stock, required this.location, this.altNumbers = '', List<String>? altBarcodes, double? avgCost, double? lastBuy, double? lastSell, this.lastSupplier = '', this.lastPurchaseDate = '', this.lastSaleDate = ''})
      :altBarcodes = altBarcodes ?? [],  avgCost = avgCost ?? buy, lastBuy = lastBuy ?? buy, lastSell = lastSell ?? sell;
  double get profitPercent => avgCost == 0 ? 0 : (sell - avgCost) / avgCost * 100;
  bool matches(String q) => matchQ(name, q) || matchQ(nameEn, q) || matchQ(number, q) || matchQ(barcode, q) || matchQ(altNumbers, q) || matchQ(location, q);
}
List<Item> allItems = [
  Item(name: 'تيل فرامل أمامي', nameEn: 'Front Brake Pad', number: '04465-02210', barcode: '6221001', unit: 'حبة', buy: 100, sell: 150, stock: 20, location: 'رف A1'),
  Item(name: 'فلتر زيت', nameEn: 'Oil Filter', number: '90915-20004', barcode: '6221002', unit: 'حبة', buy: 25, sell: 45, stock: 50, location: 'رف A2'),
  Item(name: 'سير كاتينة', nameEn: 'Timing Belt', number: '13568-09070', barcode: '6221003', unit: 'حبة', buy: 180, sell: 280, stock: 10, location: 'رف B1'),
  Item(name: 'بوجيهات', nameEn: 'Spark Plugs', number: '90919-01210', barcode: '6221004', unit: 'طقم', buy: 15, sell: 30, stock: 100, location: 'رف B2'),
  Item(name: 'مساعد أمامي', nameEn: 'Front Shock Absorber', number: '48510-0K010', barcode: '6221005', unit: 'حبة', buy: 300, sell: 450, stock: 8, location: 'رف C1'),
];
bool _isAlt(Item a, Item b) => a.altBarcodes.any((x) => normNum(x) == normNum(b.barcode) || normNum(x) == normNum(b.number));
List<Item> alternativesOf(Item e) => allItems.where((i) => i.barcode != e.barcode && (_isAlt(e, i) || _isAlt(i, e))).toList();
String altText(Item e) { var a = alternativesOf(e); return a.isEmpty ? '' : '\nبدائل: ' + a.map((x) => '${x.name} (${x.stock})').join('، '); }
 class Party {
   String name, phone, taxNumber;
  Party(this.name, this.phone, this.taxNumber);
}
List<Party> customers = [Party('عميل نقدي', '', ''), Party('أحمد علي - ورشة الأمل', '0550001111', '300111222300001'), Party('شركة النقل السريع', '0560002222', '300555666700002')];
List<Party> suppliers = [Party('شركة النور لقطع الغيار', '0555123456', '300123456700003'), Party('مؤسسة الأمانة', '0501234567', '300987654300001')];

class InvRow {
  Item? item;
  double qty, price, discPercent, discAmount, deductions;
  String note, displayName;
  InvRow({this.item, this.qty = 1, this.price = 0, this.discPercent = 0, this.discAmount = 0, this.deductions = 0, this.note = '', this.displayName = ''});
  String get name => displayName.isNotEmpty ? displayName : (item?.name ?? '');
  double get gross => price * qty;
  double get disc => gross * discPercent / 100 + discAmount + deductions;
  double get net => (gross - disc) < 0 ? 0 : gross - disc;
  double get tax => net * taxRate / 100;
  double get total => net + tax;
}

class InvoiceData {
  String no, type, branch, party, payment, phone;
  List<InvRow> rows;
  DateTime date;
  double extraDisc, discAfterTax;
  bool received;
  InvoiceData({required this.no, required this.type, required this.rows, required this.date, required this.branch, this.party = '', this.payment = 'نقدي', this.phone = '', this.extraDisc = 0, this.discAfterTax = 0, this.received = false});
  double get subTotal => rows.fold(0.0, (s, r) => s + r.net) - extraDisc;
  double get tax => (subTotal < 0 ? 0 : subTotal) * taxRate / 100;
  double get totalBefore => (subTotal < 0 ? 0 : subTotal) + tax;
  double get total => (totalBefore - discAfterTax) < 0 ? 0 : totalBefore - discAfterTax;
  double get qtyTotal => rows.fold(0.0, (s, r) => s + r.qty);
  double get profit => rows.fold(0.0, (s, r) => r.item == null ? s : s + (r.net - r.item!.buy * r.qty));
}
List<InvoiceData> savedInvoices = [];

class Account {
  String code, name;
  Account(this.code, this.name);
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
  Voucher(this.type, this.account, this.name, this.amount, this.note, this.date);
}
List<Voucher> vouchers = [];
Future<void> saveData() async {
  final p = await SharedPreferences.getInstance();
    await p.setString('items', jsonEncode(allItems.map((e) => {'name': e.name, 'nameEn': e.nameEn, 'number': e.number, 'barcode': e.barcode, 'unit': e.unit, 'buy': e.buy, 'sell': e.sell, 'stock': e.stock, 'location': e.location, 'altNumbers': e.altNumbers, 'altBarcodes': e.altBarcodes, 'avgCost': e.avgCost, 'lastBuy': e.lastBuy, 'lastSell': e.lastSell, 'lastSupplier': e.lastSupplier, 'lastPurchaseDate': e.lastPurchaseDate, 'lastSaleDate': e.lastSaleDate}).toList()));
  await p.setString('customers', jsonEncode(customers.map((e) => {'name': e.name, 'phone': e.phone, 'taxNumber': e.taxNumber}).toList()));
  await p.setString('suppliers', jsonEncode(suppliers.map((e) => {'name': e.name, 'phone': e.phone, 'taxNumber': e.taxNumber}).toList()));
  await p.setString('accounts', jsonEncode(accounts.map((e) => {'code': e.code, 'name': e.name}).toList()));
  await p.setString('vouchers', jsonEncode(vouchers.map((e) => {'type': e.type, 'account': e.account, 'name': e.name, 'amount': e.amount, 'note': e.note, 'date': e.date.toIso8601String()}).toList()));
  await p.setString('invoices', jsonEncode(savedInvoices.map((e) => {'no': e.no, 'type': e.type, 'branch': e.branch, 'party': e.party, 'payment': e.payment, 'phone': e.phone, 'extraDisc': e.extraDisc, 'discAfterTax': e.discAfterTax, 'received': e.received, 'date': e.date.toIso8601String(), 'rows': e.rows.map((r) => {'barcode': r.item?.barcode, 'qty': r.qty, 'price': r.price, 'discPercent': r.discPercent, 'discAmount': r.discAmount, 'deductions': r.deductions, 'note': r.note, 'displayName': r.displayName}).toList()}).toList()));
  await p.setString('settings', jsonEncode({'companyName': companyName, 'companyPhone': companyPhone, 'companyAddress': companyAddress, 'companyTax': companyTax, 'userName': userName, 'taxRate': taxRate}));
}

Future<void> loadData() async {
  final p = await SharedPreferences.getInstance();
  var s = p.getString('settings');
  if (s != null) { var m = jsonDecode(s); companyName = m['companyName'] ?? companyName; companyPhone = m['companyPhone'] ?? ''; companyAddress = m['companyAddress'] ?? ''; companyTax = m['companyTax'] ?? ''; userName = m['userName'] ?? userName; taxRate = (m['taxRate'] as num? ?? 15).toDouble(); }
  s = p.getString('items');  if (s != null) allItems = (jsonDecode(s) as List).map((e) => Item(name: e['name'], nameEn: e['nameEn'] ?? '', number: e['number'], barcode: e['barcode'], unit: e['unit'], buy: (e['buy'] as num).toDouble(), sell: (e['sell'] as num).toDouble(), stock: e['stock'], location: e['location'], altNumbers: e['altNumbers'] ?? '', avgCost: (e['avgCost'] as num?)?.toDouble(), lastBuy: (e['lastBuy'] as num?)?.toDouble(), lastSell: (e['lastSell'] as num?)?.toDouble(), lastSupplier: e['lastSupplier'] ?? '', lastPurchaseDate: e['lastPurchaseDate'] ?? '', lastSaleDate: e['lastSaleDate'] ?? '')).toList();
   if (s != null) allItems = (jsonDecode(s) as List).map((e) => Item(name: e['name'], nameEn: e['nameEn'] ?? '', number: e['number'], barcode: e['barcode'], unit: e['unit'], buy: (e['buy'] as num).toDouble(), sell: (e['sell'] as num).toDouble(), stock: e['stock'], location: e['location'], altNumbers: e['altNumbers'] ?? '', altBarcodes: List<String>.from(e['altBarcodes'] ?? []), avgCost: (e['avgCost'] as num?)?.toDouble(), lastBuy: (e['lastBuy'] as num?)?.toDouble(), lastSell: (e['lastSell'] as num?)?.toDouble(), lastSupplier: e['lastSupplier'] ?? '', lastPurchaseDate: e['lastPurchaseDate'] ?? '', lastSaleDate: e['lastSaleDate'] ?? '')).toList();
  s = p.getString('customers'); if (s != null) customers = (jsonDecode(s) as List).map((e) => Party(e['name'], e['phone'] ?? '', e['taxNumber'] ?? '')).toList();
   if (s != null) customers = (jsonDecode(s) as List).map((e) => Party(e['name'], e['phone'] ?? '', e['taxNumber'] ?? '')).toList(); s = p.getString('suppliers');
  s = p.getString('suppliers');
  if (s != null) suppliers = (jsonDecode(s) as List).map((e) => Party(e['name'], e['phone'] ?? '', e['taxNumber'] ?? '')).toList();
  s = p.getString('accounts');
  if (s != null) accounts = (jsonDecode(s) as List).map((e) => Account(e['code'], e['name'])).toList();
  s = p.getString('vouchers');
  if (s != null) vouchers = (jsonDecode(s) as List).map((e) => Voucher(e['type'], e['account'], e['name'], (e['amount'] as num).toDouble(), e['note'], DateTime.parse(e['date']))).toList();
  s = p.getString('invoices');
  if (s != null) {
    savedInvoices = (jsonDecode(s) as List).map((e) {
      var rows = (e['rows'] as List).map((r) {
        var m = allItems.where((i) => i.barcode == r['barcode']);
        return InvRow(item: m.isEmpty ? null : m.first, qty: (r['qty'] as num).toDouble(), price: (r['price'] as num).toDouble(), discPercent: (r['discPercent'] as num? ?? 0).toDouble(), discAmount: (r['discAmount'] as num? ?? 0).toDouble(), deductions: (r['deductions'] as num? ?? 0).toDouble(), note: r['note'] ?? '', displayName: r['displayName'] ?? '');
      }).toList();
      return InvoiceData(no: e['no'], type: e['type'], rows: rows, date: DateTime.parse(e['date']), branch: e['branch'], party: e['party'] ?? '', payment: e['payment'] ?? 'نقدي', phone: e['phone'] ?? '', extraDisc: (e['extraDisc'] as num? ?? 0).toDouble(), discAfterTax: (e['discAfterTax'] as num? ?? 0).toDouble(), received: e['received'] ?? false);
    }).toList();
  }
}

InputDecoration dec(String label) => InputDecoration(labelText: label, border: const OutlineInputBorder(), filled: true, fillColor: Colors.white, isDense: true);
bool isWide(BuildContext c) => MediaQuery.of(c).size.width >= 700;

String invoiceText(InvoiceData e) {
  var b = StringBuffer();
  b.writeln(companyName);
  if (companyAddress.isNotEmpty) b.writeln(companyAddress);
  if (companyPhone.isNotEmpty) b.writeln('جوال: $companyPhone');
  if (companyTax.isNotEmpty) b.writeln('الرقم الضريبي: $companyTax');
  b.writeln('${e.type} رقم ${e.no}');
  b.writeln('التاريخ: ${e.date.day}/${e.date.month}/${e.date.year} - ${e.branch}');
  b.writeln('الاسم: ${e.party} - ${e.payment}');
  b.writeln('----------------');
  for (int i = 0; i < e.rows.length; i++) {
    var r = e.rows[i];
    b.writeln('${i + 1}. ${r.name}');
    if (r.displayName.isEmpty && (r.item?.nameEn ?? '').isNotEmpty) b.writeln('   ${r.item!.nameEn}');
    b.writeln('   ${r.item?.number ?? ''} - ${r.qty.toStringAsFixed(0)} × ${fmt(r.price)} = ${fmt(r.net)}');
  }
  b.writeln('----------------');
  b.writeln('الصافي: ${fmt(e.subTotal < 0 ? 0 : e.subTotal)}');
  b.writeln('الضريبة $taxRate%: ${fmt(e.tax)}');
  if (e.discAfterTax > 0) b.writeln('خصم بعد الضريبة: ${fmt(e.discAfterTax)}');
  b.writeln('الإجمالي: ${fmt(e.total)}');
  return b.toString();
}
Widget _invRow(String a, String b, {bool bold = false}) => Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(children: [Expanded(child: Text(a, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal))), Text(b, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal, color: bold ? kGreen : Colors.black))]));
void showInvoiceDialog(BuildContext context, InvoiceData e) {
  showDialog(context: context, builder: (_) => AlertDialog(
    contentPadding: const EdgeInsets.all(14),
    content: SingleChildScrollView(child: Directionality(textDirection: TextDirection.rtl, child: SizedBox(width: 340, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(14)), child: Column(children: [
        Text(companyName, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
        if (companyAddress.isNotEmpty) Text(companyAddress, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        if (companyPhone.isNotEmpty) Text('جوال: $companyPhone', style: const TextStyle(color: Colors.white70, fontSize: 12)),
        if (companyTax.isNotEmpty) Text('الرقم الضريبي: $companyTax', style: const TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 8),
        Text('${e.type} رقم ${e.no}', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
      ])),
      const SizedBox(height: 10),
      _invRow('التاريخ', '${e.date.day}/${e.date.month}/${e.date.year}'),
      _invRow('الفرع', e.branch),
      _invRow('الاسم', e.party.isEmpty ? 'عميل نقدي' : e.party),
      _invRow('الدفع', e.payment),
      const Divider(thickness: 1.2),
      for (int i = 0; i < e.rows.length; i++) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [Expanded(child: Text('${i + 1}. ${e.rows[i].name}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))), Text(fmt(e.rows[i].net), style: const TextStyle(fontWeight: FontWeight.bold, color: kGreen))]),
        Text('${e.rows[i].item?.number ?? ''}   •   ${e.rows[i].qty.toStringAsFixed(0)} × ${fmt(e.rows[i].price)}', style: const TextStyle(color: Colors.grey, fontSize: 13)),
        if ((e.rows[i].item?.barcode ?? '').isNotEmpty) Align(alignment: Alignment.center, child: Padding(padding: const EdgeInsets.only(top: 4), child: barcode128(e.rows[i].item!.barcode, height: 34, unit: 1.1))),
      ])),
      const Divider(thickness: 1.2),
      _invRow('الصافي', fmt(e.subTotal < 0 ? 0 : e.subTotal)),
      _invRow('الضريبة $taxRate%', fmt(e.tax)),
      if (e.discAfterTax > 0) _invRow('خصم بعد الضريبة', fmt(e.discAfterTax)),
      Container(margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: kGreenLight, borderRadius: BorderRadius.circular(12)), child: Row(children: [const Expanded(child: Text('الإجمالي', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))), Text(fmt(e.total), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: kGreen))])),
      const SizedBox(height: 14),
      Center(child: barcode128(e.no)),
      const SizedBox(height: 6),
      const Text('شكرا لتعاملكم معنا', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
    ])))),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('إغلاق')),
      TextButton(onPressed: () async { final d = await invoicePdf(e); await Printing.layoutPdf(onLayout: (_) async => d); }, child: const Text('طباعة PDF')),
      TextButton(onPressed: () async { final d = await invoicePdf(e); await Printing.sharePdf(bytes: d, filename: 'invoice-${e.no}.pdf'); }, child: const Text('إرسال PDF')),
      ElevatedButton.icon(onPressed: () { Clipboard.setData(ClipboardData(text: invoiceText(e))); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتنسخت، الصقها في واتساب'))); }, icon: const Icon(Icons.copy), label: const Text('نسخ للواتساب')),
    ],
  ));
}
void showInvoiceDialogold(BuildContext context, InvoiceData e) {
  showDialog(context: context, builder: (_) => AlertDialog(
    contentPadding: const EdgeInsets.all(14),
    content: SingleChildScrollView(child: Directionality(textDirection: TextDirection.rtl, child: SizedBox(width: 340, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(14)), child: Column(children: [
        Text(companyName, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
        if (companyAddress.isNotEmpty) Text(companyAddress, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        if (companyPhone.isNotEmpty) Text('جوال: $companyPhone', style: const TextStyle(color: Colors.white70, fontSize: 12)),
        if (companyTax.isNotEmpty) Text('الرقم الضريبي: $companyTax', style: const TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 8),
        Text('${e.type} رقم ${e.no}', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
      ])),
      const SizedBox(height: 10),
      _invRow('التاريخ', '${e.date.day}/${e.date.month}/${e.date.year}'),
      _invRow('الفرع', e.branch),
      _invRow('الاسم', e.party.isEmpty ? 'عميل نقدي' : e.party),
      _invRow('الدفع', e.payment),
      const Divider(thickness: 1.2),
      for (int i = 0; i < e.rows.length; i++) Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [Expanded(child: Text('${i + 1}. ${e.rows[i].name}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))), Text(fmt(e.rows[i].net), style: const TextStyle(fontWeight: FontWeight.bold, color: kGreen))]),
        Text('${e.rows[i].item?.number ?? ''}   •   ${e.rows[i].qty.toStringAsFixed(0)} × ${fmt(e.rows[i].price)}', style: const TextStyle(color: Colors.grey, fontSize: 13)),
        if ((e.rows[i].item?.barcode ?? '').isNotEmpty) Align(alignment: Alignment.center, child: Padding(padding: const EdgeInsets.only(top: 4), child: barcode128(e.rows[i].item!.barcode, height: 34, unit: 1.1))),
      ])),
      const Divider(thickness: 1.2),
      _invRow('الصافي', fmt(e.subTotal < 0 ? 0 : e.subTotal)),
      _invRow('الضريبة $taxRate%', fmt(e.tax)),
      if (e.discAfterTax > 0) _invRow('خصم بعد الضريبة', fmt(e.discAfterTax)),
      Container(margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: kGreenLight, borderRadius: BorderRadius.circular(12)), child: Row(children: [const Expanded(child: Text('الإجمالي', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))), Text(fmt(e.total), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: kGreen))])),
      const SizedBox(height: 14),
      Center(child: barcode128(e.no)),
      const SizedBox(height: 6),
      const Text('شكرا لتعاملكم معنا', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
    ])))),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: const Text('إغلاق')),
      TextButton(onPressed: () async { final d = await invoicePdf(e); await Printing.layoutPdf(onLayout: (_) async => d); }, child: const Text('طباعة PDF')),
      TextButton(onPressed: () async { final d = await invoicePdf(e); await Printing.sharePdf(bytes: d, filename: 'invoice-${e.no}.pdf'); }, child: const Text('إرسال PDF')),
      ElevatedButton.icon(onPressed: () { Clipboard.setData(ClipboardData(text: invoiceText(e))); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتنسخت، الصقها في واتساب'))); }, icon: const Icon(Icons.copy), label: const Text('نسخ للواتساب')),
    ],
  ));
}

Future<Uint8List> invoicePdf(InvoiceData e) async {
  final font = await loadArabicFont();
  final doc = pw.Document();
  pw.TextStyle st(double s, {bool b = false, PdfColor? c}) => pw.TextStyle(font: font, fontSize: s, fontWeight: b ? pw.FontWeight.bold : pw.FontWeight.normal, color: c);
  pw.Widget line(String a, String b, {bool bold = false}) => pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 2), child: pw.Row(children: [pw.Expanded(child: pw.Text(a, style: st(bold ? 15 : 13, b: bold))), pw.Text(b, style: st(bold ? 15 : 13, b: bold))]));
  doc.addPage(pw.MultiPage(pageFormat: PdfPageFormat.a4, margin: const pw.EdgeInsets.all(28), build: (_) => [
    pw.Directionality(textDirection: pw.TextDirection.rtl, child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
      pw.Container(padding: const pw.EdgeInsets.all(16), decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF1B5E20), borderRadius: pw.BorderRadius.all(pw.Radius.circular(12))), child: pw.Column(children: [
        pw.Text(companyName, style: st(24, b: true, c: PdfColors.white)),
        if (companyAddress.isNotEmpty) pw.Text(companyAddress, style: st(12, c: PdfColors.white)),
        if (companyPhone.isNotEmpty) pw.Text('جوال: $companyPhone', style: st(12, c: PdfColors.white)),
        if (companyTax.isNotEmpty) pw.Text('الرقم الضريبي: $companyTax', style: st(12, c: PdfColors.white)),
        pw.SizedBox(height: 8),
        pw.Text('${e.type} رقم ${e.no}', style: st(18, b: true, c: PdfColors.white)),
      ])),
      pw.SizedBox(height: 12),
      line('التاريخ', '${e.date.day}/${e.date.month}/${e.date.year}'),
      line('الفرع', e.branch),
      line('الاسم', e.party.isEmpty ? 'عميل نقدي' : e.party),
      line('الدفع', e.payment),
      pw.Divider(thickness: 1.2),
      for (int i = 0; i < e.rows.length; i++) pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 6), child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
        pw.Row(children: [pw.Expanded(child: pw.Text('${i + 1}. ${e.rows[i].name}', style: st(15, b: true))), pw.Text(fmt(e.rows[i].net), style: st(15, b: true))]),
        pw.Text('${e.rows[i].item?.number ?? ''}   -   ${e.rows[i].qty.toStringAsFixed(0)} x ${fmt(e.rows[i].price)}', style: st(12, c: PdfColors.grey700)),
        if ((e.rows[i].item?.barcode ?? '').isNotEmpty) pw.Center(child: pw.Padding(padding: const pw.EdgeInsets.only(top: 4), child: pw.BarcodeWidget(data: e.rows[i].item!.barcode, barcode: pw.Barcode.code128(), width: 150, height: 38, drawText: true))),
      ])),
      pw.Divider(thickness: 1.2),
      line('الصافي', fmt(e.subTotal < 0 ? 0 : e.subTotal)),
      line('الضريبة $taxRate%', fmt(e.tax)),
      if (e.discAfterTax > 0) line('خصم بعد الضريبة', fmt(e.discAfterTax)),
      pw.Container(margin: const pw.EdgeInsets.only(top: 8), padding: const pw.EdgeInsets.all(12), decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFE8F5E9), borderRadius: pw.BorderRadius.all(pw.Radius.circular(10))), child: pw.Row(children: [pw.Expanded(child: pw.Text('الإجمالي', style: st(17, b: true))), pw.Text(fmt(e.total), style: st(19, b: true))])),
      pw.SizedBox(height: 18),
      pw.Center(child: pw.BarcodeWidget(data: e.no, barcode: pw.Barcode.code128(), width: 190, height: 52, drawText: true)),
      pw.SizedBox(height: 8),
      pw.Center(child: pw.Text('شكرا لتعاملكم معنا', style: st(12, c: PdfColors.grey700))),
    ])),
  ]));
  return doc.save();
}
void showInvoiceDialogold2(BuildContext context, InvoiceData e) {
  showDialog(context: context, builder: (_) => AlertDialog(
        title: Text('${e.type} رقم ${e.no}'),
        content: SingleChildScrollView(child: SelectableText(invoiceText(e))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إغلاق')),TextButton(onPressed: () async { final d = await invoicePdf(e); await Printing.layoutPdf(onLayout: (_) async => d); }, child: const Text('طباعة PDF')),
TextButton(onPressed: () async { final d = await invoicePdf(e); await Printing.sharePdf(bytes: d, filename: 'invoice.pdf'); }, child: const Text('إرسال PDF')),
          ElevatedButton.icon(onPressed: () { Clipboard.setData(ClipboardData(text: invoiceText(e))); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتنسخت، الصقها في واتساب'))); }, icon: const Icon(Icons.copy), label: const Text('نسخ للواتساب')),
        ],
      ));
}
Future<Uint8List> invoicePdfold(dynamic e) async {
  final font = await loadArabicFont();
  final doc = pw.Document();
  doc.addPage(pw.MultiPage(pageFormat: PdfPageFormat.a4, build: (_) => [
    pw.Directionality(textDirection: pw.TextDirection.rtl, child: pw.Text(invoiceText(e), style: pw.TextStyle(font: font, fontSize: 14, lineSpacing: 6))),
  ]));
  return doc.save();
}
class AlAmanaApp extends StatefulWidget {
  const AlAmanaApp({super.key});
  @override
  State<AlAmanaApp> createState() => _AppState();
}

class _AppState extends State<AlAmanaApp> {
  String page = 'الرئيسية';
  DateTime today = DateTime.now();
  @override
  void initState() { super.initState(); loadData().then((_) { if (mounted) setState(() {}); }); }
  bool _isToday(DateTime d) => d.year == today.year && d.month == today.month && d.day == today.day;
  bool _isMonth(DateTime d) => d.year == today.year && d.month == today.month;
  List<InvoiceData> _list(bool month, String type) => savedInvoices.where((e) => (month ? _isMonth(e.date) : _isToday(e.date)) && e.type == type).toList();
  double _sum(List<InvoiceData> l) => l.fold(0.0, (s, e) => s + e.total);
  void _open(String p) => setState(() => page = p);

  Widget _body() {
    switch (page) {
      case 'الرئيسية': return _home();
      case 'فاتورة مبيعات':
      case 'مردود مبيعات':
      case 'فاتورة مشتريات':
      case 'مردود مشتريات':
      case 'طلب شراء': return InvoiceWidget(key: ValueKey(page), type: page, onSaved: () => setState(() {}));
      case 'طلبات الشراء': return ReportsWidget(key: ValueKey(page), filter: 'طلب شراء', onChanged: () => setState(() {}));
      case 'تقارير مبيعات': return ReportsWidget(key: ValueKey(page), filter: 'مبيعات', onChanged: () => setState(() {}));
      case 'تقارير مشتريات': return ReportsWidget(key: ValueKey(page), filter: 'مشتريات', onChanged: () => setState(() {}));
      case 'تقارير': return ReportsWidget(key: ValueKey(page), filter: '', onChanged: () => setState(() {}));
      case 'إضافة أصناف': return const BulkAddWidget();
      case 'إضافة صنف': return const InventoryWidget(mode: 'add');
      case 'تعديل أصناف': return const InventoryWidget(mode: 'edit');
      case 'جرد المخزون': return const InventoryWidget(mode: 'jard');
      case 'طباعة باركود بالرف': return const BarcodeWidget(byShelf: true);
      case 'طباعة باركود بالباركود': return const BarcodeWidget(byShelf: false);
     case 'العملاء': return const PartiesWidget(isCustomer: true);
      case 'الموردين': return const PartiesWidget(isCustomer: false);
       case 'شجرة الحسابات': return const AccountsWidget();
      case 'سندات صرف': return const VoucherWidget(type: 'سند صرف');
      case 'سندات قبض': return const VoucherWidget(type: 'سند قبض');
      case 'الإعدادات': return SettingsWidget(onSaved: () => setState(() {}));
      default: return Center(child: Text('صفحة $page تحت التطوير', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)));
    }
  }

  @override
  Widget build(BuildContext context) {
    bool wide = isWide(context);
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: kBg,
        appBar: AppBar(
          backgroundColor: Colors.white, foregroundColor: Colors.black, elevation: 1,
          automaticallyImplyLeading: !wide,
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(page, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 19)),
            Text('$companyName - ${today.day}/${today.month}/${today.year}', style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ]),
          actions: [Padding(padding: const EdgeInsets.only(left: 14), child: CircleAvatar(backgroundColor: kGreen, child: Text(userName.isEmpty ? 'م' : userName[0], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))))],
        ),
        drawer: wide ? null : Drawer(width: 295, child: _sideMenu()),
        body: wide ? Row(children: [SizedBox(width: 265, child: _sideMenu()), Expanded(child: _body())]) : _body(),
      ),
    );
  }

  Widget _sideMenu() => Container(
        color: const Color(0xFF0F2A12),
        child: SafeArea(child: Column(children: [
          Padding(padding: const EdgeInsets.all(16), child: Row(children: [
            Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.store, color: Colors.white, size: 28)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(companyName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 19)),
              Text(userName, style: const TextStyle(color: Colors.white54, fontSize: 12)),
            ])),
          ])),
          Expanded(child: ListView(children: [
            _group('المبيعات', Icons.point_of_sale, [_item('الرئيسية', Icons.home),_item('العملاء', Icons.people),  _item('فاتورة مبيعات', Icons.receipt), _item('مردود مبيعات', Icons.undo), _item('تقارير مبيعات', Icons.bar_chart)]),
            _group('المشتريات', Icons.shopping_cart, [_item('طلب شراء', Icons.assignment),_item('الموردين', Icons.local_shipping),  _item('طلبات الشراء', Icons.assignment_turned_in), _item('فاتورة مشتريات', Icons.receipt_long), _item('مردود مشتريات', Icons.undo), _item('تقارير مشتريات', Icons.bar_chart), _item('إضافة أصناف', Icons.playlist_add)]),
            _group('المخزون', Icons.inventory, [_item('إضافة صنف', Icons.add_box), _item('تعديل أصناف', Icons.edit), _item('جرد المخزون', Icons.fact_check), _item('طباعة باركود بالرف', Icons.shelves), _item('طباعة باركود بالباركود', Icons.qr_code_2)]),
            _group('الحسابات', Icons.account_balance, [_item('شجرة الحسابات', Icons.account_tree), _item('سندات صرف', Icons.outbox), _item('سندات قبض', Icons.inbox), _item('تقارير', Icons.assessment)]),
            const Divider(color: Colors.white24, indent: 16, endIndent: 16),
            _item('الإعدادات', Icons.settings),
            ListTile(leading: const Icon(Icons.exit_to_app, color: Colors.redAccent), title: const Text('خروج من التطبيق', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)), onTap: () => SystemNavigator.pop()),
          ])),
          const Padding(padding: EdgeInsets.all(14), child: Text('النسخة 1.3.0', style: TextStyle(color: Colors.white54, fontSize: 12))),
        ])),
      );

  Widget _group(String t, IconData icon, List<Widget> ch) => Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(leading: Icon(icon, color: Colors.white), title: Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)), iconColor: Colors.white, collapsedIconColor: Colors.white70, children: ch),
      );

  Widget _item(String t, IconData icon) {
    bool sel = page == t;
    return Padding(padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3), child: ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      tileColor: sel ? Colors.white : Colors.transparent,
      leading: Icon(icon, color: sel ? kGreen : Colors.white70),
      title: Text(t, style: TextStyle(color: sel ? kGreen : Colors.white, fontWeight: sel ? FontWeight.bold : FontWeight.normal)),
      onTap: () { _open(t); if (!isWide(context)) Navigator.pop(context); },
    ));
  }

  Widget _home() {
    bool wide = isWide(context);
    var ts = _list(false, 'فاتورة مبيعات'), ms = _list(true, 'فاتورة مبيعات'), tp = _list(false, 'فاتورة مشتريات'), mp = _list(true, 'فاتورة مشتريات');
    double profit = ts.fold(0.0, (s, e) => s + e.profit);
    return SingleChildScrollView(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Container(width: double.infinity, padding: const EdgeInsets.all(18), decoration: BoxDecoration(gradient: const LinearGradient(colors: [kGreen, Color(0xFF2E7D32)]), borderRadius: BorderRadius.circular(18)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('أهلا بيك يا $userName', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 21)),
        const SizedBox(height: 6),
        Text('صافي اليوم: ${fmt0(_sum(ts) - _sum(tp))}', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
      ])),
      const SizedBox(height: 14),
      GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: wide ? 4 : 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: wide ? 1.7 : 1.45, children: [
        _card('مبيعات اليوم', _sum(ts), '${ts.length} فاتورة', kGreen, Icons.point_of_sale),
        _card('مبيعات الشهر', _sum(ms), '${ms.length} فاتورة', kBlue, Icons.calendar_month),
        _card('أرباح اليوم', profit, 'صافي', kRed, Icons.trending_up),
        _card('مشتريات اليوم', _sum(tp), '${tp.length} فاتورة', kOrange, Icons.shopping_cart),
        _card('مشتريات الشهر', _sum(mp), '${mp.length} فاتورة', kTeal, Icons.local_shipping),
        _card('أصناف المخزون', allItems.length.toDouble(), 'صنف', kPurple, Icons.inventory_2),
      ]),
      const SizedBox(height: 18),
      const Text('العمليات الرئيسية', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19)),
      const SizedBox(height: 10),
      GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: wide ? 5 : 3, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.05, children: [
        _tile('فاتورة مبيعات', Icons.receipt, kGreen), _tile('طلب شراء', Icons.assignment, kOrange), _tile('تقارير مبيعات', Icons.bar_chart, kPurple),
        _tile('فاتورة مشتريات', Icons.local_shipping, kBlue), _tile('إضافة أصناف', Icons.playlist_add, kTeal), _tile('تعديل أصناف', Icons.edit, kGreen),
        _tile('جرد المخزون', Icons.fact_check, kOrange), _tile('شجرة الحسابات', Icons.account_tree, kBlue), _tile('الإعدادات', Icons.settings, kRed),
      ]),
    ]));
  }

  Widget _card(String t, double v, String sub, Color c, IconData icon) => Container(padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(icon, color: c, size: 26), const SizedBox(height: 8),
        Text(t, style: const TextStyle(color: Colors.grey, fontSize: 13)),
        Text(fmt0(v), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
        Text(sub, style: const TextStyle(color: Colors.grey, fontSize: 12)),
      ]));

  Widget _tile(String t, IconData icon, Color c) => InkWell(onTap: () => _open(t), child: Container(decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: c.withOpacity(0.12), shape: BoxShape.circle), child: Icon(icon, color: c, size: 26)),
        const SizedBox(height: 8),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(t, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
      ])));
}
class InvoiceWidget extends StatefulWidget {
  final String type;
  final VoidCallback onSaved;
  const InvoiceWidget({super.key, required this.type, required this.onSaved});
  @override
  State<InvoiceWidget> createState() => _InvoiceState();
}

class _InvoiceState extends State<InvoiceWidget> {
  List<InvRow> rows = [];
  String branch = 'الفرع الرئيسي', warehouse = 'المخزن الرئيسي', payment = 'نقدي';
  Party? party;
  String query = '';
  double extraDiscValue = 0, extraDiscPercent = 0, discAfterTax = 0;
  var searchCtrl = TextEditingController(), phoneCtrl = TextEditingController(), refCtrl = TextEditingController(), desiredCtrl = TextEditingController();
  bool get isPurchase => widget.type.contains('مشتريات') || widget.type == 'طلب شراء';
  double get gross => rows.fold(0.0, (s, r) => s + r.gross);
  double get rowsDisc => rows.fold(0.0, (s, r) => s + r.disc);
  double get netBeforeExtra => rows.fold(0.0, (s, r) => s + r.net);
  double get extraDisc => extraDiscValue + netBeforeExtra * extraDiscPercent / 100;
  double get net => (netBeforeExtra - extraDisc) < 0 ? 0 : netBeforeExtra - extraDisc;
  double get tax => net * taxRate / 100;
  double get totalBefore => net + tax;
  double get total => (totalBefore - discAfterTax) < 0 ? 0 : totalBefore - discAfterTax;
  double get qtyTotal => rows.fold(0.0, (s, r) => s + r.qty);
  @override
    void initState() { super.initState(); party = isPurchase ? (suppliers.isEmpty ? Party('Supplier', '', '') : suppliers.first) : (customers.isEmpty ? Party('Customer', '', '') : customers.first); phoneCtrl.text = party!.phone; }
  void _addItem(Item e, {double qty = 1, double? price}) {
    var found = rows.where((r) => r.item?.barcode == e.barcode);
    setState(() {
      if (found.isNotEmpty) { found.first.qty += qty; if (price != null) found.first.price = price; }
      else rows.add(InvRow(item: e, qty: qty, price: price ?? (isPurchase ? e.buy : e.sell)));
      query = ''; searchCtrl.clear();
    });
  }

  void _pasteNumbers() {
    var ctrl = TextEditingController();
    showDialog(context: context, builder: (_) => AlertDialog(
          title: const Text('لصق أرقام الأصناف'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('كل سطر: رقم الصنف الكمية السعر\nالكمية والسعر اختياري', style: TextStyle(fontSize: 13, color: Colors.grey)),
            const SizedBox(height: 10),
            TextField(controller: ctrl, maxLines: 8, decoration: const InputDecoration(border: OutlineInputBorder(), hintText: '04465-02210 2 100')),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(onPressed: () {
              int added = 0, missing = 0;
              for (var line in ctrl.text.split(RegExp(r'[\n,;]'))) {
                var parts = line.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
                if (parts.isEmpty) continue;
                var m = allItems.where((i) => normNum(i.number) == normNum(parts[0]) || normNum(i.barcode) == normNum(parts[0]) || i.altNumbers.split(',').any((a) => normNum(a) == normNum(parts[0])));
                if (m.isEmpty) { missing++; continue; }
                _addItem(m.first, qty: parts.length > 1 ? (double.tryParse(parts[1]) ?? 1) : 1, price: parts.length > 2 ? double.tryParse(parts[2]) : null);
                added++;
              }
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('اتضاف $added صنف، ومش موجود $missing')));
            }, child: const Text('إضافة')),
          ],
        ));
  }

  void _renameRow(InvRow r) {
    var ctrl = TextEditingController(text: r.name);
    showDialog(context: context, builder: (_) => AlertDialog(
          title: const Text('اسم الصنف في الفاتورة'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: ctrl, decoration: dec('الاسم اللي يظهر في الفاتورة')),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              ActionChip(label: Text(r.item!.name), onPressed: () => ctrl.text = r.item!.name),
              if (r.item!.nameEn.isNotEmpty) ActionChip(label: Text(r.item!.nameEn), onPressed: () => ctrl.text = r.item!.nameEn),
            ]),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(onPressed: () { setState(() => r.displayName = ctrl.text.trim() == r.item!.name ? '' : ctrl.text.trim()); Navigator.pop(context); }, child: const Text('حفظ')),
          ],
        ));
  }

  void _save() {
    if (rows.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ضيف صنف واحد على الأقل'))); return; }
    var inv = InvoiceData(no: '${savedInvoices.length + 1001}', type: widget.type, rows: List.from(rows), date: DateTime.now(), branch: branch, party: party?.name ?? '', payment: payment, phone: phoneCtrl.text.trim(), extraDisc: extraDisc, discAfterTax: discAfterTax);
    savedInvoices.add(inv);
    for (var r in rows) {
      if (widget.type == 'فاتورة مبيعات') r.item!.stock -= r.qty.toInt();
      if (widget.type == 'فاتورة مشتريات') r.item!.stock += r.qty.toInt();
      if (widget.type == 'مردود مبيعات') r.item!.stock += r.qty.toInt();
      if (widget.type == 'مردود مشتريات') r.item!.stock -= r.qty.toInt();
    }
    saveData(); widget.onSaved();
    setState(() { rows = []; extraDiscValue = 0; extraDiscPercent = 0; discAfterTax = 0; desiredCtrl.clear(); });
    showInvoiceDialog(context, inv);
  }
  @override
  Widget build(BuildContext context) {
    var results = query.isEmpty ? <Item>[] : allItems.where((e) => e.matches(query)).toList();
    var parties = isPurchase ? suppliers : customers;
    return Column(children: [
      Expanded(child: SingleChildScrollView(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Card(child: ExpansionTile(
          title: Text('${party?.name ?? ''} - $payment - $branch', style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: const Text('بيانات الفاتورة'),
          children: [Padding(padding: const EdgeInsets.all(14), child: Column(children: [
            DropdownButtonFormField<Party>(value: party, isExpanded: true, decoration: dec(isPurchase ? 'اسم المورد' : 'اسم العميل'), items: parties.map((e) => DropdownMenuItem(value: e, child: Text(e.name, overflow: TextOverflow.ellipsis))).toList(), onChanged: (v) => setState(() { party = v; phoneCtrl.text = v?.phone ?? ''; })),
            const SizedBox(height: 10),
            TextField(controller: phoneCtrl, keyboardType: TextInputType.phone, decoration: dec('رقم الجوال')),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: DropdownButtonFormField<String>(value: payment, isExpanded: true, decoration: dec('طريقة الدفع'), items: ['نقدي', 'شبكة', 'تحويل', 'آجل'].map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(), onChanged: (v) => setState(() => payment = v!))),
              const SizedBox(width: 10),
              Expanded(child: DropdownButtonFormField<String>(value: branch, isExpanded: true, decoration: dec('الفرع'), items: ['الفرع الرئيسي', 'فرع رنية', 'فرع المعارض'].map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis))).toList(), onChanged: (v) => setState(() => branch = v!))),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: DropdownButtonFormField<String>(value: warehouse, isExpanded: true, decoration: dec('المخزن'), items: ['المخزن الرئيسي', 'مخزن رنية'].map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis))).toList(), onChanged: (v) => setState(() => warehouse = v!))),
              const SizedBox(width: 10),
              Expanded(child: TextField(controller: refCtrl, decoration: dec('رقم مرجعي'))),
            ]),
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerRight, child: Text('الشركة: $companyName - الموظف: $userName', style: const TextStyle(color: Colors.grey, fontSize: 13))),
          ]))],
        )),
        const SizedBox(height: 12),
        TextField(controller: searchCtrl, decoration: InputDecoration(hintText: 'ابحث بالعربي أو الإنجليزي أو الرقم أو البديل أو الباركود', prefixIcon: const Icon(Icons.search, color: kGreen), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)), filled: true, fillColor: Colors.white), onChanged: (v) => setState(() => query = v)),
        if (results.isNotEmpty) Card(child: Column(children: results.map((e) => ListTile(
              leading: const Icon(Icons.inventory_2, color: kGreen),
              title: Text(e.name, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${e.nameEn.isEmpty ? '' : '${e.nameEn}\n'}${e.number} - ${e.location} - المتاح ${e.stock} ${e.unit}'),
              isThreeLine: e.nameEn.isNotEmpty,
              trailing: Text(fmt0(isPurchase ? e.buy : e.sell), style: const TextStyle(fontWeight: FontWeight.bold, color: kGreen)),
              onTap: () => _addItem(e),
            )).toList())),
        if (query.isNotEmpty && results.isEmpty) const Padding(padding: EdgeInsets.all(12), child: Text('مفيش صنف بالبحث ده', style: TextStyle(color: kRed))),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: _pasteNumbers, icon: const Icon(Icons.content_paste), label: const Text('لصق أرقام أصناف مرة واحدة')),
        const SizedBox(height: 12),
        if (rows.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('ابحث عن صنف ودوس عليه عشان يتضاف هنا', style: TextStyle(color: Colors.grey)))),
        ...List.generate(rows.length, (i) => _rowCard(i)),
        const SizedBox(height: 6),
        Row(children: [
          Expanded(child: TextFormField(initialValue: '0', keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('خصم إضافي قيمة'), onChanged: (v) => setState(() => extraDiscValue = double.tryParse(v) ?? 0))),
          const SizedBox(width: 10),
          Expanded(child: TextFormField(initialValue: '0', keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('خصم إضافي %'), onChanged: (v) => setState(() => extraDiscPercent = double.tryParse(v) ?? 0))),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: TextFormField(key: ValueKey('dat$discAfterTax'), initialValue: discAfterTax == 0 ? '0' : discAfterTax.toStringAsFixed(2), keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('خصم بعد الضريبة'), onChanged: (v) => setState(() => discAfterTax = double.tryParse(v) ?? 0))),
          const SizedBox(width: 10),
          Expanded(child: TextField(controller: desiredCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('الإجمالي المطلوب'), onChanged: (v) => setState(() { var d = double.tryParse(v); discAfterTax = d == null ? 0 : (totalBefore - d < 0 ? 0 : totalBefore - d); }))),
        ]),
      ]))),
      Container(padding: const EdgeInsets.all(14), decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 8)]), child: Column(children: [
        _tRow('الكمية: ${qtyTotal.toStringAsFixed(0)}', 'قبل الخصم: ${fmt(gross)}'),
        _tRow('الخصم: ${fmt(rowsDisc + extraDisc)}', 'الصافي: ${fmt(net)}'),
        _tRow('الضريبة $taxRate%: ${fmt(tax)}', 'قبل خصم ما بعد الضريبة: ${fmt(totalBefore)}'),
        _tRow('خصم بعد الضريبة: ${fmt(discAfterTax)}', 'النهائي: ${fmt(total)}', bold: true),
        const SizedBox(height: 10),
        SizedBox(width: double.infinity, child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white, padding: const EdgeInsets.all(16)), onPressed: _save, child: Text('حفظ ${widget.type}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)))),
      ])),
    ]);
  }

  Widget _tRow(String a, String b, {bool bold = false}) => Padding(padding: const EdgeInsets.symmetric(vertical: 3), child: Row(children: [
        Expanded(child: Text(a, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal, fontSize: bold ? 16 : 14))),
        Text(b, style: TextStyle(fontWeight: FontWeight.bold, fontSize: bold ? 17 : 14, color: bold ? kGreen : Colors.black)),
      ]));

  Widget _num(String label, String init, String keyName, void Function(double) f) => Expanded(child: TextFormField(
        key: ValueKey(keyName), initialValue: init, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec(label),
        onChanged: (v) => setState(() => f(double.tryParse(v) ?? 0)),
      ));

  Widget _rowCard(int i) {
    var r = rows[i], e = r.item!;
    return Container(margin: const EdgeInsets.only(bottom: 12), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: InkWell(onTap: () => _renameRow(r), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${i + 1}. ${r.name}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          if (r.displayName.isEmpty && e.nameEn.isNotEmpty) Text(e.nameEn, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          Text('${e.number} - ${e.unit} - ${e.location} - المتاح ${e.stock} - دوس على الاسم لتغييره', style: const TextStyle(color: Colors.grey, fontSize: 12)),
        ]))),
        IconButton(icon: const Icon(Icons.delete, color: kRed), onPressed: () => setState(() => rows.removeAt(i))),
      ]),
      if (alternativesOf(e).isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Align(alignment: Alignment.centerRight, child: Text('البدائل: ${altText(e)}', style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)))),
      const SizedBox(height: 10),
      Row(children: [
        _num('الكمية', '${r.qty.toInt()}', 'q$i${e.barcode}', (v) => r.qty = v), const SizedBox(width: 8),
        _num('السعر', '${r.price}', 'p$i${e.barcode}', (v) => r.price = v), const SizedBox(width: 8),
        _num('خصم %', '${r.discPercent}', 'dp$i${e.barcode}', (v) => r.discPercent = v),
      ]),
      const SizedBox(height: 10),
      Row(children: [
        _num('خصم قيمة', '${r.discAmount}', 'da$i${e.barcode}', (v) => r.discAmount = v), const SizedBox(width: 8),
        _num('حسمومات', '${r.deductions}', 'dd$i${e.barcode}', (v) => r.deductions = v), const SizedBox(width: 8),
        Expanded(child: TextFormField(initialValue: r.note, decoration: dec('ملاحظة'), onChanged: (v) => r.note = v)),
      ]),
      const SizedBox(height: 10),
      Text('الصافي: ${fmt(r.net)} - الضريبة: ${fmt(r.tax)} - الإجمالي: ${fmt(r.total)}', style: const TextStyle(fontWeight: FontWeight.bold, color: kGreen)),
    ]));
  }
}
class InventoryWidget extends StatefulWidget {
  final String mode;
  const InventoryWidget({super.key, required this.mode});
  @override
  State<InventoryWidget> createState() => _InventoryState();
}

class _InventoryState extends State<InventoryWidget> {
  String q = '';
  Map<String, TextEditingController> jard = {};
  @override
  Widget build(BuildContext context) {
    var list = allItems.where((e) => q.isEmpty || e.matches(q)).toList();
    return Padding(padding: const EdgeInsets.all(14), child: Column(children: [
      TextField(decoration: InputDecoration(hintText: 'ابحث بالعربي أو الإنجليزي أو الرقم أو البديل أو الباركود أو الرف', prefixIcon: const Icon(Icons.search), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)), filled: true, fillColor: Colors.white), onChanged: (v) => setState(() => q = v)),
      const SizedBox(height: 12),
      Expanded(child: ListView.builder(itemCount: list.length, itemBuilder: (_, i) {
        var e = list[i];
        jard.putIfAbsent(e.barcode, () => TextEditingController(text: '${e.stock}'));
        return Card(child: ListTile(
          leading: CircleAvatar(backgroundColor: e.stock <= 10 ? Colors.red[100] : kGreenLight, child: Icon(Icons.inventory_2, color: e.stock <= 10 ? kRed : kGreen)),
          title: Text(e.name, style: const TextStyle(fontWeight: FontWeight.bold)),
          subtitle: Text('${e.nameEn.isEmpty ? '' : '${e.nameEn}\n'}${e.number} - باركود ${e.barcode}\n${e.location} - شراء ${fmt0(e.buy)} - بيع ${fmt0(e.sell)} - ربح ${e.profitPercent.toStringAsFixed(1)}%${altText(e)}'),
          isThreeLine: true,
          trailing: widget.mode == 'jard'
              ? SizedBox(width: 76, child: TextField(controller: jard[e.barcode], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الفعلي', border: OutlineInputBorder(), isDense: true)))
              : Text('${e.stock}\n${e.unit}', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, color: e.stock <= 10 ? kRed : kGreen)),
          onTap: widget.mode == 'jard' ? null : () => _editItem(e),
        ));
      })),
      const SizedBox(height: 10),
      if (widget.mode == 'jard') SizedBox(width: double.infinity, child: ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white, padding: const EdgeInsets.all(15)), onPressed: () {
        for (var e in allItems) { e.stock = int.tryParse(jard[e.barcode]?.text ?? '') ?? e.stock; }
        saveData(); setState(() {});
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ الجرد وتعديل المخزون')));
      }, child: const Text('حفظ الجرد'))),
      if (widget.mode != 'jard') SizedBox(width: double.infinity, child: ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white, padding: const EdgeInsets.all(15)), onPressed: () => _editItem(null), icon: const Icon(Icons.add), label: const Text('إضافة صنف جديد'))),
    ]));
  }

  void _editItem(Item? e) {
    var number = TextEditingController(text: e?.number ?? '');
    var name = TextEditingController(text: e?.name ?? '');
    var nameEn = TextEditingController(text: e?.nameEn ?? '');
    var buy = TextEditingController(text: e == null ? '' : '${e.buy}');
    var sell = TextEditingController(text: e == null ? '' : '${e.sell}');
    var profit = TextEditingController(text: e == null ? '' : e.profitPercent.toStringAsFixed(1));
    var barcode = TextEditingController(text: e?.barcode ?? '');
    var unit = TextEditingController(text: e?.unit ?? 'حبة');
    var loc = TextEditingController(text: e?.location ?? '');
    var stock = TextEditingController(text: e == null ? '' : '${e.stock}');
    var alt = TextEditingController(text: e?.altNumbers ?? '');
       var altBar = TextEditingController(text: e?.altBarcodes.join(',') ?? '');
    String error = '';
    showDialog(context: context, builder: (_) => StatefulBuilder(builder: (context, setD) {
          void fromProfit() {
            var b = double.tryParse(buy.text) ?? 0, p = double.tryParse(profit.text);
            if (b > 0 && p != null) sell.text = (b * (1 + p / 100)).toStringAsFixed(2);
          }
          void fromSell() {
            var b = double.tryParse(buy.text) ?? 0, s = double.tryParse(sell.text);
            if (b > 0 && s != null) profit.text = ((s - b) / b * 100).toStringAsFixed(1);
          }
          return AlertDialog(
            title: Text(e == null ? 'صنف جديد' : 'تعديل صنف'),
            content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: number, decoration: const InputDecoration(labelText: 'رقم الصنف')),
              TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم الصنف بالعربي')),
              TextField(controller: nameEn, decoration: const InputDecoration(labelText: 'اسم الصنف بالإنجليزي')),
              TextField(controller: buy, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'سعر الشراء'), onChanged: (_) => fromProfit()),
              TextField(controller: sell, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'سعر البيع'), onChanged: (_) => fromSell()),
              TextField(controller: profit, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'نسبة الربح % على الشراء'), onChanged: (_) => fromProfit()),
              TextField(controller: alt, decoration: const InputDecoration(labelText: 'أرقام بديلة، افصل بينها بفاصلة')),
                            TextField(controller: altBar, decoration: const InputDecoration(labelText: 'باركودات الأصناف البديلة، افصل بينها بفاصلة')),
              TextField(controller: barcode, decoration: const InputDecoration(labelText: 'الباركود')),
              TextField(controller: unit, decoration: const InputDecoration(labelText: 'الوحدة')),
              TextField(controller: loc, decoration: const InputDecoration(labelText: 'الرف / الموقع')),
              TextField(controller: stock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المخزون')),
  void _editItem(Item? e) {
    var number = TextEditingController(text: e?.number ?? '');
    var name = TextEditingController(text: e?.name ?? '');
    var nameEn = TextEditingController(text: e?.nameEn ?? '');
    var buy = TextEditingController(text: e == null ? '' : '${e.buy}');
    var sell = TextEditingController(text: e == null ? '' : '${e.sell}');
    var profit = TextEditingController(text: e == null ? '' : e.profitPercent.toStringAsFixed(1));
    var barcode = TextEditingController(text: e?.barcode ?? '');
    var unit = TextEditingController(text: e?.unit ?? 'حبة');
    var loc = TextEditingController(text: e?.location ?? '');
    var stock = TextEditingController(text: e == null ? '' : '${e.stock}');
    var alts = e == null ? <Item>[] : alternativesOf(e);
    String error = '';
    showDialog(context: context, builder: (_) => StatefulBuilder(builder: (context, setD) {
          void fromProfit() {
            var b = double.tryParse(buy.text) ?? 0, p = double.tryParse(profit.text);
            if (b > 0 && p != null) sell.text = (b * (1 + p / 100)).toStringAsFixed(2);
          }
          void fromSell() {
            var b = double.tryParse(buy.text) ?? 0, s = double.tryParse(sell.text);
            if (b > 0 && s != null) profit.text = ((s - b) / b * 100).toStringAsFixed(1);
          }
          void pickAlt() {
            var q = TextEditingController();
            showDialog(context: context, builder: (_) => StatefulBuilder(builder: (context2, setP) {
                  var list = allItems.where((i) => i != e && !alts.contains(i) && (q.text.isEmpty || i.matches(q.text))).toList();
                  return AlertDialog(
                    title: const Text('البدائل'),
                    content: SizedBox(width: double.maxFinite, child: Column(mainAxisSize: MainAxisSize.min, children: [
                      TextField(controller: q, decoration: const InputDecoration(labelText: 'بحث برقم الصنف أو اسمه', prefixIcon: Icon(Icons.search)), onChanged: (_) => setP(() {})),
                      const SizedBox(height: 10),
                      Flexible(child: ListView.builder(shrinkWrap: true, itemCount: list.length, itemBuilder: (_, i) {
                        var it = list[i];
                        return Container(margin: const EdgeInsets.only(bottom: 6), decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade400)), child: ListTile(
                          title: Text(it.number, style: const TextStyle(fontWeight: FontWeight.bold)),
                          subtitle: Text('${it.name} - الكمية ${it.stock}'),
                          onTap: () { setD(() => alts.add(it)); Navigator.pop(context2); },
                        ));
                      })),
                    ])),
                    actions: [TextButton(onPressed: () => Navigator.pop(context2), child: const Text('إلغاء'))],
                  );
                }));
          }
          return AlertDialog(
            title: Text(e == null ? 'صنف جديد' : 'تعديل صنف'),
            content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(controller: number, decoration: const InputDecoration(labelText: 'رقم الصنف')),
              TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم الصنف بالعربي')),
              TextField(controller: nameEn, decoration: const InputDecoration(labelText: 'اسم الصنف بالإنجليزي')),
              TextField(controller: buy, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'سعر الشراء'), onChanged: (_) => fromProfit()),
              TextField(controller: sell, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'سعر البيع'), onChanged: (_) => fromSell()),
              TextField(controller: profit, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'نسبة الربح % على الشراء'), onChanged: (_) => fromProfit()),
              const SizedBox(height: 14),
              const Text('البدائل', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 6),
              Container(color: kGreen, padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10), child: const Row(children: [
                SizedBox(width: 28, child: Text('م', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                Expanded(child: Text('رقم الصنف', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                Expanded(child: Text('اسم الصنف', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
                SizedBox(width: 40),
              ])),
              for (var i = 0; i < alts.length; i++)
                Container(padding: const EdgeInsets.symmetric(horizontal: 10), decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade400)), child: Row(children: [
                  SizedBox(width: 28, child: Text('${i + 1}')),
                  Expanded(child: Text(alts[i].number)),
                  Expanded(child: Text(alts[i].name)),
                  IconButton(icon: const Icon(Icons.close, color: kRed), onPressed: () => setD(() => alts.removeAt(i))),
                ])),
              const SizedBox(height: 8),
              Align(alignment: Alignment.center, child: IconButton.filled(onPressed: pickAlt, icon: const Icon(Icons.add), style: IconButton.styleFrom(backgroundColor: kGreen))),
              TextField(controller: barcode, decoration: const InputDecoration(labelText: 'الباركود')),
              TextField(controller: unit, decoration: const InputDecoration(labelText: 'الوحدة')),
              TextField(controller: loc, decoration: const InputDecoration(labelText: 'الرف / الموقع')),
              TextField(controller: stock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المخزون')),
              if (error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error, style: const TextStyle(color: kRed, fontWeight: FontWeight.bold))),
            ])),
            actions: [
              if (e != null) TextButton(onPressed: () { setState(() => allItems.remove(e)); saveData(); Navigator.pop(context); }, child: const Text('حذف', style: TextStyle(color: kRed))),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
              ElevatedButton(onPressed: () {
                if (number.text.trim().isEmpty) { setD(() => error = 'اكتب رقم الصنف'); return; }
                if (name.text.trim().isEmpty && nameEn.text.trim().isEmpty) { setD(() => error = 'اكتب اسم الصنف'); return; }
                var dupNum = allItems.where((i) => i != e && normNum(i.number) == normNum(number.text));
                if (dupNum.isNotEmpty) { setD(() => error = 'الرقم موجود مسبقًا: ${dupNum.first.name}'); return; }
                if (barcode.text.trim().isNotEmpty) {
                  var dupBar = allItems.where((i) => i != e && normNum(i.barcode) == normNum(barcode.text));
                  if (dupBar.isNotEmpty) { setD(() => error = 'الباركود موجود مسبقًا: ${dupBar.first.name}'); return; }
                }
                setState(() {
                  if (e == null) {
                    allItems.add(Item(name: name.text.trim(), nameEn: nameEn.text.trim(), number: number.text.trim(), barcode: barcode.text.trim().isEmpty ? '${6221000 + allItems.length + 1}' : barcode.text.trim(), unit: unit.text.trim(), buy: double.tryParse(buy.text) ?? 0, sell: double.tryParse(sell.text) ?? 0));
} else {
e.name = name.text.trim();
e.nameEn = nameEn.text.trim();
e.number = number.text.trim();
e.barcode = barcode.text.trim();
e.unit = unit.text.trim();
e.buy = double.tryParse(buy.text) ?? 0;
e.sell = double.tryParse(sell.text) ?? 0;
}
});
 saveAll();
if (mounted) setState(() {});
if (context.mounted) Navigator.pop(context);
}, child: const Text('حفظ')),
])),
);
});
}
class BulkAddWidget extends StatefulWidget {
  const BulkAddWidget({super.key});
  @override
  State<BulkAddWidget> createState() => _BulkAddState();
}
class _BulkAddState extends State<BulkAddWidget> {
  var ctrl = TextEditingController();
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('الصق الأصناف، كل صنف في سطر:\nالاسم العربي, الاسم الإنجليزي, رقم الصنف, سعر الشراء, سعر البيع, المخزون, الرف', style: TextStyle(color: Colors.grey)),
        const SizedBox(height: 12),
        Expanded(child: TextField(controller: ctrl, maxLines: null, expands: true, textAlignVertical: TextAlignVertical.top, decoration: const InputDecoration(border: OutlineInputBorder(), filled: true, fillColor: Colors.white, hintText: 'فلتر هواء, Air Filter, 17801-0C010, 40, 70, 30, رف A3'))),
        const SizedBox(height: 12),
        ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white, padding: const EdgeInsets.all(16)), onPressed: () {
          int added = 0, updated = 0;
          for (var line in ctrl.text.split('\n')) {
            var p = line.split(',').map((e) => e.trim()).toList();
            if (p.isEmpty || p[0].isEmpty) continue;
            var nameEn = p.length > 1 ? p[1] : '';
            var number = p.length > 2 ? p[2] : '';
            var m = allItems.where((i) => number.isNotEmpty && normNum(i.number) == normNum(number));
            if (m.isNotEmpty) {
              var e = m.first;
              e.name = p[0]; e.nameEn = nameEn;
              if (p.length > 3) e.buy = double.tryParse(p[3]) ?? e.buy;
              if (p.length > 4) e.sell = double.tryParse(p[4]) ?? e.sell;
              if (p.length > 5) e.stock += int.tryParse(p[5]) ?? 0;
              if (p.length > 6) e.location = p[6];
              updated++;
            } else {
              allItems.add(Item(name: p[0], nameEn: nameEn, number: number, barcode: '${6221000 + allItems.length + 1}', unit: 'حبة', buy: p.length > 3 ? (double.tryParse(p[3]) ?? 0) : 0, sell: p.length > 4 ? (double.tryParse(p[4]) ?? 0) : 0, stock: p.length > 5 ? (int.tryParse(p[5]) ?? 0) : 0, location: p.length > 6 ? p[6] : 'رف جديد'));
              added++;
            }
          }
          saveData();
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('اتضاف $added صنف جديد، واتعدل $updated موجود مسبقًا')));
          setState(() => ctrl.clear());
        }, child: const Text('إضافة الأصناف', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
      ]));
}

class BarcodeWidget extends StatefulWidget {
  final bool byShelf;
  const BarcodeWidget({super.key, required this.byShelf});
  @override
  State<BarcodeWidget> createState() => _BarcodeState();
}
class _BarcodeState extends State<BarcodeWidget> {
  String shelf = '';
  String q = '';
  Map<String, int> counts = {};
  @override
  Widget build(BuildContext context) {
    var shelves = allItems.map((e) => e.location).toSet().toList();
    if (shelf.isEmpty && shelves.isNotEmpty) shelf = shelves.first;
    var list = widget.byShelf ? allItems.where((e) => e.location == shelf).toList() : allItems.where((e) => q.isNotEmpty && e.matches(q)).toList();
    int totalLabels = list.fold(0, (s, e) => s + (counts[e.barcode] ?? 1));
    return SingleChildScrollView(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.byShelf) DropdownButtonFormField<String>(value: shelf, isExpanded: true, decoration: dec('اختر الرف'), items: shelves.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(), onChanged: (v) => setState(() => shelf = v!))
      else TextField(decoration: InputDecoration(hintText: 'اكتب الباركود أو رقم الصنف أو الاسم', prefixIcon: const Icon(Icons.qr_code_scanner), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)), filled: true, fillColor: Colors.white), onChanged: (v) => setState(() => q = v)),
      const SizedBox(height: 12),
      ...list.map((e) => Card(child: ListTile(
            title: Text(e.name, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${e.number} - ${e.location} - المخزون ${e.stock}'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(icon: const Icon(Icons.remove_circle, color: kRed), onPressed: () => setState(() => counts[e.barcode] = ((counts[e.barcode] ?? 1) - 1).clamp(0, 999))),
              Text('${counts[e.barcode] ?? 1}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              IconButton(icon: const Icon(Icons.add_circle, color: kGreen), onPressed: () => setState(() => counts[e.barcode] = (counts[e.barcode] ?? 1) + 1)),
            ]),
          ))),
      const SizedBox(height: 12),
      Text('إجمالي الملصقات: $totalLabels', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
      const SizedBox(height: 10),
      Wrap(spacing: 10, runSpacing: 10, children: [
        for (var e in list)
          for (int i = 0; i < (counts[e.barcode] ?? 1); i++) _label(e),
      ]),
    ]));
  }

  Widget _label(Item e) => Container(width: 158, padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.white, border: Border.all(color: Colors.black26), borderRadius: BorderRadius.circular(10)), child: Column(children: [
        Text(companyName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
        Text(e.name, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold)),
        if (e.nameEn.isNotEmpty) Text(e.nameEn, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Colors.grey)),
        Text(e.number, style: const TextStyle(fontSize: 12)),
        const SizedBox(height: 6),
                barcode128(e.barcode, height: 42, unit: 1.1),
        Text(e.barcode, style: const TextStyle(letterSpacing: 2)),
        Text(fmt0(e.sell), style: const TextStyle(fontWeight: FontWeight.bold, color: kGreen)),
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
    var list = accounts.where((e) => q.isEmpty || matchQ(e.name, q) || e.code.contains(q)).toList()..sort((a, b) => a.code.compareTo(b.code));
    return Padding(padding: const EdgeInsets.all(14), child: Column(children: [
      TextField(decoration: InputDecoration(hintText: 'ابحث برقم الحساب أو اسمه', prefixIcon: const Icon(Icons.search), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)), filled: true, fillColor: Colors.white), onChanged: (v) => setState(() => q = v)),
      const SizedBox(height: 12),
      Expanded(child: ListView.builder(itemCount: list.length, itemBuilder: (_, i) {
        var e = list[i];
        bool main = e.code.length == 1;
        return Card(color: main ? kGreenLight : Colors.white, child: ListTile(
          contentPadding: EdgeInsets.only(right: 16.0 + (e.code.length - 1) * 22, left: 8),
          leading: CircleAvatar(backgroundColor: main ? kGreen : kGreenLight, child: Text(e.code, style: TextStyle(color: main ? Colors.white : kGreen, fontWeight: FontWeight.bold, fontSize: 12))),
          title: Text(e.name, style: TextStyle(fontWeight: main ? FontWeight.bold : FontWeight.normal, fontSize: main ? 17 :  15)),
          trailing: IconButton(icon: const Icon(Icons.edit, color: kGreen), onPressed: () => _edit(e)),
          onTap: () => _edit(e),
        ));
      })),
      const SizedBox(height: 12),
      ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white, padding: const EdgeInsets.all(16)), onPressed: () => _edit(null), icon: const Icon(Icons.add), label: const Text('حساب جديد', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
    ]));
  }

  void _edit(Account? e) {
    var code = TextEditingController(text: e?.code ?? ''), name = TextEditingController(text: e?.name ?? '');
    showDialog(context: context, builder: (_) => AlertDialog(
          title: Text(e == null ? 'حساب جديد' : 'تعديل حساب'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: code, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'رقم الحساب')),
            TextField(controller: name, decoration: const InputDecoration(labelText: 'اسم الحساب')),
          ]),
          actions: [
            if (e != null) TextButton(onPressed: () { setState(() => accounts.remove(e)); saveData(); Navigator.pop(context); }, child: const Text('حذف', style: TextStyle(color: kRed))),
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
            ElevatedButton(onPressed: () {
              if (code.text.trim().isEmpty || name.text.trim().isEmpty) return;
              setState(() { if (e == null) accounts.add(Account(code.text.trim(), name.text.trim())); else { e.code = code.text.trim(); e.name = name.text.trim(); } });
              saveData(); Navigator.pop(context);
            }, child: const Text('حفظ')),
          ],
        ));
  }
}

class VoucherWidget extends StatefulWidget {
   
    final String type;
  const VoucherWidget({super.key, required this.type});
  @override
  State<VoucherWidget> createState() => _VoucherState();
}
class _VoucherState extends State<VoucherWidget> {
   
  String account = '11 - الصندوق';
  var name = TextEditingController(), amount = TextEditingController(), note = TextEditingController();
  @override
  Widget build(BuildContext context) {
    var list = vouchers.where((e) => e.type == widget.type).toList().reversed.toList();
    double total = list.fold(0.0, (s, e) => s + e.amount);
    var accs = accounts.map((e) => '${e.code} - ${e.name}').toList();
    if (!accs.contains(account) && accs.isNotEmpty) account = accs.first;
    return SingleChildScrollView(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DropdownButtonFormField<String>(value: account, isExpanded: true, decoration: dec('الحساب'), items: accs.map((e) => DropdownMenuItem(value: e, child: Text(e, overflow: TextOverflow.ellipsis))).toList(), onChanged: (v) => setState(() => account = v!)),
      const SizedBox(height: 10),
      TextField(controller: name, decoration: dec(widget.type == 'سند قبض' ? 'استلمنا من' : 'صرفنا إلى')),
      const SizedBox(height: 10),
      TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('المبلغ')),
      const SizedBox(height: 10),
      TextField(controller: note, decoration: dec('البيان / ملاحظة')),
      const SizedBox(height: 12),
      ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white, padding: const EdgeInsets.all(16)), onPressed: () {
        double a = double.tryParse(amount.text) ?? 0;
        if (a <= 0) return;
        setState(() { vouchers.add(Voucher(widget.type, account, name.text.trim(), a, note.text.trim(), DateTime.now())); name.clear(); amount.clear(); note.clear(); });
        saveData();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم حفظ ${widget.type}')));
      }, child: Text('حفظ ${widget.type}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
      const SizedBox(height: 16),
      Text('إجمالي ${widget.type}: ${fmt(total)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
      const SizedBox(height: 8),
      ...list.map((e) => Card(child: ListTile(
            leading: Icon(widget.type == 'سند قبض' ? Icons.inbox : Icons.outbox, color: kGreen),
            title: Text(e.name.isEmpty ? e.account : e.name, style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${e.account}\n${e.note} - ${e.date.day}/${e.date.month}/${e.date.year}'),
            isThreeLine: true,
            trailing: Text(fmt(e.amount), style: const TextStyle(fontWeight: FontWeight.bold, color: kGreen)),
          ))),
    ]));
  }
}
class ReportsWidget extends StatefulWidget {
   
    final String filter;
  final VoidCallback onChanged;
  const ReportsWidget({super.key, required this.filter, required this.onChanged});
  @override
  State<ReportsWidget> createState() => _ReportsState();
}
class _ReportsState extends State<ReportsWidget> {
  
  String q = '';
  void _receive(InvoiceData e) {
    setState(() {
      e.received = true;
      e.type = 'فاتورة مشتريات';
      for (var r in e.rows) { r.item!.stock += r.qty.toInt(); }
    });
    saveData(); widget.onChanged();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم الاستلام واتحول لفاتورة مشتريات وزاد المخزون')));
  }
  @override
  Widget build(BuildContext context) {
    var list = savedInvoices.where((e) => (widget.filter.isEmpty || e.type.contains(widget.filter)) && (q.isEmpty || matchQ(e.no, q) || matchQ(e.party, q) || e.rows.any((r) => r.item != null && r.item!.matches(q)))).toList().reversed.toList();
    double sales = savedInvoices.where((e) => e.type == 'فاتورة مبيعات').fold(0.0, (s, e) => s + e.total);
    double pur = savedInvoices.where((e) => e.type == 'فاتورة مشتريات').fold(0.0, (s, e) => s + e.total);
    double profit = savedInvoices.where((e) => e.type == 'فاتورة مبيعات').fold(0.0, (s, e) => s + e.profit);
    double qabdh = vouchers.where((e) => e.type == 'سند قبض').fold(0.0, (s, e) => s + e.amount);
    double sarf = vouchers.where((e) => e.type == 'سند صرف').fold(0.0, (s, e) => s + e.amount);
    return ListView(padding: const EdgeInsets.all(14), children: [
      TextField(decoration: InputDecoration(hintText: 'ابحث برقم الفاتورة أو الاسم أو الصنف', prefixIcon: const Icon(Icons.search), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)), filled: true, fillColor: Colors.white), onChanged: (v) => setState(() => q = v)),
      const SizedBox(height: 12),
      _box('إجمالي المبيعات', sales, kGreen), _box('إجمالي المشتريات', pur, kOrange), _box('إجمالي الأرباح', profit, kPurple),
      _box('سندات القبض', qabdh, kBlue), _box('سندات الصرف', sarf, kRed),
      const SizedBox(height: 8),
      if (list.isEmpty) const Center(child: Padding(padding: EdgeInsets.all(30), child: Text('لا توجد فواتير محفوظة بعد'))),
      ...list.map((e) => Card(child: Column(children: [
            ListTile(
              leading: const Icon(Icons.receipt, color: kGreen),
              title: Text('${e.type} رقم ${e.no}', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${e.party} - ${e.payment}\n${e.branch} - ${e.date.day}/${e.date.month}/${e.date.year} - كمية ${e.qtyTotal.toStringAsFixed(0)}'),
              isThreeLine: true,
              trailing: Text(fmt(e.total), style: const TextStyle(fontWeight: FontWeight.bold, color: kGreen)),
              onTap: () => showInvoiceDialog(context, e),
            ),
            if (e.type == 'طلب شراء') Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 12), child: SizedBox(width: double.infinity, child: ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: kOrange, foregroundColor: Colors.white), onPressed: () => _receive(e), icon: const Icon(Icons.local_shipping), label: const Text('تم الاستلام - تحويل لفاتورة مشتريات')))),
          ]))),
    ]);
  }
  Widget _box(String t, double v, Color c) => Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)), child: Row(children: [
        Expanded(child: Text(t, style: const TextStyle(color: Colors.grey, fontSize: 15))),
        Text(fmt0(v), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: c)),
      ]));
}

class SettingsWidget extends StatefulWidget {
  
 
  final VoidCallback onSaved;
  const SettingsWidget({super.key, required this.onSaved});
  @override
  State<SettingsWidget> createState() => _SettingsState();
}
class _SettingsState extends State<SettingsWidget> {
   
  late var company = TextEditingController(text: companyName);
  late var phone = TextEditingController(text: companyPhone);
  late var address = TextEditingController(text: companyAddress);
  late var taxNo = TextEditingController(text: companyTax);
  late var user = TextEditingController(text: userName);
  late var tax = TextEditingController(text: '$taxRate');
  Widget _field(TextEditingController c, String label, {bool number = false}) => Padding(padding: const EdgeInsets.only(bottom: 12), child: TextField(controller: c, keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text, decoration: dec(label)));
  @override
  Widget build(BuildContext context) => SingleChildScrollView(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text('بيانات المؤسسة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        const SizedBox(height: 12),
        _field(company, 'اسم المؤسسة'),
        _field(phone, 'رقم الجوال'),
        _field(address, 'العنوان'),
        _field(taxNo, 'الرقم الضريبي'),
        _field(user, 'اسم المستخدم'),
        _field(tax, 'نسبة الضريبة %', number: true),
        ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white, padding: const EdgeInsets.all(16)), onPressed: () {
          setState(() {
            companyName = company.text.trim();
            companyPhone = phone.text.trim();
            companyAddress = address.text.trim();
            companyTax = taxNo.text.trim();
            userName = user.text.trim();
            taxRate = double.tryParse(tax.text) ?? 15;
          });
          saveData(); widget.onSaved();
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ الإعدادات')));
        }, child: const Text('حفظ الإعدادات', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
      ]));
}
                                      
class PartiesWidget extends StatefulWidget {
  final bool isCustomer;
  const PartiesWidget({super.key, required this.isCustomer});
  @override
  State<PartiesWidget> createState() => _PartiesWidgetState();
}

class _PartiesWidgetState extends State<PartiesWidget> {
  String q = '';
  List<Party> get list => widget.isCustomer ? customers : suppliers;
  String get title => widget.isCustomer ? 'عميل' : 'مورد';

  void _edit([Party? p]) {
    final name = TextEditingController(text: p?.name ?? '');
    final phone = TextEditingController(text: p?.phone ?? '');
    final tax = TextEditingController(text: p?.taxNumber ?? '');
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(p == null ? 'إضافة $title' : 'تعديل $title'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, decoration: const InputDecoration(labelText: 'الاسم')),
          TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'التليفون')),
          TextField(controller: tax, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الرقم الضريبي')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              if (name.text.trim().isEmpty) return;
              setState(() {
                if (p == null) {
                  list.add(Party(name.text.trim(), phone.text.trim(), tax.text.trim()));
                } else {
                  p.name = name.text.trim();
                  p.phone = phone.text.trim();
                  p.taxNumber = tax.text.trim();
                }
              });
           saveData();
                 Navigator.pop(context);
            },
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shown = list.where((p) => p.name.contains(q) || p.phone.contains(q)).toList();
    return Scaffold(
      floatingActionButton: FloatingActionButton(onPressed: () => _edit(), child: const Icon(Icons.add)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: TextField(
            decoration: InputDecoration(hintText: 'بحث بالاسم أو التليفون', prefixIcon: const Icon(Icons.search), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
            onChanged: (v) => setState(() => q = v.trim()),
          ),
        ),
        Expanded(
          child: shown.isEmpty
              ? Center(child: Text('لا يوجد ${widget.isCustomer ? 'عملاء' : 'موردين'} بعد'))
              : ListView.builder(
                  itemCount: shown.length,
                  itemBuilder: (_, i) {
                    final p = shown[i];
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      child: ListTile(
                        leading: CircleAvatar(child: Icon(widget.isCustomer ? Icons.person : Icons.local_shipping)),
                        title: Text(p.name),
                        subtitle: Text([p.phone, if (p.taxNumber.isNotEmpty) 'ضريبي: ${p.taxNumber}'].where((e) => e.isNotEmpty).join('  •  ')),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          IconButton(icon: const Icon(Icons.edit), onPressed: () => _edit(p)),
                          IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () => setState(() => list.remove(p))),
                        ]),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
