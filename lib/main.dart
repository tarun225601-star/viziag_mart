import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ViziagMartChatApp());
}

class ViziagMartChatApp extends StatelessWidget {
  const ViziagMartChatApp({super.key});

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
      home: const MainChatAndAdminScreen(),
    );
  }
}

class OrderLineItem {
  final String name;
  final double kg;

  OrderLineItem({required this.name, required this.kg});

  Map<String, dynamic> toJson() => {'name': name, 'kg': kg};

  factory OrderLineItem.fromJson(Map<String, dynamic> json) => OrderLineItem(
        name: json['name'] as String,
        kg: (json['kg'] as num).toDouble(),
      );
}

class CustomerOrderBox {
  final String id;
  final String customerLabel;
  final DateTime createdAt;
  final List<OrderLineItem> items;
  final List<String> rawMessages;
  bool packed;

  CustomerOrderBox({
    required this.id,
    required this.customerLabel,
    required this.createdAt,
    required this.items,
    required this.rawMessages,
    this.packed = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'customerLabel': customerLabel,
        'createdAt': createdAt.toIso8601String(),
        'items': items.map((e) => e.toJson()).toList(),
        'rawMessages': rawMessages,
        'packed': packed,
      };

  factory CustomerOrderBox.fromJson(Map<String, dynamic> json) =>
      CustomerOrderBox(
        id: json['id'] as String,
        customerLabel: json['customerLabel'] as String? ?? 'ग्राहक',
        createdAt: DateTime.parse(json['createdAt'] as String),
        items: (json['items'] as List<dynamic>)
            .map((e) => OrderLineItem.fromJson(e as Map<String, dynamic>))
            .toList(),
        rawMessages: (json['rawMessages'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        packed: json['packed'] as bool? ?? false,
      );
}

class ChatBubble {
  final String text;
  final bool isUser;

  ChatBubble({required this.text, required this.isUser});
}

class MainChatAndAdminScreen extends StatefulWidget {
  const MainChatAndAdminScreen({super.key});

  @override
  State<MainChatAndAdminScreen> createState() => _MainChatAndAdminScreenState();
}

class _MainChatAndAdminScreenState extends State<MainChatAndAdminScreen> {
  int _selectedIndex = 0; // 0 = Chat, 1 = My Orders (ग्राहक), 2 = Admin
  int _adminSubTab = 0; // 0 = मंडी खरीद (Total), 1 = ग्राहक बॉक्स (Packing)

  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final stt.SpeechToText _speech = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();

  bool _isListening = false;
  bool _speechAvailable = false;

  final List<ChatBubble> _messages = [
    ChatBubble(
      text:
          'नमस्ते! बोलकर या लिखकर ऑर्डर बताइए, जैसे: "2 किलो आलू, 1 किलो प्याज, 500 ग्राम टमाटर"।',
      isUser: false,
    ),
  ];

  List<CustomerOrderBox> _orderBoxes = [];

  @override
  void initState() {
    super.initState();
    _initVoice();
    _loadOrders();
  }

  Future<void> _initVoice() async {
    try {
      _speechAvailable = await _speech.initialize();
      await _tts.setLanguage('hi-IN');
      await _tts.setSpeechRate(0.95);
    } catch (_) {
      _speechAvailable = false;
    }
    if (mounted) setState(() {});
  }

  Future<void> _loadOrders() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('viziag_mart_boxes_v1');
    if (raw != null && raw.isNotEmpty) {
      final decoded = jsonDecode(raw) as List<dynamic>;
      setState(() {
        _orderBoxes = decoded
            .map((e) => CustomerOrderBox.fromJson(e as Map<String, dynamic>))
            .toList();
      });
    }
  }

  Future<void> _saveOrders() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'viziag_mart_boxes_v1',
      jsonEncode(_orderBoxes.map((e) => e.toJson()).toList()),
    );
  }

  String _normalizeItemName(String raw) {
    final cleaned = raw
        .toLowerCase()
        .replaceAll(
          RegExp(
            r'\b(किलो|kg|kgs|ग्राम|gm|gram|आइटम|सामान|और|का|की|के|लेना|देना|चाहिए|ऑर्डर|बॉक्स|ग्राहक)\b',
          ),
          ' ',
        )
        .replaceAll(RegExp(r'[0-9\.]+'), ' ')
        .replaceAll(RegExp(r'[^\p{L}\p{N}\s]+', unicode: true), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    if (cleaned.isEmpty) return '';

    if (cleaned.contains('आलू') ||
        cleaned.contains('aloo') ||
        cleaned.contains('potato')) {
      return 'आलू';
    }
    if (cleaned.contains('प्याज') ||
        cleaned.contains('प्याज़') ||
        cleaned.contains('pyaz') ||
        cleaned.contains('onion')) {
      return 'प्याज';
    }
    if (cleaned.contains('टमाटर') ||
        cleaned.contains('tamatar') ||
        cleaned.contains('tomato')) {
      return 'टमाटर';
    }
    if (cleaned.contains('गोभी') || cleaned.contains('gobhi')) {
      return 'गोभी';
    }
    if (cleaned.contains('मटर') || cleaned.contains('matar')) {
      return 'मटर';
    }
    if (cleaned.contains('सेब') || cleaned.contains('apple')) {
      return 'सेब';
    }
    if (cleaned.contains('केला') || cleaned.contains('banana')) {
      return 'केला';
    }
    return cleaned;
  }

  List<OrderLineItem> _parseOrderFromInput(String input) {
    final parts = input.split(RegExp(r',|\n|और|\+|&'));
    final Map<String, double> totals = {};

    for (final part in parts) {
      final seg = part.trim();
      if (seg.isEmpty) continue;

      double qty = 1.0;
      final numMatch = RegExp(r'(\d+(?:\.\d+)?)').firstMatch(seg);
      if (numMatch != null) {
        qty = double.tryParse(numMatch.group(1)!) ?? 1.0;
      }

      if (RegExp(r'\b(आधा|half)\b', caseSensitive: false).hasMatch(seg) &&
          numMatch == null) {
        qty = 0.5;
      }

      final lowerSeg = seg.toLowerCase();
      if (lowerSeg.contains('ग्राम') ||
          lowerSeg.contains('gram') ||
          RegExp(r'\bgm\b').hasMatch(lowerSeg)) {
        qty = qty / 1000.0;
      }

      final itemName = _normalizeItemName(seg);
      if (itemName.isNotEmpty && qty > 0) {
        totals[itemName] = (totals[itemName] ?? 0.0) + qty;
      }
    }

    return totals.entries
        .map((e) => OrderLineItem(name: e.key, kg: e.value))
        .toList();
  }

  List<OrderLineItem> _mergeItems(List<OrderLineItem> list) {
    final Map<String, double> map = {};
    for (final item in list) {
      map[item.name] = (map[item.name] ?? 0.0) + item.kg;
    }
    return map.entries
        .map((e) => OrderLineItem(name: e.key, kg: e.value))
        .toList();
  }

  Future<void> _sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;

    _msgController.clear();
    setState(() {
      _messages.add(ChatBubble(text: trimmed, isUser: true));
    });
    _scrollToBottom();

    final parsedItems = _parseOrderFromInput(trimmed);
    String reply;

    if (parsedItems.isEmpty) {
      reply =
          'समझ नहीं आया—कृपया सामान और मात्रा लिखें, जैसे: "1 किलो आलू, 2 किलो प्याज"।';
    } else {
      final boxNumber = _orderBoxes.length + 1;
      final newBox = CustomerOrderBox(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        customerLabel: 'ऑर्डर #$boxNumber',
        createdAt: DateTime.now(),
        items: _mergeItems(parsedItems),
        rawMessages: [trimmed],
      );
      _orderBoxes.insert(0, newBox);
      await _saveOrders();

      final summary = newBox.items
          .map((item) => '${item.name}: ${_formatKg(item.kg)} किलो')
          .join(', ');
      reply =
          '${newBox.customerLabel} दर्ज हो गया ($summary)। आप "मेरे ऑर्डर" टैब में अपना हिसाब देख सकते हैं।';
    }

    setState(() {
      _messages.add(ChatBubble(text: reply, isUser: false));
    });
    _scrollToBottom();

    try {
      await _tts.speak(reply);
    } catch (_) {}
  }

  Future<void> _toggleMic() async {
    if (_isListening) {
      await _speech.stop();
      setState(() => _isListening = false);
      return;
    }

    if (!_speechAvailable) {
      _speechAvailable = await _speech.initialize();
    }

    if (!_speechAvailable) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('माइक उपलब्ध नहीं है, कीबोर्ड से लिखकर भेजें।')),
      );
      return;
    }

    setState(() => _isListening = true);
    await _speech.listen(
      localeId: 'hi_IN',
      onResult: (result) {
        _msgController.text = result.recognizedWords;
        _msgController.selection = TextSelection.fromPosition(
          TextPosition(offset: _msgController.text.length),
        );
        if (result.finalResult) {
          setState(() => _isListening = false);
          if (result.recognizedWords.trim().isNotEmpty) {
            _sendMessage(result.recognizedWords);
          }
        }
      },
    );
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent + 120,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  String _formatKg(double kg) {
    if ((kg - kg.roundToDouble()).abs() < 0.001) {
      return kg.toInt().toString();
    }
    return kg.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');
  }

  double _boxTotalKg(CustomerOrderBox box) {
    double sum = 0;
    for (final item in box.items) {
      sum += item.kg;
    }
    return sum;
  }

  Map<String, double> _mandiPurchaseTotalsKg() {
    final Map<String, double> totals = {};
    for (final box in _orderBoxes) {
      for (final item in box.items) {
        totals[item.name] = (totals[item.name] ?? 0.0) + item.kg;
      }
    }
    final sortedKeys = totals.keys.toList()
      ..sort((a, b) => (totals[b] ?? 0).compareTo(totals[a] ?? 0));
    return {for (final k in sortedKeys) k: totals[k]!};
  }

  Future<void> _addItemToBox(int boxIndex, String rawInput) async {
    final added = _parseOrderFromInput(rawInput);
    if (added.isEmpty) return;

    final box = _orderBoxes[boxIndex];
    final combined = _mergeItems([...box.items, ...added]);
    setState(() {
      _orderBoxes[boxIndex] = CustomerOrderBox(
        id: box.id,
        customerLabel: box.customerLabel,
        createdAt: box.createdAt,
        items: combined,
        rawMessages: [...box.rawMessages, rawInput.trim()],
        packed: box.packed,
      );
    });
    await _saveOrders();
  }

  void _showAddToBoxDialog(int boxIndex) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${_orderBoxes[boxIndex].customerLabel} में सामान जोड़ें'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'जैसे: 2 किलो आलू, 1 किलो प्याज',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('रद्द करें'),
          ),
          FilledButton(
            onPressed: () async {
              final text = controller.text.trim();
              Navigator.pop(ctx);
              if (text.isNotEmpty) {
                await _addItemToBox(boxIndex, text);
              }
            },
            child: const Text('जोड़ें'),
          ),
        ],
      ),
    );
  }

  Future<void> _togglePacked(int boxIndex) async {
    setState(() {
      _orderBoxes[boxIndex].packed = !_orderBoxes[boxIndex].packed;
    });
    await _saveOrders();
  }

  Future<void> _clearAllOrders() async {
    setState(() => _orderBoxes.clear());
    await _saveOrders();
  }

  String _appBarTitle() {
    if (_selectedIndex == 0) return 'Gemini Chat Order';
    if (_selectedIndex == 1) return 'मेरे ऑर्डर (My Orders)';
    return 'Admin Dashboard';
  }

  @override
  void dispose() {
    _msgController.dispose();
    _scrollController.dispose();
    _speech.stop();
    _tts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget currentBody;
    if (_selectedIndex == 0) {
      currentBody = _buildGeminiChatTab();
    } else if (_selectedIndex == 1) {
      currentBody = _buildCustomerOrdersTab();
    } else {
      currentBody = _buildAdminDashboardTab();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_appBarTitle()),
        centerTitle: false,
        elevation: 0,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        actions: [
          if (_selectedIndex == 2 && _orderBoxes.isNotEmpty)
            IconButton(
              onPressed: _clearAllOrders,
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Clear All',
            ),
        ],
      ),
      body: currentBody,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble),
            label: 'Chat',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            selectedIcon: Icon(Icons.receipt_long),
            label: 'मेरे ऑर्डर',
          ),
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Admin',
          ),
        ],
      ),
    );
  }

  Widget _buildGeminiChatTab() {
    return Column(
      children: [
        Expanded(
          child: ListView.builder(
            controller: _scrollController,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            itemCount: _messages.length,
            itemBuilder: (context, index) {
              final msg = _messages[index];
              if (msg.isUser) {
                return Align(
                  alignment: Alignment.centerRight,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 14, left: 48),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8EEF8),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      msg.text,
                      style: const TextStyle(
                        fontSize: 15.5,
                        color: Color(0xFF14181F),
                      ),
                    ),
                  ),
                );
              }

              return Container(
                margin: const EdgeInsets.only(bottom: 18, right: 24),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 2, right: 10),
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1B5E20).withOpacity(0.12),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.auto_awesome,
                        size: 16,
                        color: Color(0xFF1B5E20),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        msg.text,
                        style: const TextStyle(
                          fontSize: 15.5,
                          height: 1.45,
                          color: Color(0xFF1E2229),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
            color: const Color(0xFFF7F9FC),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: const Color(0xFFE0E5EC)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.03),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _msgController,
                      minLines: 1,
                      maxLines: 4,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _sendMessage,
                      decoration: const InputDecoration(
                        hintText: 'ऑर्डर लिखें या बोलें...',
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _toggleMic,
                    icon: Icon(
                      _isListening ? Icons.mic : Icons.mic_none,
                      color: _isListening ? Colors.red : const Color(0xFF4A5568),
                    ),
                  ),
                  IconButton(
                    onPressed: () => _sendMessage(_msgController.text),
                    icon: const Icon(
                      Icons.send_rounded,
                      color: Color(0xFF1B5E20),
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

  Widget _buildCustomerOrdersTab() {
    double allOrdersKg = 0;
    int allItemsCount = 0;
    for (final box in _orderBoxes) {
      allOrdersKg += _boxTotalKg(box);
      allItemsCount += box.items.length;
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          color: const Color(0xFF1B5E20),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'मेरे कुल ऑर्डर का वज़न',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_formatKg(allOrdersKg)} किलो',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'ऑर्डर / सामान',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_orderBoxes.length} ऑर्डर • $allItemsCount आइटम',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        if (_orderBoxes.isEmpty)
          const Card(
            elevation: 0,
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text(
                'अभी आपका कोई ऑर्डर नहीं है। Chat टैब में बोलकर या लिखकर ऑर्डर दें।',
              ),
            ),
          )
        else
          ..._orderBoxes.map((box) {
            final boxKg = _boxTotalKg(box);
            return Card(
              elevation: 0,
              color: Colors.white,
              margin: const EdgeInsets.only(bottom: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: const BorderSide(color: Color(0xFFE0E5EC)),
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
                          '${box.customerLabel} • ${_formatKg(boxKg)} किलो',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: box.packed
                                ? const Color(0xFFE8F5E9)
                                : const Color(0xFFFFF8E1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            box.packed ? 'पैक हो गया' : 'ऑर्डर दर्ज',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: box.packed
                                  ? const Color(0xFF1B5E20)
                                  : const Color(0xFF8D6E00),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    ...box.items.map(
                      (item) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '• ${item.name}',
                              style: const TextStyle(fontSize: 15),
                            ),
                            Text(
                              '${_formatKg(item.kg)} किलो',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        ),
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

  Widget _buildAdminDashboardTab() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: SegmentedButton<int>(
            segments: const [
              ButtonSegment<int>(
                value: 0,
                label: Text('मंडी खरीद (Total)'),
                icon: Icon(Icons.shopping_basket_outlined),
              ),
              ButtonSegment<int>(
                value: 1,
                label: Text('ग्राहक बॉक्स'),
                icon: Icon(Icons.inventory_2_outlined),
              ),
            ],
            selected: {_adminSubTab},
            onSelectionChanged: (set) {
              setState(() => _adminSubTab = set.first);
            },
          ),
        ),
        Expanded(
          child: _adminSubTab == 0
              ? _buildMandiPurchaseView()
              : _buildCustomerBoxesView(),
        ),
      ],
    );
  }

  Widget _buildMandiPurchaseView() {
    final totals = _mandiPurchaseTotalsKg();
    double totalAllKg = 0;
    for (final val in totals.values) {
      totalAllKg += val;
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          elevation: 0,
          color: const Color(0xFF1B5E20),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'मंडी से कुल खरीदना है',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_formatKg(totalAllKg)} किलो',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text(
                      'कुल ऑर्डर बॉक्स',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_orderBoxes.length}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'सामान के हिसाब से कुल किलो (मंडी लिस्ट)',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        if (totals.isEmpty)
          const Card(
            elevation: 0,
            child: Padding(
              padding: EdgeInsets.all(20),
              child: Text('अभी कोई ऑर्डर नहीं आया है। चैट में ऑर्डर डालें।'),
            ),
          )
        else
          ...totals.entries.map(
            (entry) => Card(
              elevation: 0,
              color: Colors.white,
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: const BorderSide(color: Color(0xFFE5E9F0)),
              ),
              child: ListTile(
                title: Text(
                  entry.key,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
                trailing: Text(
                  '${_formatKg(entry.value)} किलो',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Color(0xFF1B5E20),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCustomerBoxesView() {
    if (_orderBoxes.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('अभी कोई ग्राहक ऑर्डर बॉक्स नहीं बना है।'),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _orderBoxes.length,
      itemBuilder: (context, index) {
        final box = _orderBoxes[index];
        final boxWeight = _boxTotalKg(box);

        return Card(
          elevation: 0,
          color: box.packed ? const Color(0xFFF1F8F3) : Colors.white,
          margin: const EdgeInsets.only(bottom: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: box.packed
                  ? const Color(0xFF81C784)
                  : const Color(0xFFE0E5EC),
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
                      '${box.customerLabel} (${box.items.length} आइटम • ${_formatKg(boxWeight)} किलो)',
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
                const Divider(height: 16),
                ...box.items.map(
                  (item) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '• ${item.name}',
                          style: const TextStyle(fontSize: 15),
                        ),
                        Text(
                          '${_formatKg(item.kg)} किलो',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => _showAddToBoxDialog(index),
                    icon: const Icon(Icons.add_circle_outline, size: 18),
                    label: const Text('इसी बॉक्स में और सामान जोड़ें'),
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
