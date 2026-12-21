import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
  if (!_isValidSaudiVat(vatNo)) {
    return 'تنبيه: الرقم الضريبي السعودي يجب أن يكون 15 خانة ويبدأ وينتهي بـ 3.';
  }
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

const Color kGreen = Color(0xFF1B5E20);
const Color kBg = Color(0xFFF4F6F4);
const Color kBlue = Color(0xFF1565C0);
const Color kRed = Color(0xFFC62828);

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
double _roundStockValue(double v) => (v * 100).roundToDouble() / 100;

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

enum StockMovementType { opening, purchase, sale, purchaseReturn, saleReturn, reversal }

class StockMovement {
  final String id, itemId, refNo;
  final StockMovementType type;
  final DateTime date;
  final double qtyDelta, unitPrice, effectiveUnitCost, stockBefore, stockAfter, avgCostBefore, avgCostAfter;

  const StockMovement({
    required this.id,
    required this.itemId,
    required this.type,
    required this.refNo,
    required this.date,
    required this.qtyDelta,
    required this.unitPrice,
    required this.effectiveUnitCost,
    required this.stockBefore,
    required this.stockAfter,
    required this.avgCostBefore,
    required this.avgCostAfter,
  });
}

Map<String, double> openingStockByItemId = {};
Map<String, double> openingAvgByItemId = {};

const String _kLastStockRebuildAtKey = 'last_stock_rebuild_at';
const String _kLastStockRebuildCountKey = 'last_stock_rebuild_count';

Future<void> saveOpeningBalances() async {
  final p = await SharedPreferences.getInstance();
  await p.setString('opening_stock_by_item_id', jsonEncode(openingStockByItemId));
  await p.setString('opening_avg_by_item_id', jsonEncode(openingAvgByItemId));
}

Future<void> loadOpeningBalances() async {
  final p = await SharedPreferences.getInstance();
  final rawStock = p.getString('opening_stock_by_item_id');
  if (rawStock != null) {
    final decoded = jsonDecode(rawStock) as Map<String, dynamic>;
    openingStockByItemId = {for (final e in decoded.entries) e.key: (e.value as num).toDouble()};
  }
  final rawAvg = p.getString('opening_avg_by_item_id');
  if (rawAvg != null) {
    final decoded = jsonDecode(rawAvg) as Map<String, dynamic>;
    openingAvgByItemId = {for (final e in decoded.entries) e.key: (e.value as num).toDouble()};
  }
}

Future<void> saveLastStockRebuildMeta({required DateTime timestamp, required int movementCount}) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_kLastStockRebuildAtKey, timestamp.toUtc().toIso8601String());
  await prefs.setInt(_kLastStockRebuildCountKey, movementCount < 0 ? 0 : movementCount);
}

List<StockMovement> rebuildStockAndAvgCost({
  Map<String, double>? openingStockByItemId,
  Map<String, double>? openingAvgByItemId,
  bool resetLastMetaBeforeRebuild = true,
}) {
  final stockMap = <String, double>{
    for (final it in allItems) it.id: openingStockByItemId?[it.id] ?? it.stock.toDouble(),
  };
  final avgMap = <String, double>{
    for (final it in allItems) it.id: openingAvgByItemId?[it.id] ?? it.avgCost,
  };

  if (resetLastMetaBeforeRebuild) {
    for (final it in allItems) {
      it.lastSupplier = '';
      it.lastPurchaseDate = '';
      it.lastSaleDate = '';
    }
  }

  final movements = <StockMovement>[];
  for (final it in allItems) {
    final openQty = stockMap[it.id] ?? 0;
    final openAvg = avgMap[it.id] ?? it.buy;
    if (openQty > 0) {
      movements.add(StockMovement(
        id: _genId('mov'),
        itemId: it.id,
        type: StockMovementType.opening,
        refNo: 'OPEN',
        date: DateTime.fromMillisecondsSinceEpoch(0),
        qtyDelta: openQty,
        unitPrice: openAvg,
        effectiveUnitCost: openAvg,
        stockBefore: 0,
        stockAfter: openQty,
        avgCostBefore: 0,
        avgCostAfter: openAvg,
      ));
    }
  }

  final orderedInvoices = List<InvoiceData>.from(savedInvoices)..sort((a, b) => a.date.compareTo(b.date));

  for (final inv in orderedInvoices) {
    final ratio = inv.rowsNet > 0 ? (inv.subTotal / inv.rowsNet) : 1.0;
    for (final r in inv.rows) {
      final it = r.item;
      if (it == null) continue;
      final q = r._safeQty;
      if (q <= 0) continue;

      final beforeQty = stockMap[it.id] ?? 0;
      final beforeAvg = avgMap[it.id] ?? it.avgCost;
      double afterQty = beforeQty;
      double afterAvg = beforeAvg;
      double qtyDelta = 0;
      double effCost = r._safePrice;
      StockMovementType type = StockMovementType.reversal;

      if (inv.type == 'فاتورة مشتريات') {
        type = StockMovementType.purchase;
        qtyDelta = q;
        effCost = r.net * ratio / q;
        afterQty = beforeQty + q;
        final baseQty = beforeQty < 0 ? 0 : beforeQty;
        afterAvg = afterQty > 0 ? ((baseQty * beforeAvg) + (r.net * ratio)) / afterQty : beforeAvg;
        it.lastBuy = r._safePrice;
        it.lastSupplier = inv.party;
        it.lastPurchaseDate = inv.date.toIso8601String();
      } else if (inv.type == 'فاتورة مبيعات') {
        type = StockMovementType.sale;
        qtyDelta = -q;
        effCost = r.net * ratio / q;
        afterQty = beforeQty - q;
        it.lastSell = r._safePrice;
        it.lastSaleDate = inv.date.toIso8601String();
      } else if (inv.type == 'مردود مبيعات') {
        type = StockMovementType.saleReturn;
        qtyDelta = q;
        effCost = beforeAvg;
        afterQty = beforeQty + q;
      } else if (inv.type == 'مردود مشتريات') {
        type = StockMovementType.purchaseReturn;
        qtyDelta = -q;
        effCost = r.net * ratio / q;
        afterQty = beforeQty - q;
      }

      stockMap[it.id] = afterQty;
      avgMap[it.id] = afterAvg;

      movements.add(StockMovement(
        id: _genId('mov'),
        itemId: it.id,
        type: type,
        refNo: inv.no,
        date: inv.date,
        qtyDelta: qtyDelta,
        unitPrice: r._safePrice,
        effectiveUnitCost: effCost,
        stockBefore: beforeQty,
        stockAfter: afterQty,
        avgCostBefore: beforeAvg,
        avgCostAfter: afterAvg,
      ));
    }
  }

  for (final it in allItems) {
    it.stock = (stockMap[it.id] ?? 0).round();
    it.avgCost = avgMap[it.id] ?? it.avgCost;
  }

  return movements;
}

const String kVatPaidAccountCode = '15';
const String kVatCollectedAccountCode = '22';
const String kZakatProvisionAccountCode = '23';
const String kZakatExpenseAccountCode = '54';

class Account {
  String code, name;
  Account(this.code, this.name);
}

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

void ensureTaxAccountsInTree() {
  if (!accounts.any((a) => a.code == kVatPaidAccountCode)) accounts.add(Account(kVatPaidAccountCode, 'الضريبة المدفوعة'));
  if (!accounts.any((a) => a.code == kVatCollectedAccountCode)) accounts.add(Account(kVatCollectedAccountCode, 'الضريبة المحصلة'));
  if (!accounts.any((a) => a.code == kZakatProvisionAccountCode)) accounts.add(Account(kZakatProvisionAccountCode, 'مخصص الزكاة'));
  if (!accounts.any((a) => a.code == kZakatExpenseAccountCode)) accounts.add(Account(kZakatExpenseAccountCode, 'مصروف الزكاة'));
}

enum VoucherVatMode { auto, manual, none }

extension VoucherVatModeX on VoucherVatMode {
  String get wire => switch (this) {
        VoucherVatMode.auto => 'auto',
        VoucherVatMode.manual => 'manual',
        VoucherVatMode.none => 'none',
      };

  static VoucherVatMode fromWire(String? raw) => switch (raw) {
        'manual' => VoucherVatMode.manual,
        'none' => VoucherVatMode.none,
        _ => VoucherVatMode.auto,
      };
}

class Voucher {
  String id, type, accountCode, name, note;
  double amount;
  DateTime date;
  bool vatIncluded;
  VoucherVatMode vatMode;
  double vatAmount;
  String? vatJournalEntryId;

  Voucher({
    String? id,
    required this.type,
    required this.accountCode,
    required this.name,
    required this.amount,
    required this.note,
    required this.date,
    this.vatIncluded = true,
    VoucherVatMode? vatMode,
    double? vatAmount,
    this.vatJournalEntryId,
  })  : id = (id == null || id.isEmpty) ? _genId('vch') : id,
        vatMode = vatMode ?? (vatIncluded ? VoucherVatMode.auto : VoucherVatMode.none),
        vatAmount = vatAmount ?? 0;

  double effectiveVatAmount() {
    if (type != 'سند صرف' ||
        !_isExpenseAccountCode(accountCode) ||
        accountCode == kZakatExpenseAccountCode ||
        amount <= 0) {
      return 0;
    }
    if (vatMode == VoucherVatMode.none || !vatIncluded) return 0;
    if (vatMode == VoucherVatMode.manual) return vatAmount.clamp(0, amount);
    if (taxRate <= 0) return 0;
    return _roundStockValue(amount - (amount / (1 + taxRate / 100)));
  }
}

List<Voucher> vouchers = [];

class JournalLine {
  String accountCode;
  double debit, credit;
  String memo;
  JournalLine({required this.accountCode, this.debit = 0, this.credit = 0, this.memo = ''});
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
}

List<JournalEntry> journalEntries = [];

bool _isExpenseAccountCode(String code) => code.startsWith('5');
double voucherTaxAmount(Voucher v) => v.effectiveVatAmount();

String _purchaseVatJournalId(String invoiceNo) => 'je_pinv_$invoiceNo';
String _purchaseVatJournalNo(String invoiceNo) => 'PINV-VAT-$invoiceNo';

bool _isVoucherVatJournal(JournalEntry je) =>
    je.no.startsWith('VAT-') || je.id.startsWith('je_vat');

bool _isPurchaseVatJournal(JournalEntry je) =>
    je.no.startsWith('PINV-VAT-') || je.id.startsWith('je_pinv_');

void _removePurchaseVatJournal(InvoiceData inv) {
  final targetId = _purchaseVatJournalId(inv.no);
  final targetNo = _purchaseVatJournalNo(inv.no);
  journalEntries.removeWhere((je) => je.id == targetId || je.no == targetNo);
}

void _removeVoucherVatJournal(Voucher voucher) {
  final targetId = voucher.vatJournalEntryId;
  final targetNo = 'VAT-${voucher.id}';
  journalEntries.removeWhere(
    (je) =>
        (targetId != null && targetId.isNotEmpty && je.id == targetId) ||
        je.no == targetNo,
  );
}

JournalEntry? buildVoucherVatDeductionJournalEntry(Voucher v, {String? existingId}) {
  final tax = _roundStockValue(v.effectiveVatAmount());
  if (tax <= 0) return null;
  return JournalEntry(
    id: existingId ?? v.vatJournalEntryId ?? _genId('je_vat'),
    no: 'VAT-${v.id}',
    description: 'خصم ضريبة سند صرف (${v.name.isNotEmpty ? v.name : v.id})',
    date: v.date,
    lines: [
      JournalLine(accountCode: kVatCollectedAccountCode, debit: tax, credit: 0, memo: 'خصم ضريبة مدخلات سند صرف ${v.id}'),
      JournalLine(accountCode: kVatPaidAccountCode, debit: 0, credit: tax, memo: 'تسوية ضريبة مدفوعة لسند صرف ${v.id}'),
    ],
  );
}

void syncVoucherVatDeductionJournal(Voucher v, {bool deductFromCollectedVat = true}) {
  _removeVoucherVatJournal(v);
  if (!deductFromCollectedVat) {
    v.vatJournalEntryId = null;
    return;
  }
  final entry = buildVoucherVatDeductionJournalEntry(v);
  if (entry == null) {
    v.vatJournalEntryId = null;
    return;
  }
  journalEntries.add(entry);
  v.vatJournalEntryId = entry.id;
}

Future<void> saveData() async {
  ensureTaxAccountsInTree();
  final p = await SharedPreferences.getInstance();
  await p.setString('items', jsonEncode(allItems.map((e) => {
    'id': e.id, 'name': e.name, 'nameEn': e.nameEn, 'number': e.number, 'barcode': e.barcode, 'unit': e.unit,
    'buy': e.buy, 'sell': e.sell, 'stock': e.stock, 'location': e.location, 'altNumbers': e.altNumbers,
    'altIds': e.altIds, 'avgCost': e.avgCost, 'lastBuy': e.lastBuy, 'lastSell': e.lastSell,
    'lastSupplier': e.lastSupplier, 'lastPurchaseDate': e.lastPurchaseDate, 'lastSaleDate': e.lastSaleDate,
  }).toList()));
  await p.setString('accounts', jsonEncode(accounts.map((e) => {'code': e.code, 'name': e.name}).toList()));
  await p.setString('vouchers', jsonEncode(vouchers.map((e) => {
    'id': e.id, 'type': e.type, 'accountCode': e.accountCode, 'name': e.name, 'amount': e.amount, 'note': e.note,
    'date': e.date.toIso8601String(), 'vatIncluded': e.vatIncluded, 'vatMode': e.vatMode.wire,
    'vatAmount': e.vatAmount, 'vatJournalEntryId': e.vatJournalEntryId,
  }).toList()));
  await p.setString('journal_entries', jsonEncode(journalEntries.map((e) => {
    'id': e.id, 'no': e.no, 'description': e.description, 'date': e.date.toIso8601String(), 'isZakatEntry': e.isZakatEntry,
    'lines': e.lines.map((l) => {'accountCode': l.accountCode, 'debit': l.debit, 'credit': l.credit, 'memo': l.memo}).toList(),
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
  final sSettings = p.getString('settings');
  if (sSettings != null && sSettings.isNotEmpty) {
    final m = jsonDecode(sSettings) as Map<String, dynamic>;
    companyName = (m['companyName'] ?? companyName).toString();
    companyPhone = (m['companyPhone'] ?? '').toString();
    companyAddress = (m['companyAddress'] ?? '').toString();
    companyTax = (m['companyTax'] ?? '').toString();
    userName = (m['userName'] ?? userName).toString();
    taxRate = (m['taxRate'] as num? ?? 15).toDouble();
    zakatRate = (m['zakatRate'] as num? ?? 2.5).toDouble();
  }
  final sItems = p.getString('items');
  if (sItems != null && sItems.isNotEmpty) {
    allItems = (jsonDecode(sItems) as List).map((raw) {
      final e = raw as Map<String, dynamic>;
      return Item(
        id: e['id']?.toString(),
        name: (e['name'] ?? '').toString(),
        nameEn: (e['nameEn'] ?? '').toString(),
        number: (e['number'] ?? '').toString(),
        barcode: (e['barcode'] ?? '').toString(),
        unit: (e['unit'] ?? 'حبة').toString(),
        buy: (e['buy'] as num? ?? 0).toDouble(),
        sell: (e['sell'] as num? ?? 0).toDouble(),
        stock: (e['stock'] as num? ?? 0).toInt(),
        location: (e['location'] ?? '').toString(),
        altNumbers: (e['altNumbers'] ?? '').toString(),
        altIds: List<String>.from(e['altIds'] ?? const []),
        avgCost: (e['avgCost'] as num?)?.toDouble(),
        lastBuy: (e['lastBuy'] as num?)?.toDouble(),
        lastSell: (e['lastSell'] as num?)?.toDouble(),
        lastSupplier: (e['lastSupplier'] ?? '').toString(),
        lastPurchaseDate: (e['lastPurchaseDate'] ?? '').toString(),
        lastSaleDate: (e['lastSaleDate'] ?? '').toString(),
      );
    }).toList();
  }
  final sAcc = p.getString('accounts');
  if (sAcc != null && sAcc.isNotEmpty) {
    accounts = (jsonDecode(sAcc) as List).map((raw) {
      final e = raw as Map<String, dynamic>;
      return Account((e['code'] ?? '').toString(), (e['name'] ?? '').toString());
    }).toList();
  }
  ensureTaxAccountsInTree();
  final sV = p.getString('vouchers');
  if (sV != null && sV.isNotEmpty) {
    vouchers = (jsonDecode(sV) as List).map((raw) {
      final e = raw as Map<String, dynamic>;
      return Voucher(
        id: e['id']?.toString(),
        type: (e['type'] ?? 'سند صرف').toString(),
        accountCode: (e['accountCode'] ?? '51').toString(),
        name: (e['name'] ?? '').toString(),
        amount: (e['amount'] as num? ?? 0).toDouble(),
        note: (e['note'] ?? '').toString(),
        date: DateTime.tryParse((e['date'] ?? '').toString()) ?? DateTime.now(),
        vatIncluded: e['vatIncluded'] as bool? ?? true,
        vatMode: VoucherVatModeX.fromWire(e['vatMode']?.toString()),
        vatAmount: (e['vatAmount'] as num?)?.toDouble() ?? 0,
        vatJournalEntryId: e['vatJournalEntryId']?.toString(),
      );
    }).toList();
  }
  final sJe = p.getString('journal_entries');
  if (sJe != null && sJe.isNotEmpty) {
    journalEntries = (jsonDecode(sJe) as List).map((raw) {
      final e = raw as Map<String, dynamic>;
      return JournalEntry(
        id: e['id']?.toString(),
        no: (e['no'] ?? '').toString(),
        description: (e['description'] ?? '').toString(),
        date: DateTime.tryParse((e['date'] ?? '').toString()) ?? DateTime.now(),
        isZakatEntry: e['isZakatEntry'] as bool? ?? false,
        lines: (e['lines'] as List? ?? []).map((lRaw) {
          final l = lRaw as Map<String, dynamic>;
          return JournalLine(
            accountCode: (l['accountCode'] ?? '').toString(),
            debit: (l['debit'] as num? ?? 0).toDouble(),
            credit: (l['credit'] as num? ?? 0).toDouble(),
            memo: (l['memo'] ?? '').toString(),
          );
        }).toList(),
      );
    }).toList();
  }
  final sInv = p.getString('invoices');
  if (sInv != null && sInv.isNotEmpty) {
    savedInvoices = (jsonDecode(sInv) as List).map((raw) {
      final e = raw as Map<String, dynamic>;
      final rows = (e['rows'] as List? ?? []).map((rRaw) {
        final r = rRaw as Map<String, dynamic>;
        final itemId = r['itemId']?.toString();
        final barcode = r['barcode']?.toString();
        var matches = itemId != null ? allItems.where((i) => i.id == itemId) : const Iterable<Item>.empty();
        if (matches.isEmpty && barcode != null) matches = allItems.where((i) => i.barcode == barcode);
        return InvRow(
          item: matches.isEmpty ? null : matches.first,
          qty: (r['qty'] as num? ?? 0).toDouble(),
          price: (r['price'] as num? ?? 0).toDouble(),
          discPercent: (r['discPercent'] as num? ?? 0).toDouble(),
          discAmount: (r['discAmount'] as num? ?? 0).toDouble(),
          deductions: (r['deductions'] as num? ?? 0).toDouble(),
          note: (r['note'] ?? '').toString(),
          displayName: (r['displayName'] ?? '').toString(),
        );
      }).toList();
      final ed = (e['extraDisc'] as num? ?? 0).toDouble();
      return InvoiceData(
        no: (e['no'] ?? '').toString(),
        type: (e['type'] ?? 'فاتورة مبيعات').toString(),
        rows: rows,
        date: DateTime.tryParse((e['date'] ?? '').toString()) ?? DateTime.now(),
        branch: (e['branch'] ?? 'الفرع الرئيسي').toString(),
        party: (e['party'] ?? '').toString(),
        payment: (e['payment'] ?? 'نقدي').toString(),
        phone: (e['phone'] ?? '').toString(),
        sellerName: (e['sellerName'] ?? '').toString(),
        sellerTax: (e['sellerTax'] ?? '').toString(),
        buyerTax: (e['buyerTax'] ?? '').toString(),
        extraDisc: ed,
        extraDiscValue: (e['extraDiscValue'] as num?)?.toDouble() ?? ed,
        extraDiscPercent: (e['extraDiscPercent'] as num?)?.toDouble() ?? 0,
        discAfterTax: (e['discAfterTax'] as num? ?? 0).toDouble(),
        received: e['received'] as bool? ?? false,
        paidAmount: (e['paidAmount'] as num? ?? 0).toDouble(),
      );
    }).toList();
  }
  await loadOpeningBalances();
  if (savedInvoices.isNotEmpty || openingStockByItemId.isNotEmpty) {
    rebuildStockAndAvgCost(openingStockByItemId: openingStockByItemId, openingAvgByItemId: openingAvgByItemId);
  }
}

Future<void> upsertVoucher(Voucher updated, {Voucher? existing}) async {
  if (existing != null) {
    final idx = vouchers.indexOf(existing);
    if (idx != -1) {
      vouchers[idx] = updated;
    } else {
      final byId = vouchers.indexWhere((v) => v.id == existing.id);
      if (byId != -1) vouchers[byId] = updated; else vouchers.add(updated);
    }
  } else {
    vouchers.add(updated);
  }
  await saveData();
}

Future<void> upsertVoucherWithVatJournal(
  Voucher updated, {
  Voucher? existing,
  bool deductFromCollectedVat = true,
}) async {
  if (existing != null && existing.id != updated.id) _removeVoucherVatJournal(existing);
  syncVoucherVatDeductionJournal(updated, deductFromCollectedVat: deductFromCollectedVat);
  await upsertVoucher(updated, existing: existing);
}

Future<bool> deleteVoucher(Voucher voucher) async {
  var removed = vouchers.remove(voucher);
  if (voucher.id.isNotEmpty) {
    final beforeLen = vouchers.length;
    vouchers.removeWhere((v) => v.id == voucher.id);
    if (vouchers.length < beforeLen) removed = true;
  }
  _removeVoucherVatJournal(voucher);
  if (!removed) return false;
  await saveData();
  return true;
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

double _journalDeltaForAccount(String code) {
  double sum = 0;
  for (final je in journalEntries) {
    for (final line in je.lines) {
      if (line.accountCode == code) sum += line.debit - line.credit;
    }
  }
  return sum;
}

double accountBalance(String code) {
  final jDelta = _journalDeltaForAccount(code);
  switch (code) {
    case kVatPaidAccountCode:
      final manualCredits = journalEntries.where((je) => !_isVoucherVatJournal(je)).fold(0.0, (sum, je) {
        return sum + je.lines.where((l) => l.accountCode == kVatPaidAccountCode).fold(0.0, (a, b) => a + b.credit);
      });
      final manualDebits = journalEntries.where((je) => !_isVoucherVatJournal(je) && !_isPurchaseVatJournal(je)).fold(0.0, (sum, je) {
        return sum + je.lines.where((l) => l.accountCode == kVatPaidAccountCode).fold(0.0, (a, b) => a + b.debit);
      });
      return (vatTotalPaid() + manualDebits - manualCredits).clamp(0.0, double.infinity);
    case kVatCollectedAccountCode:
      return (vatCollectedFromInvoices() - jDelta).clamp(0.0, double.infinity);
    case kZakatProvisionAccountCode:
      return -jDelta;
    case kZakatExpenseAccountCode:
      final vZakat = vouchers.where((v) => v.type == 'سند صرف' && v.accountCode == kZakatExpenseAccountCode).fold(0.0, (s, v) => s + v.amount);
      return vZakat + jDelta;
    case '13':
      final stockValue = allItems.fold(0.0, (s, it) => s + (it.stock < 0 ? 0 : it.stock) * it.avgCost);
      return _roundStockValue(stockValue + jDelta);
    case '41':
      return savedInvoices.where((e) => e.type == 'فاتورة مبيعات').fold(0.0, (s, e) => s + e.subTotal) - jDelta;
    case '42':
      return savedInvoices.where((e) => e.type == 'مردود مبيعات').fold(0.0, (s, e) => s + e.subTotal) + jDelta;
    default:
      return jDelta;
  }
}

double vatNetPayable() => accountBalance(kVatCollectedAccountCode) - accountBalance(kVatPaidAccountCode);

JournalEntry? buildPurchaseInvoiceVatJournalEntry(InvoiceData inv) {
  if (inv.type != 'فاتورة مشتريات') return null;
  final tax = _roundStockValue(inv.tax);
  if (tax <= 0) return null;
  return JournalEntry(
    id: _purchaseVatJournalId(inv.no),
    no: _purchaseVatJournalNo(inv.no),
    description: 'خصم ضريبة فاتورة مشتريات رقم ${inv.no} (${inv.party})',
    date: inv.date,
    lines: [
      JournalLine(accountCode: kVatCollectedAccountCode, debit: tax, credit: 0, memo: 'خصم ضريبة مدخلات فاتورة مشتريات ${inv.no}'),
      JournalLine(accountCode: kVatPaidAccountCode, debit: 0, credit: tax, memo: 'تسوية ضريبة مدفوعة لفاتورة مشتريات ${inv.no}'),
    ],
  );
}

void syncPurchaseInvoiceVatJournal(InvoiceData inv, {bool deductFromCollectedVat = true}) {
  _removePurchaseVatJournal(inv);
  if (!deductFromCollectedVat) return;
  final entry = buildPurchaseInvoiceVatJournalEntry(inv);
  if (entry != null) journalEntries.add(entry);
}

Future<void> savePurchaseInvoice({
  required InvoiceData invoice,
  InvoiceData? existing,
  bool deductVatInJournal = true,
}) async {
  if (existing != null) {
    _removePurchaseVatJournal(existing);
    final idx = savedInvoices.indexOf(existing);
    if (idx != -1) {
      savedInvoices[idx] = invoice;
    } else {
      final sameDateIdx = savedInvoices.indexWhere((e) => e.type == 'فاتورة مشتريات' && e.no == existing.no && e.date == existing.date);
      if (sameDateIdx != -1) savedInvoices[sameDateIdx] = invoice; else savedInvoices.add(invoice);
    }
  } else {
    savedInvoices.removeWhere((e) => e.type == 'فاتورة مشتريات' && e.no == invoice.no && e.date == invoice.date);
    savedInvoices.add(invoice);
  }
  _removePurchaseVatJournal(invoice);
  syncPurchaseInvoiceVatJournal(invoice, deductFromCollectedVat: deductVatInJournal);
  final movements = rebuildStockAndAvgCost(openingStockByItemId: openingStockByItemId, openingAvgByItemId: openingAvgByItemId);
  await saveLastStockRebuildMeta(timestamp: DateTime.now(), movementCount: movements.length);
  await saveData();
}

Future<void> deletePurchaseInvoice(InvoiceData inv) async {
  savedInvoices.remove(inv);
  savedInvoices.removeWhere((e) => e.no == inv.no && e.type == 'فاتورة مشتريات');
  _removePurchaseVatJournal(inv);
  final movements = rebuildStockAndAvgCost(openingStockByItemId: openingStockByItemId, openingAvgByItemId: openingAvgByItemId);
  await saveLastStockRebuildMeta(timestamp: DateTime.now(), movementCount: movements.length);
  await saveData();
}

class MonthlyProfitSummary {
  final double salesSubtotal, grossProfitFromInvoices, voucherExpensesExVat, journalExpensesExVat, totalExpensesExVat, netMonthlyProfit;
  const MonthlyProfitSummary({
    required this.salesSubtotal,
    required this.grossProfitFromInvoices,
    required this.voucherExpensesExVat,
    required this.journalExpensesExVat,
    required this.totalExpensesExVat,
    required this.netMonthlyProfit,
  });
  double get marginPercent => salesSubtotal <= 0 ? 0 : (netMonthlyProfit / salesSubtotal) * 100;
}

MonthlyProfitSummary calculateMonthlyProfitSummary({DateTime? referenceDate}) {
  final ref = referenceDate ?? DateTime.now();
  bool inMonth(DateTime d) => d.year == ref.year && d.month == ref.month;

  double salesSubtotal = 0, invoiceProfit = 0;
  for (final inv in savedInvoices) {
    if (!inMonth(inv.date)) continue;
    if (inv.type == 'فاتورة مبيعات') {
      salesSubtotal += inv.subTotal;
      invoiceProfit += inv.profit;
    } else if (inv.type == 'مردود مبيعات') {
      salesSubtotal -= inv.subTotal;
      invoiceProfit += inv.profit;
    }
  }

  double voucherExpensesExVat = 0;
  for (final v in vouchers) {
    if (!inMonth(v.date)) continue;
    if (v.type == 'سند صرف' && _isExpenseAccountCode(v.accountCode)) {
      final net = v.amount - voucherTaxAmount(v);
      voucherExpensesExVat += net < 0 ? 0 : net;
    }
  }

  double journalExpensesExVat = 0;
  for (final je in journalEntries) {
    if (!inMonth(je.date)) continue;
    for (final line in je.lines) {
      if (_isExpenseAccountCode(line.accountCode)) journalExpensesExVat += (line.debit - line.credit);
    }
  }

  final totalExpensesExVat = voucherExpensesExVat + journalExpensesExVat;
  return MonthlyProfitSummary(
    salesSubtotal: salesSubtotal,
    grossProfitFromInvoices: invoiceProfit,
    voucherExpensesExVat: voucherExpensesExVat,
    journalExpensesExVat: journalExpensesExVat,
    totalExpensesExVat: totalExpensesExVat,
    netMonthlyProfit: invoiceProfit - totalExpensesExVat,
  );
}

InputDecoration dec(String label) => InputDecoration(
  labelText: label, border: const OutlineInputBorder(), filled: true, fillColor: Colors.white, isDense: true,
);

Widget _invRow(String a, String b, {bool bold = false}) => Padding(
  padding: const EdgeInsets.symmetric(vertical: 3),
  child: Row(children: [
    Expanded(child: Text(a, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal))),
    Text(b, style: TextStyle(fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
  ]),
);

class MonthlyProfitCard extends StatelessWidget {
  final DateTime? referenceDate;
  final VoidCallback? onTap;

  const MonthlyProfitCard({super.key, this.referenceDate, this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = calculateMonthlyProfitSummary(referenceDate: referenceDate);
    final isProfit = s.netMonthlyProfit >= 0;
    final accent = isProfit ? kGreen : kRed;
    final prefix = s.netMonthlyProfit > 0 ? '+' : '';
    final marginPrefix = s.marginPercent > 0 ? '+' : '';
    final ref = referenceDate ?? DateTime.now();

    return Card(
      elevation: 1.5,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            gradient: LinearGradient(colors: [accent.withValues(alpha: 0.12), Colors.white], begin: Alignment.topRight, end: Alignment.bottomLeft),
            border: Border.all(color: accent.withValues(alpha: 0.28)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(isProfit ? Icons.trending_up_rounded : Icons.trending_down_rounded, color: accent),
                  const SizedBox(width: 8),
                  Expanded(child: Text('صافي الأرباح الشهرية (${ref.month}/${ref.year})', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold))),
                  Text('$marginPrefix${s.marginPercent.toStringAsFixed(1)}%', style: TextStyle(fontWeight: FontWeight.bold, color: accent)),
                ],
              ),
              const SizedBox(height: 10),
              Text('$prefix${fmt(s.netMonthlyProfit)}', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: accent)),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(child: _invRow('ربح الفواتير', fmt(s.grossProfitFromInvoices))),
                  const SizedBox(width: 12),
                  Expanded(child: _invRow('كل المصروفات', fmt(s.totalExpensesExVat))),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class VoucherEditorScreen extends StatefulWidget {
  final Voucher? initial;
  const VoucherEditorScreen({super.key, this.initial});

  @override
  State<VoucherEditorScreen> createState() => _VoucherEditorScreenState();
}

class _VoucherEditorScreenState extends State<VoucherEditorScreen> {
  late final TextEditingController _nameCtrl, _amountCtrl, _vatCtrl, _noteCtrl;
  late String _accountCode;
  late VoucherVatMode _vatMode;
  bool _deductVatInJournal = true;

  @override
  void initState() {
    super.initState();
    final v = widget.initial;
    _nameCtrl = TextEditingController(text: v?.name ?? '');
    _amountCtrl = TextEditingController(text: v != null ? v.amount.toStringAsFixed(2) : '');
    _vatMode = v?.vatMode ?? VoucherVatMode.auto;
    _vatCtrl = TextEditingController(text: (v?.effectiveVatAmount() ?? 0).toStringAsFixed(2));
    _noteCtrl = TextEditingController(text: v?.note ?? '');
    _accountCode = v?.accountCode ?? '51';
    _deductVatInJournal = v == null ? true : (v.vatJournalEntryId != null || journalEntries.any((je) => je.no == 'VAT-${v.id}'));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    _vatCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _recalcAutoVat() {
    if (_vatMode != VoucherVatMode.auto) return;
    final amount = double.tryParse(_amountCtrl.text.replaceAll(',', '')) ?? 0;
    final isExpense = _isExpenseAccountCode(_accountCode) && _accountCode != kZakatExpenseAccountCode;
    final vat = (!isExpense || taxRate <= 0 || amount <= 0) ? 0.0 : _roundStockValue(amount - (amount / (1 + taxRate / 100)));
    _vatCtrl.text = vat.toStringAsFixed(2);
  }

  Future<void> _save() async {
    final amount = double.tryParse(_amountCtrl.text.replaceAll(',', '')) ?? 0;
    if (amount <= 0) return;
    final manualVat = double.tryParse(_vatCtrl.text.replaceAll(',', '')) ?? 0;
    final isExpense = _isExpenseAccountCode(_accountCode) && _accountCode != kZakatExpenseAccountCode;
    final autoVat = (!isExpense || taxRate <= 0) ? 0.0 : _roundStockValue(amount - (amount / (1 + taxRate / 100)));
    final voucher = Voucher(
      id: widget.initial?.id,
      type: 'سند صرف',
      accountCode: _accountCode,
      name: _nameCtrl.text.trim().isEmpty ? 'مصروف' : _nameCtrl.text.trim(),
      amount: amount,
      note: _noteCtrl.text.trim(),
      date: widget.initial?.date ?? DateTime.now(),
      vatIncluded: _vatMode != VoucherVatMode.none,
      vatMode: _vatMode,
      vatAmount: _vatMode == VoucherVatMode.manual ? manualVat.clamp(0, amount) : (_vatMode == VoucherVatMode.auto ? autoVat : 0),
      vatJournalEntryId: widget.initial?.vatJournalEntryId,
    );
    await upsertVoucherWithVatJournal(voucher, existing: widget.initial, deductFromCollectedVat: _deductVatInJournal);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final expenseAccounts = accounts.where((a) => _isExpenseAccountCode(a.code)).toList();
    final selectedCode = expenseAccounts.any((a) => a.code == _accountCode) ? _accountCode : '51';
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(title: const Text('سند صرف وضريبة المدخلات'), backgroundColor: kGreen, foregroundColor: Colors.white),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          TextField(controller: _nameCtrl, decoration: dec('البيان / المستفيد')),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: selectedCode,
            decoration: dec('حساب المصروف'),
            items: [for (final a in expenseAccounts) DropdownMenuItem(value: a.code, child: Text('${a.code} - ${a.name}'))],
            onChanged: (v) {
              if (v == null) return;
              setState(() {
                _accountCode = v;
                _recalcAutoVat();
              });
            },
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: dec('المبلغ الإجمالي (شامل الضريبة)'),
            onChanged: (_) => setState(_recalcAutoVat),
          ),
          const SizedBox(height: 10),
          SegmentedButton<VoucherVatMode>(
            segments: const [
              ButtonSegment(value: VoucherVatMode.auto, label: Text('تلقائية')),
              ButtonSegment(value: VoucherVatMode.manual, label: Text('يدوية')),
              ButtonSegment(value: VoucherVatMode.none, label: Text('بدون')),
            ],
            selected: {_vatMode},
            onSelectionChanged: (s) => setState(() {
              _vatMode = s.first;
              if (_vatMode == VoucherVatMode.auto) _recalcAutoVat();
              if (_vatMode == VoucherVatMode.none) _vatCtrl.text = '0.00';
            }),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _vatCtrl,
            enabled: _vatMode == VoucherVatMode.manual,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: dec('قيمة الضريبة (ر.س)'),
          ),
          SwitchListTile(
            value: _deductVatInJournal,
            onChanged: (v) => setState(() => _deductVatInJournal = v),
            title: const Text('ترحيل قيد خصم الضريبة من الضريبة المحصلة'),
          ),
          TextField(controller: _noteCtrl, decoration: dec('ملاحظات')),
          const SizedBox(height: 16),
          FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save), label: const Text('حفظ السند وترحيل القيد')),
        ],
      ),
    );
  }
}

class VouchersListScreen extends StatefulWidget {
  const VouchersListScreen({super.key});

  @override
  State<VouchersListScreen> createState() => _VouchersListScreenState();
}

class _VouchersListScreenState extends State<VouchersListScreen> {
  Future<void> _openEditor([Voucher? v]) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => VoucherEditorScreen(initial: v)));
    if (mounted) setState(() {});
  }

  Future<void> _confirmDelete(Voucher v) async {
    final deleted = await deleteVoucher(v);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(deleted ? 'تم حذف السند وقيد الضريبة المرتبط به.' : 'السند غير موجود.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        title: const Text('سجل السندات'),
        backgroundColor: kGreen,
        foregroundColor: Colors.white,
        actions: [IconButton(icon: const Icon(Icons.add), onPressed: () => _openEditor())],
      ),
      body: vouchers.isEmpty
          ? const Center(child: Text('لا توجد سندات مسجلة بعد.'))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: vouchers.length,
              itemBuilder: (_, i) {
                final v = vouchers[i];
                return Card(
                  child: ListTile(
                    title: Text(v.name),
                    subtitle: Text('${v.type} • ${fmt(v.amount)} • ضريبة: ${fmt(voucherTaxAmount(v))}'),
                    onTap: () => _openEditor(v),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: kRed),
                      onPressed: () => _confirmDelete(v),
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class PurchaseInvoiceScreen extends StatefulWidget {
  const PurchaseInvoiceScreen({super.key});

  @override
  State<PurchaseInvoiceScreen> createState() => _PurchaseInvoiceScreenState();
}

class _PurchaseInvoiceScreenState extends State<PurchaseInvoiceScreen> {
  final _noCtrl = TextEditingController(text: 'PINV-${DateTime.now().millisecondsSinceEpoch % 100000}');
  final _qtyCtrl = TextEditingController(text: '1');
  final _priceCtrl = TextEditingController(text: '0');
  final _discCtrl = TextEditingController(text: '0');

  late String _supplier;
  Item? _selectedItem;
  bool _deductVatInJournal = true;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _supplier = suppliers.isNotEmpty ? suppliers.first.name : 'مورد نقدي';
    if (allItems.isNotEmpty) {
      _selectedItem = allItems.first;
      _priceCtrl.text = _selectedItem!.buy.toStringAsFixed(2);
    }
  }

  @override
  void dispose() {
    _noCtrl.dispose();
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    _discCtrl.dispose();
    super.dispose();
  }

  double get _qty => ((double.tryParse(_qtyCtrl.text.replaceAll(',', '')) ?? 0) < 0)
      ? 0
      : (double.tryParse(_qtyCtrl.text.replaceAll(',', '')) ?? 0);

  double get _price => ((double.tryParse(_priceCtrl.text.replaceAll(',', '')) ?? 0) < 0)
      ? 0
      : (double.tryParse(_priceCtrl.text.replaceAll(',', '')) ?? 0);

  double get _disc {
    final v = double.tryParse(_discCtrl.text.replaceAll(',', '')) ?? 0;
    return v.clamp(0, _qty * _price);
  }

  double get _subTotal => (_qty * _price - _disc).clamp(0, double.infinity);
  double get _tax => _roundStockValue(_subTotal * taxRate / 100);
  double get _total => _subTotal + _tax;

  Future<void> _save() async {
    final no = _noCtrl.text.trim();
    if (no.isEmpty || _selectedItem == null || _qty <= 0) {
      setState(() => _errorText = 'أدخل رقم الفاتورة واختر صنفًا بكمية أكبر من صفر.');
      return;
    }
    final row = InvRow(item: _selectedItem, qty: _qty, price: _price, discAmount: _disc, displayName: _selectedItem!.name);
    final invoice = InvoiceData(
      no: no,
      type: 'فاتورة مشتريات',
      rows: [row],
      date: DateTime.now(),
      branch: 'الفرع الرئيسي',
      party: _supplier,
      payment: 'آجل',
      sellerName: _supplier,
      sellerTax: companyTax,
      paidAmount: 0,
    );
    await savePurchaseInvoice(invoice: invoice, deductVatInJournal: _deductVatInJournal);
    if (!mounted) return;
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final supplierNames = <String>{for (final s in suppliers) s.name, _supplier}.toList();
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(title: const Text('فاتورة مشتريات جديدة'), backgroundColor: kGreen, foregroundColor: Colors.white),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          TextField(controller: _noCtrl, decoration: dec('رقم الفاتورة')),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _supplier,
            decoration: dec('المورد'),
            items: [for (final name in supplierNames) DropdownMenuItem(value: name, child: Text(name))],
            onChanged: (v) {
              if (v != null) setState(() => _supplier = v);
            },
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<Item>(
            value: _selectedItem,
            decoration: dec('الصنف'),
            items: [for (final item in allItems) DropdownMenuItem(value: item, child: Text('${item.name} (${item.barcode})'))],
            onChanged: (item) {
              setState(() {
                _selectedItem = item;
                if (item != null) _priceCtrl.text = item.buy.toStringAsFixed(2);
              });
            },
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: TextField(controller: _qtyCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('الكمية'), onChanged: (_) => setState(() {}))),
              const SizedBox(width: 10),
              Expanded(child: TextField(controller: _priceCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('سعر الشراء'), onChanged: (_) => setState(() {}))),
            ],
          ),
          const SizedBox(height: 10),
          TextField(controller: _discCtrl, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: dec('خصم على السطر (ر.س)'), onChanged: (_) => setState(() {})),
          SwitchListTile(
            value: _deductVatInJournal,
            onChanged: (v) => setState(() => _deductVatInJournal = v),
            title: const Text('خصم ضريبة المشتريات من الضريبة المحصلة بالقيد'),
          ),
          if (_errorText != null) ...[
            Text(_errorText!, style: const TextStyle(color: kRed, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(children: [
                _invRow('الإجمالي قبل الضريبة', fmt(_subTotal)),
                _invRow('ضريبة القيمة المضافة (${taxRate.toStringAsFixed(0)}%)', fmt(_tax)),
                const Divider(),
                _invRow('الإجمالي شامل الضريبة', fmt(_total), bold: true),
              ]),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(onPressed: _save, icon: const Icon(Icons.check_circle_outline), label: const Text('حفظ الفاتورة وتحديث المخزون والضريبة')),
        ],
      ),
    );
  }
}

class PurchaseInvoicesListScreen extends StatefulWidget {
  const PurchaseInvoicesListScreen({super.key});

  @override
  State<PurchaseInvoicesListScreen> createState() => _PurchaseInvoicesListScreenState();
}

class _PurchaseInvoicesListScreenState extends State<PurchaseInvoicesListScreen> {
  Future<void> _delete(InvoiceData inv) async {
    await deletePurchaseInvoice(inv);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('تم حذف الفاتورة ${inv.no}.')));
  }

  @override
  Widget build(BuildContext context) {
    final list = savedInvoices.where((e) => e.type == 'فاتورة مشتريات').toList();
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(title: const Text('سجل فواتير المشتريات'), backgroundColor: kGreen, foregroundColor: Colors.white),
      body: list.isEmpty
          ? const Center(child: Text('لا توجد فواتير مشتريات محفوظة.'))
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: list.length,
              itemBuilder: (_, i) {
                final inv = list[i];
                return Card(
                  child: ListTile(
                    title: Text('${inv.no} • ${inv.party}'),
                    subtitle: Text('الإجمالي: ${fmt(inv.total)} • الضريبة: ${fmt(inv.tax)}'),
                    trailing: IconButton(icon: const Icon(Icons.delete_outline, color: kRed), onPressed: () => _delete(inv)),
                  ),
                );
              },
            ),
    );
  }
}

class AlAmanaApp extends StatefulWidget {
  const AlAmanaApp({super.key});

  @override
  State<AlAmanaApp> createState() => _AlAmanaAppState();
}

class _AlAmanaAppState extends State<AlAmanaApp> {
  Future<void> _openRoute(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final purchasesCount = savedInvoices.where((e) => e.type == 'فاتورة مشتريات').length;
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        title: Text(companyName),
        backgroundColor: kGreen,
        foregroundColor: Colors.white,
        actions: [
          IconButton(tooltip: 'فاتورة مشتريات جديدة', icon: const Icon(Icons.add_shopping_cart_rounded), onPressed: () => _openRoute(const PurchaseInvoiceScreen())),
          IconButton(tooltip: 'سند صرف جديد', icon: const Icon(Icons.receipt_long_rounded), onPressed: () => _openRoute(const VoucherEditorScreen())),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          MonthlyProfitCard(onTap: () => setState(() {})),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.add_shopping_cart_rounded, color: kBlue),
              title: const Text('فاتورة مشتريات جديدة'),
              subtitle: Text('إجمالي المشتريات المسجلة: $purchasesCount'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => _openRoute(const PurchaseInvoiceScreen()),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.inventory_2_rounded, color: kBlue),
              title: const Text('سجل فواتير المشتريات'),
              subtitle: const Text('استعراض وحذف الفواتير مع إعادة بناء المخزون'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => _openRoute(const PurchaseInvoicesListScreen()),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.receipt_long_rounded, color: kGreen),
              title: const Text('إضافة سند صرف وضريبة المدخلات'),
              subtitle: Text('صافي الضريبة المستحقة: ${fmt(vatNetPayable())}'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => _openRoute(const VoucherEditorScreen()),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.list_alt_rounded, color: kGreen),
              title: const Text('سجل السندات'),
              subtitle: Text('عدد السندات: ${vouchers.length}'),
              trailing: const Icon(Icons.chevron_left),
              onTap: () => _openRoute(const VouchersListScreen()),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadData();
  runApp(const MaterialApp(
    home: AlAmanaApp(),
    debugShowCheckedModeBanner: false,
  ));
}
