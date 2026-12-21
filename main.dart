// ============================================================
// main.dart — محل الأمانة (إدارة المخزون والفواتير)
// ============================================================

import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ==================== الخط العربي ====================
Future<pw.Font> loadArabicFont() async {
  final d = await rootBundle.load('assets/fonts/Zain-Regular.ttf');
  return pw.Font.ttf(d);
}

// ==================== باركود Code128 ====================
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

// ==================== زاتكا QR ====================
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

Future<Uint8List> _rasterToPng(PdfRaster raster) => raster.toPng();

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

// ==================== ثوابت ومتغيرات عامة ====================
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

// ==================== دوال التطبيع والبحث ====================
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

// ==================== النماذج ====================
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

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'nameEn': nameEn,
        'number': number,
        'barcode': barcode,
        'unit': unit,
        'location': location,
        'altNumbers': altNumbers,
        'altIds': altIds,
        'buy': buy,
        'sell': sell,
        'avgCost': avgCost,
        'lastBuy': lastBuy,
        'lastSell': lastSell,
        'stock': stock,
        'lastSupplier': lastSupplier,
        'lastPurchaseDate': lastPurchaseDate,
        'lastSaleDate': lastSaleDate,
      };

  static Item fromJson(Map<String, dynamic> j) => Item(
        id: j['id'] as String?,
        name: j['name'] as String? ?? '',
        nameEn: j['nameEn'] as String? ?? '',
        number: j['number'] as String? ?? '',
        barcode: j['barcode'] as String? ?? '',
        unit: j['unit'] as String? ?? 'حبة',
        location: j['location'] as String? ?? '',
        altNumbers: j['altNumbers'] as String? ?? '',
        altIds: (j['altIds'] as List?)?.cast<String>() ?? [],
        buy: (j['buy'] as num?)?.toDouble() ?? 0,
        sell: (j['sell'] as num?)?.toDouble() ?? 0,
        avgCost: (j['avgCost'] as num?)?.toDouble(),
        lastBuy: (j['lastBuy'] as num?)?.toDouble(),
        lastSell: (j['lastSell'] as num?)?.toDouble(),
        stock: (j['stock'] as num?)?.toInt() ?? 0,
        lastSupplier: j['lastSupplier'] as String? ?? '',
        lastPurchaseDate: j['lastPurchaseDate'] as String? ?? '',
        lastSaleDate: j['lastSaleDate'] as String? ?? '',
      );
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
  Map<String, dynamic> toJson() => {'name': name, 'phone': phone, 'taxNumber': taxNumber};
  static Party fromJson(Map<String, dynamic> j) =>
      Party(j['name'] ?? '', j['phone'] ?? '', j['taxNumber'] ?? '');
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

  Map<String, dynamic> toJson() => {
        'itemId': item?.id,
        'qty': qty,
        'price': price,
        'discPercent': discPercent,
        'discAmount': discAmount,
        'deductions': deductions,
        'note': note,
        'displayName': displayName,
      };

  static InvRow fromJson(Map<String, dynamic> j, List<Item> items) => InvRow(
        item: j['itemId'] == null
            ? null
            : items.firstWhere((e) => e.id == j['itemId'], orElse: () => items.first),
        qty: (j['qty'] as num?)?.toDouble() ?? 1,
        price: (j['price'] as num?)?.toDouble() ?? 0,
        discPercent: (j['discPercent'] as num?)?.toDouble() ?? 0,
        discAmount: (j['discAmount'] as num?)?.toDouble() ?? 0,
        deductions: (j['deductions'] as num?)?.toDouble() ?? 0,
        note: j['note'] as String? ?? '',
        displayName: j['displayName'] as String? ?? '',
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

  Map<String, dynamic> toJson() => {
        'no': no,
        'type': type,
        'branch': branch,
        'party': party,
        'payment': payment,
        'phone': phone,
        'sellerName': sellerName,
        'sellerTax': sellerTax,
        'buyerTax': buyerTax,
        'rows': rows.map((e) => e.toJson()).toList(),
        'date': date.toIso8601String(),
        'extraDisc': extraDisc,
        'extraDiscValue': extraDiscValue,
        'extraDiscPercent': extraDiscPercent,
        'discAfterTax': discAfterTax,
        'paidAmount': paidAmount,
        'received': received,
      };

  static InvoiceData fromJson(Map<String, dynamic> j, List<Item> items) => InvoiceData(
        no: j['no'] ?? '',
        type: j['type'] ?? 'فاتورة مبيعات',
        branch: j['branch'] ?? '',
        party: j['party'] ?? '',
        payment: j['payment'] ?? 'نقدي',
        phone: j['phone'] ?? '',
        sellerName: j['sellerName'] ?? '',
        sellerTax: j['sellerTax'] ?? '',
        buyerTax: j['buyerTax'] ?? '',
        rows: (j['rows'] as List? ?? []).map((e) => InvRow.fromJson(e, items)).toList(),
        date: DateTime.tryParse(j['date'] ?? '') ?? DateTime.now(),
        extraDisc: (j['extraDisc'] as num?)?.toDouble() ?? 0,
        extraDiscValue: (j['extraDiscValue'] as num?)?.toDouble() ?? 0,
        extraDiscPercent: (j['extraDiscPercent'] as num?)?.toDouble() ?? 0,
        discAfterTax: (j['discAfterTax'] as num?)?.toDouble() ?? 0,
        paidAmount: (j['paidAmount'] as num?)?.toDouble() ?? 0,
        received: j['received'] as bool? ?? false,
      );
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

// ==================== الحفظ والتحميل ====================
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

Future<void> saveAllData() async {
  final p = await SharedPreferences.getInstance();
  await p.setString('items', jsonEncode(allItems.map((e) => e.toJson()).toList()));
  await p.setString('invoices', jsonEncode(savedInvoices.map((e) => e.toJson()).toList()));
  await p.setString('customers', jsonEncode(customers.map((e) => e.toJson()).toList()));
  await p.setString('suppliers', jsonEncode(suppliers.map((e) => e.toJson()).toList()));
  await p.setString('companyName', companyName);
  await p.setString('companyPhone', companyPhone);
  await p.setString('companyAddress', companyAddress);
  await p.setString('companyTax', companyTax);
  await p.setString('userName', userName);
  await p.setDouble('taxRate', taxRate);
  await p.setDouble('zakatRate', zakatRate);
  await saveOpeningBalances();
}

Future<void> loadAllData() async {
  final p = await SharedPreferences.getInstance();
  final rawItems = p.getString('items');
  if (rawItems != null && rawItems.isNotEmpty) {
    final list = (jsonDecode(rawItems) as List).cast<Map<String, dynamic>>();
    allItems = list.map(Item.fromJson).toList();
  }
  final rawInv = p.getString('invoices');
  if (rawInv != null && rawInv.isNotEmpty) {
    final list = (jsonDecode(rawInv) as List).cast<Map<String, dynamic>>();
    savedInvoices = list.map((e) => InvoiceData.fromJson(e, allItems)).toList();
  }
  final rawCust = p.getString('customers');
  if (rawCust != null && rawCust.isNotEmpty) {
    final list = (jsonDecode(rawCust) as List).cast<Map<String, dynamic>>();
    customers = list.map(Party.fromJson).toList();
  }
  final rawSup = p.getString('suppliers');
  if (rawSup != null && rawSup.isNotEmpty) {
    final list = (jsonDecode(rawSup) as List).cast<Map<String, dynamic>>();
    suppliers = list.map(Party.fromJson).toList();
  }
  companyName = p.getString('companyName') ?? companyName;
  companyPhone = p.getString('companyPhone') ?? companyPhone;
  companyAddress = p.getString('companyAddress') ?? companyAddress;
  companyTax = p.getString('companyTax') ?? companyTax;
  userName = p.getString('userName') ?? userName;
  taxRate = p.getDouble('taxRate') ?? taxRate;
  zakatRate = p.getDouble('zakatRate') ?? zakatRate;
  await loadOpeningBalances();
}

Future<void> saveLastStockRebuildMeta({required DateTime timestamp, required int movementCount}) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_kLastStockRebuildAtKey, timestamp.toUtc().toIso8601String());
  await prefs.setInt(_kLastStockRebuildCountKey, movementCount < 0 ? 0 : movementCount);
}

// ==================== إعادة بناء المخزون ====================
List<StockMovement> rebuildStockAndAvgCost({
  Map<String, double>? openingStockOverride,
  Map<String, double>? openingAvgOverride,
  bool resetLastMetaBeforeRebuild = true,
}) {
  final stockMap = <String, double>{
    for (final it in allItems)
      it.id: openingStockOverride?[it.id] ??
          openingStockByItemId[it.id] ??
          it.stock.toDouble(),
  };
  final avgMap = <String, double>{
    for (final it in allItems)
      it.id: openingAvgOverride?[it.id] ??
          openingAvgByItemId[it.id] ??
          it.avgCost,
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

// ==================== الحسابات ====================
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
  Account('21', 'الموردون'),
  Account(kVatCollectedAccountCode, 'الضريبة المستحقة'),
  Account(kZakatProvisionAccountCode, 'مخصص الزكاة'),
  Account('3', 'حقوق الملكية'),
  Account('4', 'الإيرادات'),
  Account('5', 'المصروفات'),
  Account(kZakatExpenseAccountCode, 'مصروف الزكاة'),
];
// ==================== توليد PDF للفاتورة ====================
pw.Widget _pdfRow(String label, String value, {bool bold = false}) {
  final st = pw.TextStyle(
    fontSize: bold ? 11 : 10,
    fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
  );
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 2),
    child: pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [pw.Text(label, style: st), pw.Text(value, style: st)],
    ),
  );
}

Future<Uint8List> generateInvoicePdf(InvoiceData inv, {bool withQr = true}) async {
  final font = await loadArabicFont();
  final doc = pw.Document();
  final theme = pw.ThemeData.withFont(base: font, bold: font);

  Uint8List? qrPng;
  if (withQr && (inv.type == 'فاتورة مبيعات' || inv.type == 'مردود مبيعات')) {
    qrPng = await _renderQrPng(zatcaQrData(inv));
  }

  doc.addPage(pw.MultiPage(
    pageFormat: PdfPageFormat.a4,
    theme: theme,
    textDirection: pw.TextDirection.rtl,
    margin: const pw.EdgeInsets.all(24),
    build: (ctx) => [
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            pw.Text(companyName,
                style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
            if (companyAddress.isNotEmpty)
              pw.Text(companyAddress, style: const pw.TextStyle(fontSize: 10)),
            if (companyPhone.isNotEmpty)
              pw.Text('هاتف: $companyPhone', style: const pw.TextStyle(fontSize: 10)),
            if (companyTax.isNotEmpty)
              pw.Text('الرقم الضريبي: $companyTax',
                  style: const pw.TextStyle(fontSize: 10)),
          ]),
          if (qrPng != null) pw.Image(pw.MemoryImage(qrPng), width: 70, height: 70),
        ],
      ),
      pw.SizedBox(height: 8),
      pw.Divider(),
      pw.SizedBox(height: 4),
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(inv.type,
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.Text('رقم: ${inv.no}', style: const pw.TextStyle(fontSize: 11)),
        ],
      ),
      pw.SizedBox(height: 4),
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'التاريخ: ${inv.date.year}-${inv.date.month.toString().padLeft(2, '0')}-${inv.date.day.toString().padLeft(2, '0')}',
            style: const pw.TextStyle(fontSize: 10),
          ),
          pw.Text(
            'العميل: ${inv.party.isEmpty ? "عميل نقدي" : inv.party}',
            style: const pw.TextStyle(fontSize: 10),
          ),
        ],
      ),
      pw.SizedBox(height: 10),
      pw.Table.fromTextArray(
        headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 10),
        cellStyle: const pw.TextStyle(fontSize: 9),
        headerDecoration: const pw.BoxDecoration(color: PdfColors.grey300),
        cellAlignment: pw.Alignment.centerRight,
        headers: ['#', 'الصنف', 'الكمية', 'السعر', 'الخصم', 'الصافي', 'الضريبة', 'الإجمالي'],
        data: [
          for (var i = 0; i < inv.rows.length; i++)
            [
              '${i + 1}',
              inv.rows[i].name,
              inv.rows[i]._safeQty.toStringAsFixed(0),
              inv.rows[i]._safePrice.toStringAsFixed(2),
              inv.rows[i].disc.toStringAsFixed(2),
              inv.rows[i].net.toStringAsFixed(2),
              inv.rows[i].tax.toStringAsFixed(2),
              inv.rows[i].total.toStringAsFixed(2),
            ],
        ],
      ),
      pw.SizedBox(height: 10),
      pw.Align(
        alignment: pw.Alignment.centerLeft,
        child: pw.Container(
          width: 220,
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: PdfColors.grey400),
            borderRadius: pw.BorderRadius.circular(4),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              _pdfRow('الإجمالي قبل الخصم', inv.rowsNet.toStringAsFixed(2)),
              if (inv.effectiveExtraDisc > 0)
                _pdfRow('خصم إضافي', '- ${inv.effectiveExtraDisc.toStringAsFixed(2)}'),
              _pdfRow('الصافي', inv.subTotal.toStringAsFixed(2)),
              _pdfRow('ضريبة القيمة المضافة (${taxRate.toStringAsFixed(0)}%)',
                  inv.tax.toStringAsFixed(2)),
              if (inv.discAfterTax > 0)
                _pdfRow('خصم بعد الضريبة', '- ${inv.discAfterTax.toStringAsFixed(2)}'),
              pw.Divider(),
              _pdfRow('الإجمالي النهائي', inv.total.toStringAsFixed(2), bold: true),
              if (inv.paidAmount > 0)
                _pdfRow('المدفوع', inv.paidAmount.toStringAsFixed(2)),
              if (inv.remaining > 0)
                _pdfRow('المتبقي', inv.remaining.toStringAsFixed(2), bold: true),
            ],
          ),
        ),
      ),
      pw.SizedBox(height: 8),
      pw.Text('شكراً لتعاملكم معنا',
          style: const pw.TextStyle(fontSize: 10), textAlign: pw.TextAlign.center),
    ],
  ));

  return doc.save();
}

// ==================== نقطة الدخول ====================
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadAllData();
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'الأمانة',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: kGreen),
        scaffoldBackgroundColor: kBg,
        fontFamily: 'Zain',
        appBarTheme: const AppBarTheme(
          backgroundColor: kGreen,
          foregroundColor: Colors.white,
          centerTitle: true,
        ),
      ),
      builder: (ctx, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child ?? const SizedBox.shrink(),
      ),
      home: const HomePage(),
    );
  }
}
// ==================== الصفحة الرئيسية ====================
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('محل الأمانة - إدارة المخزون'),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'الإعدادات',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsPage()),
              );
              setState(() {});
            },
          ),
        ],
      ),
      body: GridView.count(
        crossAxisCount: 2,
        padding: const EdgeInsets.all(12),
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.0,
        children: [
          _HomeTile(
            icon: Icons.inventory_2,
            label: 'الأصناف',
            count: '${allItems.length}',
            color: kBlue,
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ItemsPage()),
              );
              setState(() {});
            },
          ),
          _HomeTile(
            icon: Icons.receipt_long,
            label: 'الفواتير',
            count: '${savedInvoices.length}',
            color: kGreen,
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const InvoicesPage()),
              );
              setState(() {});
            },
          ),
          _HomeTile(
            icon: Icons.point_of_sale,
            label: 'فاتورة جديدة',
            count: '',
            color: kRed,
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const InvoiceEditorPage()),
              );
              setState(() {});
            },
          ),
          _HomeTile(
            icon: Icons.settings,
            label: 'الإعدادات',
            count: '',
            color: Colors.grey.shade700,
            onTap: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsPage()),
              );
              setState(() {});
            },
          ),
        ],
      ),
    );
  }
}

class _HomeTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String count;
  final Color color;
  final VoidCallback onTap;

  const _HomeTile({
    required this.icon,
    required this.label,
    required this.count,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 48, color: color),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            if (count.isNotEmpty)
              Text(
                count,
                style: TextStyle(fontSize: 13, color: color),
              ),
          ],
        ),
      ),
    );
  }
}
// ==================== شاشة الأصناف ====================
class ItemsPage extends StatefulWidget {
  const ItemsPage({super.key});

  @override
  State<ItemsPage> createState() => _ItemsPageState();
}

class _ItemsPageState extends State<ItemsPage> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final filtered = _q.isEmpty
        ? allItems
        : allItems.where((e) => e.matches(_q)).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('الأصناف'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              onChanged: (v) => setState(() => _q = v),
              decoration: InputDecoration(
                hintText: 'بحث بالاسم / الرقم / الباركود...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            ),
          ),
        ),
      ),
      body: filtered.isEmpty
          ? const Center(child: Text('لا توجد أصناف'))
          : ListView.builder(
              padding: const EdgeInsets.all(8),
              itemCount: filtered.length,
              itemBuilder: (ctx, i) {
                final it = filtered[i];
                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  child: ListTile(
                    title: Text(it.name,
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                    subtitle: Text(
                      'رقم: ${it.number} • باركود: ${it.barcode}\n'
                      'سعر البيع: ${fmt(it.sell)} • المخزون: ${it.stock}',
                    ),
                    isThreeLine: true,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit, color: kBlue),
                          onPressed: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ItemEditorPage(item: it),
                              ),
                            );
                            setState(() {});
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: kRed),
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (_) => AlertDialog(
                                title: const Text('حذف صنف'),
                                content: Text('هل تريد حذف "${it.name}"؟'),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context, false),
                                    child: const Text('إلغاء'),
                                  ),
                                  TextButton(
                                    onPressed: () => Navigator.pop(context, true),
                                    child: const Text('حذف',
                                        style: TextStyle(color: kRed)),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true) {
                              setState(() => allItems.remove(it));
                              await saveAllData();
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ItemEditorPage()),
          );
          setState(() {});
        },
        icon: const Icon(Icons.add),
        label: const Text('صنف جديد'),
        backgroundColor: kGreen,
        foregroundColor: Colors.white,
      ),
    );
  }
}

// ==================== محرر الصنف ====================
class ItemEditorPage extends StatefulWidget {
  final Item? item;
  const ItemEditorPage({super.key, this.item});

  @override
  State<ItemEditorPage> createState() => _ItemEditorPageState();
}

class _ItemEditorPageState extends State<ItemEditorPage> {
  late final TextEditingController _name,
      _nameEn,
      _number,
      _barcode,
      _unit,
      _location,
      _buy,
      _sell,
      _stock,
      _altNumbers;

  bool get isEdit => widget.item != null;

  @override
  void initState() {
    super.initState();
    final it = widget.item;
    _name = TextEditingController(text: it?.name ?? '');
    _nameEn = TextEditingController(text: it?.nameEn ?? '');
    _number = TextEditingController(text: it?.number ?? '');
    _barcode = TextEditingController(text: it?.barcode ?? '');
    _unit = TextEditingController(text: it?.unit ?? 'حبة');
    _location = TextEditingController(text: it?.location ?? '');
    _buy = TextEditingController(text: (it?.buy ?? 0).toString());
    _sell = TextEditingController(text: (it?.sell ?? 0).toString());
    _stock = TextEditingController(text: (it?.stock ?? 0).toString());
    _altNumbers = TextEditingController(text: it?.altNumbers ?? '');
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _nameEn,
      _number,
      _barcode,
      _unit,
      _location,
      _buy,
      _sell,
      _stock,
      _altNumbers,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(isEdit ? 'تعديل صنف' : 'صنف جديد')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          _field('الاسم *', _name),
          _field('الاسم الإنجليزي', _nameEn),
          _field('رقم الصنف', _number),
          _field('الباركود', _barcode),
          _field('الوحدة', _unit),
          _field('الموقع', _location),
          _field('أرقام بديلة', _altNumbers),
          _field('سعر الشراء', _buy, number: true),
          _field('سعر البيع', _sell, number: true),
          _field('المخزون', _stock, number: true),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save),
            label: const Text('حفظ'),
            style: ElevatedButton.styleFrom(
              backgroundColor: kGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(String label, TextEditingController c, {bool number = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: TextField(
        controller: c,
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('الاسم مطلوب')));
      return;
    }
    final it = widget.item;
    if (it != null) {
      it.name = _name.text.trim();
      it.nameEn = _nameEn.text.trim();
      it.number = _number.text.trim();
      it.barcode = _barcode.text.trim();
      it.unit = _unit.text.trim().isEmpty ? 'حبة' : _unit.text.trim();
      it.location = _location.text.trim();
      it.altNumbers = _altNumbers.text.trim();
      it.buy = double.tryParse(_buy.text) ?? 0;
      it.sell = double.tryParse(_sell.text) ?? 0;
      it.stock = int.tryParse(_stock.text) ?? 0;
    } else {
      allItems.add(Item(
        name: _name.text.trim(),
        nameEn: _nameEn.text.trim(),
        number: _number.text.trim(),
        barcode: _barcode.text.trim(),
        unit: _unit.text.trim().isEmpty ? 'حبة' : _unit.text.trim(),
        location: _location.text.trim(),
        altNumbers: _altNumbers.text.trim(),
        buy: double.tryParse(_buy.text) ?? 0,
        sell: double.tryParse(_sell.text) ?? 0,
        stock: int.tryParse(_stock.text) ?? 0,
      ));
    }
    await saveAllData();
    if (mounted) Navigator.pop(context);
  }
}
// ==================== شاشة الفواتير المحفوظة ====================
class InvoicesPage extends StatefulWidget {
  const InvoicesPage({super.key});

  @override
  State<InvoicesPage> createState() => _InvoicesPageState();
}

class _InvoicesPageState extends State<InvoicesPage> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final filtered = _q.isEmpty
        ? savedInvoices
        : savedInvoices
            .where((e) =>
                matchQ(e.no, _q) ||
                matchQ(e.party, _q) ||
                matchQ(e.type, _q))
            .toList();

    final sorted = List<InvoiceData>.from(filtered)
      ..sort((a, b) => b.date.compareTo(a.date));

    return Scaffold(
      appBar: AppBar(
        title: const Text('الفواتير'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              onChanged: (v) => setState(() => _q = v),
              decoration: InputDecoration(
                hintText: 'بحث برقم الفاتورة / العميل / النوع...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              ),
            ),
          ),
        ),
      ),
      body: sorted.isEmpty
          ? const Center(child: Text('لا توجد فواتير'))
          : ListView.builder(
              padding: const EdgeInsets.all(8),
              itemCount: sorted.length,
              itemBuilder: (ctx, i) {
                final inv = sorted[i];
                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: inv.type == 'فاتورة مبيعات'
                          ? kGreen
                          : inv.type == 'فاتورة مشتريات'
                              ? kBlue
                              : kRed,
                      child: Icon(
                        inv.type == 'فاتورة مبيعات'
                            ? Icons.sell
                            : inv.type == 'فاتورة مشتريات'
                                ? Icons.shopping_cart
                                : Icons.undo,
                        color: Colors.white,
                      ),
                    ),
                    title: Text(
                      '${inv.type} #${inv.no}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${inv.party.isEmpty ? "عميل نقدي" : inv.party}\n'
                      '${inv.date.year}-${inv.date.month.toString().padLeft(2, '0')}-${inv.date.day.toString().padLeft(2, '0')} • ${fmt(inv.total)}',
                    ),
                    isThreeLine: true,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.print, color: kBlue),
                          tooltip: 'طباعة',
                          onPressed: () => _printInvoice(inv),
                        ),
                        IconButton(
                          icon: const Icon(Icons.edit, color: kGreen),
                          tooltip: 'تعديل',
                          onPressed: () async {
                            await Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    InvoiceEditorPage(invoice: inv),
                              ),
                            );
                            setState(() {});
                          },
                        ),
                        IconButton(
                          icon: const Icon(Icons.delete, color: kRed),
                          tooltip: 'حذف',
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (_) => AlertDialog(
                                title: const Text('حذف فاتورة'),
                                content: Text(
                                    'هل تريد حذف الفاتورة #${inv.no}؟'),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, false),
                                    child: const Text('إلغاء'),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(context, true),
                                    child: const Text('حذف',
                                        style: TextStyle(color: kRed)),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true) {
                              setState(() => savedInvoices.remove(inv));
                              rebuildStockAndAvgCost();
                              await saveAllData();
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }

  Future<void> _printInvoice(InvoiceData inv) async {
    try {
      final bytes = await generateInvoicePdf(inv);
      await Printing.layoutPdf(onLayout: (_) async => bytes);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('فشل الطباعة: $e')));
      }
    }
  }
}
// ==================== محرر الفاتورة ====================
class InvoiceEditorPage extends StatefulWidget {
  final InvoiceData? invoice;
  const InvoiceEditorPage({super.key, this.invoice});

  @override
  State<InvoiceEditorPage> createState() => _InvoiceEditorPageState();
}

class _InvoiceEditorPageState extends State<InvoiceEditorPage> {
  late String _type;
  late String _party;
  late String _payment;
  late DateTime _date;
  late List<InvRow> _rows;
  late TextEditingController _noCtrl;
  late TextEditingController _paidCtrl;
  late TextEditingController _extraDiscCtrl;

  bool get isEdit => widget.invoice != null;

  static const _types = [
    'فاتورة مبيعات',
    'فاتورة مشتريات',
    'مردود مبيعات',
    'مردود مشتريات',
  ];
  static const _payments = ['نقدي', 'آجل', 'شيك', 'تحويل بنكي'];

  @override
  void initState() {
    super.initState();
    final inv = widget.invoice;
    _type = inv?.type ?? 'فاتورة مبيعات';
    _party = inv?.party ?? '';
    _payment = inv?.payment ?? 'نقدي';
    _date = inv?.date ?? DateTime.now();
    _rows = inv != null ? List<InvRow>.from(inv.rows) : [];
    _noCtrl = TextEditingController(text: inv?.no ?? _nextInvoiceNo());
    _paidCtrl = TextEditingController(text: (inv?.paidAmount ?? 0).toString());
    _extraDiscCtrl =
        TextEditingController(text: (inv?.extraDisc ?? 0).toString());
  }

  String _nextInvoiceNo() {
    final nums = savedInvoices.map((e) => int.tryParse(e.no) ?? 0).toList();
    final max = nums.isEmpty ? 0 : nums.reduce((a, b) => a > b ? a : b);
    return (max + 1).toString();
  }

  @override
  void dispose() {
    _noCtrl.dispose();
    _paidCtrl.dispose();
    _extraDiscCtrl.dispose();
    super.dispose();
  }

  InvoiceData _buildInvoice() {
    return InvoiceData(
      no: _noCtrl.text.trim().isEmpty ? _nextInvoiceNo() : _noCtrl.text.trim(),
      type: _type,
      rows: _rows,
      date: _date,
      branch: 'الرئيسي',
      party: _party,
      payment: _payment,
      sellerName: companyName,
      sellerTax: companyTax,
      extraDisc: double.tryParse(_extraDiscCtrl.text) ?? 0,
      paidAmount: double.tryParse(_paidCtrl.text) ?? 0,
    );
  }

  @override
  Widget build(BuildContext context) {
    final inv = _buildInvoice();
    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'تعديل فاتورة' : 'فاتورة جديدة'),
        actions: [
          IconButton(
            icon: const Icon(Icons.save),
            tooltip: 'حفظ',
            onPressed: _save,
          ),
          IconButton(
            icon: const Icon(Icons.print),
            tooltip: 'حفظ وطباعة',
            onPressed: () async {
              await _save();
              if (mounted) {
                try {
                  final bytes = await generateInvoicePdf(inv);
                  await Printing.layoutPdf(onLayout: (_) async => bytes);
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('فشل الطباعة: $e')));
                }
              }
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _type,
                          decoration:
                              const InputDecoration(labelText: 'نوع الفاتورة'),
                          items: _types
                              .map((e) => DropdownMenuItem(
                                  value: e, child: Text(e)))
                              .toList(),
                          onChanged: (v) => setState(() => _type = v!),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _noCtrl,
                          decoration:
                              const InputDecoration(labelText: 'رقم الفاتورة'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          decoration: const InputDecoration(
                              labelText: 'العميل / المورد'),
                          controller: TextEditingController(text: _party),
                          onChanged: (v) => _party = v,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: _payment,
                          decoration: const InputDecoration(labelText: 'الدفع'),
                          items: _payments
                              .map((e) => DropdownMenuItem(
                                  value: e, child: Text(e)))
                              .toList(),
                          onChanged: (v) => setState(() => _payment = v!),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.calendar_today),
                          label: Text(
                              '${_date.year}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}'),
                          onPressed: () async {
                            final d = await showDatePicker(
                              context: context,
                              initialDate: _date,
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2100),
                            );
                            if (d != null) setState(() => _date = d);
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Expanded(
                child: Text('الأصناف',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              ElevatedButton.icon(
                onPressed: _addRow,
                icon: const Icon(Icons.add),
                label: const Text('إضافة صنف'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: kGreen,
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          if (_rows.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('لم تتم إضافة أصناف بعد')),
            )
          else
            ...List.generate(_rows.length, (i) => _rowCard(i)),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  TextField(
                    controller: _extraDiscCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'خصم إضافي (مبلغ)'),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _paidCtrl,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'المدفوع'),
                    onChanged: (_) => setState(() {}),
                  ),
                  const Divider(),
                  _sumRow('الصافي', inv.subTotal),
                  _sumRow('الضريبة (${taxRate.toStringAsFixed(0)}%)', inv.tax),
                  _sumRow('الإجمالي', inv.total, bold: true),
                  _sumRow('المتبقي', inv.remaining),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sumRow(String label, double value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(
                  fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
          Text(fmt(value),
              style: TextStyle(
                  fontWeight: bold ? FontWeight.bold : FontWeight.normal)),
        ],
      ),
    );
  }

  Widget _rowCard(int i) {
    final r = _rows[i];
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    r.name.isEmpty ? 'صنف #${i + 1}' : r.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete, color: kRed),
                  onPressed: () => setState(() => _rows.removeAt(i)),
                ),
              ],
            ),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    initialValue: r.qty.toString(),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'الكمية'),
                    onChanged: (v) =>
                        setState(() => r.qty = double.tryParse(v) ?? 1),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    initialValue: r.price.toString(),
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(labelText: 'السعر'),
                    onChanged: (v) =>
                        setState(() => r.price = double.tryParse(v) ?? 0),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('الصافي: ${fmt(r.net)}',
                    style: const TextStyle(fontSize: 12)),
                Text('الضريبة: ${fmt(r.tax)}',
                    style: const TextStyle(fontSize: 12)),
                Text('الإجمالي: ${fmt(r.total)}',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.bold)),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addRow() async {
    if (allItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('أضف أصنافاً أولاً من شاشة الأصناف')));
      return;
    }
    final selected = await showModalBottomSheet<Item>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _ItemPickerSheet(),
    );
    if (selected != null) {
      setState(() {
        _rows.add(InvRow(item: selected, qty: 1, price: selected.sell));
      });
    }
  }

  Future<void> _save() async {
    final inv = _buildInvoice();
    if (inv.rows.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('أضف صنفاً واحداً على الأقل')));
      return;
    }
    if (isEdit) {
      final idx = savedInvoices.indexOf(widget.invoice!);
      if (idx >= 0) savedInvoices[idx] = inv;
    } else {
      savedInvoices.add(inv);
    }
    rebuildStockAndAvgCost();
    await saveAllData();
    if (mounted) Navigator.pop(context);
  }
}

// ==================== منتقي الأصناف (Bottom Sheet) ====================
class _ItemPickerSheet extends StatefulWidget {
  @override
  State<_ItemPickerSheet> createState() => _ItemPickerSheetState();
}

class _ItemPickerSheetState extends State<_ItemPickerSheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final list =
        _q.isEmpty ? allItems : allItems.where((e) => e.matches(_q)).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        height: MediaQuery.of(context).size.height * 0.7,
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            TextField(
              onChanged: (v) => setState(() => _q = v),
              decoration: InputDecoration(
                hintText: 'بحث...',
                prefixIcon: const Icon(Icons.search),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                itemCount: list.length,
                itemBuilder: (ctx, i) => ListTile(
                  title: Text(list[i].name),
                  subtitle: Text('${list[i].number} • ${fmt(list[i].sell)}'),
                  onTap: () => Navigator.pop(context, list[i]),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
// ==================== شاشة الإعدادات ====================
class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final TextEditingController _name,
      _phone,
      _address,
      _tax,
      _user,
      _taxRate,
      _zakatRate;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: companyName);
    _phone = TextEditingController(text: companyPhone);
    _address = TextEditingController(text: companyAddress);
    _tax = TextEditingController(text: companyTax);
    _user = TextEditingController(text: userName);
    _taxRate = TextEditingController(text: taxRate.toString());
    _zakatRate = TextEditingController(text: zakatRate.toString());
  }

  @override
  void dispose() {
    for (final c in [
      _name,
      _phone,
      _address,
      _tax,
      _user,
      _taxRate,
      _zakatRate,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      body: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          _field('اسم المنشأة', _name),
          _field('الهاتف', _phone),
          _field('العنوان', _address),
          _field('الرقم الضريبي', _tax),
          _field('اسم المستخدم', _user),
          _field('معدل الضريبة %', _taxRate, number: true),
          _field('معدل الزكاة %', _zakatRate, number: true),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save),
            label: const Text('حفظ'),
            style: ElevatedButton.styleFrom(
              backgroundColor: kGreen,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(String label, TextEditingController c, {bool number = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: TextField(
        controller: c,
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        ),
      ),
    );
  }

  Future<void> _save() async {
    companyName = _name.text.trim().isEmpty ? 'محل الأمانة' : _name.text.trim();
    companyPhone = _phone.text.trim();
    companyAddress = _address.text.trim();
    companyTax = _tax.text.trim();
    userName = _user.text.trim();
    taxRate = double.tryParse(_taxRate.text) ?? 15;
    zakatRate = double.tryParse(_zakatRate.text) ?? 2.5;
    await saveAllData();
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('تم الحفظ')));
      Navigator.pop(context);
    }
  }
}
