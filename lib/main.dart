import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const String kFirebaseBaseUrl =
    'https://viziawork-default-rtdb.firebaseio.com/top10_mart';
const double kMinOrderAmount = 100.0;

void main() {
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
  };

  runZonedGuarded(() {
    WidgetsFlutterBinding.ensureInitialized();
    runApp(const Top10PreOrderMartApp());
  }, (Object error, StackTrace stack) {
    debugPrint('Uncaught Zone Error: $error');
  });
}

class Top10Item {
  final String id;
  final String name;
  final String category; // 'Vegetable' or 'Fruit'
  final String unit;
  double price;
  bool inStock;

  Top10Item({
    required this.id,
    required this.name,
    required this.category,
    required this.unit,
    required this.price,
    this.inStock = true,
  });

  Top10Item copyWith({
    double? price,
    bool? inStock,
  }) {
    return Top10Item(
      id: id,
      name: name,
      category: category,
      unit: unit,
      price: price ?? this.price,
      inStock: inStock ?? this.inStock,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'unit': unit,
        'price': price,
        'inStock': inStock,
      };

  factory Top10Item.fromJson(String fallbackId, Map<dynamic, dynamic> json) {
    final rawPrice = json['price'];
    final parsedPrice = rawPrice is num
        ? rawPrice.toDouble()
        : double.tryParse(rawPrice?.toString() ?? '') ?? 40.0;

    return Top10Item(
      id: json['id']?.toString() ?? fallbackId,
      name: json['name']?.toString() ?? 'Item',
      category: json['category']?.toString() ?? 'Vegetable',
      unit: json['unit']?.toString() ?? 'kg',
      price: parsedPrice < 0 ? 0 : parsedPrice,
      inStock: json['inStock'] is bool ? json['inStock'] as bool : true,
    );
  }
}

class ParsedOrderLine {
  final String name;
  final String quantityText;
  final double qtyKg; // Normalized weight in kg when applicable
  final double estimatedAmount;
  final bool isMatchedCatalog;

  ParsedOrderLine({
    required this.name,
    required this.quantityText,
    required this.qtyKg,
    required this.estimatedAmount,
    required this.isMatchedCatalog,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'quantityText': quantityText,
        'qtyKg': qtyKg,
        'estimatedAmount': estimatedAmount,
        'isMatchedCatalog': isMatchedCatalog,
      };

  factory ParsedOrderLine.fromJson(Map<dynamic, dynamic> json) {
    final rawAmt = json['estimatedAmount'];
    final amt = rawAmt is num
        ? rawAmt.toDouble()
        : double.tryParse(rawAmt?.toString() ?? '') ?? 0.0;

    final rawKg = json['qtyKg'];
    double kg = rawKg is num
        ? rawKg.toDouble()
        : double.tryParse(rawKg?.toString() ?? '') ?? 0.0;

    // Fallback parsing from quantityText if qtyKg wasn't stored
    if (kg == 0.0) {
      final qText = (json['quantityText']?.toString() ?? '').toLowerCase();
      final m = RegExp(r'(\d+(?:\.\d+)?)\s*(kg|किलो|gm|ग्राम|g)').firstMatch(qText);
      if (m != null) {
        final numVal = double.tryParse(m.group(1) ?? '0') ?? 0.0;
        final u = m.group(2) ?? '';
        kg = (u.contains('gm') || u.contains('ग्राम') || u == 'g')
            ? numVal / 1000.0
            : numVal;
      }
    }

    return ParsedOrderLine(
      name: json['name']?.toString() ?? 'Item',
      quantityText: json['quantityText']?.toString() ?? '1 unit',
      qtyKg: kg,
      estimatedAmount: amt,
      isMatchedCatalog: json['isMatchedCatalog'] == true,
    );
  }
}

class DemandItem {
  final String id;
  final String name;
  final String tag;
  int votes;

  DemandItem({
    required this.id,
    required this.name,
    required this.tag,
    this.votes = 0,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'tag': tag,
        'votes': votes,
      };

  factory DemandItem.fromJson(String fallbackId, Map<dynamic, dynamic> json) {
    final rawVotes = json['votes'];
    final v = rawVotes is int
        ? rawVotes
        : int.tryParse(rawVotes?.toString() ?? '') ?? 0;
    return DemandItem(
      id: json['id']?.toString() ?? fallbackId,
      name: json['name']?.toString() ?? 'Demand Item',
      tag: json['tag']?.toString() ?? 'Next Morning',
      votes: v < 0 ? 0 : v,
    );
  }
}

class PreOrderRecord {
  final String id;
  final String customerName;
  final String phone;
  final String address;
  final String rawChatInput;
  final List<ParsedOrderLine> items;
  final double totalAmount;
  final String deliveryWindow;
  final String status;
  final String createdAt;

  PreOrderRecord({
    required this.id,
    required this.customerName,
    required this.phone,
    required this.address,
    required this.rawChatInput,
    required this.items,
    required this.totalAmount,
    required this.deliveryWindow,
    required this.status,
    required this.createdAt,
  });

  double get totalOrderKg {
    double sum = 0;
    for (final line in items) {
      sum += line.qtyKg;
    }
    return sum;
  }

  PreOrderRecord copyWith({String? status}) {
    return PreOrderRecord(
      id: id,
      customerName: customerName,
      phone: phone,
      address: address,
      rawChatInput: rawChatInput,
      items: items,
      totalAmount: totalAmount,
      deliveryWindow: deliveryWindow,
      status: status ?? this.status,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'customerName': customerName,
        'phone': phone,
        'address': address,
        'rawChatInput': rawChatInput,
        'items': items.map((e) => e.toJson()).toList(),
        'totalAmount': totalAmount,
        'deliveryWindow': deliveryWindow,
        'status': status,
        'createdAt': createdAt,
      };

  factory PreOrderRecord.fromJson(String fallbackId, Map<dynamic, dynamic> json) {
    final rawList = json['items'];
    final parsedItems = <ParsedOrderLine>[];
    if (rawList is List) {
      for (final entry in rawList) {
        if (entry is Map) {
          parsedItems.add(ParsedOrderLine.fromJson(entry));
        }
      }
    }
    final rawTotal = json['totalAmount'];
    final total = rawTotal is num
        ? rawTotal.toDouble()
        : double.tryParse(rawTotal?.toString() ?? '') ?? 0.0;

    return PreOrderRecord(
      id: json['id']?.toString() ?? fallbackId,
      customerName: json['customerName']?.toString() ?? 'Customer',
      phone: json['phone']?.toString() ?? '',
      address: json['address']?.toString() ?? '',
      rawChatInput: json['rawChatInput']?.toString() ?? '',
      items: parsedItems,
      totalAmount: total,
      deliveryWindow:
          json['deliveryWindow']?.toString() ?? 'Night Order -> Morning Delivery',
      status: json['status']?.toString() ?? 'Pre-Order Booked',
      createdAt: json['createdAt']?.toString() ?? '',
    );
  }
}

class FirebaseLiteService {
  static const Duration _timeout = Duration(seconds: 8);

  static List<Top10Item> defaultTop10Items() => [
        // 5 Daily Vegetables
        Top10Item(
          id: 'veg_potato',
          name: 'Potato (आलू)',
          category: 'Vegetable',
          unit: 'kg',
          price: 28,
        ),
        Top10Item(
          id: 'veg_onion',
          name: 'Onion (प्याज)',
          category: 'Vegetable',
          unit: 'kg',
          price: 38,
        ),
        Top10Item(
          id: 'veg_tomato',
          name: 'Tomato (टमाटर)',
          category: 'Vegetable',
          unit: 'kg',
          price: 34,
        ),
        Top10Item(
          id: 'veg_cauliflower',
          name: 'Cauliflower (गोभी)',
          category: 'Vegetable',
          unit: 'kg',
          price: 45,
        ),
        Top10Item(
          id: 'veg_peas',
          name: 'Green Peas (मटर)',
          category: 'Vegetable',
          unit: 'kg',
          price: 60,
        ),
        // 5 Daily Fruits
        Top10Item(
          id: 'fruit_banana',
          name: 'Banana (केला)',
          category: 'Fruit',
          unit: 'dozen',
          price: 60,
        ),
        Top10Item(
          id: 'fruit_apple',
          name: 'Apple (सेब)',
          category: 'Fruit',
          unit: 'kg',
          price: 140,
        ),
        Top10Item(
          id: 'fruit_papaya',
          name: 'Papaya (पपीता)',
          category: 'Fruit',
          unit: 'kg',
          price: 50,
        ),
        Top10Item(
          id: 'fruit_pomegranate',
          name: 'Pomegranate (अनार)',
          category: 'Fruit',
          unit: 'kg',
          price: 150,
        ),
        Top10Item(
          id: 'fruit_guava',
          name: 'Guava (अमरूद)',
          category: 'Fruit',
          unit: 'kg',
          price: 60,
        ),
      ];

  static List<DemandItem> defaultDemandItems() => [
        DemandItem(id: 'dem_fortune_oil', name: 'Fortune Oil / Atta Pack', tag: 'Grocery', votes: 6),
        DemandItem(id: 'dem_bhindi', name: 'Ladyfinger / Bhindi (भिंडी)', tag: 'Vegetable', votes: 4),
        DemandItem(id: 'dem_ginger_chilli', name: 'Ginger & Green Chilli (अदरक-मिर्च)', tag: 'Vegetable', votes: 5),
        DemandItem(id: 'dem_kinnow', name: 'Kinnow / Orange (संतरा)', tag: 'Fruit', votes: 3),
        DemandItem(id: 'dem_dishwash', name: 'Cleaning & Utensil Pack', tag: 'Household', votes: 2),
      ];

  Future<List<Top10Item>> fetchCatalog() async {
    try {
      final res = await http
          .get(Uri.parse('$kFirebaseBaseUrl/catalog.json'))
          .timeout(_timeout);
      if (res.statusCode == 200 && res.body.isNotEmpty && res.body != 'null') {
        final decoded = jsonDecode(res.body);
        if (decoded is Map) {
          final list = <Top10Item>[];
          decoded.forEach((key, value) {
            if (value is Map) {
              list.add(Top10Item.fromJson(key.toString(), value));
            }
          });
          if (list.isNotEmpty) return list;
        }
      }
    } catch (e) {
      debugPrint('fetchCatalog fallback: $e');
    }
    return defaultTop10Items();
  }

  Future<bool> saveCatalogItem(Top10Item item) async {
    try {
      final res = await http
          .put(
            Uri.parse('$kFirebaseBaseUrl/catalog/${item.id}.json'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(item.toJson()),
          )
          .timeout(_timeout);
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (e) {
      debugPrint('saveCatalogItem error: $e');
      return false;
    }
  }

  Future<List<DemandItem>> fetchDemandList() async {
    try {
      final res = await http
          .get(Uri.parse('$kFirebaseBaseUrl/demand.json'))
          .timeout(_timeout);
      if (res.statusCode == 200 && res.body.isNotEmpty && res.body != 'null') {
        final decoded = jsonDecode(res.body);
        if (decoded is Map) {
          final list = <DemandItem>[];
          decoded.forEach((key, value) {
            if (value is Map) {
              list.add(DemandItem.fromJson(key.toString(), value));
            }
          });
          if (list.isNotEmpty) return list;
        }
      }
    } catch (e) {
      debugPrint('fetchDemandList fallback: $e');
    }
    return defaultDemandItems();
  }

  Future<bool> updateDemandItem(DemandItem item) async {
    try {
      final res = await http
          .put(
            Uri.parse('$kFirebaseBaseUrl/demand/${item.id}.json'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(item.toJson()),
          )
          .timeout(_timeout);
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (e) {
      debugPrint('updateDemandItem error: $e');
      return false;
    }
  }

  Future<bool> addDemandItem(DemandItem item) async {
    return updateDemandItem(item);
  }

  Future<List<PreOrderRecord>> fetchOrders() async {
    try {
      final res = await http
          .get(Uri.parse('$kFirebaseBaseUrl/orders.json'))
          .timeout(_timeout);
      if (res.statusCode == 200 && res.body.isNotEmpty && res.body != 'null') {
        final decoded = jsonDecode(res.body);
        if (decoded is Map) {
          final list = <PreOrderRecord>[];
          decoded.forEach((key, value) {
            if (value is Map) {
              list.add(PreOrderRecord.fromJson(key.toString(), value));
            }
          });
          list.sort((a, b) => b.id.compareTo(a.id));
          return list;
        }
      }
    } catch (e) {
      debugPrint('fetchOrders error: $e');
    }
    return [];
  }

  Future<bool> submitOrder(PreOrderRecord order) async {
    try {
      final res = await http
          .put(
            Uri.parse('$kFirebaseBaseUrl/orders/${order.id}.json'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(order.toJson()),
          )
          .timeout(_timeout);
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (e) {
      debugPrint('submitOrder error: $e');
      return false;
    }
  }

  Future<bool> updateOrderStatus(String orderId, String newStatus) async {
    try {
      final res = await http
          .patch(
            Uri.parse('$kFirebaseBaseUrl/orders/$orderId.json'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'status': newStatus}),
          )
          .timeout(_timeout);
      return res.statusCode >= 200 && res.statusCode < 300;
    } catch (e) {
      debugPrint('updateOrderStatus error: $e');
      return false;
    }
  }
}

/// Converts natural chat/voice text such as:
/// "1 किलो गोभी, 1 किलो मटर, 2 किलो प्याज, 5 किलो आलू और फॉर्च्यून के आइटम"
/// into structured line items with weight in KG where applicable.
class ChatOrderParser {
  static List<ParsedOrderLine> parse(String input, List<Top10Item> catalog) {
    final cleaned = input.trim();
    if (cleaned.isEmpty) return [];

    final rawParts = cleaned
        .split(RegExp(r',|\n|;|\band\b|\baur\b|और', caseSensitive: false))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final result = <ParsedOrderLine>[];

    for (final part in rawParts) {
      final qtyMatch = RegExp(
        r'(\d+(?:\.\d+)?)\s*(kg|किलो|kilo|gm|ग्राम|g|dozen|दर्जन|packet|पैकेट|pack|पैक|piece|पीस)?',
        caseSensitive: false,
      ).firstMatch(part);

      double qtyNumber = 1.0;
      String unitLabel = 'unit';
      if (qtyMatch != null) {
        qtyNumber = double.tryParse(qtyMatch.group(1) ?? '1') ?? 1.0;
        final rawUnit = (qtyMatch.group(2) ?? '').toLowerCase().trim();
        if (rawUnit.contains('kg') || rawUnit.contains('किलो') || rawUnit.contains('kilo')) {
          unitLabel = 'kg';
        } else if (rawUnit.contains('gm') || rawUnit.contains('ग्राम') || rawUnit == 'g') {
          unitLabel = 'gm';
        } else if (rawUnit.contains('dozen') || rawUnit.contains('दर्जन')) {
          unitLabel = 'dozen';
        } else if (rawUnit.isNotEmpty) {
          unitLabel = rawUnit;
        }
      }

      Top10Item? matchedItem;
      final lowerPart = part.toLowerCase();
      for (final item in catalog) {
        final itemLower = item.name.toLowerCase();
        final keywords = <String>[];
        if (item.id.contains('potato') || lowerPart.contains('आलू') || lowerPart.contains('potato')) {
          keywords.add('potato');
        }
        if (item.id.contains('onion') || lowerPart.contains('प्याज') || lowerPart.contains('प्याज़') || lowerPart.contains('onion')) {
          keywords.add('onion');
        }
        if (item.id.contains('tomato') || lowerPart.contains('टमाटर') || lowerPart.contains('tomato')) {
          keywords.add('tomato');
        }
        if (item.id.contains('cauliflower') || lowerPart.contains('गोभी') || lowerPart.contains('cauliflower')) {
          keywords.add('cauliflower');
        }
        if (item.id.contains('peas') || lowerPart.contains('मटर') || lowerPart.contains('peas')) {
          keywords.add('peas');
        }
        if (item.id.contains('banana') || lowerPart.contains('केला') || lowerPart.contains('banana')) {
          keywords.add('banana');
        }
        if (item.id.contains('apple') || lowerPart.contains('सेब') || lowerPart.contains('apple')) {
          keywords.add('apple');
        }
        if (item.id.contains('papaya') || lowerPart.contains('पपीता') || lowerPart.contains('papaya')) {
          keywords.add('papaya');
        }
        if (item.id.contains('pomegranate') || lowerPart.contains('अनार') || lowerPart.contains('pomegranate')) {
          keywords.add('pomegranate');
        }
        if (item.id.contains('guava') || lowerPart.contains('अमरूद') || lowerPart.contains('guava')) {
          keywords.add('guava');
        }

        if (keywords.any((k) => item.id.contains(k))) {
          matchedItem = item;
          break;
        }
        final firstWord = itemLower.split(' ').first;
        if (firstWord.length > 2 && lowerPart.contains(firstWord)) {
          matchedItem = item;
          break;
        }
      }

      if (matchedItem != null) {
        final effectiveUnit = unitLabel == 'unit' ? matchedItem.unit : unitLabel;
        final double kgValue = effectiveUnit == 'kg'
            ? qtyNumber
            : (effectiveUnit == 'gm' ? qtyNumber / 1000.0 : 0.0);
        final effectivePriceQty = effectiveUnit == 'gm' ? qtyNumber / 1000.0 : qtyNumber;
        final amount = (effectivePriceQty * matchedItem.price).roundToDouble();
        final qtyDisplay = qtyMatch != null
            ? '${qtyMatch.group(1)} $effectiveUnit'
            : '1 ${matchedItem.unit}';

        result.add(
          ParsedOrderLine(
            name: matchedItem.name,
            quantityText: qtyDisplay,
            qtyKg: kgValue,
            estimatedAmount: amount < 10 ? matchedItem.price : amount,
            isMatchedCatalog: true,
          ),
        );
      } else {
        final double kgValue = unitLabel == 'kg'
            ? qtyNumber
            : (unitLabel == 'gm' ? qtyNumber / 1000.0 : 0.0);
        final qtyDisplay = qtyMatch != null
            ? '${qtyMatch.group(1)} ${unitLabel == 'unit' ? 'pack' : unitLabel}'
            : '1 pack';
        final estimatedCustomRate = lowerPart.contains('fortune') || lowerPart.contains('फॉर्च्यून')
            ? 120.0 * (qtyNumber < 1 ? 1 : qtyNumber)
            : 60.0 * (qtyNumber < 1 ? 1 : qtyNumber);

        result.add(
          ParsedOrderLine(
            name: part,
            quantityText: qtyDisplay,
            qtyKg: kgValue,
            estimatedAmount: estimatedCustomRate.roundToDouble(),
            isMatchedCatalog: false,
          ),
        );
      }
    }

    return result;
  }
}

class Top10PreOrderMartApp extends StatelessWidget {
  const Top10PreOrderMartApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TOP 10 Pre-Order Mart',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.green,
        scaffoldBackgroundColor: const Color(0xFFF6F8F5),
      ),
      home: const MartHomeScreen(),
    );
  }
}

class MartHomeScreen extends StatefulWidget {
  const MartHomeScreen({super.key});

  @override
  State<MartHomeScreen> createState() => _MartHomeScreenState();
}

class _MartHomeScreenState extends State<MartHomeScreen> {
  final FirebaseLiteService _service = FirebaseLiteService();

  int _tabIndex = 0;
  bool _loading = true;
  bool _submittingOrder = false;

  List<Top10Item> _catalog = FirebaseLiteService.defaultTop10Items();
  Map<String, int> _cardQty = {};
  List<DemandItem> _demandList = FirebaseLiteService.defaultDemandItems();
  List<PreOrderRecord> _orders = [];

  final TextEditingController _chatOrderController = TextEditingController();
  List<ParsedOrderLine> _chatParsedLines = [];

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _newDemandController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadAllData();
  }

  @override
  void dispose() {
    _chatOrderController.dispose();
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _newDemandController.dispose();
    super.dispose();
  }

  Future<void> _loadAllData() async {
    setState(() => _loading = true);
    try {
      final results = await Future.wait([
        _service.fetchCatalog(),
        _service.fetchDemandList(),
        _service.fetchOrders(),
      ]);
      if (!mounted) return;
      setState(() {
        _catalog = results[0] as List<Top10Item>;
        _demandList = results[1] as List<DemandItem>;
        _orders = results[2] as List<PreOrderRecord>;
        _loading = false;
      });
    } catch (e) {
      debugPrint('_loadAllData error: $e');
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  void _parseChatText() {
    final lines = ChatOrderParser.parse(_chatOrderController.text, _catalog);
    setState(() {
      _chatParsedLines = lines;
    });
  }

  List<ParsedOrderLine> get _combinedOrderLines {
    final lines = <ParsedOrderLine>[];

    for (final item in _catalog) {
      final qty = _cardQty[item.id] ?? 0;
      if (qty > 0) {
        final double kgVal = item.unit.toLowerCase() == 'kg' ? qty.toDouble() : 0.0;
        lines.add(
          ParsedOrderLine(
            name: item.name,
            quantityText: '$qty ${item.unit}',
            qtyKg: kgVal,
            estimatedAmount: qty * item.price,
            isMatchedCatalog: true,
          ),
        );
      }
    }

    lines.addAll(_chatParsedLines);
    return lines;
  }

  double get _cartTotal {
    double sum = 0;
    for (final line in _combinedOrderLines) {
      sum += line.estimatedAmount;
    }
    return sum;
  }

  void _changeCardQty(Top10Item item, int delta) {
    if (!item.inStock && delta > 0) {
      _showSnack('${item.name} is currently Out of Stock');
      return;
    }
    final current = _cardQty[item.id] ?? 0;
    final next = current + delta;
    setState(() {
      if (next <= 0) {
        _cardQty.remove(item.id);
      } else {
        _cardQty[item.id] = next;
      }
    });
  }

  Future<void> _placePreOrder() async {
    final lines = _combinedOrderLines;
    if (lines.isEmpty) {
      _showSnack('Please speak/type your order or select TOP 10 items.');
      return;
    }
    if (_cartTotal < kMinOrderAmount) {
      final diff = (kMinOrderAmount - _cartTotal).ceil();
      _showSnack('Minimum order is ₹${kMinOrderAmount.toInt()}. Add ₹$diff more.');
      return;
    }

    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    final address = _addressController.text.trim();

    if (name.isEmpty || phone.length < 10 || address.isEmpty) {
      _showSnack('Please enter Customer Name, 10-digit Phone, and Address.');
      return;
    }

    setState(() => _submittingOrder = true);
    try {
      final now = DateTime.now();
      final orderId = 'ORD_${now.millisecondsSinceEpoch}';
      final record = PreOrderRecord(
        id: orderId,
        customerName: name,
        phone: phone,
        address: address,
        rawChatInput: _chatOrderController.text.trim(),
        items: lines,
        totalAmount: _cartTotal,
        deliveryWindow: 'Night Order -> Next Morning Tempo Route',
        status: 'Pre-Order Booked',
        createdAt:
            '${now.day}/${now.month}/${now.year} ${now.hour}:${now.minute.toString().padLeft(2, '0')}',
      );

      final ok = await _service.submitOrder(record);
      if (!mounted) return;
      if (ok) {
        setState(() {
          _orders.insert(0, record);
          _cardQty.clear();
          _chatOrderController.clear();
          _chatParsedLines.clear();
          _addressController.clear();
        });
        _showSnack('Pre-Order booked for Next Morning Tempo Delivery!');
      } else {
        _showSnack('Could not sync order. Check connection and retry.');
      }
    } catch (e) {
      debugPrint('_placePreOrder error: $e');
      _showSnack('Error placing order.');
    } finally {
      if (mounted) {
        setState(() => _submittingOrder = false);
      }
    }
  }

  Future<void> _voteDemand(DemandItem item) async {
    final updated = DemandItem(
      id: item.id,
      name: item.name,
      tag: item.tag,
      votes: item.votes + 1,
    );
    setState(() {
      _demandList = _demandList
          .map((d) => d.id == item.id ? updated : d)
          .toList();
    });
    await _service.updateDemandItem(updated);
  }

  Future<void> _addNewDemandSuggestion() async {
    final text = _newDemandController.text.trim();
    if (text.isEmpty) return;
    final newItem = DemandItem(
      id: 'dem_${DateTime.now().millisecondsSinceEpoch}',
      name: text,
      tag: 'Customer Request',
      votes: 1,
    );
    _newDemandController.clear();
    setState(() {
      _demandList.add(newItem);
    });
    await _service.addDemandItem(newItem);
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      _buildPreOrderTab(),
      _buildDemandPollTab(),
      _buildAdminTab(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'TOP 10 Pre-Order Mart',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            Text(
              'Night Order • Next Morning Tempo • Min ₹${kMinOrderAmount.toInt()}',
              style: const TextStyle(fontSize: 11),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _loadAllData,
            icon: const Icon(Icons.refresh),
            tooltip: 'Sync Data',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : tabs[_tabIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) => setState(() => _tabIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.chat_outlined),
            selectedIcon: Icon(Icons.chat),
            label: 'Chat & Order',
          ),
          NavigationDestination(
            icon: Icon(Icons.poll_outlined),
            selectedIcon: Icon(Icons.poll),
            label: 'Demand %',
          ),
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Admin Board',
          ),
        ],
      ),
    );
  }

  Widget _buildPreOrderTab() {
    final veggies = _catalog.where((i) => i.category == 'Vegetable').toList();
    final fruits = _catalog.where((i) => i.category == 'Fruit').toList();
    final remainingForMin = (kMinOrderAmount - _cartTotal).ceil();

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.green.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.green.shade200),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pre-Order Rule: Order at Night, Get Delivered Next Morning',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              const SizedBox(height: 4),
              Text(
                'Tempo covers sector stops in morning batch. Minimum order ₹${kMinOrderAmount.toInt()}. Light text-only mode (no heavy photos).',
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Voice / Chat Order Box
        Card(
          elevation: 1,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.mic_none, color: Colors.green),
                    SizedBox(width: 8),
                    Text(
                      'Voice / Chat Order List Builder',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Speak via keyboard mic or type: "1 किलो गोभी, 1 किलो मटर, 2 किलो प्याज, 5 किलो आलू और फॉर्च्यून के आइटम"',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _chatOrderController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: 'Tap keyboard mic to speak or type full order list...',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    ElevatedButton.icon(
                      onPressed: _parseChatText,
                      icon: const Icon(Icons.auto_awesome, size: 18),
                      label: const Text('Build Order List'),
                    ),
                    const SizedBox(width: 8),
                    if (_chatParsedLines.isNotEmpty)
                      TextButton(
                        onPressed: () {
                          _chatOrderController.clear();
                          setState(() => _chatParsedLines.clear());
                        },
                        child: const Text('Clear'),
                      ),
                  ],
                ),
                if (_chatParsedLines.isNotEmpty) ...[
                  const Divider(),
                  const Text(
                    'Generated Order List:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  ..._chatParsedLines.map(
                    (line) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '• ${line.name} (${line.quantityText})${line.isMatchedCatalog ? '' : ' [Custom/Grocery]'}',
                              style: const TextStyle(fontSize: 13),
                            ),
                          ),
                          Text(
                            '₹${line.estimatedAmount.toInt()}',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        const Text(
          '5 Daily Vegetables (रोज़ की 5 सब्ज़ियाँ)',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: 6),
        ...veggies.map(_buildCatalogCard),

        const SizedBox(height: 12),
        const Text(
          '5 Daily Fruits (रोज़ के 5 फल)',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: 6),
        ...fruits.map(_buildCatalogCard),

        const SizedBox(height: 14),

        Card(
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Order Total:',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    Text(
                      '₹${_cartTotal.toInt()}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: _cartTotal >= kMinOrderAmount
                            ? Colors.green.shade800
                            : Colors.red.shade700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  _cartTotal >= kMinOrderAmount
                      ? 'Minimum ₹${kMinOrderAmount.toInt()} met. Ready for Next Morning Tempo Route.'
                      : 'Add ₹$remainingForMin more to reach ₹${kMinOrderAmount.toInt()} minimum order.',
                  style: TextStyle(
                    fontSize: 12,
                    color: _cartTotal >= kMinOrderAmount
                        ? Colors.green.shade700
                        : Colors.red.shade700,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Customer Name',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Mobile Number (10 digits)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _addressController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Sector / House / Delivery Address',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _submittingOrder ? null : _placePreOrder,
                    child: Text(
                      _submittingOrder
                          ? 'Booking Pre-Order...'
                          : 'Book Pre-Order for Next Morning (₹${_cartTotal.toInt()})',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildCatalogCard(Top10Item item) {
    final qty = _cardQty[item.id] ?? 0;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        title: Text(
          item.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          item.inStock
              ? '₹${item.price.toInt()} / ${item.unit}'
              : 'Out of Stock (स्टॉक खत्म)',
          style: TextStyle(
            color: item.inStock ? Colors.black87 : Colors.red,
            fontWeight: item.inStock ? FontWeight.normal : FontWeight.bold,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              onPressed: qty > 0 ? () => _changeCardQty(item, -1) : null,
              icon: const Icon(Icons.remove_circle_outline),
            ),
            Text(
              '$qty',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            IconButton(
              onPressed: item.inStock ? () => _changeCardQty(item, 1) : null,
              icon: const Icon(Icons.add_circle_outline),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDemandPollTab() {
    final totalVotes = _demandList.fold<int>(0, (acc, d) => acc + d.votes);
    final sorted = List<DemandItem>.from(_demandList)
      ..sort((a, b) => b.votes.compareTo(a.votes));

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Text(
          'Tomorrow / Next Sourcing Demand (%)',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        const SizedBox(height: 4),
        Text(
          'Tap to vote. Percentages calculate automatically to guide morning mandi/wholesale buying. Total votes: $totalVotes',
          style: const TextStyle(fontSize: 12, color: Colors.black54),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _newDemandController,
                decoration: const InputDecoration(
                  hintText: 'Suggest item for tomorrow...',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton(
              onPressed: _addNewDemandSuggestion,
              child: const Text('Add'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...sorted.map((item) {
          final pct = totalVotes > 0 ? ((item.votes * 100.0) / totalVotes) : 0.0;
          return Card(
            margin: const EdgeInsets.symmetric(vertical: 5),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '${item.name} (${item.tag})',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      Text(
                        '${pct.toStringAsFixed(1)}% (${item.votes})',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.green,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: totalVotes > 0 ? (item.votes / totalVotes).clamp(0.0, 1.0) : 0.0,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      onPressed: () => _voteDemand(item),
                      icon: const Icon(Icons.thumb_up_alt_outlined, size: 16),
                      label: const Text('Demand +1'),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildAdminTab() {
    // Aggregate total KG across all orders and per item
    double grandTotalKg = 0;
    double grandTotalAmount = 0;
    final Map<String, double> itemKgTotals = {};

    for (final ord in _orders) {
      grandTotalAmount += ord.totalAmount;
      for (final line in ord.items) {
        if (line.qtyKg > 0) {
          grandTotalKg += line.qtyKg;
          itemKgTotals[line.name] = (itemKgTotals[line.name] ?? 0.0) + line.qtyKg;
        }
      }
    }

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const Text(
          'Admin Dashboard (Total KG, Customer Orders & Rates)',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        const SizedBox(height: 10),

        // Aggregated Summary Card
        Card(
          color: Colors.green.shade50,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: Colors.green.shade200),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Combined Order Summary (जुड़ा हुआ कुल हिसाब)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Total Orders: ${_orders.length}',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    Text('Total KG: ${grandTotalKg.toStringAsFixed(1)} kg',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, color: Colors.green)),
                    Text('Total ₹: ₹${grandTotalAmount.toInt()}',
                        style: const TextStyle(fontWeight: FontWeight.bold)),
                  ],
                ),
                if (itemKgTotals.isNotEmpty) ...[
                  const Divider(),
                  const Text(
                    'Item-wise Total KG to Source:',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  ...itemKgTotals.entries.map(
                    (e) => Text(
                      '• ${e.key}: ${e.value.toStringAsFixed(1)} kg',
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Customer Orders List
        Text(
          'Customer Orders (${_orders.length})',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        const SizedBox(height: 6),
        if (_orders.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text('No customer orders yet.'),
            ),
          )
        else
          ..._orders.map((ord) {
            return Card(
              margin: const EdgeInsets.symmetric(vertical: 5),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${ord.customerName} (${ord.phone})',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        Text(
                          '₹${ord.totalAmount.toInt()} • ${ord.totalOrderKg.toStringAsFixed(1)} kg',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.green,
                          ),
                        ),
                      ],
                    ),
                    Text('Address: ${ord.address}', style: const TextStyle(fontSize: 12)),
                    Text('Time: ${ord.createdAt} • ${ord.deliveryWindow}',
                        style: const TextStyle(fontSize: 11, color: Colors.black54)),
                    const Divider(),
                    ...ord.items.map(
                      (line) => Text(
                        '• ${line.name} — ${line.quantityText} (₹${line.estimatedAmount.toInt()})',
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<String>(
                      initialValue: ord.status,
                      decoration: const InputDecoration(
                        labelText: 'Batch / Tempo Status',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'Pre-Order Booked',
                          child: Text('Pre-Order Booked (Next Morning)'),
                        ),
                        DropdownMenuItem(
                          value: 'Morning Tempo Loaded',
                          child: Text('Morning Tempo Loaded'),
                        ),
                        DropdownMenuItem(
                          value: 'Delivered',
                          child: Text('Delivered'),
                        ),
                      ],
                      onChanged: (val) async {
                        if (val == null) return;
                        setState(() {
                          _orders = _orders
                              .map((o) => o.id == ord.id ? o.copyWith(status: val) : o)
                              .toList();
                        });
                        await _service.updateOrderStatus(ord.id, val);
                      },
                    ),
                  ],
                ),
              ),
            );
          }),

        const SizedBox(height: 16),
        const Text(
          'Daily TOP 10 Rates & Stock',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        const SizedBox(height: 6),
        ..._catalog.map((item) {
          final controller = TextEditingController(text: item.price.toInt().toString());
          return Card(
            margin: const EdgeInsets.symmetric(vertical: 4),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text('Unit: ${item.unit}', style: const TextStyle(fontSize: 11)),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: controller,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: '₹ Rate',
                        isDense: true,
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Switch(
                    value: item.inStock,
                    onChanged: (val) async {
                      final updated = item.copyWith(inStock: val);
                      setState(() {
                        _catalog = _catalog
                            .map((c) => c.id == item.id ? updated : c)
                            .toList();
                      });
                      await _service.saveCatalogItem(updated);
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.save, color: Colors.green),
                    onPressed: () async {
                      final newRate = double.tryParse(controller.text.trim());
                      if (newRate == null || newRate < 0) {
                        _showSnack('Enter a valid rate');
                        return;
                      }
                      final updated = item.copyWith(price: newRate);
                      setState(() {
                        _catalog = _catalog
                            .map((c) => c.id == item.id ? updated : c)
                            .toList();
                      });
                      final ok = await _service.saveCatalogItem(updated);
                      _showSnack(ok ? 'Updated ${item.name} rate' : 'Saved locally');
                    },
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}
