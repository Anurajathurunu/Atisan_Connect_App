import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'dart:convert';

import '../constants.dart';
import '../main.dart';
import '../theme/app_theme.dart';

typedef SellerItem = Map<String, dynamic>;

class SellerDashboard extends StatefulWidget {
  final String sellerEmail;
  const SellerDashboard({super.key, required this.sellerEmail});

  @override
  State<SellerDashboard> createState() => _SellerDashboardState();
}

class _SellerDashboardState extends State<SellerDashboard> {
  int _currentTab = 0; // 0: Overview, 1: Crafts, 2: Orders, 3: Studio

  List<SellerItem> sellerProducts = [];
  List<SellerItem> sellerOrders = [];
  bool isLoading = true;
  bool isOrdersLoading = true;
  String totalInventoryValue = 'Rs. 0';
  String _orderFilter = 'All';

  final List<String> _categories = [
    'Pottery',
    'Woodwork',
    'Cane Crafts',
    'Metalwork',
    'Textiles',
  ];

  @override
  void initState() {
    super.initState();
    _refreshAll();
  }

  Future<void> _refreshAll() async {
    await Future.wait([
      _fetchSellerProducts(),
      _fetchSellerOrders(),
    ]);
  }

  void _showSnack(String message, Color bgColor) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontWeight: FontWeight.w500)),
        backgroundColor: bgColor,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget _buildProductImage(String? imageStr, {double? width, double? height}) {
    Widget fallback() => Container(
      width: width,
      height: height,
      color: AppColors.creamBg,
      child: const Center(
        child: Icon(
          Icons.handyman_outlined,
          color: AppColors.textSecondary,
          size: 28,
        ),
      ),
    );

    if (imageStr == null || imageStr.isEmpty) return fallback();

    if (imageStr.startsWith('assets/')) {
      return Image.asset(
        imageStr,
        width: width,
        height: height,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => fallback(),
      );
    }

    if (imageStr.startsWith('data:image')) {
      try {
        final base64Data = imageStr.split(',').last;
        return Image.memory(
          base64Decode(base64Data),
          width: width,
          height: height,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => fallback(),
        );
      } catch (_) {
        return fallback();
      }
    }

    return Image.network(
      imageStr,
      width: width,
      height: height,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => fallback(),
    );
  }

  Future<void> _pickImage(
      ImageSource source,
      TextEditingController imageController,
      StateSetter setSheetState,
      ) async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? pickedFile = await picker.pickImage(
        source: source,
        maxWidth: 600,
        imageQuality: 55,
      );

      if (pickedFile != null) {
        final bytes = await pickedFile.readAsBytes();
        final base64Image = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        setSheetState(() {
          imageController.text = base64Image;
        });
      }
    } catch (e) {
      _showSnack('Failed to pick image: $e', AppColors.danger);
    }
  }

  // ==================== API CALLS ====================

  Future<void> _fetchSellerProducts() async {
    try {
      final response = await http
          .get(
        Uri.parse(
          '${ApiConstants.products}?sellerEmail=${widget.sellerEmail}',
        ),
      )
          .timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        final List data = jsonDecode(response.body);
        double calculatedTotal = 0;
        final List<SellerItem> loadedProducts = [];

        for (final item in data) {
          final double price =
              double.tryParse(item['price']?.toString() ?? '0') ?? 0.0;
          final int stock =
              int.tryParse(item['stock']?.toString() ?? '0') ?? 0;
          calculatedTotal += (price * stock);

          loadedProducts.add({
            'id': item['_id']?.toString() ?? '',
            'title': item['title']?.toString() ?? 'Artisan Craft',
            'category': item['category']?.toString() ?? 'Pottery',
            'description': item['description']?.toString() ?? '',
            'rawPrice': price,
            'price': 'Rs. ${price.toStringAsFixed(0)}',
            'stock': stock.toString(),
            'image': item['image']?.toString() ?? '',
          });
        }

        if (!mounted) return;
        setState(() {
          sellerProducts = loadedProducts;
          totalInventoryValue = 'Rs. ${calculatedTotal.toStringAsFixed(0)}';
          isLoading = false;
        });
      } else {
        if (mounted) setState(() => isLoading = false);
      }
    } catch (_) {
      // Offline preview fallback (auto-replaced when backend is online)
      if (!mounted) return;
      setState(() {
        sellerProducts = [
          {
            'id': 'demo_s1',
            'title': 'Handcrafted Clay Pot',
            'category': 'Pottery',
            'description': 'Traditional Kelaniya clay vessel.',
            'rawPrice': 2450.0,
            'price': 'Rs. 2450',
            'stock': '12',
            'image': 'assets/images/slide1.webp',
          },
          {
            'id': 'demo_s2',
            'title': 'Ambalangoda Raksha Mask',
            'category': 'Woodwork',
            'description': 'Hand-carved Kaduru wood mask.',
            'rawPrice': 6800.0,
            'price': 'Rs. 6800',
            'stock': '4',
            'image': 'assets/images/slide2.webp',
          },
          {
            'id': 'demo_s3',
            'title': 'Woven Cane Gift Basket',
            'category': 'Cane Crafts',
            'description': 'Eco-friendly handwoven cane basket.',
            'rawPrice': 3200.0,
            'price': 'Rs. 3200',
            'stock': '9',
            'image': 'assets/images/slide3.webp',
          },
        ];
        totalInventoryValue = 'Rs. 85,400';
        isLoading = false;
      });
    }
  }

  Future<void> _fetchSellerOrders() async {
    try {
      final response = await http
          .get(
        Uri.parse(
          '${ApiConstants.baseUrl}/orders/seller/${widget.sellerEmail}',
        ),
      )
          .timeout(const Duration(seconds: 3));

      if (response.statusCode == 200) {
        final List data = jsonDecode(response.body);
        final List<SellerItem> tempOrders = [];

        for (final order in data) {
          final product = order['productId'];
          String title = 'Artisan Craft';
          dynamic priceRaw = 0;
          String image = '';

          if (product != null && product is Map) {
            title = product['title'] ?? 'Artisan Craft';
            priceRaw = product['price'] ?? 0;
            image = product['image'] ?? '';
          } else {
            title = order['productTitle'] ?? 'Artisan Craft';
          }

          final int qty = order['quantity'] ?? 1;
          double unitPrice = 0.0;
          if (priceRaw is num) {
            unitPrice = priceRaw.toDouble();
          } else if (priceRaw is String) {
            unitPrice = double.tryParse(priceRaw) ?? 0.0;
          }

          tempOrders.add({
            'id': order['_id']?.toString() ?? '',
            'productTitle': title,
            'image': image,
            'unitPrice': unitPrice,
            'quantity': qty,
            'totalPrice': unitPrice * qty,
            'buyerName': order['buyerDetails']?['fullName'] ??
                order['customerName'] ??
                'Unknown Buyer',
            'buyerPhone':
            order['buyerDetails']?['phoneNumber'] ?? order['phone'] ?? '',
            'deliveryAddress': order['deliveryAddress'] ??
                order['buyerDetails']?['deliveryAddress'] ??
                order['address'] ??
                '',
            'paymentMethod': order['paymentMethod'] ?? 'Cash on Delivery',
            'orderStatus': order['orderStatus'] ?? 'Pending',
            'createdAt': order['createdAt'] ?? '',
          });
        }

        if (!mounted) return;
        setState(() {
          sellerOrders = tempOrders;
          isOrdersLoading = false;
        });
      } else {
        if (mounted) setState(() => isOrdersLoading = false);
      }
    } catch (_) {
      // Offline preview fallback
      if (!mounted) return;
      setState(() {
        sellerOrders = [
          {
            'id': 'ord_demo_1',
            'productTitle': 'Ambalangoda Raksha Mask',
            'image': 'assets/images/slide2.webp',
            'unitPrice': 6800.0,
            'quantity': 1,
            'totalPrice': 6800.0,
            'buyerName': 'Nimal Perera',
            'buyerPhone': '077 452 8891',
            'deliveryAddress': '42 Galle Road, Dehiwala, Colombo',
            'paymentMethod': 'Cash on Delivery',
            'orderStatus': 'Pending',
            'createdAt': '',
          },
          {
            'id': 'ord_demo_2',
            'productTitle': 'Handcrafted Clay Pot',
            'image': 'assets/images/slide1.webp',
            'unitPrice': 2450.0,
            'quantity': 2,
            'totalPrice': 4900.0,
            'buyerName': 'Dilani Silva',
            'buyerPhone': '071 238 1104',
            'deliveryAddress': '18 Peradeniya Rd, Kandy',
            'paymentMethod': 'Online Payment',
            'orderStatus': 'Processed',
            'createdAt': '',
          },
        ];
        isOrdersLoading = false;
      });
    }
  }

  Future<void> _updateOrderStatus(String orderId, String newStatus) async {
    try {
      final response = await http
          .put(
        Uri.parse('${ApiConstants.baseUrl}/orders/status/$orderId'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'status': newStatus}),
      )
          .timeout(const Duration(seconds: 4));

      if (response.statusCode == 200) {
        _showSnack('Order marked as $newStatus!', AppColors.success);
        _fetchSellerOrders();
      } else {
        _showSnack('Failed to update status', AppColors.danger);
      }
    } catch (_) {
      _showSnack('Connection Error: Backend unreachable', AppColors.warning);
    }
  }

  Future<void> _addProductToDatabase(
      String title,
      String price,
      String stock,
      String category,
      String description,
      String image,
      ) async {
    try {
      final double parsedPrice = double.tryParse(price) ?? 0.0;
      final int parsedStock = int.tryParse(stock) ?? 0;

      final response = await http
          .post(
        Uri.parse(ApiConstants.addProduct),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'title': title,
          'price': parsedPrice,
          'stock': parsedStock,
          'category': category,
          'description': description,
          'image': image.isNotEmpty ? image : 'https://picsum.photos/400',
          'sellerEmail': widget.sellerEmail,
        }),
      )
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 201 || response.statusCode == 200) {
        _showSnack('Craft added to your store!', AppColors.success);
        _fetchSellerProducts();
      } else {
        final errorResponse = jsonDecode(response.body);
        _showSnack(
          'Failed: ${errorResponse['error'] ?? 'Unknown error'}',
          AppColors.danger,
        );
      }
    } catch (_) {
      _showSnack('Connection Error: Check backend connection!', AppColors.warning);
    }
  }

  Future<void> _updateProductInDatabase(
      String id,
      String title,
      String price,
      String stock,
      String category,
      String description,
      String image,
      ) async {
    try {
      final double parsedPrice = double.tryParse(price) ?? 0.0;
      final int parsedStock = int.tryParse(stock) ?? 0;

      final response = await http
          .put(
        Uri.parse('${ApiConstants.products}/$id'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'title': title,
          'price': parsedPrice,
          'stock': parsedStock,
          'category': category,
          'description': description,
          'image': image.isNotEmpty ? image : 'https://picsum.photos/400',
        }),
      )
          .timeout(const Duration(seconds: 5));

      if (response.statusCode == 200) {
        _showSnack('Craft updated successfully!', AppColors.success);
        _fetchSellerProducts();
      } else {
        _showSnack('Failed to update craft', AppColors.danger);
      }
    } catch (_) {
      _showSnack('Connection Error!', AppColors.warning);
    }
  }

  Future<void> _deleteProduct(String productId) async {
    try {
      final response = await http
          .delete(Uri.parse('${ApiConstants.products}/$productId'))
          .timeout(const Duration(seconds: 4));
      if (response.statusCode == 200) {
        _showSnack('Craft removed from store', AppColors.success);
        _fetchSellerProducts();
      } else {
        _showSnack('Failed to delete craft', AppColors.danger);
      }
    } catch (_) {
      _showSnack('Connection Error!', AppColors.warning);
    }
  }

  // ==================== COMPUTED METRICS ====================

  int get _pendingOrderCount => sellerOrders
      .where((o) =>
  o['orderStatus'] == 'Pending' || o['orderStatus'] == 'Paid (Card)')
      .length;

  double get _totalOrderRevenue {
    double sum = 0;
    for (final o in sellerOrders) {
      if (o['orderStatus'] != 'Cancelled') {
        sum += (o['totalPrice'] as num? ?? 0).toDouble();
      }
    }
    return sum;
  }

  List<SellerItem> get _filteredOrders {
    if (_orderFilter == 'All') return sellerOrders;
    if (_orderFilter == 'Pending') {
      return sellerOrders
          .where((o) =>
      o['orderStatus'] == 'Pending' ||
          o['orderStatus'] == 'Paid (Card)')
          .toList();
    }
    if (_orderFilter == 'Active') {
      return sellerOrders
          .where((o) =>
      o['orderStatus'] == 'Processed' || o['orderStatus'] == 'Shipped')
          .toList();
    }
    return sellerOrders
        .where((o) =>
    o['orderStatus'] == 'Delivered' || o['orderStatus'] == 'Cancelled')
        .toList();
  }

  // ==================== DIALOGS & BOTTOM SHEETS ====================

  void _confirmLogout() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Sign Out',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: AppColors.espresso,
          ),
        ),
        content: const Text(
          'Are you sure you want to sign out from your Artisan Studio?',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              Navigator.pop(context);
              Navigator.pushAndRemoveUntil(
                context,
                MaterialPageRoute(builder: (context) => const LoginScreen()),
                    (route) => false,
              );
            },
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
  }

  void _showDeleteConfirm(SellerItem item) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Delete Craft?',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: AppColors.espresso,
          ),
        ),
        content: Text(
          'Remove "${item['title']}" permanently from your store?',
          style: const TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              Navigator.pop(context);
              _deleteProduct(item['id']);
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _showProductDetailsSheet(SellerItem product) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: SizedBox(
                      width: 90,
                      height: 90,
                      child: _buildProductImage(
                        product['image'],
                        width: 90,
                        height: 90,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.terracotta.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            product['category'] ?? 'Craft',
                            style: const TextStyle(
                              color: AppColors.terracotta,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          product['title'],
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.espresso,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          product['price'],
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                            color: AppColors.terracotta,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Icon(
                    Icons.inventory_2_outlined,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Available Stock: ${product['stock']} units',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.espresso,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      'Active Listing',
                      style: TextStyle(
                        color: AppColors.success,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              if ((product['description'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(
                  product['description'],
                  style: const TextStyle(
                    fontSize: 13.5,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
              ],
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _showCraftFormSheet(existingProduct: product);
                      },
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Edit Craft'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.espresso,
                        side: const BorderSide(color: AppColors.espresso),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.espresso,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text('Done'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showCraftFormSheet({SellerItem? existingProduct}) {
    final bool isEdit = existingProduct != null;
    final titleController =
    TextEditingController(text: existingProduct?['title'] ?? '');
    final rawPrice = existingProduct != null
        ? existingProduct['price']
        .toString()
        .replaceAll(RegExp(r'[^0-9.]'), '')
        : '';
    final priceController = TextEditingController(text: rawPrice);
    final stockController =
    TextEditingController(text: existingProduct?['stock']?.toString() ?? '');
    final descController =
    TextEditingController(text: existingProduct?['description'] ?? '');
    final imageController =
    TextEditingController(text: existingProduct?['image'] ?? '');
    String selectedCat = existingProduct?['category'] ?? 'Pottery';
    if (!_categories.contains(selectedCat)) selectedCat = _categories.first;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.creamBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (context, setSheetState) {
          final bottomInset = MediaQuery.of(context).viewInsets.bottom;
          return Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, bottomInset + 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: AppColors.border,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isEdit ? 'Edit Craft Listing' : 'Add New Craft',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: AppColors.espresso,
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Photo Preview & Picker
                  if (imageController.text.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: SizedBox(
                          height: 140,
                          width: double.infinity,
                          child: _buildProductImage(imageController.text),
                        ),
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.camera_alt_outlined, size: 18),
                          label: const Text('Camera'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.espresso,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => _pickImage(
                            ImageSource.camera,
                            imageController,
                            setSheetState,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.photo_library_outlined,
                              size: 18),
                          label: const Text('Gallery'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.espresso,
                            side: const BorderSide(color: AppColors.espresso),
                            backgroundColor: AppColors.surface,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: () => _pickImage(
                            ImageSource.gallery,
                            imageController,
                            setSheetState,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: imageController.text.startsWith('data:image')
                        ? null
                        : imageController,
                    onChanged: (val) =>
                        setSheetState(() => imageController.text = val),
                    decoration: InputDecoration(
                      hintText: imageController.text.startsWith('data:image')
                          ? 'Photo captured! (Or paste URL)'
                          : 'Or paste image URL',
                      prefixIcon: const Icon(Icons.link_rounded, size: 20),
                      suffixIcon: IconButton(
                        icon: const Icon(Icons.auto_fix_high_rounded,
                            color: AppColors.terracotta, size: 20),
                        tooltip: 'Sample Photo',
                        onPressed: () {
                          setSheetState(() {
                            imageController.text =
                            'https://picsum.photos/seed/${DateTime.now().millisecondsSinceEpoch}/400/400';
                          });
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Category Chips
                  const Text(
                    'Category',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.espresso,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _categories.map((cat) {
                      final selected = cat == selectedCat;
                      return GestureDetector(
                        onTap: () => setSheetState(() => selectedCat = cat),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppColors.terracotta
                                : AppColors.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: selected
                                  ? AppColors.terracotta
                                  : AppColors.border,
                            ),
                          ),
                          child: Text(
                            cat,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color:
                              selected ? Colors.white : AppColors.espresso,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  TextField(
                    controller: titleController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      hintText: 'Craft Title (e.g. Kelaniya Clay Vase)',
                      prefixIcon: Icon(Icons.title_rounded, size: 20),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: priceController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            hintText: 'Price (Rs.)',
                            prefixIcon: Icon(Icons.payments_outlined, size: 20),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: stockController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            hintText: 'Stock Qty',
                            prefixIcon:
                            Icon(Icons.inventory_2_outlined, size: 20),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: descController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      hintText: 'Short craft story or materials used',
                      prefixIcon: Icon(Icons.description_outlined, size: 20),
                    ),
                  ),
                  const SizedBox(height: 22),

                  SizedBox(
                    height: 52,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.terracotta,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      onPressed: () {
                        if (titleController.text.trim().isEmpty ||
                            priceController.text.trim().isEmpty) {
                          _showSnack(
                            'Please enter craft title and price',
                            AppColors.espresso,
                          );
                          return;
                        }
                        Navigator.pop(sheetCtx);
                        if (isEdit) {
                          _updateProductInDatabase(
                            existingProduct['id'],
                            titleController.text.trim(),
                            priceController.text.trim(),
                            stockController.text.trim(),
                            selectedCat,
                            descController.text.trim(),
                            imageController.text.trim(),
                          );
                        } else {
                          _addProductToDatabase(
                            titleController.text.trim(),
                            priceController.text.trim(),
                            stockController.text.trim(),
                            selectedCat,
                            descController.text.trim(),
                            imageController.text.trim(),
                          );
                        }
                      },
                      child: Text(
                        isEdit ? 'Save Changes' : 'Publish Craft',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ==================== MAIN BUILD ====================

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.creamBg,
        body: IndexedStack(
          index: _currentTab,
          children: [
            _buildOverviewTab(),
            _buildCraftsTab(),
            _buildOrdersTab(),
            _buildStudioProfileTab(),
          ],
        ),
        floatingActionButton: _currentTab == 1
            ? FloatingActionButton.extended(
          onPressed: () => _showCraftFormSheet(),
          backgroundColor: AppColors.terracotta,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add_rounded),
          label: const Text(
            'Add Craft',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        )
            : null,
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            boxShadow: [
              BoxShadow(
                color: AppColors.espresso.withValues(alpha: 0.08),
                blurRadius: 16,
                offset: const Offset(0, -4),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: NavigationBar(
              height: 68,
              backgroundColor: AppColors.surface,
              indicatorColor: AppColors.terracotta.withValues(alpha: 0.14),
              selectedIndex: _currentTab,
              onDestinationSelected: (i) => setState(() => _currentTab = i),
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.dashboard_outlined,
                      color: AppColors.textSecondary),
                  selectedIcon:
                  Icon(Icons.dashboard_rounded, color: AppColors.terracotta),
                  label: 'Overview',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.inventory_2_outlined,
                      color: AppColors.textSecondary),
                  selectedIcon: Icon(Icons.inventory_2_rounded,
                      color: AppColors.terracotta),
                  label: 'Crafts',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: _pendingOrderCount > 0,
                    backgroundColor: AppColors.terracotta,
                    label: Text('$_pendingOrderCount'),
                    child: const Icon(Icons.local_shipping_outlined,
                        color: AppColors.textSecondary),
                  ),
                  selectedIcon: const Icon(Icons.local_shipping_rounded,
                      color: AppColors.terracotta),
                  label: 'Orders',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.storefront_outlined,
                      color: AppColors.textSecondary),
                  selectedIcon:
                  Icon(Icons.storefront_rounded, color: AppColors.terracotta),
                  label: 'Studio',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==================== SHARED ESPRESSO HEADER ====================

  Widget _buildEspressoHeader({
    required String title,
    required String subtitle,
    bool showLogo = false,
  }) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: AppColors.espresso,
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
          child: Row(
            children: [
              if (showLogo) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.asset(
                    'assets/images/logo.webp',
                    width: 36,
                    height: 36,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.terracotta,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.storefront_rounded,
                          color: Colors.white, size: 20),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: 12.5,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              InkWell(
                onTap: _refreshAll,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.refresh_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ==================== TAB 0: OVERVIEW ====================

  Widget _buildOverviewTab() {
    final pendingOrders = sellerOrders
        .where((o) =>
    o['orderStatus'] == 'Pending' || o['orderStatus'] == 'Paid (Card)')
        .toList();

    return Column(
      children: [
        _buildEspressoHeader(
          title: 'Artisan Studio',
          subtitle: widget.sellerEmail,
          showLogo: true,
        ),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.terracotta,
            onRefresh: _refreshAll,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 2x2 KPI Stats Grid
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatCard(
                          'Order Revenue',
                          'Rs. ${_totalOrderRevenue.toStringAsFixed(0)}',
                          Icons.trending_up_rounded,
                          AppColors.success,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatCard(
                          'Pending Orders',
                          '$_pendingOrderCount',
                          Icons.pending_actions_rounded,
                          AppColors.terracotta,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildStatCard(
                          'Active Crafts',
                          '${sellerProducts.length}',
                          Icons.inventory_2_outlined,
                          AppColors.espresso,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _buildStatCard(
                          'Stock Value',
                          totalInventoryValue,
                          Icons.account_balance_wallet_outlined,
                          const Color(0xFF8B5E3C),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  // Quick Action Banner
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: AppColors.espresso,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'List a New Handmade Craft',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Reach buyers islandwide with your latest creation.',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.72),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton(
                          onPressed: () => _showCraftFormSheet(),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.terracotta,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            '+ Add',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Recent Pending Orders Preview
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Orders Needing Action',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.espresso,
                        ),
                      ),
                      TextButton(
                        onPressed: () => setState(() => _currentTab = 2),
                        child: const Text(
                          'View All',
                          style: TextStyle(
                            color: AppColors.terracotta,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (isOrdersLoading)
                    const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(
                          color: AppColors.terracotta,
                        ),
                      ),
                    )
                  else if (pendingOrders.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Column(
                        children: [
                          Icon(Icons.check_circle_outline_rounded,
                              size: 36, color: AppColors.success),
                          SizedBox(height: 8),
                          Text(
                            'All caught up!',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: AppColors.espresso,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'No pending orders waiting right now.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    ...pendingOrders
                        .take(3)
                        .map((order) => _buildOrderCard(order)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatCard(
      String title,
      String value,
      IconData icon,
      Color accent,
      ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: accent, size: 20),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: AppColors.espresso,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  // ==================== TAB 1: MY CRAFTS ====================

  Widget _buildCraftsTab() {
    return Column(
      children: [
        _buildEspressoHeader(
          title: 'My Craft Inventory',
          subtitle: '${sellerProducts.length} handmade products listed',
        ),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.terracotta,
            onRefresh: _fetchSellerProducts,
            child: isLoading
                ? const Center(
              child: CircularProgressIndicator(
                color: AppColors.terracotta,
              ),
            )
                : sellerProducts.isEmpty
                ? ListView(
              children: [
                const SizedBox(height: 100),
                const Icon(Icons.inventory_2_outlined,
                    size: 52, color: AppColors.textSecondary),
                const SizedBox(height: 12),
                const Center(
                  child: Text(
                    'No crafts listed yet',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.espresso,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                const Center(
                  child: Text(
                    'Tap "+ Add Craft" to publish your first handmade item.',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            )
                : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
              itemCount: sellerProducts.length,
              itemBuilder: (context, index) {
                final item = sellerProducts[index];
                final int stockNum =
                    int.tryParse(item['stock'].toString()) ?? 0;

                return GestureDetector(
                  onTap: () => _showProductDetailsSheet(item),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            width: 72,
                            height: 72,
                            child: _buildProductImage(
                              item['image'],
                              width: 72,
                              height: 72,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              Text(
                                item['title'],
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: AppColors.espresso,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item['price'],
                                style: const TextStyle(
                                  color: AppColors.terracotta,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  Container(
                                    padding:
                                    const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: stockNum > 0
                                          ? AppColors.success
                                          .withValues(alpha: 0.12)
                                          : AppColors.danger
                                          .withValues(alpha: 0.12),
                                      borderRadius:
                                      BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      stockNum > 0
                                          ? 'Stock: ${item['stock']}'
                                          : 'Out of Stock',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: stockNum > 0
                                            ? AppColors.success
                                            : AppColors.danger,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Column(
                          children: [
                            IconButton(
                              icon: const Icon(
                                Icons.edit_outlined,
                                color: AppColors.espresso,
                                size: 20,
                              ),
                              onPressed: () => _showCraftFormSheet(
                                existingProduct: item,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                color: AppColors.danger,
                                size: 20,
                              ),
                              onPressed: () =>
                                  _showDeleteConfirm(item),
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
        ),
      ],
    );
  }

  // ==================== TAB 2: INCOMING ORDERS ====================

  Widget _buildOrdersTab() {
    const filters = ['All', 'Pending', 'Active', 'Done'];
    final orders = _filteredOrders;

    return Column(
      children: [
        _buildEspressoHeader(
          title: 'Customer Orders',
          subtitle: '${sellerOrders.length} total orders received',
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 38,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: filters.length,
            itemBuilder: (context, index) {
              final f = filters[index];
              final selected = f == _orderFilter;
              return Padding(
                padding: const EdgeInsets.only(right: 8),
                child: GestureDetector(
                  onTap: () => setState(() => _orderFilter = f),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? AppColors.espresso : AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: selected ? AppColors.espresso : AppColors.border,
                      ),
                    ),
                    child: Text(
                      f,
                      style: TextStyle(
                        color: selected ? Colors.white : AppColors.espresso,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: RefreshIndicator(
            color: AppColors.terracotta,
            onRefresh: _fetchSellerOrders,
            child: isOrdersLoading
                ? const Center(
              child: CircularProgressIndicator(
                color: AppColors.terracotta,
              ),
            )
                : orders.isEmpty
                ? ListView(
              children: const [
                SizedBox(height: 100),
                Icon(Icons.local_shipping_outlined,
                    size: 50, color: AppColors.textSecondary),
                SizedBox(height: 12),
                Center(
                  child: Text(
                    'No orders in this category',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppColors.espresso,
                    ),
                  ),
                ),
              ],
            )
                : ListView.builder(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
              itemCount: orders.length,
              itemBuilder: (context, index) =>
                  _buildOrderCard(orders[index]),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOrderCard(SellerItem order) {
    final String status = order['orderStatus'].toString();

    Color statusColor;
    if (status == 'Cancelled') {
      statusColor = AppColors.danger;
    } else if (status == 'Delivered') {
      statusColor = AppColors.success;
    } else if (status == 'Processed' || status == 'Shipped') {
      statusColor = const Color(0xFF2563EB);
    } else {
      statusColor = AppColors.terracotta;
    }

    // Progressive next status button
    String? nextActionLabel;
    String? nextStatusValue;
    if (status == 'Pending' || status == 'Paid (Card)') {
      nextActionLabel = 'Mark as Processed';
      nextStatusValue = 'Processed';
    } else if (status == 'Processed') {
      nextActionLabel = 'Mark as Shipped';
      nextStatusValue = 'Shipped';
    } else if (status == 'Shipped') {
      nextActionLabel = 'Mark as Delivered';
      nextStatusValue = 'Delivered';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${order['productTitle']} (x${order['quantity']})',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15.5,
                    color: AppColors.espresso,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  status,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 22, color: AppColors.border),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 64,
                  height: 64,
                  child: _buildProductImage(
                    order['image'],
                    width: 64,
                    height: 64,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total: Rs. ${(order['totalPrice'] as num).toStringAsFixed(2)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                        color: AppColors.terracotta,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Payment: ${order['paymentMethod']}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.person_outline,
                            size: 15, color: AppColors.espresso),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            order['buyerName'],
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.espresso,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (order['buyerPhone'].toString().isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          const Icon(Icons.phone_outlined,
                              size: 15, color: AppColors.textSecondary),
                          const SizedBox(width: 5),
                          Text(
                            order['buyerPhone'],
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (order['deliveryAddress'].toString().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.creamBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.location_on_outlined,
                      size: 16, color: AppColors.terracotta),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      order['deliveryAddress'],
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.espresso,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (nextActionLabel != null && nextStatusValue != null) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              height: 44,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.terracotta,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () =>
                    _updateOrderStatus(order['id'], nextStatusValue!),
                icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                label: Text(
                  nextActionLabel,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ==================== TAB 3: STUDIO PROFILE ====================

  Widget _buildStudioProfileTab() {
    return Column(
      children: [
        _buildEspressoHeader(
          title: 'My Artisan Studio',
          subtitle: widget.sellerEmail,
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 28,
                      backgroundColor:
                      AppColors.terracotta.withValues(alpha: 0.15),
                      child: const Icon(
                        Icons.storefront_rounded,
                        color: AppColors.terracotta,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Text(
                                'Verified Artisan',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.espresso,
                                ),
                              ),
                              SizedBox(width: 5),
                              Icon(Icons.verified_rounded,
                                  size: 16, color: AppColors.success),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.sellerEmail,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              _buildStudioTile(
                icon: Icons.add_box_outlined,
                title: 'Add a New Craft',
                subtitle: 'Upload photos and set stock availability',
                onTap: () => _showCraftFormSheet(),
              ),
              _buildStudioTile(
                icon: Icons.inventory_2_outlined,
                title: 'Manage Inventory',
                subtitle: '${sellerProducts.length} active craft listings',
                onTap: () => setState(() => _currentTab = 1),
              ),
              _buildStudioTile(
                icon: Icons.local_shipping_outlined,
                title: 'Incoming Orders',
                subtitle: '$_pendingOrderCount pending orders to fulfill',
                onTap: () => setState(() => _currentTab = 2),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: _confirmLogout,
                  icon: const Icon(Icons.logout_rounded, size: 20),
                  label: const Text(
                    'Sign Out',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.danger,
                    side: const BorderSide(color: AppColors.danger, width: 1.4),
                    backgroundColor: AppColors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStudioTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      ),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.creamBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.espresso, size: 20),
        ),
        title: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14.5,
            color: AppColors.espresso,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}