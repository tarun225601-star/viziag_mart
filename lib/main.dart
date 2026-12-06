import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

const FirebaseOptions kViziagMartFirebaseOptions = FirebaseOptions(
  apiKey: 'AIzaSyCzDiHEh7mmDVJqk2EvbsNGYa6POks4FE',
  appId: '1:335927019140:android:c7730be6057ad18036a401',
  messagingSenderId: '335927019140',
  projectId: 'viziagmart',
  storageBucket: 'viziagmart.appspot.com',
);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp(options: kViziagMartFirebaseOptions);
  } catch (_) {}
  runApp(const ViziagMartFirebaseApp());
}

class ViziagMartFirebaseApp extends StatelessWidget {
  const ViziagMartFirebaseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Viziag Mart',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF1B5E20),
        scaffoldBackgroundColor: const Color(0xFFF7F9FC),
      ),
      home: const MartFirebaseScreen(),
    );
  }
}

class QtyOption {
  final String label;
  final double kgEquivalent;
  final String unitType;

  const QtyOption({
    required this.label,
    required this.kgEquivalent,
    required this.unitType,
  });
}

const List<QtyOption> kWeightOptions = [
  QtyOption(label: '50 ग्राम', kgEquivalent: 0.05, unitType: 'kg'),
  QtyOption(label: '100 ग्राम', kgEquivalent: 0.10, unitType: 'kg'),
  QtyOption(label: '250 ग्राम', kgEquivalent: 0.25, unitType: 'kg'),
  QtyOption(label: '500 ग्राम', kgEquivalent: 0.50, unitType: 'kg'),
  QtyOption(label: '1 किलो', kgEquivalent: 1.0, unitType: 'kg'),
  QtyOption(label: '2 किलो', kgEquivalent: 2.0, unitType: 'kg'),
  QtyOption(label: '3 किलो', kgEquivalent: 3.0, unitType: 'kg'),
  QtyOption(label: '5 किलो', kgEquivalent: 5.0, unitType: 'kg'),
];

const List<QtyOption> kBananaPieceDozenOptions = [
  QtyOption(label: '1 पीस', kgEquivalent: 0.08, unitType: 'dozen_piece'),
  QtyOption(label: '6 पीस', kgEquivalent: 0.50, unitType: 'dozen_piece'),
  QtyOption(label: '1 दर्जन', kgEquivalent: 1.0, unitType: 'dozen_piece'),
  QtyOption(label: '2 दर्जन', kgEquivalent: 2.0, unitType: 'dozen_piece'),
  QtyOption(label: '50 ग्राम', kgEquivalent: 0.05, unitType: 'kg'),
  QtyOption(label: '100 ग्राम', kgEquivalent: 0.10, unitType: 'kg'),
  QtyOption(label: '250 ग्राम', kgEquivalent: 0.25, unitType: 'kg'),
  QtyOption(label: '500 ग्राम', kgEquivalent: 0.50, unitType: 'kg'),
  QtyOption(label: '1 किलो', kgEquivalent: 1.0, unitType: 'kg'),
  QtyOption(label: '2 किलो', kgEquivalent: 2.0, unitType: 'kg'),
  QtyOption(label: '3 किलो', kgEquivalent: 3.0, unitType: 'kg'),
  QtyOption(label: '5 किलो', kgEquivalent: 5.0, unitType: 'kg'),
];

class CatalogItem {
  final String id;
  final String name;
  final String category;
  final bool supportsPieceDozen;
  final int sortOrder;
  bool inStock;

  CatalogItem({
    required this.id,
    required this.name,
    required this.category,
    this.supportsPieceDozen = false,
    this.sortOrder = 0,
    this.inStock = true,
  });

  List<QtyOption> get options =>
      supportsPieceDozen ? kBananaPieceDozenOptions : kWeightOptions;

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'category': category,
        'supportsPieceDozen': supportsPieceDozen,
        'sortOrder': sortOrder,
        'inStock': inStock,
      };

  factory CatalogItem.fromMap(Map<String, dynamic> map, String docId) =>
      CatalogItem(
        id: (map['id'] as String?) ?? docId,
        name: (map['name'] as String?) ?? '',
        category: (map['category'] as String?) ?? 'सब्जी',
        supportsPieceDozen: (map['supportsPieceDozen'] as bool?) ?? false,
        sortOrder: (map['sortOrder'] as num?)?.toInt() ?? 0,
        inStock: (map['inStock'] as bool?) ?? true,
      );
}

class OrderLineItem {
  final String itemId;
  final String name;
  final String category;
  final String qtyLabel;
  final double kgEquivalent;

  OrderLineItem({
    required this.itemId,
    required this.name,
    required this.category,
    required this.qtyLabel,
    required this.kgEquivalent,
  });

  Map<String, dynamic> toMap() => {
        'itemId': itemId,
        'name': name,
        'category': category,
        'qtyLabel': qtyLabel,
        'kgEquivalent': kgEquivalent,
      };

  factory OrderLineItem.fromMap(Map<String, dynamic> map) => OrderLineItem(
        itemId: (map['itemId'] as String?) ?? '',
        name: (map['name'] as String?) ?? '',
        category: (map['category'] as String?) ?? 'सब्जी',
        qtyLabel: (map['qtyLabel'] as String?) ?? '1 किलो',
        kgEquivalent: (map['kgEquivalent'] as num?)?.toDouble() ?? 1.0,
      );
}

class CustomerOrderBox {
  final String id;
  final String boxTitle;
  final DateTime createdAt;
  final List<OrderLineItem> items;
  bool packed;

  CustomerOrderBox({
    required this.id,
    required this.boxTitle,
    required this.createdAt,
    required this.items,
    this.packed = false,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'boxTitle': boxTitle,
        'createdAt': createdAt.toIso8601String(),
        'items': items.map((e) => e.toMap()).toList(),
        'packed': packed,
      };

  factory CustomerOrderBox.fromMap(Map<String, dynamic> map, String docId) =>
      CustomerOrderBox(
        id: (map['id'] as String?) ?? docId,
        boxTitle: (map['boxTitle'] as String?) ?? 'ऑर्डर बॉक्स',
        createdAt: DateTime.tryParse((map['createdAt'] as String?) ?? '') ??
            DateTime.now(),
        items: ((map['items'] as List<dynamic>?) ?? [])
            .map((e) => OrderLineItem.fromMap(e as Map<String, dynamic>))
            .toList(),
        packed: (map['packed'] as bool?) ?? false,
      );
}

class MartFirebaseScreen extends StatefulWidget {
  const MartFirebaseScreen({super.key});

  @override
  State<MartFirebaseScreen> createState() => _MartFirebaseScreenState();
}

class _MartFirebaseScreenState extends State<MartFirebaseScreen> {
  int _navIndex = 0; // 0 = सूची, 1 = मेरे ऑर्डर, 2 = Admin
  int _adminSubTab = 0; // 0 = स्टॉक व कुल ऑर्डर, 1 = ग्राहक बॉक्स
  String _selectedCategoryFilter = 'सभी';

  final FirebaseFirestore _db = FirebaseFirestore.instance;
  CollectionReference get _catalogRef => _db.collection('viziag_mart_catalog');
  CollectionReference get _ordersRef => _db.collection('viziag_mart_orders');

  List<CatalogItem> _catalog = [];
  List<CustomerOrderBox> _orderBoxes = [];
  final Map<String, QtyOption> _selectedQty = {};
  final Map<String, int> _selectedCartQty = {};

  StreamSubscription? _catalogSub;
  StreamSubscription? _ordersSub;
  bool _seededDefaults = false;

  @override
  void initState() {
    super.initState();
    _catalog = _defaultCatalog();
    _syncDefaultQtySelections();
    _listenFirestore();
  }

  List<CatalogItem> _defaultCatalog() {
    final raw = [
      ('aloo', 'आलू', 'सब्जी', false),
      ('pyaz', 'प्याज', 'सब्जी', false),
      ('tamatar', 'टमाटर', 'सब्जी', false),
      ('gobhi', 'फूलगोभी', 'सब्जी', false),
      ('pattagobhi', 'पत्तागोभी', 'सब्जी', false),
      ('matar', 'मटर', 'सब्जी', false),
      ('bhindi', 'भिंडी', 'सब्जी', false),
      ('baingan', 'बैंगन', 'सब्जी', false),
      ('shimla_mirch', 'शिमला मिर्च', 'सब्जी', false),
      ('hari_mirch', 'हरी मिर्च', 'सब्जी', false),
      ('adrak', 'अदरक', 'सब्जी', false),
      ('lahsun', 'लहसुन', 'सब्जी', false),
      ('dhaniya', 'हरा धनिया', 'सब्जी', false),
      ('palak', 'पालक', 'सब्जी', false),
      ('methi', 'मेथी', 'सब्जी', false),
      ('gajar', 'गाजर', 'सब्जी', false),
      ('mooli', 'मूली', 'सब्जी', false),
      ('lauki', 'लौकी (घीया)', 'सब्जी', false),
      ('tori', 'तोरई', 'सब्जी', false),
      ('karela', 'करेला', 'सब्जी', false),
      ('tinda', 'टिंडा', 'सब्जी', false),
      ('kaddu', 'कद्दू (पेठा)', 'सब्जी', false),
      ('arbi', 'अरबी', 'सब्जी', false),
      ('nimbu', 'नींबू', 'सब्जी', false),
      ('kela', 'केला', 'फल', true),
      ('seb', 'सेब', 'फल', false),
      ('santra', 'संतरा', 'फल', false),
      ('kinnow', 'किन्नू', 'फल', false),
      ('anar', 'अनार', 'फल', false),
      ('amrud', 'अमरूद', 'फल', false),
      ('papita', 'पपीता', 'फल', false),
      ('angoor', 'अंगूर', 'फल', false),
      ('tarbooz', 'तरबूज', 'फल', false),
      ('kharbooja', 'खरबूजा', 'फल', false),
      ('aam', 'आम', 'फल', false),
      ('nashpati', 'नाशपाती', 'फल', false),
      ('chikoo', 'चीकू', 'फल', false),
      ('pineapple', 'अनानास', 'फल', false),
    ];

    return [
      for (int i = 0; i < raw.length; i++)
        CatalogItem(
          id: raw[i].$1,
          name: raw[i].$2,
          category: raw[i].$3,
          supportsPieceDozen: raw[i].$4,
          sortOrder: i,
          inStock: true,
        ),
    ];
  }

  void _syncDefaultQtySelections() {
    for (final item in _catalog) {
      if (!_selectedQty.containsKey(item.id)) {
        _selectedQty[item.id] = item.supportsPieceDozen
            ? kBananaPieceDozenOptions[2]
            : kWeightOptions[4];
      }
    }
  }

  void _listenFirestore() {
    _catalogSub = _catalogRef.orderBy('sortOrder').snapshots().listen(
      (snap) async {
        if (snap.docs.isEmpty && !_seededDefaults) {
          _seededDefaults = true;
          final batch = _db.batch();
          for (final item in _defaultCatalog()) {
            batch.set(_catalogRef.doc(item.id), item.toMap());
          }
          try {
            await batch.commit();
          } catch (_) {}
          return;
        }

        if (snap.docs.isNotEmpty) {
          final loaded = snap.docs
              .map((d) =>
                  CatalogItem.fromMap(d.data() as Map<String, dynamic>, d.id))
              .toList();
          if (mounted) {
            setState(() {
              _catalog = loaded;
              _syncDefaultQtySelections();
            });
          }
        }
      },
      onError: (_) {},
    );

    _ordersSub =
        _ordersRef.orderBy('createdAt', descending: true).snapshots().listen(
      (snap) {
        final loadedBoxes = snap.docs
            .map((d) =>
                CustomerOrderBox.fromMap(d.data() as Map<String, dynamic>, d.id))
            .toList();
        if (mounted) {
          setState(() => _orderBoxes = loadedBoxes);
        }
      },
      onError: (_) {},
    );
  }

  @override
  void dispose() {
    _catalogSub?.cancel();
    _ordersSub?.cancel();
    super.dispose();
  }

  void _showAddCatalogItemDialog() {
    final nameController = TextEditingController();
    String category = 'सब्जी';
    bool supportsPieceDozen = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('नया आइटम जोड़ें'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'आइटम का नाम',
                  hintText: 'जैसे: टिंडा, शलगम, स्ट्रॉबेरी',
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: category,
                decoration: const InputDecoration(labelText: 'कैटेगरी'),
                items: const [
                  DropdownMenuItem(value: 'सब्जी', child: Text('सब्जी')),
                  DropdownMenuItem(value: 'फल', child: Text('फल')),
                ],
                onChanged: (v) {
                  if (v != null) setDialogState(() => category = v);
                },
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('पीस / दर्जन ऑप्शन रखें'),
                subtitle: const Text('केला या गिनती वाले आइटम के लिए'),
                value: supportsPieceDozen,
                onChanged: (v) => setDialogState(() => supportsPieceDozen = v),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('रद्द करें'),
            ),
            FilledButton(
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isEmpty) return;
                Navigator.pop(ctx);

                final id = 'item_${DateTime.now().millisecondsSinceEpoch}';
                final minSort = _catalog.isEmpty
                    ? 0
                    : (_catalog
                            .map((e) => e.sortOrder)
                            .reduce((a, b) => a < b ? a : b) -
                        1);

                final newItem = CatalogItem(
                  id: id,
                  name: name,
                  category: category,
                  supportsPieceDozen: supportsPieceDozen,
                  sortOrder: minSort,
                  inStock: true,
                );

                setState(() {
                  _catalog.insert(0, newItem);
                  _syncDefaultQtySelections();
                });

                try {
                  await _catalogRef.doc(id).set(newItem.toMap());
                } catch (_) {}
              },
              child: const Text('जोड़ें'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmAndDeleteCatalogItem(CatalogItem item) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('आइटम हटाएं?'),
        content: Text('क्या आप "${item.name}" को सूची से डिलीट करना चाहते हैं?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('नहीं'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('डिलीट करें'),
          ),
        ],
      ),
    );

    if (shouldDelete != true) return;

    setState(() {
      _catalog.removeWhere((c) => c.id == item.id);
      _selectedQty.remove(item.id);
      _selectedCartQty.remove(item.id);
    });

    try {
      await _catalogRef.doc(item.id).delete();
    } catch (_) {}
  }

  Future<void> _toggleStock(CatalogItem item, bool val) async {
    setState(() => item.inStock = val);
    try {
      await _catalogRef.doc(item.id).update({'inStock': val});
    } catch (_) {}
  }

  void _addItemToSelection(CatalogItem item) {
    if (!item.inStock) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${item.name} अभी Out of Stock है।')),
      );
      return;
    }
    setState(() {
      _selectedCartQty[item.id] = (_selectedCartQty[item.id] ?? 0) + 1;
    });
  }

  void _removeItemFromSelection(CatalogItem item) {
    final current = _selectedCartQty[item.id] ?? 0;
    if (current <= 0) return;
    setState(() {
      if (current == 1) {
        _selectedCartQty.remove(item.id);
      } else {
        _selectedCartQty[item.id] = current - 1;
      }
    });
  }

  int get _selectedItemCount {
    int count = 0;
    for (final v in _selectedCartQty.values) {
      count += v;
    }
    return count;
  }

  double get _selectedTotalKg {
    double sum = 0;
    for (final entry in _selectedCartQty.entries) {
      final matches = _catalog.where((c) => c.id == entry.key);
      if (matches.isEmpty) continue;
      final item = matches.first;
      final opt = _selectedQty[item.id] ?? item.options.first;
      sum += opt.kgEquivalent * entry.value;
    }
    return sum;
  }

  Future<void> _placeOrderBox() async {
    if (_selectedCartQty.isEmpty) return;

    final List<OrderLineItem> lines = [];
    for (final entry in _selectedCartQty.entries) {
      final matches = _catalog.where((c) => c.id == entry.key);
      if (matches.isEmpty) continue;
      final item = matches.first;
      if (!item.inStock) continue;
      final opt = _selectedQty[item.id] ?? item.options.first;
      final mult = entry.value;
      final label = mult > 1 ? '${opt.label} × $mult' : opt.label;
      lines.add(
        OrderLineItem(
          itemId: item.id,
          name: item.name,
          category: item.category,
          qtyLabel: label,
          kgEquivalent: opt.kgEquivalent * mult,
        ),
      );
    }

    if (lines.isEmpty) return;

    final id = 'box_${DateTime.now().millisecondsSinceEpoch}';
    final boxNum = _orderBoxes.length + 1;
    final box = CustomerOrderBox(
      id: id,
      boxTitle: 'ऑर्डर बॉक्स #$boxNum',
      createdAt: DateTime.now(),
      items: lines,
      packed: false,
    );

    setState(() {
      _orderBoxes.insert(0, box);
      _selectedCartQty.clear();
    });

    try {
      await _ordersRef.doc(id).set(box.toMap());
    } catch (_) {}

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('${box.boxTitle} Firebase में दर्ज हो गया।')),
    );
  }

  Future<void> _togglePacked(int index) async {
    final box = _orderBoxes[index];
    final nextVal = !box.packed;
    setState(() => box.packed = nextVal);
    try {
      await _ordersRef.doc(box.id).update({'packed': nextVal});
    } catch (_) {}
  }

  Future<void> _clearOrders() async {
    final oldBoxes = List<CustomerOrderBox>.from(_orderBoxes);
    setState(() => _orderBoxes.clear());
    try {
      final batch = _db.batch();
      for (final b in oldBoxes) {
        batch.delete(_ordersRef.doc(b.id));
      }
      await batch.commit();
    } catch (_) {}
  }

  Map<String, ({int orderCount, double totalKg, Map<String, int> qtyBreakdown})>
      _itemOrderStats() {
    final Map<
        String,
        ({int orderCount, double totalKg, Map<String, int> qtyBreakdown})> stats = {};

    for (final box in _orderBoxes) {
      for (final line in box.items) {
        final existing = stats[line.itemId] ??
            (
              orderCount: 0,
              totalKg: 0.0,
              qtyBreakdown: <String, int>{},
            );
        final updatedBreakdown = Map<String, int>.from(existing.qtyBreakdown);
        updatedBreakdown[line.qtyLabel] =
            (updatedBreakdown[line.qtyLabel] ?? 0) + 1;

        stats[line.itemId] = (
          orderCount: existing.orderCount + 1,
          totalKg: existing.totalKg + line.kgEquivalent,
          qtyBreakdown: updatedBreakdown,
        );
      }
    }
    return stats;
  }

  double _boxWeight(CustomerOrderBox box) {
    double sum = 0;
    for (final i in box.items) {
      sum += i.kgEquivalent;
    }
    return sum;
  }

  String _formatNum(double v) {
    if ((v - v.roundToDouble()).abs() < 0.001) {
      return v.toInt().toString();
    }
    return v.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    String title;
    if (_navIndex == 0) {
      title = 'सब्ज़ी व फल सूची';
      body = _buildCatalogListTab();
    } else if (_navIndex == 1) {
      title = 'मेरे ऑर्डर';
      body = _buildMyOrdersTab();
    } else {
      title = 'Admin Dashboard';
      body = _buildAdminTab();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        actions: [
          IconButton(
            onPressed: _showAddCatalogItemDialog,
            icon: const Icon(Icons.add_circle_outline),
            tooltip: 'नया आइटम जोड़ें',
          ),
          if (_navIndex == 2 && _orderBoxes.isNotEmpty)
            IconButton(
              onPressed: _clearOrders,
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Clear Orders',
            ),
        ],
      ),
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _navIndex,
        onDestinationSelected: (i) => setState(() => _navIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.storefront_outlined),
            selectedIcon: Icon(Icons.storefront),
            label: 'लिस्ट',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'मेरे ऑर्डर',
          ),
          NavigationDestination(
            icon: Icon(Icons.admin_panel_settings_outlined),
            selectedIcon: Icon(Icons.admin_panel_settings),
            label: 'Admin',
          ),
        ],
      ),
    );
  }

  Widget _buildCatalogListTab() {
    final filtered = _selectedCategoryFilter == 'सभी'
        ? _catalog
        : _catalog.where((c) => c.category == _selectedCategoryFilter).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: Row(
            children: ['सभी', 'सब्जी', 'फल'].map((cat) {
              final selected = _selectedCategoryFilter == cat;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(cat),
                  selected: selected,
                  onSelected: (_) =>
                      setState(() => _selectedCategoryFilter = cat),
                ),
              );
            }).toList(),
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 90),
            itemCount: filtered.length,
            itemBuilder: (context, idx) {
              final item = filtered[idx];
              final chosenOpt = _selectedQty[item.id] ?? item.options.first;
              final cartCount = _selectedCartQty[item.id] ?? 0;

              return Card(
                elevation: 0,
                color: item.inStock ? Colors.white : const Color(0xFFF3F4F6),
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: item.inStock
                        ? const Color(0xFFE2E8F0)
                        : const Color(0xFFCBD5E1),
                  ),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        flex: 4,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: item.inStock
                                    ? const Color(0xFF111827)
                                    : Colors.grey,
                              ),
                            ),
                            Text(
                              item.inStock
                                  ? item.category
                                  : '${item.category} • Out of Stock',
                              style: TextStyle(
                                fontSize: 12,
                                color: item.inStock
                                    ? const Color(0xFF1B5E20)
                                    : Colors.red.shade700,
                                fontWeight: item.inStock
                                    ? FontWeight.normal
                                    : FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        flex: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: const Color(0xFFCBD5E1)),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<QtyOption>(
                              isExpanded: true,
                              value: chosenOpt,
                              items: item.options
                                  .map(
                                    (opt) => DropdownMenuItem<QtyOption>(
                                      value: opt,
                                      child: Text(
                                        opt.label,
                                        style: const TextStyle(fontSize: 13.5),
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: item.inStock
                                  ? (val) {
                                      if (val != null) {
                                        setState(
                                            () => _selectedQty[item.id] = val);
                                      }
                                    }
                                  : null,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      if (cartCount == 0)
                        FilledButton.tonal(
                          onPressed: item.inStock
                              ? () => _addItemToSelection(item)
                              : null,
                          child: const Text('जोड़ें'),
                        )
                      else
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _removeItemFromSelection(item),
                              icon: const Icon(Icons.remove_circle_outline),
                            ),
                            Text(
                              '$cartCount',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              onPressed: () => _addItemToSelection(item),
                              icon: const Icon(Icons.add_circle_outline),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (_selectedItemCount > 0)
          SafeArea(
            top: false,
            child: Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$_selectedItemCount आइटम चुने गए',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'अनुमानित वज़न: ${_formatNum(_selectedTotalKg)} किलो',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: Color(0xFF1B5E20),
                        ),
                      ),
                    ],
                  ),
                  FilledButton(
                    onPressed: _placeOrderBox,
                    child: const Text('ऑर्डर बॉक्स बनाएं'),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildMyOrdersTab() {
    double allKg = 0;
    for (final b in _orderBoxes) {
      allKg += _boxWeight(b);
    }

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          elevation: 0,
          color: const Color(0xFF1B5E20),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'मेरे कुल ऑर्डर',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    Text(
                      '${_orderBoxes.length} ऑर्डर बॉक्स',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Text(
                  '${_formatNum(allKg)} किलो',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_orderBoxes.isEmpty)
          const Card(
            elevation: 0,
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('अभी कोई ऑर्डर दर्ज नहीं है।'),
            ),
          )
        else
          ..._orderBoxes.map(
            (box) => Card(
              elevation: 0,
              color: Colors.white,
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: Color(0xFFE2E8F0)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${box.boxTitle} • ${_formatNum(_boxWeight(box))} किलो',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15.5,
                          ),
                        ),
                        Text(
                          box.packed ? 'पैक हो गया' : 'ऑर्डर दर्ज',
                          style: TextStyle(
                            color: box.packed
                                ? const Color(0xFF1B5E20)
                                : Colors.orange.shade800,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 14),
                    ...box.items.map(
                      (i) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('• ${i.name}'),
                            Text(
                              i.qtyLabel,
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildAdminTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: SegmentedButton<int>(
            segments: const [
              ButtonSegment<int>(
                value: 0,
                label: Text('स्टॉक व कुल ऑर्डर'),
                icon: Icon(Icons.inventory_outlined),
              ),
              ButtonSegment<int>(
                value: 1,
                label: Text('ग्राहक बॉक्स'),
                icon: Icon(Icons.all_inbox_outlined),
              ),
            ],
            selected: {_adminSubTab},
            onSelectionChanged: (s) => setState(() => _adminSubTab = s.first),
          ),
        ),
        Expanded(
          child: _adminSubTab == 0
              ? _buildAdminStockAndTotalsList()
              : _buildAdminCustomerBoxesList(),
        ),
      ],
    );
  }

  Widget _buildAdminStockAndTotalsList() {
    final stats = _itemOrderStats();
    int totalOrderLines = 0;
    double grandTotalKg = 0;

    for (final st in stats.values) {
      totalOrderLines += st.orderCount;
      grandTotalKg += st.totalKg;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 24),
      children: [
        Card(
          elevation: 0,
          color: const Color(0xFF1B5E20),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'कुल ऑर्डर एंट्री',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    Text(
                      '$totalOrderLines ऑर्डर',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'कुल मात्रा (मंडी हिसाब)',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    Text(
                      '${_formatNum(grandTotalKg)} किलो',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ..._catalog.map((item) {
          final st = stats[item.id];
          final orderCount = st?.orderCount ?? 0;
          final totalKg = st?.totalKg ?? 0.0;
          final breakdownText = (st == null || st.qtyBreakdown.isEmpty)
              ? 'अभी कोई ऑर्डर नहीं'
              : st.qtyBreakdown.entries
                  .map((e) => '${e.key} (${e.value})')
                  .join(', ');

          return Card(
            elevation: 0,
            color: Colors.white,
            margin: const EdgeInsets.only(bottom: 10),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: Color(0xFFE2E8F0)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${item.name}  •  कुल ऑर्डर: $orderCount',
                          style: const TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'कुल मात्रा: ${_formatNum(totalKg)} किलो ($breakdownText)',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF334155),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: item.inStock,
                    onChanged: (v) => _toggleStock(item, v),
                  ),
                  IconButton(
                    onPressed: () => _confirmAndDeleteCatalogItem(item),
                    icon: Icon(Icons.delete_outline, color: Colors.red.shade700),
                    tooltip: 'आइटम डिलीट करें',
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildAdminCustomerBoxesList() {
    if (_orderBoxes.isEmpty) {
      return const Center(child: Text('अभी कोई ग्राहक बॉक्स नहीं बना है।'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(14),
      itemCount: _orderBoxes.length,
      itemBuilder: (context, index) {
        final box = _orderBoxes[index];
        return Card(
          elevation: 0,
          color: box.packed ? const Color(0xFFF1F8F3) : Colors.white,
          margin: const EdgeInsets.only(bottom: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: box.packed
                  ? const Color(0xFF81C784)
                  : const Color(0xFFE2E8F0),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${box.boxTitle} • ${_formatNum(_boxWeight(box))} किलो',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15.5,
                      ),
                    ),
                    FilterChip(
                      selected: box.packed,
                      label: Text(box.packed ? 'पैक हो गया' : 'पैक करें'),
                      onSelected: (_) => _togglePacked(index),
                    ),
                  ],
                ),
                const Divider(height: 14),
                ...box.items.map(
                  (i) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('• ${i.name}'),
                        Text(
                          i.qtyLabel,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
