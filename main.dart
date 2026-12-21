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
  if (rawStock != null && rawStock.isNotEmpty) {
    final decoded = jsonDecode(rawStock) as Map<String, dynamic>;
    openingStockByItemId = {
      for (final e in decoded.entries) e.key: (e.value as num).toDouble(),
    };
  }
  final rawAvg = p.getString('opening_avg_by_item_id');
  if (rawAvg != null && rawAvg.isNotEmpty) {
    final decoded = jsonDecode(rawAvg) as Map<String, dynamic>;
    openingAvgByItemId = {
      for (final e in decoded.entries) e.key: (e.value as num).toDouble(),
    };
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
  Account('2', 'الخص
