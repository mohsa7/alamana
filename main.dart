import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

Future<pw.Font> loadArabicFont() async {
  final d = await rootBundle.load('assets/fonts/Zain-Regular.ttf');
  return pw.Font.ttf(d);
}

const _c128 =
    '212222 222122 222221 121223 121322 131222 122213 122312 132212 221213 221312 231212 112232 122132 122231 113222 123122 123221 223211 221132 221231 213212 223112 312131 311222 321122 321221 312212 322112 322211 212123 212321 232121 111323 131123 131321 112313 132113 132311 211313 231113 231311 112133 112331 132131 113123 113321 133121 313121 211331 231131 213113 213311 213131 311123 311321 331121 312113 312311 332111 314111 221411 431111 111224 111422 121124 121421 141122 141221 112214 112412 122114 122411 142112 142211 241211 221114 413111 241112 134111 111242 121142 121241 114212 124112 124211 411212 421112 421211 212141 214121 412121 111143 111341 131141 114113 114311 411113 411311 113141 114131 311141 411131 211412 211214 211232 2331112';

List<int> code128Widths(String data) {
  var codes = <int>[104];
  var sum = 104;
  for (int i = 0; i < data.length; i++) {
    int c = data.codeUnitAt(i) - 32;
    if (c < 0 || c > 94) c = 0;
    codes.add(c);
    sum += c * (i + 1);
  }
  codes.add(sum % 103);
  codes.add(106);
  var pats = _c128.split(' ');
  return [for (var c in codes) ...pats[c].split('').map(int.parse)];
}

Widget barcode128(String data, {double height = 46, double unit = 1.6}) {
  var w = code128Widths(data);
  return Column(mainAxisSize: MainAxisSize.min, children: [
    SizedBox(
      height: height,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < w.length; i++)
            Container(width: w[i] * unit, color: i.isEven ? Colors.black : Colors.white),
        ],
      ),
    ),
    Text(data, style: const TextStyle(letterSpacing: 2, fontSize: 12)),
  ]);
}

List<int> _tlvField(int tag, String value) {
  var bytes = utf8.encode(value);
  if (bytes.length > 255) {
    final runes = value.runes.toList();
    while (runes.isNotEmpty && utf8.encode(String.fromCharCodes(runes)).length > 255) {
      runes.removeLast();
    }
    bytes = utf8.encode(String.fromCharCodes(runes));
  }
  return [tag, bytes.length, ...bytes];
}

String _zatcaUtcTimestamp(DateTime dt) {
  final u = dt.toUtc();
  String p2(int n) => n.toString().padLeft(2, '0');
  return '${u.year.toString().padLeft(4, '0')}-${p2(u.month)}-${p2(u.day)}T${p2(u.hour)}:${p2(u.minute)}:${p2(u.second)}Z';
}

bool _isValidSaudiVat(String vat) => RegExp(r'^3\d{13}3$').hasMatch(vat.trim());

String zatcaValidationMessage(InvoiceData e) {
  final seller = (e.sellerName.isNotEmpty ? e.sellerName : companyName).trim();
  final vatNo = (e.sellerTax.isNotEmpty ? e.sellerTax : companyTax).trim();
  if (seller.isEmpty) return 'تنبيه: اسم المنشأة فارغ في الإعدادات.';
  if (vatNo.isEmpty) return 'تنبيه: الرقم الضريبي غير مضبوط في الإعدادات.';
  if (!_isValidSaudiVat(vatNo)) return 'تنبيه: الرقم الضريبي السعودي يجب أن يكون 15 خانة ويبدأ وينتهي بـ 3.';
  return '';
}

String zatcaQrData(InvoiceData e) {
  final seller = (e.sellerName.isNotEmpty ? e.sellerName : companyName).trim();
  final vatNo = (e.sellerTax.isNotEmpty ? e.sellerTax : companyTax).trim();
  final bytes = <int>[
    ..._tlvField(1, seller),
    ..._tlvField(2, vatNo),
    ..._tlvField(3, _zatcaUtcTimestamp(e.date)),
    ..._tlvField(4, e.total.toStringAsFixed(2)),
    ..._tlvField(5, e.tax.toStringAsFixed(2)),
  ];
  return base64Encode(bytes);
}

Future<Uint8List> _rasterToPng(PdfRaster raster) async {
  try {
    final dynamic r = raster;
    final res = await r.toPng();
    if (res is Uint8List) return res;
  } catch (_) {}
  final dynamic r = raster;
  final res = await r.asPng();
  return res as Uint8List;
}

Future<Uint8List> _renderQrPng(String payload) async {
  final doc = pw.Document();
  doc.addPage(pw.Page(
    pageFormat: const PdfPageFormat(220, 220),
    margin: pw.EdgeInsets.zero,
    build: (_) => pw.Center(
      child: pw.BarcodeWidget(
        data: payload,
        barcode: pw.Barcode.qrCode(),
        width: 200,
        height: 200,
      ),
    ),
  ));
  final bytes = await doc.save();
  final raster = await Printing.raster(bytes, pages: [0], dpi: 140).first;
  return _rasterToPng(raster);
}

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
double zakatRate = 2.5;
String companyName = 'محل الأمانة';
String companyPhone = '';
String companyAddress = '';
String companyTax = '';
String userName = 'محمد ربيع';

int _idCounter = 100;
String _genId(String prefix) => '${prefix}_${DateTime.now().microsecondsSinceEpoch}_${_idCounter++}';

String fmt(double v) => '${v.toStringAsFixed(2)} ر.س';
String fmt0(double v) => '${v.toStringAsFixed(0)} ر.س';

String norm(String s) {
  var r = s.toLowerCase().trim();
  for (var c in ['ً', 'ٌ', 'ٍ', 'َ', 'ُ', 'ِ', 'ّ', 'ْ', 'ٰ', 'ـ']) {
    r = r.replaceAll(c, '');
  }
  r = r.replaceAll('أ', 'ا').replaceAll('إ', 'ا').replaceAll('آ', 'ا').replaceAll('ٱ', 'ا');
  r = r.replaceAll('ة', 'ه').replaceAll('ى', 'ي').replaceAll('ئ', 'ي').replaceAll('ؤ', 'و');
  r = r.replaceAll(RegExp(r'\s+'), ' ');
  return r;
}

String normNum(String s) => norm(s).replaceAll(RegExp(r'[^a-z0-9]'), '');
bool matchQ(String text, String q) =>
    norm(text).contains(norm(q)) || (normNum(q).isNotEmpty && normNum(text).contains(normNum(q)));

class Item {
  String id;
  String name, nameEn, number, barcode, unit, location, altNumbers;
  List<String> altIds;
  double buy, sell, avgCost, lastBuy, lastSell;
  int stock;
  String lastSupplier, lastPurchaseDate, lastSaleDate;

  Item({
    String? id,
    required this.name,
    this.nameEn = '',
    required this.number,
    required this.barcode,
    required this.unit,
    required this.buy,
    required this.sell,
    required this.stock,
    required this.location,
    this.altNumbers = '',
    List<String>? altIds,
    double? avgCost,
    double? lastBuy,
    double? lastSell,
    this.lastSupplier = '',
    this.lastPurchaseDate = '',
    this.lastSaleDate = '',
  })  : id = (id == null || id.isEmpty) ? _genId('itm') : id,
        altIds = altIds ?? [],
        avgCost = avgCost ?? buy,
        lastBuy = lastBuy ?? buy,
        lastSell = lastSell ?? sell;

  double get profitPercent => avgCost <= 0 ? 0 : (sell - avgCost) / avgCost * 100;

  bool matches(String q) =>
      matchQ(name, q) ||
      matchQ(nameEn, q) ||
      matchQ(number, q) ||
      matchQ(barcode, q) ||
      matchQ(altNumbers, q) ||
      matchQ(location, q);
}

List<Item> allItems = [
  Item(id: 'itm_1', name: 'تيل فرامل أمامي', nameEn: 'Front Brake Pad', number: '04465-02210', barcode: '6221001', unit: 'حبة', buy: 100, sell: 150, stock: 20, location: 'رف A1'),
  Item(id: 'itm_2', name: 'فلتر زيت', nameEn: 'Oil Filter', number: '90915-20004', barcode: '6221002', unit: 'حبة', buy: 25, sell: 45, stock: 50, location: 'رف A2'),
  Item(id: 'itm_3', name: 'سير كاتينة', nameEn: 'Timing Belt', number: '13568-09070', barcode: '6221003', unit: 'حبة', buy: 180, sell: 280, stock: 10, location: 'رف B1'),
  Item(id: 'itm_4', name: 'بوجيهات', nameEn: 'Spark Plugs', number: '90919-01210', barcode: '6221004', unit: 'طقم', buy: 15, sell: 30, stock: 100, location: 'رف B2'),
  Item(id: 'itm_5', name: 'مساعد أمامي', nameEn: 'Front Shock Absorber', number: '48510-0K010', barcode: '6221005', unit: 'حبة', buy: 300, sell: 450, stock: 8, location: 'رف C1'),
];

bool _isAlt(Item a, Item b) =>
    a.altIds.any((x) => x == b.id || normNum(x) == normNum(b.barcode) || normNum(x) == normNum(b.number));

List<Item> alternativesOf(Item e) =>
    allItems.where((i) => i.id != e.id && (_isAlt(e, i) || _isAlt(i, e))).toList();

String altText(Item e) {
  var a = alternativesOf(e);
  return a.isEmpty ? '' : '\nبدائل: ${a.map((x) => '${x.name} (${x.stock})').join('، ')}';
}

class Party {
  String name, phone, taxNumber;
  Party(this.name, this.phone, this.taxNumber);
}

List<Party> customers = [
  Party('عميل نقدي', '', ''),
  Party('أحمد علي - ورشة الأمل', '0550001111', '300111222300001'),
  Party('شركة النقل السريع', '0560002222', '300555666700002'),
];

List<Party> suppliers = [
  Party('شركة النور لقطع الغيار', '0555123456', '300123456700003'),
  Party('مؤسسة الأمانة', '0501234567', '300987654300001'),
];

class InvRow {
  Item? item;
  double qty, price, discPercent, discAmount, deductions;
  String note, displayName;
  InvRow({
    this.item,
    this.qty = 1,
    this.price = 0,
    this.discPercent = 0,
    this.discAmount = 0,
    this.deductions = 0,
    this.note = '',
    this.displayName = '',
  });
  String get name => displayName.isNotEmpty ? displayName : (item?.name ?? '');
  double get _safeQty => qty < 0 ? 0 : qty;
  double get _safePrice => price < 0 ? 0 : price;
  double get gross => _safePrice * _safeQty;
  double get disc {
    final raw = gross * (discPercent < 0 ? 0 : discPercent.clamp(0, 100)) / 100 +
        (discAmount < 0 ? 0 : discAmount) +
        (deductions < 0 ? 0 : deductions);
    return raw > gross ? gross : (raw < 0 ? 0 : raw);
  }
  double get net => (gross - disc) < 0 ? 0 : gross - disc;
  double get tax => net * taxRate / 100;
  double get total => net + tax;

  InvRow copy() => InvRow(
        item: item,
        qty: qty,
        price: price,
        discPercent: discPercent,
        discAmount: discAmount,
        deductions: deductions,
        note: note,
        displayName: displayName,
      );
}

class InvoiceData {
  String no, type, branch, party, payment, phone, sellerName, sellerTax, buyerTax;
  List<InvRow> rows;
  DateTime date;
  double extraDisc, extraDiscValue, extraDiscPercent, discAfterTax, paidAmount;
  bool received;
  InvoiceData({
    required this.no,
    required this.type,
    required this.rows,
    required this.date,
    required this.branch,
    this.party = '',
    this.payment = 'نقدي',
    this.phone = '',
    this.extraDisc = 0,
    this.extraDiscValue = 0,
    this.extraDiscPercent = 0,
    this.discAfterTax = 0,
    this.received = false,
    this.sellerName = '',
    this.sellerTax = '',
    this.buyerTax = '',
    this.paidAmount = 0,
  });
  double get rowsNet => rows.fold(0.0, (s, r) => s + r.net);
  double get effectiveExtraDisc {
    if (extraDisc > 0 && extraDiscValue == 0 && extraDiscPercent == 0) {
      return extraDisc > rowsNet ? rowsNet : extraDisc;
    }
    final v = extraDiscValue < 0 ? 0 : extraDiscValue;
    final p = extraDiscPercent < 0 ? 0 : extraDiscPercent.clamp(0, 100);
    final d = v + rowsNet * p / 100;
    return d > rowsNet ? rowsNet : d;
  }
  double get subTotal => (rowsNet - effectiveExtraDisc) < 0 ? 0 : rowsNet - effectiveExtraDisc;
  double get tax => subTotal * taxRate / 100;
  double get totalBefore => subTotal + tax;
  double get total => (totalBefore - discAfterTax) < 0 ? 0 : totalBefore - discAfterTax;
  double get remaining => total - paidAmount;
  double get qtyTotal => rows.fold(0.0, (s, r) => s + r._safeQty);
  double get profit {
    if (type != 'فاتورة مبيعات' && type != 'مردود مبيعات') return 0;
    final grossProfit = rows.fold(
      0.0,
      (s, r) => r.item == null ? s : s + (r.net - r.item!.avgCost * r._safeQty),
    );
    final netProfit = grossProfit - effectiveExtraDisc;
    return type == 'مردود مبيعات' ? -netProfit : netProfit;
  }
}

List<InvoiceData> savedInvoices = [];

void applyInvoiceStock(InvoiceData inv, {bool reverse = false}) {
  final sign = reverse ? -1 : 1;
  final ratio = inv.rowsNet > 0 ? (inv.subTotal / inv.rowsNet) : 1.0;
  for (var r in inv.rows) {
    final it = r.item;
    if (it == null) continue;
    final q = r._safeQty;
    final delta = q.toInt() * sign;
    if (inv.type == 'فاتورة مبيعات') {
      it.stock -= delta;
      if (!reverse) {
        it.lastSell = r._safePrice;
        it.lastSaleDate = inv.date.toIso8601String();
      }
    } else if (inv.type == 'فاتورة مشتريات') {
      if (!reverse) {
        final prevStock = it.stock;
        final addQty = q.toInt();
        final newStock = prevStock + addQty;
        final rowNetAfterExtra = r.net * ratio;
        if (newStock > 0 && addQty > 0) {
          final baseStock = prevStock < 0 ? 0 : prevStock;
          it.avgCost = ((baseStock * it.avgCost) + rowNetAfterExtra) / (baseStock + addQty);
        }
        it.lastBuy = r._safePrice;
        it.lastSupplier = inv.party;
        it.lastPurchaseDate = inv.date.toIso8601String();
      }
      it.stock += delta;
    } else if (inv.type == 'مردود مبيعات') {
      it.stock += delta;
    } else if (inv.type == 'مردود مشتريات') {
      it.stock -= delta;
    }
  }
}

class Account {
  String code, name;
  Account(this.code, this.name);
}

const String kVatPaidAccountCode = '15';
const String kVatCollectedAccountCode = '22';
const String kZakatProvisionAccountCode = '23';
const String kZakatExpenseAccountCode = '54';

List<Account> accounts = [
  Account('1', 'الأصول'),
  Account('11', 'الصندوق'),
  Account('12', 'البنك'),
  Account('13', 'المخزون'),
  Account('14', 'العملاء'),
  Account(kVatPaidAccountCode, 'الضريبة المدفوعة'),
  Account('2', 'الخصوم'),
  Account('21', 'الموردين'),
  Account(kVatCollectedAccountCode, 'الضريبة المحصلة'),
  Account(kZakatProvisionAccountCode, 'مخصص الزكاة'),
  Account('3', 'رأس المال'),
  Account('4', 'الإيرادات'),
  Account('41', 'المبيعات'),
  Account('42', 'مردودات المبيعات'),
  Account('5', 'المصروفات'),
  Account('51', 'مصروفات تشغيل'),
  Account('52', 'رواتب'),
  Account('53', 'إيجار'),
  Account(kZakatExpenseAccountCode, 'مصروف الزكاة'),
];

int _compareAccountCodes(String a, String b) {
  final pa = a.split('.').map((e) => int.tryParse(e) ?? 0).toList();
  final pb = b.split('.').map((e) => int.tryParse(e) ?? 0).toList();
  final len = pa.length < pb.length ? pa.length : pb.length;
  for (int i = 0; i < len; i++) {
    if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
  }
  return a.compareTo(b);
}

void ensureTaxAccountsInTree() {
  if (!accounts.any((a) => a.code == kVatPaidAccountCode)) {
    accounts.add(Account(kVatPaidAccountCode, 'الضريبة المدفوعة'));
  }
  if (!accounts.any((a) => a.code == kVatCollectedAccountCode)) {
    accounts.add(Account(kVatCollectedAccountCode, 'الضريبة المحصلة'));
  }
  if (!accounts.any((a) => a.code == kZakatProvisionAccountCode)) {
    accounts.add(Account(kZakatProvisionAccountCode, 'مخصص الزكاة'));
  }
  if (!accounts.any((a) => a.code == kZakatExpenseAccountCode)) {
    accounts.add(Account(kZakatExpenseAccountCode, 'مصروف الزكاة'));
  }
}

String accountDisplayName(String codeOrLabel) {
  final byCode = accounts.where((a) => a.code == codeOrLabel);
  if (byCode.isNotEmpty) return '${byCode.first.code} - ${byCode.first.name}';
  return codeOrLabel;
}

class Voucher {
  String id, type, accountCode, name, note;
  double amount;
  DateTime date;
  bool vatIncluded;
  Voucher({
    String? id,
    required this.type,
    required this.accountCode,
    required this.name,
    required this.amount,
    required this.note,
    required this.date,
    this.vatIncluded = true,
  }) : id = (id == null || id.isEmpty) ? _genId('vch') : id;
}

List<Voucher> vouchers = [];

Future<void> upsertVoucher(Voucher updated, {Voucher? existing}) async {
  if (existing != null) {
    final idx = vouchers.indexOf(existing);
    if (idx != -1) {
      vouchers[idx] = updated;
    } else {
      final byId = vouchers.indexWhere((v) => v.id == existing.id);
      if (byId != -1) {
        vouchers[byId] = updated;
      } else {
        vouchers.add(updated);
      }
    }
  } else {
    vouchers.add(updated);
  }
  await saveData();
}

class JournalLine {
  String accountCode;
  double debit, credit;
  String memo;
  JournalLine({required this.accountCode, this.debit = 0, this.credit = 0, this.memo = ''});
  JournalLine copy() => JournalLine(accountCode: accountCode, debit: debit, credit: credit, memo: memo);
}

class JournalEntry {
  String id, no, description;
  DateTime date;
  List<JournalLine> lines;
  bool isZakatEntry;
  JournalEntry({
    String? id,
    required this.no,
    required this.description,
    required this.date,
    required this.lines,
    this.isZakatEntry = false,
  }) : id = (id == null || id.isEmpty) ? _genId('je') : id;
  double get totalDebit => lines.fold(0.0, (s, l) => s + (l.debit < 0 ? 0 : l.debit));
  double get totalCredit => lines.fold(0.0, (s, l) => s + (l.credit < 0 ? 0 : l.credit));
  bool get isBalanced => (totalDebit - totalCredit).abs() < 0.005 && totalDebit > 0;
}

List<JournalEntry> journalEntries = [];

bool _isExpenseAccountCode(String code) => code.startsWith('5');

double voucherTaxAmount(Voucher v) {
  if (v.type != 'سند صرف' || !_isExpenseAccountCode(v.accountCode) || v.accountCode == kZakatExpenseAccountCode || !v.vatIncluded || taxRate <= 0) return 0;
  return v.amount - (v.amount / (1 + taxRate / 100));
}

double vatPaidFromInvoices() =>
    savedInvoices.where((e) => e.type == 'فاتورة مشتريات').fold(0.0, (s, e) => s + e.tax) -
    savedInvoices.where((e) => e.type == 'مردود مشتريات').fold(0.0, (s, e) => s + e.tax);

double vatPaidFromExpenses() =>
    vouchers.where((v) => v.type == 'سند صرف' && _isExpenseAccountCode(v.accountCode)).fold(0.0, (s, v) => s + voucherTaxAmount(v));

double vatTotalPaid() => vatPaidFromInvoices() + vatPaidFromExpenses();

double vatCollectedFromInvoices() =>
    savedInvoices.where((e) => e.type == 'فاتورة مبيعات').fold(0.0, (s, e) => s + e.tax) -
    savedInvoices.where((e) => e.type == 'مردود مبيعات').fold(0.0, (s, e) => s + e.tax);

double vatNetPayable() => vatCollectedFromInvoices() - vatTotalPaid();

double _journalDeltaForAccount(String code) {
  double sum = 0;
  for (final je in journalEntries) {
    for (final line in je.lines) {
      if (line.accountCode == code) {
        sum += line.debit - line.credit;
      }
    }
  }
  return sum;
}

double accountBalance(String code) {
  final jDelta = _journalDeltaForAccount(code);
  switch (code) {
    case kVatPaidAccountCode:
      return vatTotalPaid() + jDelta;
    case kVatCollectedAccountCode:
      return vatCollectedFromInvoices() - jDelta;
    case kZakatProvisionAccountCode:
      return -jDelta;
    case kZakatExpenseAccountCode:
      final vZakat = vouchers.where((v) => v.type == 'سند صرف' && v.accountCode == kZakatExpenseAccountCode).fold(0.0, (s, v) => s + v.amount);
      return vZakat + jDelta;
    case '11':
      final cashSales = savedInvoices
          .where((e) => e.type == 'فاتورة مبيعات' && e.payment == 'نقدي')
          .fold(0.0, (s, e) => s + (e.paidAmount > 0 ? e.paidAmount : e.total));
      final cashReturns = savedInvoices
          .where((e) => e.type == 'مردود مبيعات' && e.payment == 'نقدي')
          .fold(0.0, (s, e) => s + e.total);
      final cashPurchases = savedInvoices
          .where((e) => e.type == 'فاتورة مشتريات' && e.payment == 'نقدي')
          .fold(0.0, (s, e) => s + (e.paidAmount > 0 ? e.paidAmount : e.total));
      final vCash = vouchers
          .where((v) => v.accountCode == '11')
          .fold(0.0, (s, v) => s + (v.type == 'سند قبض' ? v.amount : -v.amount));
      return cashSales - cashReturns - cashPurchases + vCash + jDelta;
    case '12':
      final bankSales = savedInvoices
          .where((e) => e.type == 'فاتورة مبيعات' && (e.payment == 'شبكة' || e.payment == 'تحويل'))
          .fold(0.0, (s, e) => s + (e.paidAmount > 0 ? e.paidAmount : e.total));
      final vBank = vouchers
          .where((v) => v.accountCode == '12')
          .fold(0.0, (s, v) => s + (v.type == 'سند قبض' ? v.amount : -v.amount));
      return bankSales + vBank + jDelta;
    case '13':
      return allItems.fold(0.0, (s, it) => s + (it.stock < 0 ? 0 : it.stock) * it.avgCost) + jDelta;
    case '14':
      final creditSales = savedInvoices
          .where((e) => e.type == 'فاتورة مبيعات' && e.payment == 'آجل')
          .fold(0.0, (s, e) => s + (e.remaining > 0 ? e.remaining : e.total));
      final vRec = vouchers
          .where((v) => v.accountCode == '14')
          .fold(0.0, (s, v) => s + (v.type == 'سند قبض' ? -v.amount : v.amount));
      return creditSales + vRec + jDelta;
    case '21':
      final creditPurchases = savedInvoices
          .where((e) => e.type == 'فاتورة مشتريات' && e.payment == 'آجل')
          .fold(0.0, (s, e) => s + (e.remaining > 0 ? e.remaining : e.total));
      final vPay = vouchers
          .where((v) => v.accountCode == '21')
          .fold(0.0, (s, v) => s + (v.type == 'سند صرف' ? -v.amount : v.amount));
      return creditPurchases + vPay + jDelta;
    case '41':
      return savedInvoices.where((e) => e.type == 'فاتورة مبيعات').fold(0.0, (s, e) => s + e.subTotal) - jDelta;
    case '42':
      return savedInvoices.where((e) => e.type == 'مردود مبيعات').fold(0.0, (s, e) => s + e.subTotal) + jDelta;
    default:
      if (code == '5' || _isExpenseAccountCode(code)) {
        final vExp = vouchers
            .where((v) => v.type == 'سند صرف' && (code == '5' ? _isExpenseAccountCode(v.accountCode) : v.accountCode == code))
            .fold(0.0, (s, v) => s + (v.amount - voucherTaxAmount(v)));
        if (code == '5') {
          double expJournal = 0;
          for (final je in journalEntries) {
            for (final l in je.lines) {
              if (_isExpenseAccountCode(l.accountCode)) expJournal += l.debit - l.credit;
            }
          }
          return vExp + expJournal;
        }
        return vExp + jDelta;
      }
      return vouchers.where((v) => v.accountCode == code).fold(0.0, (s, v) => s + (v.type == 'سند قبض' ? v.amount : -v.amount)) + jDelta;
  }
}

double zakatBaseAmount() {
  final currentAssets = accountBalance('11') + accountBalance('12') + accountBalance('13') + accountBalance('14');
  final currentLiabilities = accountBalance('21') + (vatNetPayable() > 0 ? vatNetPayable() : 0);
  final base = currentAssets - currentLiabilities;
  return base > 0 ? base : 0;
}

double zakatEstimatedDue() => zakatBaseAmount() * (zakatRate / 100);

Future<void> saveData() async {
  ensureTaxAccountsInTree();
  final p = await SharedPreferences.getInstance();
  await p.setString('items', jsonEncode(allItems.map((e) => {
    'id': e.id, 'name': e.name, 'nameEn': e.nameEn, 'number': e.number, 'barcode': e.barcode, 'unit': e.unit,
    'buy': e.buy, 'sell': e.sell, 'stock': e.stock, 'location': e.location, 'altNumbers': e.altNumbers,
    'altIds': e.altIds, 'avgCost': e.avgCost, 'lastBuy': e.lastBuy, 'lastSell': e.lastSell,
    'lastSupplier': e.lastSupplier, 'lastPurchaseDate': e.lastPurchaseDate, 'lastSaleDate': e.lastSaleDate,
  }).toList()));
  await p.setString('customers', jsonEncode(customers.map((e) => {'name': e.name, 'phone': e.phone, 'taxNumber': e.taxNumber}).toList()));
  await p.setString('suppliers', jsonEncode(suppliers.map((e) => {'name': e.name, 'phone': e.phone, 'taxNumber': e.taxNumber}).toList()));
  await p.setString('accounts', jsonEncode(accounts.map((e) => {'code': e.code, 'name': e.name}).toList()));
  await p.setString('vouchers', jsonEncode(vouchers.map((e) => {
    'id': e.id, 'type': e.type, 'accountCode': e.accountCode, 'name': e.name, 'amount': e.amount, 'note': e.note,
    'date': e.date.toIso8601String(), 'vatIncluded': e.vatIncluded,
  }).toList()));
  await p.setString('journal_entries', jsonEncode(journalEntries.map((e) => {
    'id': e.id,
    'no': e.no,
    'description': e.description,
    'date': e.date.toIso8601String(),
    'isZakatEntry': e.isZakatEntry,
    'lines': e.lines.map((l) => {
      'accountCode': l.accountCode,
      'debit': l.debit,
      'credit': l.credit,
      'memo': l.memo,
    }).toList(),
  }).toList()));
  await p.setString('invoices', jsonEncode(savedInvoices.map((e) => {
    'no': e.no, 'type': e.type, 'branch': e.branch, 'party': e.party, 'payment': e.payment,
    'paidAmount': e.paidAmount, 'sellerName': e.sellerName, 'sellerTax': e.sellerTax, 'buyerTax': e.buyerTax, 'phone': e.phone,
    'extraDisc': e.effectiveExtraDisc, 'extraDiscValue': e.extraDiscValue, 'extraDiscPercent': e.extraDiscPercent,
    'discAfterTax': e.discAfterTax, 'received': e.received, 'date': e.date.toIso8601String(),
    'rows': e.rows.map((r) => {
      'itemId': r.item?.id, 'barcode': r.item?.barcode, 'qty': r.qty, 'price': r.price,
      'discPercent': r.discPercent, 'discAmount': r.discAmount, 'deductions': r.deductions,
      'note': r.note, 'displayName': r.displayName,
    }).toList(),
  }).toList()));
  await p.setString('settings', jsonEncode({
    'companyName': companyName, 'companyPhone': companyPhone, 'companyAddress': companyAddress,
    'companyTax': companyTax, 'userName': userName, 'taxRate': taxRate, 'zakatRate': zakatRate,
  }));
}

Future<void> loadData() async {
  final p = await SharedPreferences.getInstance();
  var s = p.getString('settings');
  if (s != null) {
    var m = jsonDecode(s);
    companyName = m['companyName'] ?? companyName;
    companyPhone = m['companyPhone'] ?? '';
    companyAddress = m['companyAddress'] ?? '';
    companyTax = m['companyTax'] ?? '';
    userName = m['userName'] ?? userName;
    taxRate = (m['taxRate'] as num? ?? 15).toDouble();
    zakatRate = (m['zakatRate'] as num? ?? 2.5).toDouble();
  }
  s = p.getString('items');
  if (s != null) {
    allItems = (jsonDecode(s) as List).map((e) {
      final legacyAlts = List<String>.from(e['altIds'] ?? e['altBarcodes'] ?? []);
      return Item(
        id: e['id'],
        name: e['name'],
        nameEn: e['nameEn'] ?? '',
        number: e['number'],
        barcode: e['barcode'],
        unit: e['unit'],
        buy: (e['buy'] as num).toDouble(),
        sell: (e['sell'] as num).toDouble(),
        stock: e['stock'],
        location: e['location'],
        altNumbers: e['altNumbers'] ?? '',
        altIds: legacyAlts,
        avgCost: (e['avgCost'] as num?)?.toDouble(),
        lastBuy: (e['lastBuy'] as num?)?.toDouble(),
        lastSell: (e['lastSell'] as num?)?.toDouble(),
        lastSupplier: e['lastSupplier'] ?? '',
        lastPurchaseDate: e['lastPurchaseDate'] ?? '',
        lastSaleDate: e['lastSaleDate'] ?? '',
      );
    }).toList();
  }
  s = p.getString('customers');
  if (s != null) customers = (jsonDecode(s) as List).map((e) => Party(e['name'], e['phone'] ?? '', e['taxNumber'] ?? '')).toList();
  s = p.getString('suppliers');
  if (s != null) suppliers = (jsonDecode(s) as List).map((e) => Party(e['name'], e['phone'] ?? '', e['taxNumber'] ?? '')).toList();
  s = p.getString('accounts');
  if (s != null) accounts = (jsonDecode(s) as List).map((e) => Account(e['code'], e['name'])).toList();
  ensureTaxAccountsInTree();
  s = p.getString('vouchers');
  if (s != null) {
    vouchers = (jsonDecode(s) as List).map((e) {
      final rawAcc = (e['accountCode'] ?? e['account'] ?? '').toString();
      final code = rawAcc.contains(' - ') ? rawAcc.split(' - ').first.trim() : rawAcc;
      final defaultVat = code != '52' && code != kZakatExpenseAccountCode;
      return Voucher(
        id: e['id'],
        type: e['type'],
        accountCode: code,
        name: e['name'],
        amount: (e['amount'] as num).toDouble(),
        note: e['note'],
        date: DateTime.parse(e['date']),
        vatIncluded: e['vatIncluded'] as bool? ?? defaultVat,
      );
    }).toList();
  }
  s = p.getString('journal_entries');
  if (s != null) {
    journalEntries = (jsonDecode(s) as List).map((e) {
      final lines = (e['lines'] as List? ?? []).map((l) => JournalLine(
        accountCode: (l['accountCode'] ?? '').toString(),
        debit: (l['debit'] as num? ?? 0).toDouble(),
        credit: (l['credit'] as num? ?? 0).toDouble(),
        memo: l['memo'] ?? '',
      )).toList();
      return JournalEntry(
        id: e['id'],
        no: e['no'] ?? '',
        description: e['description'] ?? '',
        date: DateTime.tryParse(e['date'] ?? '') ?? DateTime.now(),
        lines: lines,
        isZakatEntry: e['isZakatEntry'] as bool? ?? false,
      );
    }).toList();
  }
  s = p.getString('invoices');
  if (s != null) {
    savedInvoices = (jsonDecode(s) as List).map((e) {
      var rows = (e['rows'] as List).map((r) {
        final itemId = r['itemId'];
        final barcode = r['barcode'];
        var m = itemId != null ? allItems.where((i) => i.id == itemId) : const Iterable<Item>.empty();
        if (m.isEmpty && barcode != null) {
          m = allItems.where((i) => i.barcode == barcode);
        }
        return InvRow(
          item: m.isEmpty ? null : m.first,
          qty: (r['qty'] as num).toDouble(),
          price: (r['price'] as num).toDouble(),
          discPercent: (r['discPercent'] as num? ?? 0).toDouble(),
          discAmount: (r['discAmount'] as num? ?? 0).toDouble(),
          deductions: (r['deductions'] as num? ?? 0).toDouble(),
          note: r['note'] ?? '',
          displayName: r['displayName'] ?? '',
        );
      }).toList();
      final ed = (e['extraDisc'] as num? ?? 0).toDouble();
      return InvoiceData(
        no: e['no'],
        type: e['type'],
        rows: rows,
        date: DateTime.parse(e['date']),
        branch: e['branch'],
        party: e['party'] ?? '',
        payment: e['payment'] ?? 'نقدي',
        phone: e['phone'] ?? '',
        sellerName: e['sellerName'] ?? '',
        sellerTax: e['sellerTax'] ?? '',
        buyerTax: e['buyerTax'] ?? '',
        extraDisc: ed,
        extraDiscValue: (e['extraDiscValue'] as num?)?.toDouble() ?? ed,
        extraDiscPercent: (e['extraDiscPercent'] as num?)?.toDouble() ?? 0,
        discAfterTax: (e['discAfterTax'] as num? ?? 0).toDouble(),
        received: e['received'] ?? false,
        paidAmount: (e['paidAmount'] as num? ?? 0).toDouble(),
      );
    }).toList();
  }
}

InputDecoration dec(String label) => InputDecoration(
  labelText: label, border: const OutlineInputBorder(), filled: true, fillColor: Colors.white, isDense: true,
);
bool isWide(BuildContext c) => MediaQuery.of(c).size.width >= 700;

String invoiceText(InvoiceData e) {
  var b = StringBuffer();
  b.writeln(e.sellerName.isNotEmpty ? e.sellerName : companyName);
  if (companyAddress.isNotEmpty) b.writeln(companyAddress);
  if (companyPhone.isNotEmpty) b.writeln('جوال: $companyPhone');
  final sTax = e.sellerTax.isNotEmpty ? e.sellerTax : companyTax;
  if (sTax.isNotEmpty) b.writeln('الرقم الضريبي: $sTax');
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
  b.writeln('الصافي: ${fmt(e.subTotal)}');
  b.writeln('الضريبة $taxRate%: ${fmt(e.tax)}');
  if (e.discAfterTax > 0) b.writeln('خصم بعد الضريبة: ${fmt(e.discAfterTax)}');
  b.writeln('الإجمالي: ${fmt(e.total)}');
  return b.toString();
}

Widget _invRow(String a, String b, {bool bold = false}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 3),
  child: Row(children: [
    Expanded(child: Text(a, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal))),
    Text(b, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal, color: bold ? kGreen : Colors.black)),
  ]),
);

void showInvoiceDialog(BuildContext context, InvoiceData e) {
  final sName = e.sellerName.isNotEmpty ? e.sellerName : companyName;
  final sTax = e.sellerTax.isNotEmpty ? e.sellerTax : companyTax;
  showDialog(
    context: context,
    builder: (_) => AlertDialog(
      contentPadding: const EdgeInsets.all(14),
      content: SingleChildScrollView(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: SizedBox(
            width: 340,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(14)),
                child: Column(children: [
                  Text(sName, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                  if (companyAddress.isNotEmpty) Text(companyAddress, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  if (companyPhone.isNotEmpty) Text('جوال: $companyPhone', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  if (sTax.isNotEmpty) Text('الرقم الضريبي: $sTax', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                  const SizedBox(height: 8),
                  Text('${e.type} رقم ${e.no}', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
                ]),
              ),
              const SizedBox(height: 10),
              _invRow('التاريخ', '${e.date.day}/${e.date.month}/${e.date.year}'),
              _invRow('الفرع', e.branch),
              _invRow('الاسم', e.party.isEmpty ? 'عميل نقدي' : e.party),
              _invRow('الدفع', e.payment),
              const Divider(thickness: 1.2),
              for (int i = 0; i < e.rows.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      Expanded(child: Text('${i + 1}. ${e.rows[i].name}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
                      Text(fmt(e.rows[i].net), style: const TextStyle(fontWeight: FontWeight.bold, color: kGreen)),
                    ]),
                    Text('${e.rows[i].item?.number ?? ''}   •   ${e.rows[i].qty.toStringAsFixed(0)} × ${fmt(e.rows[i].price)}', style: const TextStyle(color: Colors.grey, fontSize: 13)),
                    if ((e.rows[i].item?.barcode ?? '').isNotEmpty)
                      Align(alignment: Alignment.center, child: Padding(padding: const EdgeInsets.only(top: 4), child: barcode128(e.rows[i].item!.barcode, height: 34, unit: 1.1))),
                  ]),
                ),
              const Divider(thickness: 1.2),
              _invRow('الصافي', fmt(e.subTotal)),
              _invRow('الضريبة $taxRate%', fmt(e.tax)),
              if (e.discAfterTax > 0) _invRow('خصم بعد الضريبة', fmt(e.discAfterTax)),
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: kGreenLight, borderRadius: BorderRadius.circular(12)),
                child: Row(children: [
                  const Expanded(child: Text('الإجمالي', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
                  Text(fmt(e.total), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: kGreen)),
                ]),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () {
                  final qr = zatcaQrData(e);
                  final warn = zatcaValidationMessage(e);
                  showDialog(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('QR فاتورة ضريبية (ZATCA)'),
                      content: SizedBox(
                        width: 260,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (warn.isNotEmpty)
                              Container(
                                margin: const EdgeInsets.only(bottom: 10),
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(color: Colors.amber.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.amber.shade400)),
                                child: Text(warn, style: const TextStyle(color: Colors.brown, fontSize: 12, fontWeight: FontWeight.bold)),
                              ),
                            SizedBox(
                              width: 210,
                              height: 210,
                              child: FutureBuilder<Uint8List>(
                                future: _renderQrPng(qr),
                                builder: (context, snap) {
                                  if (snap.connectionState != ConnectionState.done) {
                                    return const Center(child: CircularProgressIndicator());
                                  }
                                  if (snap.hasError || !snap.hasData) {
                                    return const Center(child: Text('تعذر توليد QR', style: TextStyle(color: kRed)));
                                  }
                                  return Image.memory(snap.data!, fit: BoxFit.contain);
                                },
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(_zatcaUtcTimestamp(e.date), style: const TextStyle(color: Colors.grey, fontSize: 11)),
                          ],
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: qr));
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم نسخ بيانات QR (Base64)')));
                          },
                          child: const Text('نسخ TLV'),
                        ),
                        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إغلاق')),
                      ],
                    ),
                  );
                },
                icon: const Icon(Icons.qr_code_2),
                label: const Text('عرض رمز QR الضريبي'),
              ),
              const SizedBox(height: 10),
              Center(child: barcode128(e.no)),
              const SizedBox(height: 6),
              const Text('شكرا لتعاملكم معنا', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
            ]),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إغلاق')),
        TextButton(onPressed: () async { final d = await invoicePdf(e); await Printing.layoutPdf(onLayout: (_) async => d); }, child: const Text('طباعة PDF')),
        TextButton(onPressed: () async { final d = await invoicePdf(e); await Printing.sharePdf(bytes: d, filename: 'invoice-${e.no}.pdf'); }, child: const Text('إرسال PDF')),
        ElevatedButton.icon(onPressed: () { Clipboard.setData(ClipboardData(text: invoiceText(e))); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('اتنسخت، الصقها في واتساب'))); }, icon: const Icon(Icons.copy), label: const Text('نسخ للواتساب')),
      ],
    ),
  );
}

Future<Uint8List> invoicePdf(InvoiceData e) async {
  final font = await loadArabicFont();
  final doc = pw.Document();
  final qrPayload = zatcaQrData(e);
  final sName = e.sellerName.isNotEmpty ? e.sellerName : companyName;
  final sTax = e.sellerTax.isNotEmpty ? e.sellerTax : companyTax;
  pw.TextStyle st(double s, {bool b = false, PdfColor? c}) =>
      pw.TextStyle(font: font, fontSize: s, fontWeight: b ? pw.FontWeight.bold : pw.FontWeight.normal, color: c);
  pw.Widget line(String a, String b, {bool bold = false}) => pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 2),
    child: pw.Row(children: [pw.Expanded(child: pw.Text(a, style: st(bold ? 15 : 13, b: bold))), pw.Text(b, style: st(bold ? 15 : 13, b: bold))]),
  );
  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    margin: const pw.EdgeInsets.all(28),
    build: (_) => [
      pw.Directionality(
        textDirection: pw.TextDirection.rtl,
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF1B5E20), borderRadius: pw.BorderRadius.all(pw.Radius.circular(12))),
            child: pw.Column(children: [
              pw.Text(sName, style: st(24, b: true, c: PdfColors.white)),
              if (companyAddress.isNotEmpty) pw.Text(companyAddress, style: st(12, c: PdfColors.white)),
              if (companyPhone.isNotEmpty) pw.Text('جوال: $companyPhone', style: st(12, c: PdfColors.white)),
              if (sTax.isNotEmpty) pw.Text('الرقم الضريبي: $sTax', style: st(12, c: PdfColors.white)),
              pw.SizedBox(height: 8),
              pw.Text('${e.type} رقم ${e.no}', style: st(18, b: true, c: PdfColors.white)),
            ]),
          ),
          pw.SizedBox(height: 12),
          line('التاريخ', '${e.date.day}/${e.date.month}/${e.date.year}'),
          line('الفرع', e.branch),
          line('الاسم', e.party.isEmpty ? 'عميل نقدي' : e.party),
          line('الدفع', e.payment),
          pw.Divider(thickness: 1.2),
          for (int i = 0; i < e.rows.length; i++)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 6),
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.stretch, children: [
                pw.Row(children: [
                  pw.Expanded(child: pw.Text('${i + 1}. ${e.rows[i].name}', style: st(15, b: true))),
                  pw.Text(fmt(e.rows[i].net), style: st(15, b: true)),
                ]),
                pw.Text('${e.rows[i].item?.number ?? ''}   -   ${e.rows[i].qty.toStringAsFixed(0)} x ${fmt(e.rows[i].price)}', style: st(12, c: PdfColors.grey700)),
                if ((e.rows[i].item?.barcode ?? '').isNotEmpty)
                  pw.Center(child: pw.Padding(padding: const pw.EdgeInsets.only(top: 4), child: pw.BarcodeWidget(data: e.rows[i].item!.barcode, barcode: pw.Barcode.code128(), width: 150, height: 38, drawText: true))),
              ]),
            ),
          pw.Divider(thickness: 1.2),
          line('الصافي', fmt(e.subTotal)),
          line('الضريبة $taxRate%', fmt(e.tax)),
          if (e.discAfterTax > 0) line('خصم بعد الضريبة', fmt(e.discAfterTax)),
          pw.Container(
            margin: const pw.EdgeInsets.only(top: 8),
            padding: const pw.EdgeInsets.all(12),
            decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFE8F5E9), borderRadius: pw.BorderRadius.all(pw.Radius.circular(10))),
            child: pw.Row(children: [pw.Expanded(child: pw.Text('الإجمالي', style: st(17, b: true))), pw.Text(fmt(e.total), style: st(19, b: true))]),
          ),
          pw.SizedBox(height: 16),
          pw.Row(mainAxisAlignment: pw.MainAxisAlignment.spaceEvenly, children: [
            pw.Column(children: [
              pw.BarcodeWidget(data: qrPayload, barcode: pw.Barcode.qrCode(), width: 110, height: 110),
              pw.SizedBox(height: 4),
              pw.Text('QR ضريبي', style: st(11, c: PdfColors.grey700)),
            ]),
            pw.Column(children: [
              pw.BarcodeWidget(data: e.no, barcode: pw.Barcode.code128(), width: 170, height: 52, drawText: true),
              pw.SizedBox(height: 4),
              pw.Text('رقم الفاتورة', style: st(11, c: PdfColors.grey700)),
            ]),
          ]),
          pw.SizedBox(height: 8),
          pw.Center(child: pw.Text('شكرا لتعاملكم معنا', style: st(12, c: PdfColors.grey700))),
        ]),
      ),
    ],
  ));
  return doc.save();
}

class AlAmanaApp extends StatefulWidget {
  const AlAmanaApp({super.key});
  @override
  State<AlAmanaApp> createState() => _AppState();
}

class _AppState extends State<AlAmanaApp> {
  String page = 'الرئيسية';
  InvoiceData? editingInvoice;
  DateTime today = DateTime.now();

  @override
  void initState() {
    super.initState();
    ensureTaxAccountsInTree();
    loadData().then((_) {
      if (mounted) setState(() {});
    });
  }

  bool _isToday(DateTime d) => d.year == today.year && d.month == today.month && d.day == today.day;
  bool _isMonth(DateTime d) => d.year == today.year && d.month == today.month;
  List<InvoiceData> _list(bool month, String type) =>
      savedInvoices.where((e) => (month ? _isMonth(e.date) : _isToday(e.date)) && e.type == type).toList();
  double _sum(List<InvoiceData> l) => l.fold(0.0, (s, e) => s + e.total);
  void _open(String p) => setState(() {
    editingInvoice = null;
    page = p;
  });

  void _openEditInvoice(InvoiceData inv) => setState(() {
    editingInvoice = inv;
    page = inv.type;
  });

  Widget _body() {
    switch (page) {
      case 'الرئيسية': return _home();
      case 'فاتورة مبيعات':
      case 'مردود مبيعات':
      case 'فاتورة مشتريات':
      case 'مردود مشتريات':
      case 'طلب شراء':
        return InvoiceWidget(
          key: ValueKey('$page-${editingInvoice?.no ?? 'new'}'),
          type: page,
          initialInvoice: editingInvoice,
          onSaved: () => setState(() => editingInvoice = null),
        );
      case 'طلبات الشراء': return ReportsWidget(key: ValueKey(page), filter: 'طلب شراء', onChanged: () => setState(() {}), onEdit: _openEditInvoice);
      case 'تقارير مبيعات': return ReportsWidget(key: ValueKey(page), filter: 'مبيعات', onChanged: () => setState(() {}), onEdit: _openEditInvoice);
      case 'تقارير مشتريات': return ReportsWidget(key: ValueKey(page), filter: 'مشتريات', onChanged: () => setState(() {}), onEdit: _openEditInvoice);
      case 'تقارير': return ReportsWidget(key: ValueKey(page), filter: '', onChanged: () => setState(() {}), onEdit: _openEditInvoice);
      case 'إضافة أصناف': return const BulkAddWidget();
      case 'إضافة صنف': return const InventoryWidget(mode: 'add');
      case 'تعديل أصناف': return const InventoryWidget(mode: 'edit');
      case 'جرد المخزون': return const InventoryWidget(mode: 'jard');
      case 'طباعة باركود بالرف': return const AppBarcodeWidget(byShelf: true);
      case 'طباعة باركود بالباركود': return const AppBarcodeWidget(byShelf: false);
      case 'العملاء': return PartiesWidget(isCustomer: true, onChanged: () => setState(() {}));
      case 'الموردين': return PartiesWidget(isCustomer: false, onChanged: () => setState(() {}));
      case 'شجرة الحسابات': return const AccountsWidget();
      case 'قيود يومية': return JournalWidget(onChanged: () => setState(() {}));
      case 'سندات صرف': return VoucherWidget(type: 'سند صرف', onChanged: () => setState(() {}));
      case 'سندات قبض': return VoucherWidget(type: 'سند قبض', onChanged: () => setState(() {}));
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
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 1,
          automaticallyImplyLeading: !wide,
          title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(editingInvoice != null ? 'تعديل ${editingInvoice!.type} #${editingInvoice!.no}' : page, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 19)),
            Text('$companyName - ${today.day}/${today.month}/${today.year}', style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ]),
          actions: [
            Padding(
              padding: const EdgeInsets.only(left: 14),
              child: CircleAvatar(backgroundColor: kGreen, child: Text(userName.isEmpty ? 'م' : userName[0], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))),
            ),
          ],
        ),
        drawer: wide ? null : Drawer(width: 295, child: _sideMenu()),
        body: wide ? Row(children: [SizedBox(width: 265, child: _sideMenu()), Expanded(child: _body())]) : _body(),
      ),
    );
  }

  Widget _sideMenu() => Container(
    color: const Color(0xFF0F2A12),
    child: SafeArea(
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(14)), child: const Icon(Icons.store, color: Colors.white, size: 28)),
            const SizedBox(width: 10),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(companyName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 19)),
              Text(userName, style: const TextStyle(color: Colors.white54, fontSize: 12)),
            ])),
          ]),
        ),
        Expanded(
          child: ListView(children: [
            _group('المبيعات', Icons.point_of_sale, [_item('الرئيسية', Icons.home), _item('العملاء', Icons.people), _item('فاتورة مبيعات', Icons.receipt), _item('مردود مبيعات', Icons.undo), _item('تقارير مبيعات', Icons.bar_chart)]),
            _group('المشتريات', Icons.shopping_cart, [_item('طلب شراء', Icons.assignment), _item('الموردين', Icons.local_shipping), _item('طلبات الشراء', Icons.assignment_turned_in), _item('فاتورة مشتريات', Icons.receipt_long), _item('مردود مشتريات', Icons.undo), _item('تقارير مشتريات', Icons.bar_chart), _item('إضافة أصناف', Icons.playlist_add)]),
            _group('المخزون', Icons.inventory, [_item('إضافة صنف', Icons.add_box), _item('تعديل أصناف', Icons.edit), _item('جرد المخزون', Icons.fact_check), _item('طباعة باركود بالرف', Icons.shelves), _item('طباعة باركود بالباركود', Icons.qr_code_2)]),
            _group('الحسابات', Icons.account_balance, [_item('شجرة الحسابات', Icons.account_tree), _item('قيود يومية', Icons.menu_book), _item('سندات صرف', Icons.outbox), _item('سندات قبض', Icons.inbox), _item('تقارير', Icons.assessment)]),
            const Divider(color: Colors.white24, indent: 16, endIndent: 16),
            _item('الإعدادات', Icons.settings),
            ListTile(leading: const Icon(Icons.exit_to_app, color: Colors.redAccent), title: const Text('خروج من التطبيق', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)), onTap: () => SystemNavigator.pop()),
          ]),
        ),
        const Padding(padding: EdgeInsets.all(14), child: Text('النسخة 1.7.2', style: TextStyle(color: Colors.white54, fontSize: 12))),
      ]),
    ),
  );

  Widget _group(String t, IconData icon, List<Widget> ch) => Theme(
    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
    child: ExpansionTile(leading: Icon(icon, color: Colors.white), title: Text(t, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)), iconColor: Colors.white, collapsedIconColor: Colors.white70, children: ch),
  );

  Widget _item(String t, IconData icon) {
    bool sel = page == t && editingInvoice == null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 3),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        tileColor: sel ? Colors.white : Colors.transparent,
        leading: Icon(icon, color: sel ? kGreen : Colors.white70),
        title: Text(t, style: TextStyle(color: sel ? kGreen : Colors.white, fontWeight: sel ? FontWeight.bold : FontWeight.normal)),
        onTap: () {
          _open(t);
          if (!isWide(context)) Navigator.pop(context);
        },
      ),
    );
  }

  Widget _home() {
    bool wide = isWide(context);
    var ts = _list(false, 'فاتورة مبيعات'), ms = _list(true, 'فاتورة مبيعات'), tp = _list(false, 'فاتورة مشتريات'), mp = _list(true, 'فاتورة مشتريات');
    double profit = ts.fold(0.0, (s, e) => s + e.profit);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(gradient: const LinearGradient(colors: [kGreen, Color(0xFF2E7D32)]), borderRadius: BorderRadius.circular(18)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('أهلا بيك يا $userName', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 21)),
            const SizedBox(height: 6),
            Text('صافي اليوم: ${fmt0(_sum(ts) - _sum(tp))}', style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
          ]),
        ),
        const SizedBox(height: 14),
        GridView.count(
          shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: wide ? 4 : 2, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: wide ? 1.7 : 1.45,
          children: [
            _card('مبيعات اليوم', _sum(ts), '${ts.length} فاتورة', kGreen, Icons.point_of_sale),
            _card('مبيعات الشهر', _sum(ms), '${ms.length} فاتورة', kBlue, Icons.calendar_month),
            _card('أرباح اليوم', profit, 'صافي', kRed, Icons.trending_up),
            _card('مشتريات اليوم', _sum(tp), '${tp.length} فاتورة', kOrange, Icons.shopping_cart),
            _card('مشتريات الشهر', _sum(mp), '${mp.length} فاتورة', kTeal, Icons.local_shipping),
            _card('أصناف المخزون', allItems.length.toDouble(), 'صنف', kPurple, Icons.inventory_2),
          ],
        ),
        const SizedBox(height: 18),
        const Text('العمليات الرئيسية', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 19)),
        const SizedBox(height: 10),
        GridView.count(
          shrinkWrap: true, physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: wide ? 5 : 3, crossAxisSpacing: 10, mainAxisSpacing: 10, childAspectRatio: 1.05,
          children: [
            _tile('فاتورة مبيعات', Icons.receipt, kGreen), _tile('طلب شراء', Icons.assignment, kOrange), _tile('تقارير مبيعات', Icons.bar_chart, kPurple),
            _tile('فاتورة مشتريات', Icons.local_shipping, kBlue), _tile('إضافة أصناف', Icons.playlist_add, kTeal), _tile('تعديل أصناف', Icons.edit, kGreen),
            _tile('جرد المخزون', Icons.fact_check, kOrange), _tile('قيود يومية', Icons.menu_book, kPurple), _tile('شجرة الحسابات', Icons.account_tree, kBlue), _tile('الإعدادات', Icons.settings, kRed),
          ],
        ),
      ]),
    );
  }

  Widget _card(String t, double v, String sub, Color c, IconData icon) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(icon, color: c, size: 26), const SizedBox(height: 8),
      Text(t, style: const TextStyle(color: Colors.grey, fontSize: 13)),
      Text(fmt0(v), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
      Text(sub, style: const TextStyle(color: Colors.grey, fontSize: 12)),
    ]),
  );

  Widget _tile(String t, IconData icon, Color c) => InkWell(
    onTap: () => _open(t),
    child: Container(
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: c.withValues(alpha: 0.12), shape: BoxShape.circle), child: Icon(icon, color: c, size: 26)),
        const SizedBox(height: 8),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: Text(t, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13))),
      ]),
    ),
  );
}

class JournalWidget extends StatefulWidget {
  final VoidCallback onChanged;
  const JournalWidget({super.key, required this.onChanged});
  @override
  State<JournalWidget> createState() => _JournalState();
}

class _JournalState extends State<JournalWidget> {
  final descCtrl = TextEditingController();
  final zakatAmountCtrl = TextEditingController();
  String zakatSettlementAcc = '11';
  List<_DraftLine> draftLines = [
    _DraftLine(accountCode: '54', debit: 0, credit: 0),
    _DraftLine(accountCode: '23', debit: 0, credit: 0),
  ];

  @override
  void initState() {
    super.initState();
    ensureTaxAccountsInTree();
    final est = zakatEstimatedDue();
    zakatAmountCtrl.text = est > 0 ? est.toStringAsFixed(2) : '';
  }

  @override
  void dispose() {
    descCtrl.dispose();
    zakatAmountCtrl.dispose();
    for (final l in draftLines) {
      l.dispose();
    }
    super.dispose();
  }

  double get _draftDebit => draftLines.fold(0.0, (s, l) => s + (double.tryParse(l.debitCtrl.text) ?? 0));
  double get _draftCredit => draftLines.fold(0.0, (s, l) => s + (double.tryParse(l.creditCtrl.text) ?? 0));

  Future<void> _saveJournal() async {
    final lines = draftLines.map((l) => JournalLine(
      accountCode: l.accountCode,
      debit: double.tryParse(l.debitCtrl.text) ?? 0,
      credit: double.tryParse(l.creditCtrl.text) ?? 0,
      memo: l.memoCtrl.text.trim(),
    )).where((l) => l.debit > 0 || l.credit > 0).toList();

    final entry = JournalEntry(
      no: 'JE-${journalEntries.length + 101}',
      description: descCtrl.text.trim().isEmpty ? 'قيد يومية' : descCtrl.text.trim(),
      date: DateTime.now(),
      lines: lines,
    );

    if (!entry.isBalanced) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('القيد غير متوازن: يجب أن يساوي المدين الدائن وأكبر من صفر')));
      return;
    }

    setState(() {
      journalEntries.add(entry);
      descCtrl.clear();
      for (final l in draftLines) {
        l.debitCtrl.clear();
        l.creditCtrl.clear();
        l.memoCtrl.clear();
      }
    });
    await saveData();
    if (!mounted) return;
    widget.onChanged();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم ترحيل القيد ${entry.no}')));
  }

  void _editJournalDialog(JournalEntry entry) {
    final sortedAccs = [...accounts]..sort((a, b) => _compareAccountCodes(a.code, b.code));
    final editDesc = TextEditingController(text: entry.description);
    final editLines = entry.lines
        .map((l) => _DraftLine(accountCode: l.accountCode, debit: l.debit, credit: l.credit, memo: l.memo))
        .toList();
    if (editLines.length < 2) {
      editLines.add(_DraftLine(accountCode: sortedAccs.first.code));
    }
    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setD) {
          final dSum = editLines.fold(0.0, (s, l) => s + (double.tryParse(l.debitCtrl.text) ?? 0));
          final cSum = editLines.fold(0.0, (s, l) => s + (double.tryParse(l.creditCtrl.text) ?? 0));
          final diff = (dSum - cSum).abs();
          return AlertDialog(
            title: Text('تعديل القيد ${entry.no}'),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  TextField(controller: editDesc, decoration: dec('بيان القيد')),
                  const SizedBox(height: 10),
                  for (int i = 0; i < editLines.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(children: [
                        Expanded(
                          flex: 3,
                          child: DropdownButtonFormField<String>(
                            value: sortedAccs.any((a) => a.code == editLines[i].accountCode) ? editLines[i].accountCode : sortedAccs.first.code,
                            isExpanded: true,
                            decoration: dec('الحساب'),
                            items: sortedAccs.map((a) => DropdownMenuItem(value: a.code, child: Text('${a.code} - ${a.name}', overflow: TextOverflow.ellipsis))).toList(),
                            onChanged: (v) => setD(() => editLines[i].accountCode = v ?? sortedAccs.first.code),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(flex: 2, child: TextField(controller: editLines[i].debitCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('مدين'), onChanged: (_) => setD(() {}))),
                        const SizedBox(width: 6),
                        Expanded(flex: 2, child: TextField(controller: editLines[i].creditCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('دائن'), onChanged: (_) => setD(() {}))),
                        if (editLines.length > 2)
                          IconButton(icon: const Icon(Icons.close, color: kRed), onPressed: () => setD(() => editLines.removeAt(i).dispose())),
                      ]),
                    ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => setD(() => editLines.add(_DraftLine(accountCode: sortedAccs.first.code))),
                      icon: const Icon(Icons.add),
                      label: const Text('إضافة سطر'),
                    ),
                  ),
                  Row(children: [
                    Expanded(child: Text('مدين: ${fmt(dSum)}', style: const TextStyle(fontWeight: FontWeight.bold, color: kGreen))),
                    Expanded(child: Text('دائن: ${fmt(cSum)}', style: const TextStyle(fontWeight: FontWeight.bold, color: kBlue))),
                    Text('الفرق: ${fmt(diff)}', style: TextStyle(fontWeight: FontWeight.bold, color: diff < 0.005 ? kGreen : kRed)),
                  ]),
                ]),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('إغلاق')),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white),
                onPressed: () async {
                  final parsedLines = editLines.map((l) => JournalLine(
                    accountCode: l.accountCode,
                    debit: double.tryParse(l.debitCtrl.text) ?? 0,
                    credit: double.tryParse(l.creditCtrl.text) ?? 0,
                    memo: l.memoCtrl.text.trim(),
                  )).where((l) => l.debit > 0 || l.credit > 0).toList();
                  final candidate = JournalEntry(
                    id: entry.id,
                    no: entry.no,
                    description: editDesc.text.trim().isEmpty ? entry.description : editDesc.text.trim(),
                    date: entry.date,
                    lines: parsedLines,
                    isZakatEntry: entry.isZakatEntry,
                  );
                  if (!candidate.isBalanced) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('القيد غير متوازن: يجب أن يساوي المدين الدائن وأكبر من صفر')));
                    return;
                  }
                  setState(() {
                    final idx = journalEntries.indexOf(entry);
                    if (idx != -1) {
                      journalEntries[idx] = candidate;
                    } else {
                      final byId = journalEntries.indexWhere((e) => e.id == entry.id);
                      if (byId != -1) journalEntries[byId] = candidate;
                    }
                  });
                  await saveData();
                  if (!mounted) return;
                  widget.onChanged();
                  if (context.mounted) Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم تحديث القيد ${entry.no} وضبط الحسابات')));
                },
                child: const Text('حفظ التعديل'),
              ),
            ],
          );
        },
      ),
    ).whenComplete(() {
      editDesc.dispose();
      for (final l in editLines) {
        l.dispose();
      }
    });
  }

  Future<void> _postZakatProvision() async {
    final amt = double.tryParse(zakatAmountCtrl.text) ?? 0;
    if (amt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('أدخل مبلغ زكاة صحيح')));
      return;
    }
    final entry = JournalEntry(
      no: 'ZK-${journalEntries.length + 101}',
      description: 'إثبات مخصص الزكاة الشرعية ($zakatRate%)',
      date: DateTime.now(),
      isZakatEntry: true,
      lines: [
        JournalLine(accountCode: kZakatExpenseAccountCode, debit: amt, memo: 'مصروف الزكاة'),
        JournalLine(accountCode: kZakatProvisionAccountCode, credit: amt, memo: 'مخصص الزكاة المستحقة'),
      ],
    );
    setState(() => journalEntries.add(entry));
    await saveData();
    if (!mounted) return;
    widget.onChanged();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم إنشاء قيد الزكاة ${entry.no}')));
  }

  Future<void> _postZakatPayment() async {
    final amt = double.tryParse(zakatAmountCtrl.text) ?? 0;
    final provBal = accountBalance(kZakatProvisionAccountCode);
    final payAmt = amt > 0 ? amt : provBal;
    if (payAmt <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('لا يوجد رصيد مخصص زكاة للسداد')));
      return;
    }
    final entry = JournalEntry(
      no: 'ZP-${journalEntries.length + 101}',
      description: 'سداد مخصص الزكاة عبر ${accountDisplayName(zakatSettlementAcc)}',
      date: DateTime.now(),
      isZakatEntry: true,
      lines: [
        JournalLine(accountCode: kZakatProvisionAccountCode, debit: payAmt, memo: 'تخفيض مخصص الزكاة'),
        JournalLine(accountCode: zakatSettlementAcc, credit: payAmt, memo: 'سداد الزكاة'),
      ],
    );
    setState(() => journalEntries.add(entry));
    await saveData();
    if (!mounted) return;
    widget.onChanged();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم تسجيل قيد سداد الزكاة ${entry.no}')));
  }

  @override
  Widget build(BuildContext context) {
    ensureTaxAccountsInTree();
    final sortedAccs = [...accounts]..sort((a, b) => _compareAccountCodes(a.code, b.code));
    final diff = (_draftDebit - _draftCredit).abs();
    final zBase = zakatBaseAmount();
    final zEst = zakatEstimatedDue();
    final zProv = accountBalance(kZakatProvisionAccountCode);
    final zExp = accountBalance(kZakatExpenseAccountCode);

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('حاسبة وربط الزكاة المحاسبي', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17, color: kGreen)),
              const SizedBox(height: 8),
              Text('وعاء الزكاة التقديري: ${fmt(zBase)}  •  التقدير ($zakatRate%): ${fmt(zEst)}', style: const TextStyle(fontSize: 13)),
              Text('رصيد مخصص الزكاة (23): ${fmt(zProv)}  •  مصروف الزكاة (54): ${fmt(zExp)}', style: const TextStyle(fontSize: 13, color: kBlue)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextField(controller: zakatAmountCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('مبلغ قيد الزكاة'))),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: zakatSettlementAcc,
                    isExpanded: true,
                    decoration: dec('حساب السداد'),
                    items: const [
                      DropdownMenuItem(value: '11', child: Text('11 - الصندوق')),
                      DropdownMenuItem(value: '12', child: Text('12 - البنك')),
                    ],
                    onChanged: (v) => setState(() => zakatSettlementAcc = v ?? '11'),
                  ),
                ),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white),
                    onPressed: _postZakatProvision,
                    icon: const Icon(Icons.playlist_add_check),
                    label: const Text('قيد إثبات مخصص (54 / 23)'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _postZakatPayment,
                    icon: const Icon(Icons.payments),
                    label: const Text('قيد سداد الزكاة'),
                  ),
                ),
              ]),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Text('قيد يومية جديد', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
              const SizedBox(height: 10),
              TextField(controller: descCtrl, decoration: dec('بيان القيد')),
              const SizedBox(height: 10),
              for (int i = 0; i < draftLines.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(children: [
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<String>(
                        value: sortedAccs.any((a) => a.code == draftLines[i].accountCode) ? draftLines[i].accountCode : sortedAccs.first.code,
                        isExpanded: true,
                        decoration: dec('الحساب'),
                        items: sortedAccs.map((a) => DropdownMenuItem(value: a.code, child: Text('${a.code} - ${a.name}', overflow: TextOverflow.ellipsis))).toList(),
                        onChanged: (v) => setState(() => draftLines[i].accountCode = v ?? '11'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(flex: 2, child: TextField(controller: draftLines[i].debitCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('مدين'), onChanged: (_) => setState(() {}))),
                    const SizedBox(width: 6),
                    Expanded(flex: 2, child: TextField(controller: draftLines[i].creditCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('دائن'), onChanged: (_) => setState(() {}))),
                    if (draftLines.length > 2)
                      IconButton(icon: const Icon(Icons.close, color: kRed), onPressed: () => setState(() { draftLines.removeAt(i).dispose(); })),
                  ]),
                ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => setState(() => draftLines.add(_DraftLine(accountCode: '11'))),
                  icon: const Icon(Icons.add),
                  label: const Text('إضافة سطر'),
                ),
              ),
              Row(children: [
                Expanded(child: Text('مدين: ${fmt(_draftDebit)}', style: const TextStyle(fontWeight: FontWeight.bold, color: kGreen))),
                Expanded(child: Text('دائن: ${fmt(_draftCredit)}', style: const TextStyle(fontWeight: FontWeight.bold, color: kBlue))),
                Text('الفرق: ${fmt(diff)}', style: TextStyle(fontWeight: FontWeight.bold, color: diff < 0.005 ? kGreen : kRed)),
              ]),
              const SizedBox(height: 10),
              ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white, padding: const EdgeInsets.all(14)),
                onPressed: _saveJournal,
                child: const Text('ترحيل القيد اليومي', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 12),
        const Text('سجل القيود المرحّلة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
        const SizedBox(height: 6),
        if (journalEntries.isEmpty)
          const Card(child: Padding(padding: EdgeInsets.all(20), child: Center(child: Text('لا توجد قيود يومية بعد')))),
        ...journalEntries.reversed.map((je) => Card(
          child: ExpansionTile(
            leading: Icon(je.isZakatEntry ? Icons.mosque : Icons.book, color: je.isZakatEntry ? kTeal : kGreen),
            title: Text('${je.no} - ${je.description}', style: const TextStyle(fontWeight: FontWeight.bold)),
            subtitle: Text('${je.date.day}/${je.date.month}/${je.date.year} • ${fmt(je.totalDebit)}'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(icon: const Icon(Icons.edit, color: kBlue), onPressed: () => _editJournalDialog(je)),
              IconButton(
                icon: const Icon(Icons.delete_outline, color: kRed),
                onPressed: () async {
                  setState(() => journalEntries.remove(je));
                  await saveData();
                  if (!mounted) return;
                  widget.onChanged();
                },
              ),
            ]),
            children: [
              for (final l in je.lines)
                ListTile(
                  dense: true,
                  title: Text(accountDisplayName(l.accountCode)),
                  subtitle: l.memo.isEmpty ? null : Text(l.memo),
                  trailing: Text('مدين: ${fmt(l.debit)}  |  دائن: ${fmt(l.credit)}'),
                ),
            ],
          ),
        )),
      ],
    );
  }
}

class _DraftLine {
  String accountCode;
  final TextEditingController debitCtrl;
  final TextEditingController creditCtrl;
  final TextEditingController memoCtrl;
  _DraftLine({required this.accountCode, double debit = 0, double credit = 0, String memo = ''})
      : debitCtrl = TextEditingController(text: debit == 0 ? '' : debit.toString()),
        creditCtrl = TextEditingController(text: credit == 0 ? '' : credit.toString()),
        memoCtrl = TextEditingController(text: memo);
  void dispose() {
    debitCtrl.dispose();
    creditCtrl.dispose();
    memoCtrl.dispose();
  }
}

class InvoiceWidget extends StatefulWidget {
  final String type;
  final InvoiceData? initialInvoice;
  final VoidCallback onSaved;
  const InvoiceWidget({super.key, required this.type, required this.onSaved, this.initialInvoice});
  @override
  State<InvoiceWidget> createState() => _InvoiceState();
}

class _InvoiceState extends State<InvoiceWidget> {
  List<InvRow> rows = [];
  String branch = 'الفرع الرئيسي', warehouse = 'المخزن الرئيسي', payment = 'نقدي';
  Party? party;
  String query = '';
  double extraDiscValue = 0, extraDiscPercent = 0, discAfterTax = 0;
  final searchCtrl = TextEditingController(), phoneCtrl = TextEditingController(), refCtrl = TextEditingController(), desiredCtrl = TextEditingController(), paidCtrl = TextEditingController();

  bool get isPurchase => widget.type.contains('مشتريات') || widget.type == 'طلب شراء';
  double get gross => rows.fold(0.0, (s, r) => s + r.gross);
  double get rowsDisc => rows.fold(0.0, (s, r) => s + r.disc);
  double get netBeforeExtra => rows.fold(0.0, (s, r) => s + r.net);
  double get extraDisc {
    final v = extraDiscValue < 0 ? 0 : extraDiscValue;
    final p = extraDiscPercent < 0 ? 0 : extraDiscPercent.clamp(0, 100);
    final d = v + netBeforeExtra * p / 100;
    return d > netBeforeExtra ? netBeforeExtra : d;
  }
  double get net => (netBeforeExtra - extraDisc) < 0 ? 0 : netBeforeExtra - extraDisc;
  double get tax => net * taxRate / 100;
  double get totalBefore => net + tax;
  double get total => (totalBefore - discAfterTax) < 0 ? 0 : totalBefore - discAfterTax;
  double get qtyTotal => rows.fold(0.0, (s, r) => s + r._safeQty);

  @override
  void initState() {
    super.initState();
    final inv = widget.initialInvoice;
    final parties = isPurchase ? suppliers : customers;
    if (inv != null) {
      rows = inv.rows.map((r) => r.copy()).toList();
      branch = inv.branch;
      payment = inv.payment;
      extraDiscValue = inv.extraDiscValue;
      extraDiscPercent = inv.extraDiscPercent;
      discAfterTax = inv.discAfterTax;
      phoneCtrl.text = inv.phone;
      paidCtrl.text = inv.paidAmount > 0 ? inv.paidAmount.toString() : '';
      final match = parties.where((p) => p.name == inv.party);
      party = match.isNotEmpty ? match.first : (parties.isNotEmpty ? parties.first : Party(inv.party, inv.phone, inv.buyerTax));
    } else {
      party = isPurchase
          ? (suppliers.isEmpty ? Party('مورد', '', '') : suppliers.first)
          : (customers.isEmpty ? Party('عميل', '', '') : customers.first);
      phoneCtrl.text = party!.phone;
    }
  }

  @override
  void dispose() {
    searchCtrl.dispose(); phoneCtrl.dispose(); refCtrl.dispose(); desiredCtrl.dispose(); paidCtrl.dispose();
    super.dispose();
  }

  void _addItem(Item e, {double qty = 1, double? price}) {
    var found = rows.where((r) => r.item?.id == e.id);
    setState(() {
      if (found.isNotEmpty) {
        found.first.qty += qty;
        if (price != null) found.first.price = price;
      } else {
        rows.add(InvRow(item: e, qty: qty, price: price ?? (isPurchase ? e.buy : e.sell)));
      }
      query = '';
      searchCtrl.clear();
    });
  }

  void _pasteNumbers() {
    var ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('لصق أرقام الأصناف'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('كل سطر: رقم الصنف الكمية السعر\nالكمية والسعر اختياري', style: TextStyle(fontSize: 13, color: Colors.grey)),
          const SizedBox(height: 10),
          TextField(controller: ctrl, maxLines: 8, decoration: const InputDecoration(border: OutlineInputBorder(), hintText: '04465-02210 2 100')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
          ElevatedButton(
            onPressed: () {
              int added = 0, missing = 0;
              for (var line in ctrl.text.split(RegExp(r'[\n,;]'))) {
                var parts = line.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
                if (parts.isEmpty) continue;
                var m = allItems.where((i) =>
                    normNum(i.number) == normNum(parts[0]) ||
                    normNum(i.barcode) == normNum(parts[0]) ||
                    i.altNumbers.split(RegExp(r'[,،]')).any((a) => normNum(a) == normNum(parts[0])));
                if (m.isEmpty) { missing++; continue; }
                _addItem(m.first, qty: parts.length > 1 ? (double.tryParse(parts[1]) ?? 1) : 1, price: parts.length > 2 ? double.tryParse(parts[2]) : null);
                added++;
              }
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('اتضاف $added صنف، ومش موجود $missing')));
            },
            child: const Text('إضافة'),
          ),
        ],
      ),
    );
  }

  void _renameRow(InvRow r) {
    if (r.item == null) return;
    var ctrl = TextEditingController(text: r.name);
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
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
      ),
    );
  }

  Future<void> _save() async {
    if (rows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('ضيف صنف واحد على الأقل')));
      return;
    }
    final old = widget.initialInvoice;
    final snapshots = <String, ({int stock, double avgCost, double lastBuy, double lastSell, String lastSupplier})>{};
    if (old != null) {
      for (final r in old.rows) {
        final it = r.item;
        if (it != null && !snapshots.containsKey(it.id)) {
          snapshots[it.id] = (stock: it.stock, avgCost: it.avgCost, lastBuy: it.lastBuy, lastSell: it.lastSell, lastSupplier: it.lastSupplier);
        }
      }
      applyInvoiceStock(old, reverse: true);
      for (final entry in snapshots.entries) {
        final m = allItems.where((i) => i.id == entry.key);
        if (m.isNotEmpty) {
          final it = m.first;
          it.avgCost = entry.value.avgCost;
          it.lastBuy = entry.value.lastBuy;
          it.lastSell = entry.value.lastSell;
          it.lastSupplier = entry.value.lastSupplier;
        }
      }
    }
    var inv = InvoiceData(
      no: old?.no ?? '${savedInvoices.length + 1001}',
      type: widget.type,
      rows: rows.map((r) => r.copy()).toList(),
      date: old?.date ?? DateTime.now(),
      branch: branch,
      party: party?.name ?? '',
      buyerTax: party?.taxNumber ?? '',
      sellerName: old?.sellerName.isNotEmpty == true ? old!.sellerName : companyName,
      sellerTax: old?.sellerTax.isNotEmpty == true ? old!.sellerTax : companyTax,
      payment: payment,
      phone: phoneCtrl.text.trim(),
      extraDisc: extraDisc,
      extraDiscValue: extraDiscValue,
      extraDiscPercent: extraDiscPercent,
      discAfterTax: discAfterTax,
      received: old?.received ?? false,
      paidAmount: double.tryParse(paidCtrl.text) ?? 0,
    );
    if (old != null) {
      final idx = savedInvoices.indexOf(old);
      if (idx != -1) {
        savedInvoices[idx] = inv;
      } else {
        savedInvoices.add(inv);
      }
    } else {
      savedInvoices.add(inv);
    }
    applyInvoiceStock(inv);
    await saveData();
    if (!mounted) return;
    widget.onSaved();
    if (old == null) {
      setState(() {
        rows = [];
        extraDiscValue = 0;
        extraDiscPercent = 0;
        discAfterTax = 0;
        desiredCtrl.clear();
        paidCtrl.clear();
      });
    }
    showInvoiceDialog(context, inv);
  }

  @override
  Widget build(BuildContext context) {
    var results = query.isEmpty ? <Item>[] : allItems.where((e) => e.matches(query)).toList();
    var parties = isPurchase ? suppliers : customers;
    return Column(children: [
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Card(
              child: ExpansionTile(
                title: Text('${party?.name ?? ''} - $payment - $branch', style: const TextStyle(fontWeight: FontWeight.bold)),
                subtitle: Text(widget.initialInvoice != null ? 'تعديل فاتورة رقم ${widget.initialInvoice!.no} — يتم ضبط الحسابات والمخزون تلقائيًا' : 'بيانات الفاتورة'),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(children: [
                      DropdownButtonFormField<Party>(
                        value: parties.contains(party) ? party : null,
                        isExpanded: true,
                        decoration: dec(isPurchase ? 'اسم المورد' : 'اسم العميل'),
                        items: parties.map((e) => DropdownMenuItem(value: e, child: Text(e.name, overflow: TextOverflow.ellipsis))).toList(),
                        onChanged: (v) => setState(() { party = v; phoneCtrl.text = v?.phone ?? ''; }),
                      ),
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
                    ]),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: searchCtrl,
              decoration: InputDecoration(hintText: 'ابحث بالعربي أو الإنجليزي أو الرقم أو البديل أو الباركود', prefixIcon: const Icon(Icons.search, color: kGreen), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)), filled: true, fillColor: Colors.white),
              onChanged: (v) => setState(() => query = v),
            ),
            if (results.isNotEmpty)
              Card(
                child: Column(
                  children: results.map((e) => ListTile(
                    leading: const Icon(Icons.inventory_2, color: kGreen),
                    title: Text(e.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text('${e.nameEn.isEmpty ? '' : '${e.nameEn}\n'}${e.number} - ${e.location} - المتاح ${e.stock} ${e.unit}'),
                    isThreeLine: e.nameEn.isNotEmpty,
                    trailing: Text(fmt0(isPurchase ? e.buy : e.sell), style: const TextStyle(fontWeight: FontWeight.bold, color: kGreen)),
                    onTap: () => _addItem(e),
                  )).toList(),
                ),
              ),
            if (query.isNotEmpty && results.isEmpty)
              const Padding(padding: EdgeInsets.all(12), child: Text('مفيش صنف بالبحث ده', style: TextStyle(color: kRed))),
            const SizedBox(height: 10),
            OutlinedButton.icon(onPressed: _pasteNumbers, icon: const Icon(Icons.content_paste), label: const Text('لصق أرقام أصناف مرة واحدة')),
            const SizedBox(height: 12),
            if (rows.isEmpty)
              const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('ابحث عن صنف ودوس عليه عشان يتضاف هنا', style: TextStyle(color: Colors.grey)))),
            ...List.generate(rows.length, (i) => _rowCard(i)),
            const SizedBox(height: 6),
            Row(children: [
              Expanded(child: TextFormField(initialValue: extraDiscValue == 0 ? '0' : extraDiscValue.toString(), keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('خصم إضافي قيمة'), onChanged: (v) => setState(() => extraDiscValue = (double.tryParse(v) ?? 0).clamp(0, double.infinity)))),
              const SizedBox(width: 10),
              Expanded(child: TextFormField(initialValue: extraDiscPercent == 0 ? '0' : extraDiscPercent.toString(), keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('خصم إضافي %'), onChanged: (v) => setState(() => extraDiscPercent = (double.tryParse(v) ?? 0).clamp(0, 100)))),
            ]),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: TextFormField(key: ValueKey('dat$discAfterTax'), initialValue: discAfterTax == 0 ? '0' : discAfterTax.toStringAsFixed(2), keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('خصم بعد الضريبة'), onChanged: (v) => setState(() => discAfterTax = (double.tryParse(v) ?? 0).clamp(0, double.infinity)))),
              const SizedBox(width: 10),
              Expanded(child: TextField(controller: desiredCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('الإجمالي المطلوب'), onChanged: (v) => setState(() { var d = double.tryParse(v); discAfterTax = d == null ? 0 : (totalBefore - d < 0 ? 0 : totalBefore - d); }))),
            ]),
          ]),
        ),
      ),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: const BoxDecoration(color: Colors.white, boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 8)]),
        child: Column(children: [
          _tRow('الكمية: ${qtyTotal.toStringAsFixed(0)}', 'قبل الخصم: ${fmt(gross)}'),
          _tRow('الخصم: ${fmt(rowsDisc + extraDisc)}', 'الصافي: ${fmt(net)}'),
          _tRow('الضريبة $taxRate%: ${fmt(tax)}', 'قبل خصم ما بعد الضريبة: ${fmt(totalBefore)}'),
          _tRow('خصم بعد الضريبة: ${fmt(discAfterTax)}', 'النهائي: ${fmt(total)}', bold: true),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white, padding: const EdgeInsets.all(16)),
              onPressed: _save,
              child: Text(widget.initialInvoice != null ? 'حفظ تعديل ${widget.type}' : 'حفظ ${widget.type}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
            ),
          ),
        ]),
      ),
    ]);
  }

  Widget _tRow(String a, String b, {bool bold = false}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(children: [
      Expanded(child: Text(a, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal, fontSize: bold ? 16 : 14))),
      Text(b, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal, fontSize: bold ? 17 : 14, color: bold ? kGreen : Colors.black)),
    ]),
  );

  Widget _num(String label, String init, String keyName, void Function(double) f) => Expanded(
    child: TextFormField(
      key: ValueKey(keyName), initialValue: init,
      keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec(label),
      onChanged: (v) => setState(() {
        final parsed = double.tryParse(v) ?? 0;
        f(parsed < 0 ? 0 : parsed);
      }),
    ),
  );

  Widget _rowCard(int i) {
    var r = rows[i], e = r.item;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: InkWell(
              onTap: () => _renameRow(r),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${i + 1}. ${r.name}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                if (e != null && r.displayName.isEmpty && e.nameEn.isNotEmpty) Text(e.nameEn, style: const TextStyle(color: Colors.grey, fontSize: 12)),
                if (e != null) Text('${e.number} - ${e.unit} - ${e.location} - المتاح ${e.stock} - دوس على الاسم لتغييره', style: const TextStyle(color: Colors.grey, fontSize: 12)),
              ]),
            ),
          ),
          IconButton(icon: const Icon(Icons.delete, color: kRed), onPressed: () => setState(() => rows.removeAt(i))),
        ]),
        if (e != null && alternativesOf(e).isNotEmpty)
          Padding(padding: const EdgeInsets.only(top: 6), child: Align(alignment: Alignment.centerRight, child: Text('البدائل: ${altText(e)}', style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.bold)))),
        const SizedBox(height: 10),
        Row(children: [
          _num('الكمية', '${r.qty.toInt()}', 'q$i${e?.id ?? i}', (v) => r.qty = v),
          const SizedBox(width: 8),
          _num('السعر', '${r.price}', 'p$i${e?.id ?? i}', (v) => r.price = v),
          const SizedBox(width: 8),
          _num('خصم %', '${r.discPercent}', 'dp$i${e?.id ?? i}', (v) => r.discPercent = v.clamp(0, 100)),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          _num('خصم قيمة', '${r.discAmount}', 'da$i${e?.id ?? i}', (v) => r.discAmount = v),
          const SizedBox(width: 8),
          _num('حسمومات', '${r.deductions}', 'dd$i${e?.id ?? i}', (v) => r.deductions = v),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton(
              onPressed: (e == null || alternativesOf(e).isEmpty)
                  ? null
                  : () {
                      showModalBottomSheet(
                        context: context,
                        builder: (_) => ListView(
                          shrinkWrap: true,
                          children: [
                            const ListTile(title: Text('اختر بديل')),
                            for (var a in alternativesOf(e))
                              ListTile(
                                title: Text(a.name),
                                subtitle: Text('رقم: ${a.number}   مخزون: ${a.stock}   سعر: ${fmt(a.sell)}'),
                                onTap: () {
                                  setState(() {
                                    r.item = a;
                                    r.price = isPurchase ? a.buy : a.sell;
                                    r.discPercent = 0;
                                    r.discAmount = 0;
                                  });
                                  Navigator.pop(context);
                                },
                              ),
                          ],
                        ),
                      );
                    },
              child: const Text('البدائل'),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Text('الصافي: ${fmt(r.net)} - الضريبة: ${fmt(r.tax)} - الإجمالي: ${fmt(r.total)}', style: const TextStyle(fontWeight: FontWeight.bold, color: kGreen)),
      ]),
    );
  }
}

class ReportsWidget extends StatefulWidget {
  final String filter;
  final VoidCallback onChanged;
  final void Function(InvoiceData invoice)? onEdit;
  const ReportsWidget({super.key, required this.filter, required this.onChanged, this.onEdit});
  @override
  State<ReportsWidget> createState() => _ReportsState();
}

class _ReportsState extends State<ReportsWidget> {
  String q = '';

  bool _matchesFilter(InvoiceData e) {
    if (widget.filter.isEmpty) return true;
    if (widget.filter == 'طلب شراء') return e.type == 'طلب شراء';
    if (widget.filter == 'مبيعات') return e.type == 'فاتورة مبيعات' || e.type == 'مردود مبيعات';
    if (widget.filter == 'مشتريات') return e.type == 'فاتورة مشتريات' || e.type == 'مردود مشتريات';
    return e.type == widget.filter;
  }

  Future<void> _receive(InvoiceData e) async {
    if (e.received || e.type != 'طلب شراء') return;
    setState(() {
      e.received = true;
      e.type = 'فاتورة مشتريات';
      applyInvoiceStock(e);
    });
    await saveData();
    if (!mounted) return;
    widget.onChanged();
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم الاستلام واتحول لفاتورة مشتريات وزاد المخزون')));
  }

  @override
  Widget build(BuildContext context) {
    var list = savedInvoices.where((e) => _matchesFilter(e) && (q.isEmpty || matchQ(e.no, q) || matchQ(e.party, q) || e.rows.any((r) => r.item != null && r.item!.matches(q)))).toList().reversed.toList();
    double sales = savedInvoices.where((e) => e.type == 'فاتورة مبيعات').fold(0.0, (s, e) => s + e.total) -
        savedInvoices.where((e) => e.type == 'مردود مبيعات').fold(0.0, (s, e) => s + e.total);
    double pur = savedInvoices.where((e) => e.type == 'فاتورة مشتريات').fold(0.0, (s, e) => s + e.total) -
        savedInvoices.where((e) => e.type == 'مردود مشتريات').fold(0.0, (s, e) => s + e.total);
    double profit = savedInvoices.where((e) => e.type == 'فاتورة مبيعات' || e.type == 'مردود مبيعات').fold(0.0, (s, e) => s + e.profit);
    double qabdh = vouchers.where((e) => e.type == 'سند قبض').fold(0.0, (s, e) => s + e.amount);
    double sarf = vouchers.where((e) => e.type == 'سند صرف').fold(0.0, (s, e) => s + e.amount);
    double vatCollected = vatCollectedFromInvoices();
    double vatPaidInv = vatPaidFromInvoices();
    double vatPaidExp = vatPaidFromExpenses();
    double vatNet = vatNetPayable();
    double zBase = zakatBaseAmount();
    double zEst = zakatEstimatedDue();
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        TextField(
          decoration: InputDecoration(hintText: 'ابحث برقم الفاتورة أو الاسم أو الصنف', prefixIcon: const Icon(Icons.search), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)), filled: true, fillColor: Colors.white),
          onChanged: (v) => setState(() => q = v),
        ),
        const SizedBox(height: 12),
        _box('صافي المبيعات', sales, kGreen),
        _box('صافي المشتريات', pur, kOrange),
        _box('صافي الأرباح', profit, kPurple),
        _box('الضريبة المحصلة (22)', vatCollected, kBlue),
        _box('الضريبة المدفوعة - فواتير (15)', vatPaidInv, kTeal),
        _box('الضريبة المدفوعة - مصروفات (15)', vatPaidExp, kOrange),
        _box('صافي الضريبة المستحقة', vatNet, vatNet >= 0 ? kRed : kGreen),
        _box('وعاء الزكاة التقديري', zBase, kTeal),
        _box('الزكاة التقديرية ($zakatRate%)', zEst, kGreen),
        _box('سندات القبض', qabdh, kBlue),
        _box('سندات الصرف', sarf, kRed),
        const SizedBox(height: 8),
        if (list.isEmpty) const Center(child: Padding(padding: EdgeInsets.all(30), child: Text('لا توجد فواتير محفوظة بعد'))),
        ...list.map((e) => Card(
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.receipt, color: kGreen),
              title: Text('${e.type} رقم ${e.no}', style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text('${e.party} - ${e.payment}\n${e.branch} - ${e.date.day}/${e.date.month}/${e.date.year} - كمية ${e.qtyTotal.toStringAsFixed(0)}'),
              isThreeLine: true,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(fmt(e.total), style: const TextStyle(fontWeight: FontWeight.bold, color: kGreen)),
                if (widget.onEdit != null)
                  IconButton(icon: const Icon(Icons.edit, color: kBlue), onPressed: () => widget.onEdit!(e)),
              ]),
              onTap: () => showInvoiceDialog(context, e),
            ),
            if (e.type == 'طلب شراء' && !e.received)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                child: SizedBox(width: double.infinity, child: ElevatedButton.icon(style: ElevatedButton.styleFrom(backgroundColor: kOrange, foregroundColor: Colors.white), onPressed: () => _receive(e), icon: const Icon(Icons.local_shipping), label: const Text('تم الاستلام - تحويل لفاتورة مشتريات'))),
              ),
          ]),
        )),
      ],
    );
  }

  Widget _box(String t, double v, Color c) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
    child: Row(children: [
      Expanded(child: Text(t, style: const TextStyle(color: Colors.grey, fontSize: 15))),
      Text(fmt0(v), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: c)),
    ]),
  );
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
  void dispose() {
    for (final c in jard.values) { c.dispose(); }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    var list = allItems.where((e) => q.isEmpty || e.matches(q)).toList();
    return Padding(
      padding: const EdgeInsets.all(14),
      child: Column(children: [
        TextField(
          decoration: InputDecoration(hintText: 'ابحث بالعربي أو الإنجليزي أو الرقم أو البديل أو الباركود أو الرف', prefixIcon: const Icon(Icons.search), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)), filled: true, fillColor: Colors.white),
          onChanged: (v) => setState(() => q = v),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: ListView.builder(
            itemCount: list.length,
            itemBuilder: (_, i) {
              var e = list[i];
              jard.putIfAbsent(e.id, () => TextEditingController(text: '${e.stock}'));
              return Card(
                child: ListTile(
                  leading: CircleAvatar(backgroundColor: e.stock <= 10 ? Colors.red[100] : kGreenLight, child: Icon(Icons.inventory_2, color: e.stock <= 10 ? kRed : kGreen)),
                  title: Text(e.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  subtitle: Text('${e.nameEn.isEmpty ? '' : '${e.nameEn}\n'}${e.number} - باركود ${e.barcode}\n${e.location} - شراء ${fmt0(e.buy)} - بيع ${fmt0(e.sell)} - ربح ${e.profitPercent.toStringAsFixed(1)}%${altText(e)}'),
                  isThreeLine: true,
                  trailing: widget.mode == 'jard'
                      ? SizedBox(width: 76, child: TextField(controller: jard[e.id], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الفعلي', border: OutlineInputBorder(), isDense: true)))
                      : Text('${e.stock}\n${e.unit}', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, color: e.stock <= 10 ? kRed : kGreen)),
                  onTap: widget.mode == 'jard' ? null : () => _editItem(e),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        if (widget.mode == 'jard')
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white, padding: const EdgeInsets.all(15)),
              onPressed: () async {
                for (var e in allItems) { e.stock = int.tryParse(jard[e.id]?.text ?? '') ?? e.stock; }
                await saveData();
                if (!mounted) return;
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ الجرد وتعديل المخزون')));
              },
              child: const Text('حفظ الجرد'),
            ),
          ),
        if (widget.mode != 'jard')
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white, padding: const EdgeInsets.all(15)),
              onPressed: () => _editItem(null),
              icon: const Icon(Icons.add),
              label: const Text('إضافة صنف جديد'),
            ),
          ),
      ]),
    );
  }

  void _editItem(Item? e) {
    var number = TextEditingController(text: e?.number ?? '');
    var barcode = TextEditingController(text: e?.barcode ?? '');
    var name = TextEditingController(text: e?.name ?? '');
    var nameEn = TextEditingController(text: e?.nameEn ?? '');
    var buy = TextEditingController(text: e == null ? '' : '${e.buy}');
    var sell = TextEditingController(text: e == null ? '' : '${e.sell}');
    var profit = TextEditingController(text: e == null ? '' : e.profitPercent.toStringAsFixed(1));
    var unit = TextEditingController(text: e?.unit ?? 'حبة');
    var loc = TextEditingController(text: e?.location ?? '');
    var stock = TextEditingController(text: e == null ? '' : '${e.stock}');
    var alts = e == null ? <Item>[] : alternativesOf(e);
    String error = '';
    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setD) {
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
            showDialog(
              context: context,
              builder: (_) => StatefulBuilder(
                builder: (context2, setP) {
                  var list = allItems.where((i) => i != e && !alts.contains(i) && (q.text.isEmpty || i.matches(q.text))).toList();
                  return AlertDialog(
                    title: const Text('البدائل'),
                    content: SizedBox(
                      width: double.maxFinite,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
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
                      ]),
                    ),
                    actions: [TextButton(onPressed: () => Navigator.pop(context2), child: const Text('إلغاء'))],
                  );
                },
              ),
            );
          }
          return AlertDialog(
            title: Text(e == null ? 'صنف جديد' : 'تعديل صنف'),
            content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              TextField(controller: number, decoration: const InputDecoration(labelText: 'رقم الصنف')),
              TextField(controller: barcode, decoration: const InputDecoration(labelText: 'الباركود (اختياري)')),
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
              TextField(controller: unit, decoration: const InputDecoration(labelText: 'الوحدة')),
              TextField(controller: loc, decoration: const InputDecoration(labelText: 'الرف / الموقع')),
              TextField(controller: stock, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'المخزون')),
              if (error.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(error, style: const TextStyle(color: kRed, fontWeight: FontWeight.bold))),
            ])),
            actions: [
              if (e != null) TextButton(onPressed: () async { setState(() => allItems.remove(e)); await saveData(); if (context.mounted) Navigator.pop(context); }, child: const Text('حذف', style: TextStyle(color: kRed))),
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
              ElevatedButton(onPressed: () async {
                if (number.text.trim().isEmpty) { setD(() => error = 'اكتب رقم الصنف'); return; }
                if (name.text.trim().isEmpty && nameEn.text.trim().isEmpty) { setD(() => error = 'اكتب اسم الصنف'); return; }
                var dupNum = allItems.where((i) => i != e && normNum(i.number) == normNum(number.text));
                if (dupNum.isNotEmpty) { setD(() => error = 'الرقم موجود مسبقًا: ${dupNum.first.name}'); return; }
                final finalBarcode = barcode.text.trim().isEmpty ? (e?.barcode ?? '${6221000 + allItems.length + 1}') : barcode.text.trim();
                var dupBar = allItems.where((i) => i != e && normNum(i.barcode) == normNum(finalBarcode));
                if (dupBar.isNotEmpty) { setD(() => error = 'الباركود موجود مسبقًا: ${dupBar.first.name}'); return; }
                setState(() {
                  final newBuy = double.tryParse(buy.text) ?? 0;
                  final newSell = double.tryParse(sell.text) ?? 0;
                  if (e == null) {
                    allItems.add(Item(
                      name: name.text.trim(), nameEn: nameEn.text.trim(), number: number.text.trim(), barcode: finalBarcode,
                      unit: unit.text.trim().isEmpty ? 'حبة' : unit.text.trim(), buy: newBuy, avgCost: newBuy,
                      sell: newSell, stock: int.tryParse(stock.text) ?? 0, location: loc.text.trim(),
                      altIds: alts.map((a) => a.id).toList(),
                    ));
                  } else {
                    e.name = name.text.trim(); e.nameEn = nameEn.text.trim(); e.number = number.text.trim(); e.barcode = finalBarcode;
                    e.unit = unit.text.trim().isEmpty ? 'حبة' : unit.text.trim(); e.buy = newBuy;
                    e.sell = newSell; e.stock = int.tryParse(stock.text) ?? e.stock; e.location = loc.text.trim();
                    e.altIds = alts.map((a) => a.id).toList();
                  }
                });
                await saveData();
                if (mounted) setState(() {});
                if (context.mounted) Navigator.pop(context);
              }, child: const Text('حفظ')),
            ],
          );
        },
      ),
    );
  }
}

class BulkAddWidget extends StatefulWidget {
  const BulkAddWidget({super.key});
  @override
  State<BulkAddWidget> createState() => _BulkAddState();
}

class _BulkAddState extends State<BulkAddWidget> {
  final ctrl = TextEditingController();
  @override
  void dispose() { ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(14),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('الصق الأصناف، كل صنف في سطر:\nالاسم العربي, الاسم الإنجليزي, رقم الصنف, سعر الشراء, سعر البيع, المخزون, الرف', style: TextStyle(color: Colors.grey)),
      const SizedBox(height: 12),
      Expanded(child: TextField(controller: ctrl, maxLines: null, expands: true, textAlignVertical: TextAlignVertical.top, decoration: const InputDecoration(border: OutlineInputBorder(), filled: true, fillColor: Colors.white, hintText: 'فلتر هواء, Air Filter, 17801-0C010, 40, 70, 30, رف A3'))),
      const SizedBox(height: 12),
      ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white, padding: const EdgeInsets.all(16)), onPressed: () async {
        int added = 0, updated = 0;
        for (var line in ctrl.text.split('\n')) {
          var p = line.split(',').map((e) => e.trim()).toList();
          if (p.isEmpty || p[0].isEmpty) continue;
          var nameEn = p.length > 1 ? p[1] : '';
          var number = p.length > 2 ? p[2] : '';
          var m = allItems.where((i) => number.isNotEmpty && normNum(i.number) == normNum(number));
          if (m.isNotEmpty) {
            var e = m.first; e.name = p[0]; e.nameEn = nameEn;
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
        await saveData();
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('اتضاف $added صنف جديد، واتعدل $updated موجود مسبقًا')));
        setState(() => ctrl.clear());
      }, child: const Text('إضافة الأصناف', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
    ]),
  );
}

class AppBarcodeWidget extends StatefulWidget {
  final bool byShelf;
  const AppBarcodeWidget({super.key, required this.byShelf});
  @override
  State<AppBarcodeWidget> createState() => _AppBarcodeState();
}

class _AppBarcodeState extends State<AppBarcodeWidget> {
  String shelf = '', q = '';
  Map<String, int> counts = {};
  @override
  Widget build(BuildContext context) {
    var shelves = allItems.map((e) => e.location).toSet().toList();
    if (shelf.isEmpty && shelves.isNotEmpty) shelf = shelves.first;
    var list = widget.byShelf ? allItems.where((e) => e.location == shelf).toList() : allItems.where((e) => q.isNotEmpty && e.matches(q)).toList();
    int totalLabels = list.fold(0, (s, e) => s + (counts[e.id] ?? 1));
    return SingleChildScrollView(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.byShelf) DropdownButtonFormField<String>(value: shelves.contains(shelf) ? shelf : null, isExpanded: true, decoration: dec('اختر الرف'), items: shelves.map((e) => DropdownMenuItem(value: e, child: Text(e))).toList(), onChanged: (v) => setState(() { shelf = v!; counts.clear(); }))
      else TextField(decoration: InputDecoration(hintText: 'اكتب الباركود أو رقم الصنف أو الاسم', prefixIcon: const Icon(Icons.qr_code_scanner), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)), filled: true, fillColor: Colors.white), onChanged: (v) => setState(() => q = v)),
      const SizedBox(height: 12),
      ...list.map((e) => Card(child: ListTile(title: Text(e.name, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text('${e.number} - ${e.location} - المخزون ${e.stock}'), trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(icon: const Icon(Icons.remove_circle, color: kRed), onPressed: () => setState(() => counts[e.id] = ((counts[e.id] ?? 1) - 1).clamp(0, 999))),
        Text('${counts[e.id] ?? 1}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        IconButton(icon: const Icon(Icons.add_circle, color: kGreen), onPressed: () => setState(() => counts[e.id] = (counts[e.id] ?? 1) + 1)),
      ])))),
      const SizedBox(height: 12),
      Text('إجمالي الملصقات: $totalLabels', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
      const SizedBox(height: 10),
      Wrap(spacing: 10, runSpacing: 10, children: [for (var e in list) for (int i = 0; i < (counts[e.id] ?? 1); i++) _label(e)]),
    ]));
  }
  Widget _label(Item e) => Container(width: 158, padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.white, border: Border.all(color: Colors.black26), borderRadius: BorderRadius.circular(10)), child: Column(children: [
    Text(companyName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
    Text(e.name, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold)),
    if (e.nameEn.isNotEmpty) Text(e.nameEn, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11, color: Colors.grey)),
    Text(e.number, style: const TextStyle(fontSize: 12)),
    const SizedBox(height: 6),
    barcode128(e.barcode, height: 42, unit: 1.1),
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
    ensureTaxAccountsInTree();
    var list = accounts.where((e) => q.isEmpty || matchQ(e.name, q) || e.code.contains(q)).toList()
      ..sort((a, b) => _compareAccountCodes(a.code, b.code));
    return Padding(padding: const EdgeInsets.all(14), child: Column(children: [
      TextField(decoration: InputDecoration(hintText: 'ابحث برقم الحساب أو اسمه', prefixIcon: const Icon(Icons.search), border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)), filled: true, fillColor: Colors.white), onChanged: (v) => setState(() => q = v)),
      const SizedBox(height: 12),
      Expanded(child: ListView.builder(itemCount: list.length, itemBuilder: (_, i) {
        var e = list[i]; bool isMain = e.code.length == 1;
        final bal = accountBalance(e.code);
        return Card(color: isMain ? kGreenLight : Colors.white, child: ListTile(
          contentPadding: EdgeInsets.only(right: 16.0 + (e.code.length - 1) * 22, left: 8),
          leading: CircleAvatar(backgroundColor: isMain ? kGreen : kGreenLight, child: Text(e.code, style: TextStyle(color: isMain ? Colors.white : kGreen, fontWeight: FontWeight.bold, fontSize: 12))),
          title: Text(e.name, style: TextStyle(fontWeight: isMain ? FontWeight.bold : FontWeight.normal, fontSize: isMain ? 17 : 15)),
          subtitle: (e.code == kVatPaidAccountCode || e.code == kVatCollectedAccountCode || e.code == kZakatProvisionAccountCode || e.code == kZakatExpenseAccountCode)
              ? Text(
                  e.code == kVatPaidAccountCode
                      ? 'مرتبط بفواتير المشتريات والمردودات والمصروفات والقيود'
                      : e.code == kVatCollectedAccountCode
                          ? 'مرتبط بفواتير المبيعات والمردودات والقيود'
                          : 'حساب زكاة مرتبط بالقيود اليومية',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                )
              : null,
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            if (bal != 0 || e.code == kVatPaidAccountCode || e.code == kVatCollectedAccountCode || e.code == kZakatProvisionAccountCode || e.code == kZakatExpenseAccountCode)
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Text(fmt(bal), style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: e.code == kVatCollectedAccountCode ? kBlue : kGreen)),
              ),
            IconButton(icon: const Icon(Icons.edit, color: kGreen), onPressed: () => _edit(e)),
          ]),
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
        if (e != null) TextButton(onPressed: () async { setState(() => accounts.remove(e)); await saveData(); if (context.mounted) Navigator.pop(context); }, child: const Text('حذف', style: TextStyle(color: kRed))),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        ElevatedButton(onPressed: () async {
          if (code.text.trim().isEmpty || name.text.trim().isEmpty) return;
          setState(() { if (e == null) accounts.add(Account(code.text.trim(), name.text.trim())); else { e.code = code.text.trim(); e.name = name.text.trim(); } });
          await saveData();
          if (context.mounted) Navigator.pop(context);
        }, child: const Text('حفظ')),
      ],
    ));
  }
}

class VoucherWidget extends StatefulWidget {
  final String type;
  final VoidCallback? onChanged;
  const VoucherWidget({super.key, required this.type, this.onChanged});
  @override
  State<VoucherWidget> createState() => _VoucherState();
}

class _VoucherState extends State<VoucherWidget> {
  String accountCode = '11';
  bool vatIncluded = true;
  Voucher? editingVoucher;
  final name = TextEditingController(), amount = TextEditingController(), note = TextEditingController();
  @override
  void dispose() { name.dispose(); amount.dispose(); note.dispose(); super.dispose(); }

  void _startEdit(Voucher v) {
    setState(() {
      editingVoucher = v;
      accountCode = v.accountCode;
      vatIncluded = v.vatIncluded;
      name.text = v.name;
      amount.text = v.amount.toString();
      note.text = v.note;
    });
  }

  void _cancelEdit() {
    setState(() {
      editingVoucher = null;
      name.clear();
      amount.clear();
      note.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    var list = vouchers.where((e) => e.type == widget.type).toList().reversed.toList();
    double total = list.fold(0.0, (s, e) => s + e.amount);
    if (!accounts.any((a) => a.code == accountCode) && accounts.isNotEmpty) accountCode = accounts.first.code;
    final showVatSwitch = widget.type == 'سند صرف' && _isExpenseAccountCode(accountCode) && accountCode != kZakatExpenseAccountCode;
    return SingleChildScrollView(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (editingVoucher != null)
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: Colors.amber.shade50, borderRadius: BorderRadius.circular(10), border: Border.all(color: Colors.amber.shade400)),
          child: Row(children: [
            const Expanded(child: Text('وضع تعديل السند — سيتم تحديث الحسابات والضريبة تلقائيًا', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.brown))),
            TextButton(onPressed: _cancelEdit, child: const Text('إلغاء')),
          ]),
        ),
      DropdownButtonFormField<String>(
        value: accounts.any((a) => a.code == accountCode) ? accountCode : null,
        isExpanded: true,
        decoration: dec('الحساب'),
        items: accounts.map((a) => DropdownMenuItem(value: a.code, child: Text('${a.code} - ${a.name}', overflow: TextOverflow.ellipsis))).toList(),
        onChanged: (v) => setState(() {
          accountCode = v!;
          if (accountCode == '52' || accountCode == kZakatExpenseAccountCode) vatIncluded = false;
        }),
      ),
      if (showVatSwitch)
        SwitchListTile(
          value: vatIncluded,
          title: const Text('المبلغ شامل ضريبة القيمة المضافة'),
          onChanged: (v) => setState(() => vatIncluded = v),
        ),
      const SizedBox(height: 10),
      TextField(controller: name, decoration: dec(widget.type == 'سند قبض' ? 'استلمنا من' : 'صرفنا إلى')),
      const SizedBox(height: 10),
      TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('المبلغ')),
      const SizedBox(height: 10),
      TextField(controller: note, decoration: dec('البيان / ملاحظة')),
      const SizedBox(height: 12),
      ElevatedButton(
        style: ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white, padding: const EdgeInsets.all(16)),
        onPressed: () async {
          double a = double.tryParse(amount.text) ?? 0;
          if (a <= 0) return;
          final existing = editingVoucher;
          final voucher = Voucher(
            id: existing?.id,
            type: widget.type,
            accountCode: accountCode,
            name: name.text.trim(),
            amount: a,
            note: note.text.trim(),
            date: existing?.date ?? DateTime.now(),
            vatIncluded: showVatSwitch ? vatIncluded : false,
          );
          await upsertVoucher(voucher, existing: existing);
          if (!mounted) return;
          setState(() {
            editingVoucher = null;
            name.clear();
            amount.clear();
            note.clear();
          });
          widget.onChanged?.call();
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(existing != null ? 'تم تعديل ${widget.type}' : 'تم حفظ ${widget.type}')));
        },
        child: Text(editingVoucher != null ? 'حفظ تعديل ${widget.type}' : 'حفظ ${widget.type}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      ),
      const SizedBox(height: 16),
      Text('إجمالي ${widget.type}: ${fmt(total)}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
      const SizedBox(height: 8),
      ...list.map((e) => Card(child: ListTile(
        leading: Icon(widget.type == 'سند قبض' ? Icons.inbox : Icons.outbox, color: kGreen),
        title: Text(e.name.isEmpty ? accountDisplayName(e.accountCode) : e.name, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('${accountDisplayName(e.accountCode)}\n${e.note} - ${e.date.day}/${e.date.month}/${e.date.year}${e.type == 'سند صرف' && _isExpenseAccountCode(e.accountCode) ? ' • ضريبة: ${fmt(voucherTaxAmount(e))}' : ''}'),
        isThreeLine: true,
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(fmt(e.amount), style: const TextStyle(fontWeight: FontWeight.bold, color: kGreen)),
          IconButton(icon: const Icon(Icons.edit, color: kBlue), onPressed: () => _startEdit(e)),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: kRed),
            onPressed: () async {
              setState(() {
                vouchers.remove(e);
                if (editingVoucher == e) editingVoucher = null;
              });
              await saveData();
              if (!mounted) return;
              widget.onChanged?.call();
            },
          ),
        ]),
      ))),
    ]));
  }
}

class SettingsWidget extends StatefulWidget {
  final VoidCallback onSaved;
  const SettingsWidget({super.key, required this.onSaved});
  @override
  State<SettingsWidget> createState() => _SettingsState();
}

class _SettingsState extends State<SettingsWidget> {
  late final company = TextEditingController(text: companyName);
  late final phone = TextEditingController(text: companyPhone);
  late final address = TextEditingController(text: companyAddress);
  late final taxNo = TextEditingController(text: companyTax);
  late final user = TextEditingController(text: userName);
  late final tax = TextEditingController(text: '$taxRate');
  late final zakat = TextEditingController(text: '$zakatRate');
  @override
  void dispose() { company.dispose(); phone.dispose(); address.dispose(); taxNo.dispose(); user.dispose(); tax.dispose(); zakat.dispose(); super.dispose(); }
  Widget _field(TextEditingController c, String label, {bool number = false}) => Padding(padding: const EdgeInsets.only(bottom: 12), child: TextField(controller: c, keyboardType: number ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text, decoration: dec(label)));
  @override
  Widget build(BuildContext context) => SingleChildScrollView(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    const Text('بيانات المؤسسة', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
    const SizedBox(height: 12),
    _field(company, 'اسم المؤسسة'), _field(phone, 'رقم الجوال'), _field(address, 'العنوان'), _field(taxNo, 'الرقم الضريبي'), _field(user, 'اسم المستخدم'), _field(tax, 'نسبة الضريبة %', number: true), _field(zakat, 'نسبة الزكاة %', number: true),
    ElevatedButton(style: ElevatedButton.styleFrom(backgroundColor: kGreen, foregroundColor: Colors.white, padding: const EdgeInsets.all(16)), onPressed: () async {
      setState(() {
        companyName = company.text.trim(); companyPhone = phone.text.trim(); companyAddress = address.text.trim();
        companyTax = taxNo.text.trim(); userName = user.text.trim();
        taxRate = (double.tryParse(tax.text) ?? 15).clamp(0, 100);
        zakatRate = (double.tryParse(zakat.text) ?? 2.5).clamp(0, 100);
      });
      await saveData();
      if (!mounted) return;
      widget.onSaved();
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تم حفظ الإعدادات')));
    }, child: const Text('حفظ الإعدادات', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
  ]));
}

class PartiesWidget extends StatefulWidget {
  final bool isCustomer;
  final VoidCallback? onChanged;
  const PartiesWidget({super.key, required this.isCustomer, this.onChanged});
  @override
  State<PartiesWidget> createState() => _PartiesWidgetState();
}

class _PartiesWidgetState extends State<PartiesWidget> {
  String q = '';
  List<Party> get list => widget.isCustomer ? customers : suppliers;
  String get title => widget.isCustomer ? 'عميل' : 'مورد';
  void _edit([Party? p]) {
    final name = TextEditingController(text: p?.name ?? ''), phone = TextEditingController(text: p?.phone ?? ''), tax = TextEditingController(text: p?.taxNumber ?? '');
    showDialog(context: context, builder: (_) => AlertDialog(
      title: Text(p == null ? 'إضافة $title' : 'تعديل $title'),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: name, decoration: const InputDecoration(labelText: 'الاسم')),
        TextField(controller: phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'التليفون')),
        TextField(controller: tax, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'الرقم الضريبي')),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('إلغاء')),
        ElevatedButton(onPressed: () async {
          if (name.text.trim().isEmpty) return;
          setState(() {
            if (p == null) list.add(Party(name.text.trim(), phone.text.trim(), tax.text.trim()));
            else { p.name = name.text.trim(); p.phone = phone.text.trim(); p.taxNumber = tax.text.trim(); }
          });
          await saveData();
          if (!mounted) return;
          widget.onChanged?.call();
          if (context.mounted) Navigator.pop(context);
        }, child: const Text('حفظ')),
      ],
    ));
  }
  @override
  Widget build(BuildContext context) {
    final shown = list.where((p) => matchQ(p.name, q) || p.phone.contains(q)).toList();
    return Scaffold(
      floatingActionButton: FloatingActionButton(onPressed: () => _edit(), child: const Icon(Icons.add)),
      body: Column(children: [
        Padding(padding: const EdgeInsets.all(12), child: TextField(decoration: InputDecoration(hintText: 'بحث بالاسم أو التليفون', prefixIcon: const Icon(Icons.search), border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))), onChanged: (v) => setState(() => q = v.trim()))),
        Expanded(child: shown.isEmpty
            ? Center(child: Text('لا يوجد ${widget.isCustomer ? 'عملاء' : 'موردين'} بعد'))
            : ListView.builder(itemCount: shown.length, itemBuilder: (_, i) {
              final p = shown[i];
              return Card(margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4), child: ListTile(
                leading: CircleAvatar(child: Icon(widget.isCustomer ? Icons.person : Icons.local_shipping)),
                title: Text(p.name),
                subtitle: Text([p.phone, if (p.taxNumber.isNotEmpty) 'ضريبي: ${p.taxNumber}'].where((e) => e.isNotEmpty).join('  •  ')),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(icon: const Icon(Icons.edit), onPressed: () => _edit(p)),
                  IconButton(icon: const Icon(Icons.delete, color: Colors.red), onPressed: () async {
                    setState(() => list.remove(p));
                    await saveData();
                    if (!mounted) return;
                    widget.onChanged?.call();
                  }),
                ]),
              ));
            })),
      ]),
    );
  }
}
