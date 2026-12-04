import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _lastFatalError = '';

void main() {
  runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();

    FlutterError.onError = (FlutterErrorDetails details) {
      _lastFatalError = details.exceptionAsString();
      debugPrint('FlutterError: ${details.exceptionAsString()}');
    };

    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: "AlzaSyDummyKeyForViziawork",
          appId: "1:23456789:android:abcdef",
          messagingSenderId: "123456789",
          projectId: "viziawork",
          databaseURL: "https://viziawork-default-rtdb.firebaseio.com/",
        ),
      );
    } catch (e) {
      debugPrint("Firebase init warning: $e");
    }

    runApp(const ViziagMartApp());
  }, (error, stackTrace) {
    _lastFatalError = error.toString();
    debugPrint('Uncaught Zone Error: $error');
  });
}

class ViziagDatabase {
  static String firebaseRestUrl = "https://viziawork-default-rtdb.firebaseio.com";
}

class ViziagMartApp extends StatelessWidget {
  const ViziagMartApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Viziag Mart',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF4F6F8),
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
      ),
      builder: (context, child) {
        ErrorWidget.builder = (FlutterErrorDetails errorDetails) {
          return SafeArea(
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.error_outline, color: Colors.red, size: 44),
                  const SizedBox(height: 10),
                  const Text(
                    'स्क्रीन में एरर आया (ऐप क्रैश नहीं हुआ):',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    errorDetails.exceptionAsString(),
                    style: const TextStyle(color: Colors.red, fontSize: 12),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        };
        return child ?? const SizedBox.shrink();
      },
      home: const MainHubScreen(),
    );
  }
}

class MainHubScreen extends StatefulWidget {
  const MainHubScreen({super.key});

  @override
  State<MainHubScreen> createState() => _MainHubScreenState();
}

class _MainHubScreenState extends State<MainHubScreen> {
  int _selectedTabIndex = 0;

  void _showErrorSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('⚠️ एरर: $msg'),
        backgroundColor: Colors.red.shade700,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> tabScreens = [
      CustomerMarketplaceView(
        key: ValueKey('market_$_selectedTabIndex'),
        onError: _showErrorSnack,
      ),
      VendorDashboardPortalView(onError: _showErrorSnack),
    ];

    return Scaffold(
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(65),
        child: AppBar(
          backgroundColor: Colors.white,
          elevation: 1,
          title: const Row(
            children: [
              Icon(Icons.campaign, color: Colors.green, size: 28),
              SizedBox(width: 8),
              Text(
                'VIZIAG MART',
                style: TextStyle(
                  color: Colors.black87,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'एरर लॉग देखें',
              icon: const Icon(Icons.bug_report, color: Colors.orange),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: const Text('आखिरी एरर लॉग'),
                    content: Text(
                      _lastFatalError.isEmpty
                          ? 'अभी तक कोई अनहैंडल्ड एरर दर्ज नहीं हुआ है।'
                          : _lastFatalError,
                      style: const TextStyle(fontSize: 12),
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(c),
                        child: const Text('बंद करें'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
      body: tabScreens[_selectedTabIndex],
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedTabIndex,
        selectedItemColor: Colors.green.shade700,
        unselectedItemColor: Colors.grey,
        backgroundColor: Colors.white,
        onTap: (i) {
          try {
            setState(() => _selectedTabIndex = i);
          } catch (e) {
            _showErrorSnack('टैब बदलने में एरर: $e');
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.storefront_outlined),
            activeIcon: Icon(Icons.storefront),
            label: 'लाइव मार्केट (ग्राहक)',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.add_alert_outlined),
            activeIcon: Icon(Icons.add_alert),
            label: 'नोटिफिकेशन डालें (वेंडर)',
          ),
        ],
      ),
    );
  }
}

Widget _buildSafeBase64Image(
  String? base64Str, {
  double? width,
  double? height,
  BoxFit fit = BoxFit.cover,
  Widget? fallback,
}) {
  if (base64Str == null || base64Str.trim().isEmpty) {
    return fallback ?? const SizedBox.shrink();
  }
  try {
    final String cleanStr = base64Str.contains(',')
        ? base64Str.split(',').last.trim()
        : base64Str.trim();
    final Uint8List bytes = base64Decode(cleanStr);
    if (bytes.isEmpty) {
      return fallback ?? const SizedBox.shrink();
    }
    return Image.memory(
      bytes,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (context, error, stackTrace) =>
          fallback ??
          Container(
            width: width,
            height: height ?? 100,
            color: Colors.grey.shade200,
            alignment: Alignment.center,
            child: Text(
              'इमेज एरर: $error',
              style: const TextStyle(fontSize: 10, color: Colors.red),
              textAlign: TextAlign.center,
            ),
          ),
    );
  } catch (e) {
    return fallback ??
        Container(
          width: width,
          height: height ?? 100,
          color: Colors.grey.shade200,
          alignment: Alignment.center,
          child: Text(
            'Base64 एरर: $e',
            style: const TextStyle(fontSize: 10, color: Colors.red),
            textAlign: TextAlign.center,
          ),
        );
  }
}

// =============================================================
// 1️⃣ ग्राहक डैशबोर्ड
// =============================================================
class CustomerMarketplaceView extends StatefulWidget {
  final void Function(String message) onError;
  const CustomerMarketplaceView({super.key, required this.onError});

  @override
  State<CustomerMarketplaceView> createState() => _CustomerMarketplaceViewState();
}

class _CustomerMarketplaceViewState extends State<CustomerMarketplaceView> {
  List> _liveBroadcasts = [];
  List> _filteredBroadcasts = [];
  bool _isLoading = true;
  String _errorMessage = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fetchLiveBroadcasts();
    _searchController.addListener(_filterSearch);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchLiveBroadcasts() async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = '';
      });
    }
    try {
      final res = await http
          .get(Uri.parse('${ViziagDatabase.firebaseRestUrl}/live_broadcasts.json'))
          .timeout(const Duration(seconds: 15));

      if (res.statusCode < 200 || res.statusCode >= 300) {
        throw Exception('HTTP ${res.statusCode}: ${res.body}');
      }

      final List> loadedList = [];
      if (res.body != 'null' && res.body.trim().isNotEmpty) {
        final decoded = json.decode(res.body);
        final int currentTime = DateTime.now().millisecondsSinceEpoch;

        if (decoded is Map) {
          decoded.forEach((key, val) {
            if (val is Map) {
              final mapVal = Map<String, dynamic>.from(val);
              mapVal['id'] = key.toString();

              final rawTs = mapVal['timestamp'];
              final int postTime = rawTs is int
                  ? rawTs
                  : int.tryParse('$rawTs') ?? currentTime;
              final int expiryLimit = postTime + (24 * 60 * 60 * 1000);

              if (currentTime < expiryLimit) {
                loadedList.add(mapVal);
              }
            }
          });
        }
      }

      if (mounted) {
        setState(() {
          _liveBroadcasts = loadedList.reversed.toList();
          _filteredBroadcasts = List.from(_liveBroadcasts);
        });
      }
    } catch (e) {
      final errText = e.toString();
      _lastFatalError = errText;
      if (mounted) {
        setState(() => _errorMessage = errText);
      }
      widget.onError(errText);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _filterSearch() {
    try {
      final String query = _searchController.text.toLowerCase().trim();
      setState(() {
        if (query.isEmpty) {
          _filteredBroadcasts = List.from(_liveBroadcasts);
        } else {
          _filteredBroadcasts = _liveBroadcasts.where((item) {
            final String itemName = (item['itemName'] ?? '').toString().toLowerCase();
            final String shopName = (item['shopName'] ?? '').toString().toLowerCase();
            final String ownerName = (item['ownerName'] ?? '').toString().toLowerCase();
            final String location = (item['location'] ?? '').toString().toLowerCase();
            return itemName.contains(query) ||
                shopName.contains(query) ||
                ownerName.contains(query) ||
                location.contains(query);
          }).toList();
        }
      });
    } catch (e) {
      widget.onError('सर्च फ़िल्टर एरर: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _fetchLiveBroadcasts,
      child: ListView(
        padding: const EdgeInsets.all(12),
        children: [
          TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: 'समान, दुकान या मालिक का नाम खोजें...',
              prefixIcon: const Icon(Icons.search, color: Colors.green),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.green.shade700,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Row(
              children: [
                Icon(Icons.notifications_active, color: Colors.white, size: 26),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '⚡ आसपास की दुकानों के लाइव अपडेट देखें और सीधा कॉल करें!',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_errorMessage.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.red.shade300),
              ),
              child: Text(
                '⚠️ डेटा लोड एरर: $_errorMessage',
                style: TextStyle(color: Colors.red.shade900, fontSize: 12),
              ),
            ),
          ],
          const SizedBox(height: 15),
          if (_isLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: CircularProgressIndicator(),
              ),
            )
          else if (_filteredBroadcasts.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(40),
                child: Text(
                  'कोई लाइव नोटिफिकेशन नहीं मिला।',
                  style: TextStyle(color: Colors.grey),
                ),
              ),
            )
          else
            ..._filteredBroadcasts.map((item) {
              final String serviceMode =
                  (item['serviceMode'] ?? 'होम डिलीवरी + पिकअप').toString();
              final String? imageBase64 = item['imageBase64']?.toString();
              final String? shopLogoBase64 = item['shopLogoBase64']?.toString();
              final String phoneStr = (item['phone'] ?? 'नंबर').toString();

              return Card(
                margin: const EdgeInsets.only(bottom: 15),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (imageBase64 != null && imageBase64.isNotEmpty)
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                        child: _buildSafeBase64Image(
                          imageBase64,
                          height: 190,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              _buildSafeBase64Image(
                                shopLogoBase64,
                                width: 40,
                                height: 40,
                                fit: BoxFit.cover,
                                fallback: CircleAvatar(
                                  backgroundColor: Colors.green.shade100,
                                  radius: 20,
                                  child: const Icon(Icons.store, color: Colors.green, size: 22),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      (item['shopName'] ?? 'दुकानदार').toString(),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16,
                                      ),
                                    ),
                                    Text(
                                      'मालिक: ${item['ownerName'] ?? "व्यापारी"}',
                                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade50,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  '⏰ ${item['validTill'] ?? "आज ही"}',
                                  style: TextStyle(
                                    color: Colors.red.shade700,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 15),
                          Text(
                            (item['itemName'] ?? '').toString(),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'कीमत / रेट: ₹${item['rate'] ?? ''}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              color: Colors.green,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.blue.shade200),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  serviceMode.contains('होम डिलीवरी')
                                      ? Icons.local_shipping
                                      : Icons.storefront,
                                  size: 14,
                                  color: Colors.blue.shade800,
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  serviceMode,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.blue.shade900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(Icons.location_on, size: 14, color: Colors.grey),
                              const SizedBox(width: 4),
                              Text(
                                (item['location'] ?? 'Faridabad').toString(),
                                style: const TextStyle(fontSize: 11, color: Colors.grey),
                              ),
                            ],
                          ),
                          const Divider(height: 20),
                          SizedBox(
                            width: double.infinity,
                            height: 45,
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green.shade700,
                                foregroundColor: Colors.white,
                              ),
                              onPressed: () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('📞 कॉल मिलाया जा रहा है: $phoneStr'),
                                    backgroundColor: Colors.green,
                                  ),
                                );
                              },
                              icon: const Icon(Icons.call),
                              label: Text(
                                'दुकान पर सीधे कॉल करें ($phoneStr)',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

// =============================================================
// 2️⃣ वेंडर डैशबोर्ड
// =============================================================
class VendorDashboardPortalView extends StatefulWidget {
  final void Function(String message) onError;
  const VendorDashboardPortalView({super.key, required this.onError});

  @override
  State<VendorDashboardPortalView> createState() => _VendorDashboardPortalViewState();
}

class _VendorDashboardPortalViewState extends State<VendorDashboardPortalView> {
  bool _isProfileSetup = false;

  final shopNameCtrl = TextEditingController();
  final ownerNameCtrl = TextEditingController();
  final shopPhoneCtrl = TextEditingController();
  String _savedShopLogo = '';

  final itemNameCtrl = TextEditingController();
  final rateCtrl = TextEditingController();
  final locationCtrl = TextEditingController();
  final validTimeCtrl = TextEditingController();

  String _imageBase64 = '';
  String _videoBase64 = '';
  bool _isImageSelected = false;
  bool _isVideoSelected = false;

  String _selectedServiceMode = 'होम डिलीवरी + दुकान से पिकअप दोनों उपलब्ध';
  final List<String> _serviceOptions = [
    'होम डिलीवरी + दुकान से पिकअप दोनों उपलब्ध',
    'केवल दुकान से पिकअप (Self Pickup Only)',
    'केवल होम डिलीवरी (Home Delivery Only)'
  ];

  int _vendorWalletBalance = 500;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadVendorProfile();
  }

  @override
  void dispose() {
    shopNameCtrl.dispose();
    ownerNameCtrl.dispose();
    shopPhoneCtrl.dispose();
    itemNameCtrl.dispose();
    rateCtrl.dispose();
    locationCtrl.dispose();
    validTimeCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadVendorProfile() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? sName = prefs.getString('shop_name');
      if (sName != null && sName.isNotEmpty && mounted) {
        setState(() {
          shopNameCtrl.text = sName;
          ownerNameCtrl.text = prefs.getString('owner_name') ?? '';
          shopPhoneCtrl.text = prefs.getString('shop_phone') ?? '';
          _savedShopLogo = prefs.getString('shop_logo') ?? '';
          _vendorWalletBalance = prefs.getInt('vendor_wallet') ?? 500;
          _isProfileSetup = true;
        });
      }
    } catch (e) {
      widget.onError('प्रोफाइल लोड एरर: $e');
    }
  }

  Future<void> _saveWalletBalance() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('vendor_wallet', _vendorWalletBalance);
    } catch (e) {
      widget.onError('वॉलेट सेव एरर: $e');
    }
  }

  Future<void> _saveVendorProfile() async {
    if (shopNameCtrl.text.trim().isEmpty || shopPhoneCtrl.text.trim().length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('⚠️ कृपया दुकान का नाम और सही मोबाइल नंबर भरें!'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('shop_name', shopNameCtrl.text.trim());
      await prefs.setString('owner_name', ownerNameCtrl.text.trim());
      await prefs.setString('shop_phone', shopPhoneCtrl.text.trim());
      await prefs.setString('shop_logo', _savedShopLogo);
      await prefs.setInt('vendor_wallet', _vendorWalletBalance);

      if (!mounted) return;
      setState(() {
        _isProfileSetup = true;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('✅ दुकान की प्रोफाइल हमेशा के लिए सेव हो गई!')),
      );
    } catch (e) {
      widget.onError('प्रोफाइल सेव एरर: $e');
    }
  }

  void _editProfile() {
    setState(() {
      _isProfileSetup = false;
    });
  }

  Future<void> _pickShopLogo() async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: ImageSource.gallery, imageQuality: 30);
      if (pickedFile != null) {
        final Uint8List bytes = await pickedFile.readAsBytes();
        if (!mounted) return;
        setState(() {
          _savedShopLogo = base64Encode(bytes);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ लोगो चुन लिया गया!')),
        );
      }
    } catch (e) {
      widget.onError('लोगो चुनने में एरर: $e');
    }
  }

  Future<void> _pickImageFromGallery() async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickImage(source: ImageSource.gallery, imageQuality: 40);
      if (pickedFile != null) {
        final Uint8List bytes = await pickedFile.readAsBytes();
        if (!mounted) return;
        setState(() {
          _imageBase64 = base64Encode(bytes);
          _isImageSelected = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ सामान की फोटो चुन ली गई!')),
        );
      }
    } catch (e) {
      widget.onError('फोटो चुनने में एरर: $e');
    }
  }

  Future<void> _pickVideoFromGallery() async {
    try {
      final picker = ImagePicker();
      final pickedFile = await picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(seconds: 10),
      );
      if (pickedFile != null) {
        final Uint8List bytes = await pickedFile.readAsBytes();
        if (!mounted) return;
        setState(() {
          _videoBase64 = base64Encode(bytes);
          _isVideoSelected = true;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('✅ 10s वीडियो चुन लिया गया!')),
        );
      }
    } catch (e) {
      widget.onError('वीडियो चुनने में एरर: $e');
    }
  }

  Future<void> _sendLiveNotificationBroadcast() async {
    if (itemNameCtrl.text.trim().isEmpty || rateCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('⚠️ कृपया सामान का नाम और रेट भरें!'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (_vendorWalletBalance < 100) {
      showDialog(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('⚠️ वॉलेट बैलेंस कम है'),
          content: const Text(
            'लाइव नोटिफिकेशन पोस्ट करने के लिए कम से कम ₹100 का बैलेंस चाहिए।',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('ठीक है')),
          ],
        ),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final int updatedBalance = _vendorWalletBalance - 100;

      final broadcastData = {
        'shopName': shopNameCtrl.text.trim(),
        'ownerName': ownerNameCtrl.text.trim().isEmpty ? 'व्यापारी' : ownerNameCtrl.text.trim(),
        'phone': shopPhoneCtrl.text.trim(),
        'shopLogoBase64': _savedShopLogo,
        'itemName': itemNameCtrl.text.trim(),
        'rate': rateCtrl.text.trim(),
        'location': locationCtrl.text.trim().isEmpty ? 'Faridabad Market' : locationCtrl.text.trim(),
        'validTill': validTimeCtrl.text.trim().isEmpty ? 'आज शाम तक' : validTimeCtrl.text.trim(),
        'serviceMode': _selectedServiceMode,
        'imageBase64': _imageBase64,
        'videoBase64': _videoBase64,
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };

      final response = await http
          .post(
            Uri.parse('${ViziagDatabase.firebaseRestUrl}/live_broadcasts.json'),
            body: json.encode(broadcastData),
          )
          .timeout(const Duration(seconds: 15));

      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw Exception('HTTP ${response.statusCode}: ${response.body}');
      }

      if (mounted) {
        setState(() {
          _vendorWalletBalance = updatedBalance;
        });
        await _saveWalletBalance();

        itemNameCtrl.clear();
        rateCtrl.clear();
        validTimeCtrl.clear();
        if (!mounted) return;
        setState(() {
          _imageBase64 = '';
          _videoBase64 = '';
          _isImageSelected = false;
          _isVideoSelected = false;
        });

        showDialog(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('🚀 नोटिफिकेशन लाइव भेज दिया गया!'),
            content: Text(
              'आपकी दुकान से पोस्ट लाइव हो गई है।\n\nबचा वॉलेट बैलेंस: ₹$_vendorWalletBalance',
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c), child: const Text('शानदार!')),
            ],
          ),
        );
      }
    } catch (e) {
      final errText = e.toString();
      _lastFatalError = errText;
      widget.onError('पोस्ट भेजने में एरर: $errText');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isProfileSetup) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SizedBox(height: 20),
          const Center(
            child: Icon(Icons.store_mall_directory, size: 70, color: Colors.green),
          ),
          const SizedBox(height: 10),
          const Text(
            '🏪 अपनी दुकान की परमानेंट प्रोफाइल बनाएं',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 5),
          const Text(
            'यह जानकारी सिर्फ एक बार भरनी है, फिर हमेशा सेव रहेगी।',
            style: TextStyle(fontSize: 12, color: Colors.grey),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 25),
          TextField(
            controller: shopNameCtrl,
            decoration: const InputDecoration(
              labelText: 'दुकान का नाम (Shop Name)',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.store),
            ),
          ),
          const SizedBox(height: 15),
          TextField(
            controller: ownerNameCtrl,
            decoration: const InputDecoration(
              labelText: 'मालिक का नाम (Owner Name)',
              border: OutlineInputBorder(),
              prefixIcon: Icon(Icons.person),
            ),
          ),
          const SizedBox(height: 15),
          TextField(
            controller: shopPhoneCtrl,
            keyboardType: TextInputType.phone,
            maxLength: 10,
            decoration: const InputDecoration(
              labelText: 'मोबाइल नंबर (Calling Number)',
              border: OutlineInputBorder(),
              counterText: '',
              prefixIcon: Icon(Icons.phone),
            ),
          ),
          const SizedBox(height: 15),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: _savedShopLogo.isNotEmpty ? Colors.green : Colors.black87,
              side: BorderSide(
                color: _savedShopLogo.isNotEmpty ? Colors.green : Colors.grey,
              ),
              padding: const EdgeInsets.symmetric(vertical: 12),
            ),
            onPressed: _pickShopLogo,
            icon: const Icon(Icons.add_a_photo, size: 18),
            label: Text(
              _savedShopLogo.isNotEmpty
                  ? '✅ दुकान का लोगो/फोटो सेट हो गया'
                  : 'दुकान का लोगो/प्रोफाइल फोटो लगाएं',
              style: const TextStyle(fontSize: 12),
            ),
          ),
          const SizedBox(height: 25),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade700,
                foregroundColor: Colors.white,
              ),
              onPressed: _saveVendorProfile,
              child: const Text(
                'प्रोफाइल सेव करें और आगे बढ़ें ➔',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.green.shade800, Colors.green.shade600],
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'वेंडर वॉलेट बैलेंस',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '₹$_vendorWalletBalance',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '🏪 ${shopNameCtrl.text}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.amber,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                    ),
                    onPressed: () async {
                      setState(() => _vendorWalletBalance += 500);
                      await _saveWalletBalance();
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('💳 ₹500 का रीचार्ज सफल!'),
                          backgroundColor: Colors.green,
                        ),
                      );
                    },
                    icon: const Icon(Icons.add_card, size: 14),
                    label: const Text(
                      'रीचार्ज (+₹500)',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap: _editProfile,
                    child: const Text(
                      '✏️ प्रोफाइल बदलें',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Card(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.send_to_mobile, color: Colors.green),
                    const SizedBox(width: 8),
                    const Text(
                      'नया नोटिफिकेशन पोस्ट करें',
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'शुल्क: ₹100 / पोस्ट',
                        style: TextStyle(
                          color: Colors.red.shade700,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 20),
                TextField(
                  controller: itemNameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'सामान / स्टॉक का नाम (उदा: 5G मोबाइल / मीठा शरीफा)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: rateCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'रेट / कीमत',
                          border: OutlineInputBorder(),
                          isDense: true,
                          prefixText: '₹ ',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: validTimeCtrl,
                        decoration: const InputDecoration(
                          labelText: 'ऑफर कब तक है?',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: locationCtrl,
                  decoration: const InputDecoration(
                    labelText: 'दुकान का पता / लोकेशन',
                    border: OutlineInputBorder(),
                    isDense: true,
                    prefixIcon: Icon(Icons.my_location),
                  ),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _selectedServiceMode,
                  decoration: const InputDecoration(
                    labelText: 'डिलीवरी / पिकअप सुविधा',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: _serviceOptions.map((String opt) {
                    return DropdownMenuItem<String>(
                      value: opt,
                      child: Text(opt, style: const TextStyle(fontSize: 11)),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _selectedServiceMode = val);
                  },
                ),
                const SizedBox(height: 15),
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              _isImageSelected ? Colors.green.shade100 : Colors.grey.shade200,
                          foregroundColor: Colors.black87,
                        ),
                        onPressed: _pickImageFromGallery,
                        icon: const Icon(Icons.photo_library, size: 16),
                        label: Text(
                          _isImageSelected ? '✅ फोटो चुन ली' : 'गैलरी से फोटो चुनें',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              _isVideoSelected ? Colors.amber.shade100 : Colors.grey.shade200,
                          foregroundColor: Colors.black87,
                        ),
                        onPressed: _pickVideoFromGallery,
                        icon: const Icon(Icons.videocam, size: 16),
                        label: Text(
                          _isVideoSelected ? '✅ वीडियो चुन लिया' : '10s वीडियो चुनें',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _isLoading ? null : _sendLiveNotificationBroadcast,
                    icon: const Icon(Icons.notifications_active),
                    label: _isLoading
                        ? const CircularProgressIndicator(color: Colors.white)
                        : const Text(
                            '₹100 काटें और लाइव पोस्ट करें 🚀',
                            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
