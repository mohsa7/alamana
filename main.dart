import 'dart:convert';
import 'dart:io';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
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

const String _kCsvSeparatorPrefKey = 'stock_movements_csv_separator';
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

Future<void> saveLastCsvSeparator(String separator) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_kCsvSeparatorPrefKey, separator == ';' ? ';' : ',');
}

Future<String> loadLastCsvSeparator() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString(_kCsvSeparatorPrefKey) == ';' ? ';' : ',';
}

Future<void> saveLastStockRebuildMeta({required DateTime timestamp, required int movementCount}) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_kLastStockRebuildAtKey, timestamp.toUtc().toIso8601String());
  await prefs.setInt(_kLastStockRebuildCountKey, movementCount < 0 ? 0 : movementCount);
}

Future<DateTime?> loadLastStockRebuildAt() async {
  final prefs = await SharedPreferences.getInstance();
  final raw = prefs.getString(_kLastStockRebuildAtKey);
  if (raw == null || raw.isEmpty) return null;
  return DateTime.tryParse(raw)?.toLocal();
}

Future<int?> loadLastStockRebuildCount() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getInt(_kLastStockRebuildCountKey);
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

Future<List<StockMovement>> runRebuildAndSaveOpeningBalances({
  Map<String, double>? stockMap,
  Map<String, double>? avgMap,
  bool resetLastMetaBeforeRebuild = true,
}) async {
  if (stockMap != null) openingStockByItemId = Map<String, double>.from(stockMap);
  if (avgMap != null) openingAvgByItemId = Map<String, double>.from(avgMap);
  await saveOpeningBalances();
  final movements = rebuildStockAndAvgCost(
    openingStockByItemId: openingStockByItemId,
    openingAvgByItemId: openingAvgByItemId,
    resetLastMetaBeforeRebuild: resetLastMetaBeforeRebuild,
  );
  await saveData();
  await saveLastStockRebuildMeta(timestamp: DateTime.now(), movementCount: movements.length);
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
  journalEntries.removeWhere((je) => je.id == v.vatJournalEntryId || je.no == 'VAT-${v.id}');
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
  if (existing != null && existing.id != updated.id) {
    journalEntries.removeWhere((je) => je.id == existing.vatJournalEntryId || je.no == 'VAT-${existing.id}');
  }
  syncVoucherVatDeductionJournal(updated, deductFromCollectedVat: deductFromCollectedVat);
  await upsertVoucher(updated, existing: existing);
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

double _journalCreditForAccount(String code, {String? prefixToExclude}) {
  double sum = 0;
  for (final je in journalEntries) {
    if (prefixToExclude != null && je.no.startsWith(prefixToExclude)) continue;
    for (final line in je.lines) {
      if (line.accountCode == code) sum += line.credit;
    }
  }
  return sum;
}

double accountBalance(String code) {
  final jDelta = _journalDeltaForAccount(code);
  switch (code) {
    case kVatPaidAccountCode:
      final manualCredits = _journalCreditForAccount(kVatPaidAccountCode, prefixToExclude: 'VAT-');
      final debits = journalEntries
          .where((je) => !je.no.startsWith('VAT-') && !je.no.startsWith('PINV-VAT-'))
          .fold(0.0, (s, je) => s + je.lines.where((l) => l.accountCode == kVatPaidAccountCode).fold(0.0, (a, b) => a + b.debit));
      return (vatTotalPaid() + debits - manualCredits).clamp(0, double.infinity);
    case kVatCollectedAccountCode:
      return (vatCollectedFromInvoices() - jDelta).clamp(0, double.infinity);
    case kZakatProvisionAccountCode:
      return -jDelta;
    case kZakatExpenseAccountCode:
      final vZakat = vouchers.where((v) => v.type == 'سند صرف' && v.accountCode == kZakatExpenseAccountCode).fold(0.0, (s, v) => s + v.amount);
      return vZakat + jDelta;
    case '13':
      return allItems.fold(0.0, (s, it) => s + (it.stock < 0 ? 0 : it.stock) * it.avgCost) + jDelta;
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
    id: 'je_pinv_${inv.no}',
    no: 'PINV-VAT-${inv.no}',
    description: 'خصم ضريبة فاتورة مشتريات رقم ${inv.no} (${inv.party})',
    date: inv.date,
    lines: [
      JournalLine(accountCode: kVatCollectedAccountCode, debit: tax, credit: 0, memo: 'خصم ضريبة مدخلات فاتورة مشتريات ${inv.no}'),
      JournalLine(accountCode: kVatPaidAccountCode, debit: 0, credit: tax, memo: 'تسوية ضريبة مدفوعة لفاتورة مشتريات ${inv.no}'),
    ],
  );
}

void syncPurchaseInvoiceVatJournal(InvoiceData inv, {bool deductFromCollectedVat = true}) {
  journalEntries.removeWhere((je) => je.no == 'PINV-VAT-${inv.no}' || je.id == 'je_pinv_${inv.no}');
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
    final idx = savedInvoices.indexOf(existing);
    if (idx != -1) {
      savedInvoices[idx] = invoice;
    } else {
      final byNo = savedInvoices.indexWhere((e) => e.no == existing.no && e.type == 'فاتورة مشتريات');
      if (byNo != -1) savedInvoices[byNo] = invoice; else savedInvoices.add(invoice);
    }
    journalEntries.removeWhere((je) => je.no == 'PINV-VAT-${existing.no}' || je.id == 'je_pinv_${existing.no}');
  } else {
    savedInvoices.removeWhere((e) => e.no == invoice.no && e.type == 'فاتورة مشتريات');
    savedInvoices.add(invoice);
  }
  syncPurchaseInvoiceVatJournal(invoice, deductFromCollectedVat: deductVatInJournal);
  final movements = rebuildStockAndAvgCost(openingStockByItemId: openingStockByItemId, openingAvgByItemId: openingAvgByItemId);
  await saveLastStockRebuildMeta(timestamp: DateTime.now(), movementCount: movements.length);
  await saveData();
}

Future<void> deletePurchaseInvoice(InvoiceData inv) async {
  savedInvoices.remove(inv);
  savedInvoices.removeWhere((e) => e.no == inv.no && e.type == 'فاتورة مشتريات');
  journalEntries.removeWhere((je) => je.no == 'PINV-VAT-${inv.no}' || je.id == 'je_pinv_${inv.no}');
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
  for (final inv in savedInvoices)
