import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

import '../constants.dart';
import '../main.dart';
import '../theme/app_theme.dart';

typedef CraftItem = Map<String, dynamic>;

// 🖼 Universal Image Builder (Supports Base64, Web URLs & Clean Fallback)
Widget buildCraftImage(
    String? imageStr, {
      double? width,
      double? height,
      BoxFit fit = BoxFit.cover,
    }) {
  Widget fallback() => Container(
    width: width,
    height: height,
    color: AppColors.creamBg,
    child: const Center(
      child: Icon(
        Icons.handyman_outlined,
        color: AppColors.textSecondary,
        size: 32,
      ),
    ),
  );

  if (imageStr == null || imageStr.isEmpty) return fallback();

  if (imageStr.startsWith('data:image')) {
    try {
      final base64Data = imageStr.split(',').last;
      return Image.memory(
        base64Decode(base64Data),
        width: width,
        height: height,
        fit: fit,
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
    fit: fit,
    errorBuilder: (context, error, stackTrace) => fallback(),
  );
}

// ==================== BUYER DASHBOARD ====================
class BuyerDashboard extends StatefulWidget {
  final String buyerEmail;
  const BuyerDashboard({super.key, required this.buyerEmail});

  @override
  State<BuyerDashboard> createState() => _BuyerDashboardState();
}

class _BuyerDashboardState extends State<BuyerDashboard> {
  int _currentTab = 0; // 0: Explore, 1: Saved, 2: Orders, 3: Profile

  List<CraftItem> products = [];
  List<CraftItem> cartItems = [];
  final Set<String> _savedIds = {};

  bool isLoading = true;
  String searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  final List<String> categories = [
    'All',
    'Pottery',
    'Woodwork',
    'Cane Crafts',
    'Metalwork',
    'Textiles',
  ];
  String selectedCategory = 'All';

  @override
  void initState() {
    super.initState();
    _fetchProducts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  double _parsePrice(dynamic raw) {
    if (raw is num) return raw.toDouble();
    if (raw is String) return double.tryParse(raw) ?? 0.0;
    return 0.0;
  }

  Future<void> _fetchProducts() async {
    try {
      final response = await http.get(Uri.parse(ApiConstants.products));
      if (response.statusCode == 200) {
        final List<dynamic> data = jsonDecode(response.body);
        if (!mounted) return;
        setState(() {
          products = data.map<CraftItem>((item) {
            final double priceVal = _parsePrice(item['price']);
            return {
              'id': item['_id']?.toString() ?? '',
              'title': item['title']?.toString() ?? 'Artisan Craft',
              'description': item['description']?.toString() ??
                  'Authentic Sri Lankan handmade craft created with traditional techniques and natural materials.',
              'price': priceVal,
              'priceString': 'Rs. ${priceVal.toStringAsFixed(0)}',
              'category': item['category']?.toString() ?? 'General',
              'sellerEmail': item['sellerEmail']?.toString() ?? '',
              'image': item['image']?.toString() ?? '',
            };
          }).toList();
          isLoading = false;
        });
      } else {
        if (mounted) setState(() => isLoading = false);
      }
    } catch (_) {
      if (mounted) setState(() => isLoading = false);
    }
  }

  // Working Search + Category Filter
  List<CraftItem> get filteredProducts {
    return products.where((p) {
      final matchesSearch = searchQuery.isEmpty ||
          p['title']
              .toString()
              .toLowerCase()
              .contains(searchQuery.toLowerCase()) ||
          p['category']
              .toString()
              .toLowerCase()
              .contains(searchQuery.toLowerCase());

      final matchesCategory = selectedCategory == 'All' ||
          p['category'].toString().toLowerCase() ==
              selectedCategory.toLowerCase();

      return matchesSearch && matchesCategory;
    }).toList();
  }

  List<CraftItem> get savedProducts {
    return products.where((p) => _savedIds.contains(p['id'])).toList();
  }

  int get totalCartCount {
    int total = 0;
    for (final item in cartItems) {
      total += (item['quantity'] as int? ?? 1);
    }
    return total;
  }

  void _addToCart(CraftItem product, {int qty = 1}) {
    setState(() {
      final idx = cartItems.indexWhere((item) => item['id'] == product['id']);
      if (idx != -1) {
        cartItems[idx]['quantity'] = (cartItems[idx]['quantity'] as int) + qty;
      } else {
        cartItems.add({...product, 'quantity': qty});
      }
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${product['title']} added to bag'),
        backgroundColor: AppColors.espresso,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  void _toggleSaved(String productId) {
    setState(() {
      if (_savedIds.contains(productId)) {
        _savedIds.remove(productId);
      } else {
        _savedIds.add(productId);
      }
    });
  }

  void _openCart() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CartScreen(
          cartItems: cartItems,
          buyerEmail: widget.buyerEmail,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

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
          'Are you sure you want to log out from Artisan Connect?',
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

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.creamBg,
        body: IndexedStack(
          index: _currentTab,
          children: [
            _buildExploreTab(),
            _buildSavedTab(),
            BuyerOrdersScreen(
              buyerEmail: widget.buyerEmail,
              isEmbeddedTab: true,
            ),
            _buildProfileTab(),
          ],
        ),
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
              onDestinationSelected: (index) =>
                  setState(() => _currentTab = index),
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.explore_outlined,
                      color: AppColors.textSecondary),
                  selectedIcon: Icon(Icons.explore, color: AppColors.terracotta),
                  label: 'Explore',
                ),
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: _savedIds.isNotEmpty,
                    backgroundColor: AppColors.terracotta,
                    label: Text('${_savedIds.length}'),
                    child: const Icon(Icons.favorite_border_rounded,
                        color: AppColors.textSecondary),
                  ),
                  selectedIcon: const Icon(Icons.favorite_rounded,
                      color: AppColors.terracotta),
                  label: 'Saved',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.receipt_long_outlined,
                      color: AppColors.textSecondary),
                  selectedIcon:
                  Icon(Icons.receipt_long, color: AppColors.terracotta),
                  label: 'Orders',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.person_outline_rounded,
                      color: AppColors.textSecondary),
                  selectedIcon:
                  Icon(Icons.person_rounded, color: AppColors.terracotta),
                  label: 'Profile',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ==================== TAB 0: EXPLORE ====================
  Widget _buildExploreTab() {
    return Column(
      children: [
        // Top Espresso Header + Search Bar
        Container(
          color: AppColors.espresso,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Image.asset(
                              'assets/images/logo.webp',
                              width: 34,
                              height: 34,
                              fit: BoxFit.cover,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Artisan Connect',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 17,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              Text(
                                'Authentic Sri Lankan Crafts',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.65),
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),

                      // Cart Button with Badge
                      InkWell(
                        onTap: _openCart,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                          child: Badge(
                            isLabelVisible: totalCartCount > 0,
                            backgroundColor: AppColors.terracotta,
                            label: Text(
                              '$totalCartCount',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            child: const Icon(
                              Icons.shopping_bag_outlined,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Search Bar
                  TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => searchQuery = value),
                    style: const TextStyle(
                      color: AppColors.espresso,
                      fontSize: 14,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search pottery, masks, handloom...',
                      hintStyle: TextStyle(
                        color: AppColors.textSecondary.withValues(alpha: 0.7),
                        fontSize: 14,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        color: AppColors.terracotta,
                      ),
                      suffixIcon: searchQuery.isNotEmpty
                          ? IconButton(
                        icon: const Icon(Icons.close_rounded,
                            size: 18, color: AppColors.textSecondary),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => searchQuery = '');
                        },
                      )
                          : null,
                      filled: true,
                      fillColor: AppColors.surface,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Body Content with Pull-to-Refresh
        Expanded(
          child: RefreshIndicator(
            color: AppColors.terracotta,
            onRefresh: _fetchProducts,
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Category Chips
                  SizedBox(
                    height: 40,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: categories.length,
                      itemBuilder: (context, index) {
                        final cat = categories[index];
                        final isSelected = cat == selectedCategory;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: GestureDetector(
                            onTap: () => setState(() => selectedCategory = cat),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 9,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.espresso
                                    : AppColors.surface,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.espresso
                                      : AppColors.border,
                                ),
                              ),
                              child: Text(
                                cat,
                                style: TextStyle(
                                  color: isSelected
                                      ? Colors.white
                                      : AppColors.espresso,
                                  fontWeight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Section Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        selectedCategory == 'All'
                            ? 'Featured Crafts'
                            : selectedCategory,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: AppColors.espresso,
                        ),
                      ),
                      Text(
                        '${filteredProducts.length} items',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Grid or Empty/Loading State
                  if (isLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 60),
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.terracotta,
                        ),
                      ),
                    )
                  else if (filteredProducts.isEmpty)
                    _buildEmptyState(
                      icon: Icons.search_off_rounded,
                      title: 'No crafts found',
                      subtitle:
                      'Try another keyword or switch back to all categories.',
                      actionLabel: 'Reset Filters',
                      onAction: () {
                        _searchController.clear();
                        setState(() {
                          searchQuery = '';
                          selectedCategory = 'All';
                        });
                      },
                    )
                  else
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        childAspectRatio: 0.70,
                      ),
                      itemCount: filteredProducts.length,
                      itemBuilder: (context, index) {
                        return _buildProductCard(filteredProducts[index]);
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProductCard(CraftItem product) {
    final bool isSaved = _savedIds.contains(product['id']);

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ProductDetailScreen(
              product: product,
              buyerEmail: widget.buyerEmail,
              isSaved: isSaved,
              onToggleSave: () => _toggleSaved(product['id']),
              onAddToCart: (qty) => _addToCart(product, qty: qty),
            ),
          ),
        );
      },
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
          boxShadow: [
            BoxShadow(
              color: AppColors.espresso.withValues(alpha: 0.05),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Image + Category Pill + Wishlist Button
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Hero(
                      tag: 'craft_${product['id']}',
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(17),
                        ),
                        child: buildCraftImage(product['image']),
                      ),
                    ),
                  ),
                  // Category Badge
                  Positioned(
                    left: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.espresso.withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        product['category'],
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  // Wishlist Heart
                  Positioned(
                    right: 8,
                    top: 8,
                    child: GestureDetector(
                      onTap: () => _toggleSaved(product['id']),
                      child: Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: AppColors.surface.withValues(alpha: 0.92),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isSaved
                              ? Icons.favorite_rounded
                              : Icons.favorite_border_rounded,
                          size: 16,
                          color: isSaved
                              ? AppColors.danger
                              : AppColors.espresso,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Title, Price & Quick Add Button
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 10, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product['title'],
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: AppColors.espresso,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          product['priceString'],
                          style: const TextStyle(
                            color: AppColors.terracotta,
                            fontWeight: FontWeight.w800,
                            fontSize: 14.5,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      InkWell(
                        onTap: () => _addToCart(product),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: AppColors.espresso,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.add_shopping_cart_rounded,
                            color: Colors.white,
                            size: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== TAB 1: SAVED / WISHLIST ====================
  Widget _buildSavedTab() {
    return Column(
      children: [
        _buildSimpleEspressoHeader(
          title: 'Saved Crafts',
          subtitle: '${savedProducts.length} handcrafted pieces you loved',
        ),
        Expanded(
          child: savedProducts.isEmpty
              ? _buildEmptyState(
            icon: Icons.favorite_border_rounded,
            title: 'No saved crafts yet',
            subtitle:
            'Tap the heart icon on any craft to save it here for later.',
            actionLabel: 'Explore Crafts',
            onAction: () => setState(() => _currentTab = 0),
          )
              : GridView.builder(
            padding: const EdgeInsets.all(16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
              childAspectRatio: 0.70,
            ),
            itemCount: savedProducts.length,
            itemBuilder: (context, index) =>
                _buildProductCard(savedProducts[index]),
          ),
        ),
      ],
    );
  }

  // ==================== TAB 3: PROFILE ====================
  Widget _buildProfileTab() {
    return Column(
      children: [
        _buildSimpleEspressoHeader(
          title: 'My Account',
          subtitle: widget.buyerEmail,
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
                      child: Text(
                        widget.buyerEmail.isNotEmpty
                            ? widget.buyerEmail[0].toUpperCase()
                            : 'B',
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.terracotta,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Verified Buyer',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: AppColors.espresso,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            widget.buyerEmail,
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
              _buildProfileTile(
                icon: Icons.shopping_bag_outlined,
                title: 'My Shopping Bag',
                subtitle: '$totalCartCount items waiting',
                onTap: _openCart,
              ),
              _buildProfileTile(
                icon: Icons.receipt_long_outlined,
                title: 'Order History & Tracking',
                subtitle: 'Check delivery status of your crafts',
                onTap: () => setState(() => _currentTab = 2),
              ),
              _buildProfileTile(
                icon: Icons.favorite_border_rounded,
                title: 'Saved Crafts',
                subtitle: '${_savedIds.length} items in wishlist',
                onTap: () => setState(() => _currentTab = 1),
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

  Widget _buildProfileTile({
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

  Widget _buildSimpleEspressoHeader({
    required String title,
    required String subtitle,
  }) {
    return Container(
      width: double.infinity,
      color: AppColors.espresso,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.7),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
    required String actionLabel,
    required VoidCallback onAction,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: AppColors.surface,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.border),
              ),
              child: Icon(icon, size: 40, color: AppColors.terracotta),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.espresso,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: onAction,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.terracotta,
                foregroundColor: Colors.white,
                padding:
                const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: Text(
                actionLabel,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== PRODUCT DETAIL SCREEN ====================
class ProductDetailScreen extends StatefulWidget {
  final CraftItem product;
  final String buyerEmail;
  final bool isSaved;
  final VoidCallback onToggleSave;
  final Function(int qty) onAddToCart;

  const ProductDetailScreen({
    super.key,
    required this.product,
    required this.buyerEmail,
    required this.isSaved,
    required this.onToggleSave,
    required this.onAddToCart,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late bool _saved;
  int _qty = 1;

  @override
  void initState() {
    super.initState();
    _saved = widget.isSaved;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.product;

    return Scaffold(
      backgroundColor: AppColors.creamBg,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 340,
            pinned: true,
            backgroundColor: AppColors.espresso,
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: CircleAvatar(
                backgroundColor: AppColors.espresso.withValues(alpha: 0.7),
                child: IconButton(
                  icon: const Icon(Icons.arrow_back_ios_new_rounded,
                      color: Colors.white, size: 16),
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.all(8),
                child: CircleAvatar(
                  backgroundColor: AppColors.espresso.withValues(alpha: 0.7),
                  child: IconButton(
                    icon: Icon(
                      _saved
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      color: _saved ? AppColors.danger : Colors.white,
                      size: 20,
                    ),
                    onPressed: () {
                      setState(() => _saved = !_saved);
                      widget.onToggleSave();
                    },
                  ),
                ),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: Hero(
                tag: 'craft_${p['id']}',
                child: buildCraftImage(p['image']),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Container(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
              decoration: const BoxDecoration(
                color: AppColors.creamBg,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.terracotta.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          p['category'],
                          style: const TextStyle(
                            color: AppColors.terracotta,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const Row(
                        children: [
                          Icon(Icons.verified_rounded,
                              size: 16, color: AppColors.success),
                          SizedBox(width: 4),
                          Text(
                            'Verified Artisan',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.success,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    p['title'],
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.espresso,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    p['priceString'],
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: AppColors.terracotta,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Quantity Selector
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Quantity',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.espresso,
                          ),
                        ),
                        Row(
                          children: [
                            _qtyBtn(
                              Icons.remove,
                              _qty > 1 ? () => setState(() => _qty--) : null,
                            ),
                            Padding(
                              padding:
                              const EdgeInsets.symmetric(horizontal: 16),
                              child: Text(
                                '$_qty',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.espresso,
                                ),
                              ),
                            ),
                            _qtyBtn(
                              Icons.add,
                              _qty < 10 ? () => setState(() => _qty++) : null,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  const Text(
                    'Craft Story & Details',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppColors.espresso,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    p['description'] ?? '',
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppColors.textSecondary,
                      height: 1.6,
                    ),
                  ),
                  const SizedBox(height: 20),

                  // Trust Highlights
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _TrustBadge(
                            icon: Icons.local_shipping_outlined,
                            label: 'Islandwide'),
                        _TrustBadge(
                            icon: Icons.payments_outlined,
                            label: 'COD Available'),
                        _TrustBadge(
                            icon: Icons.eco_outlined, label: '100% Handmade'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          boxShadow: [
            BoxShadow(
              color: AppColors.espresso.withValues(alpha: 0.08),
              blurRadius: 14,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: Row(
            children: [
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: OutlinedButton(
                    onPressed: () => widget.onAddToCart(_qty),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.espresso,
                      side: const BorderSide(
                          color: AppColors.espresso, width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Add to Bag',
                      style:
                      TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 52,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => CheckoutScreen(
                            product: p,
                            buyerEmail: widget.buyerEmail,
                            initialQuantity: _qty,
                          ),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.terracotta,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Buy Now',
                      style:
                      TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _qtyBtn(IconData icon, VoidCallback? onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: onTap != null
              ? AppColors.creamBg
              : AppColors.creamBg.withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          icon,
          size: 18,
          color: onTap != null ? AppColors.espresso : Colors.grey,
        ),
      ),
    );
  }
}

class _TrustBadge extends StatelessWidget {
  final IconData icon;
  final String label;
  const _TrustBadge({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: AppColors.terracotta, size: 22),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: AppColors.espresso,
          ),
        ),
      ],
    );
  }
}

// ==================== CHECKOUT SCREEN ====================
class CheckoutScreen extends StatefulWidget {
  final CraftItem product;
  final String buyerEmail;
  final int initialQuantity;

  const CheckoutScreen({
    super.key,
    required this.product,
    required this.buyerEmail,
    this.initialQuantity = 1,
  });

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _districtController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();

  String _paymentMethod = 'Cash on Delivery';
  bool _isSubmitting = false;
  late int _quantity;

  @override
  void initState() {
    super.initState();
    _quantity = widget.initialQuantity;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _districtController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  Future<bool> _submitOrderToBackend() async {
    final fullAddress =
        '${_addressController.text.trim()}, ${_districtController.text.trim()}';

    try {
      final response = await http.post(
        Uri.parse('${ApiConstants.baseUrl}/orders'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'productId': widget.product['id'],
          'sellerEmail': widget.product['sellerEmail'],
          'buyerEmail': widget.buyerEmail,
          'buyerDetails': {
            'fullName': _nameController.text.trim(),
            'phoneNumber': _phoneController.text.trim(),
            'deliveryAddress': fullAddress,
          },
          'deliveryAddress': fullAddress,
          'paymentMethod': _paymentMethod,
          'orderStatus':
          _paymentMethod == 'Online Payment' ? 'Paid (Card)' : 'Pending',
          'quantity': _quantity,
        }),
      );
      return response.statusCode == 200 || response.statusCode == 201;
    } catch (e) {
      debugPrint('Order submit error: $e');
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    double unitPrice = 0.0;
    if (widget.product['price'] is num) {
      unitPrice = widget.product['price'].toDouble();
    } else if (widget.product['price'] is String) {
      unitPrice = double.tryParse(widget.product['price']) ?? 0.0;
    }

    return Scaffold(
      backgroundColor: AppColors.creamBg,
      appBar: AppBar(
        title: const Text(
          'Checkout',
          style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
        ),
        backgroundColor: AppColors.espresso,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Order Summary',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.espresso,
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            width: 64,
                            height: 64,
                            child: buildCraftImage(widget.product['image']),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.product['title'],
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                  color: AppColors.espresso,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Rs. ${unitPrice.toStringAsFixed(2)} each',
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
                    const Divider(height: 24, color: AppColors.border),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Quantity',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.espresso,
                          ),
                        ),
                        Row(
                          children: [
                            IconButton(
                              onPressed: _quantity > 1
                                  ? () => setState(() => _quantity--)
                                  : null,
                              icon: Icon(
                                Icons.remove_circle_outline,
                                color: _quantity > 1
                                    ? AppColors.espresso
                                    : Colors.grey,
                              ),
                            ),
                            Text(
                              '$_quantity',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.espresso,
                              ),
                            ),
                            IconButton(
                              onPressed: _quantity < 10
                                  ? () => setState(() => _quantity++)
                                  : null,
                              icon: Icon(
                                Icons.add_circle_outline,
                                color: _quantity < 10
                                    ? AppColors.espresso
                                    : Colors.grey,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const Divider(height: 20, color: AppColors.border),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Total Amount',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppColors.espresso,
                          ),
                        ),
                        Text(
                          'Rs. ${(unitPrice * _quantity).toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: AppColors.terracotta,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              const Text(
                'Delivery Details',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.espresso,
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  hintText: 'Full Name',
                  prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                ),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Full name is required'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  hintText: 'Phone Number (e.g. 0771234567)',
                  prefixIcon: Icon(Icons.phone_outlined, size: 20),
                ),
                validator: (v) {
                  final cleaned = v?.replaceAll(' ', '') ?? '';
                  if (cleaned.isEmpty) return 'Phone number is required';
                  if (cleaned.length < 9 || cleaned.length > 12) {
                    return 'Enter a valid Sri Lankan phone number';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _districtController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  hintText: 'City / District (e.g. Colombo, Kandy)',
                  prefixIcon: Icon(Icons.location_city_outlined, size: 20),
                ),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'City / District is required'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _addressController,
                maxLines: 2,
                decoration: const InputDecoration(
                  hintText: 'Street Address / House No.',
                  prefixIcon: Icon(Icons.home_outlined, size: 20),
                ),
                validator: (v) => v == null || v.trim().isEmpty
                    ? 'Delivery address is required'
                    : null,
              ),
              const SizedBox(height: 24),

              const Text(
                'Payment Method',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppColors.espresso,
                ),
              ),
              const SizedBox(height: 10),
              _buildPaymentTile(
                value: 'Cash on Delivery',
                title: 'Cash on Delivery (Recommended)',
                subtitle: 'Pay in cash when your craft arrives',
                icon: Icons.payments_outlined,
              ),
              const SizedBox(height: 10),
              _buildPaymentTile(
                value: 'Online Payment',
                title: 'Online Card Payment',
                subtitle: 'Pay securely via Visa / Mastercard',
                icon: Icons.credit_card_rounded,
              ),
              const SizedBox(height: 28),

              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.terracotta,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  onPressed: _isSubmitting
                      ? null
                      : () async {
                    if (!_formKey.currentState!.validate()) return;
                    setState(() => _isSubmitting = true);
                    final success = await _submitOrderToBackend();
                    if (!mounted) return;
                    setState(() => _isSubmitting = false);

                    if (success) {
                      Navigator.pop(context, true);
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text(
                              'Order placed successfully! Track it in My Orders.'),
                          backgroundColor: AppColors.success,
                          behavior: SnackBarBehavior.floating,
                          margin: const EdgeInsets.all(16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      );
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: const Text(
                              'Failed to place order. Please check your connection.'),
                          backgroundColor: AppColors.danger,
                          behavior: SnackBarBehavior.floating,
                          margin: const EdgeInsets.all(16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      );
                    }
                  },
                  child: _isSubmitting
                      ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.2,
                    ),
                  )
                      : Text(
                    'Confirm Order • Rs. ${(unitPrice * _quantity).toStringAsFixed(0)}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentTile({
    required String value,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final bool isSelected = _paymentMethod == value;
    return GestureDetector(
      onTap: () => setState(() => _paymentMethod = value),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFFDF3EC) : AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.terracotta : AppColors.border,
            width: isSelected ? 2 : 1.2,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: isSelected ? AppColors.terracotta : AppColors.espresso,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                      color: AppColors.espresso,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              isSelected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
              color: isSelected ? AppColors.terracotta : AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

// ==================== UPGRADED CART SCREEN ====================
class CartScreen extends StatefulWidget {
  final List<CraftItem> cartItems;
  final String buyerEmail;

  const CartScreen({
    super.key,
    required this.cartItems,
    required this.buyerEmail,
  });

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  double get _cartTotal {
    double sum = 0;
    for (final item in widget.cartItems) {
      final price = (item['price'] is num)
          ? (item['price'] as num).toDouble()
          : double.tryParse(item['price'].toString()) ?? 0.0;
      final qty = item['quantity'] as int? ?? 1;
      sum += price * qty;
    }
    return sum;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.creamBg,
      appBar: AppBar(
        title: const Text(
          'Shopping Bag',
          style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white),
        ),
        backgroundColor: AppColors.espresso,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: widget.cartItems.isEmpty
          ? const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.shopping_bag_outlined,
                size: 54, color: AppColors.textSecondary),
            SizedBox(height: 12),
            Text(
              'Your bag is empty',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.espresso,
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Explore handcrafted Sri Lankan treasures to add items.',
              style:
              TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          ],
        ),
      )
          : Column(
        children: [
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: widget.cartItems.length,
              itemBuilder: (context, index) {
                final item = widget.cartItems[index];
                final int qty = item['quantity'] as int? ?? 1;
                final double price = (item['price'] is num)
                    ? (item['price'] as num).toDouble()
                    : double.tryParse(item['price'].toString()) ?? 0.0;

                return Container(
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
                          child: buildCraftImage(item['image']),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item['title'],
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 14.5,
                                color: AppColors.espresso,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Rs. ${(price * qty).toStringAsFixed(0)}',
                              style: const TextStyle(
                                color: AppColors.terracotta,
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                _miniQtyBtn(Icons.remove, () {
                                  setState(() {
                                    if (qty > 1) {
                                      item['quantity'] = qty - 1;
                                    } else {
                                      widget.cartItems.removeAt(index);
                                    }
                                  });
                                }),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10),
                                  child: Text(
                                    '$qty',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.espresso,
                                    ),
                                  ),
                                ),
                                _miniQtyBtn(Icons.add, () {
                                  if (qty < 10) {
                                    setState(() =>
                                    item['quantity'] = qty + 1);
                                  }
                                }),
                                const Spacer(),
                                ElevatedButton(
                                  onPressed: () async {
                                    final placed = await Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) =>
                                            CheckoutScreen(
                                              product: item,
                                              buyerEmail: widget.buyerEmail,
                                              initialQuantity: qty,
                                            ),
                                      ),
                                    );
                                    if (placed == true && mounted) {
                                      setState(() => widget.cartItems
                                          .removeAt(index));
                                    }
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: AppColors.terracotta,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 6),
                                    minimumSize: Size.zero,
                                    shape: RoundedRectangleBorder(
                                      borderRadius:
                                      BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text(
                                    'Checkout',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),

          // Cart Summary Bar
          Container(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              boxShadow: [
                BoxShadow(
                  color: AppColors.espresso.withValues(alpha: 0.08),
                  blurRadius: 12,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: SafeArea(
              top: false,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Bag Subtotal',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  Text(
                    'Rs. ${_cartTotal.toStringAsFixed(2)}',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: AppColors.espresso,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniQtyBtn(IconData icon, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.creamBg,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Icon(icon, size: 16, color: AppColors.espresso),
      ),
    );
  }
}

// ==================== MY ORDERS / HISTORY SCREEN ====================
class BuyerOrdersScreen extends StatefulWidget {
  final String buyerEmail;
  final bool isEmbeddedTab;

  const BuyerOrdersScreen({
    super.key,
    required this.buyerEmail,
    this.isEmbeddedTab = false,
  });

  @override
  State<BuyerOrdersScreen> createState() => _BuyerOrdersScreenState();
}

class _BuyerOrdersScreenState extends State<BuyerOrdersScreen> {
  List<CraftItem> buyerOrders = [];
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchBuyerOrders();
  }

  Future<void> _fetchBuyerOrders() async {
    try {
      final response = await http.get(
        Uri.parse('${ApiConstants.baseUrl}/orders/buyer/${widget.buyerEmail}'),
      );

      if (response.statusCode == 200) {
        final decodedData = jsonDecode(response.body);
        List data = [];

        if (decodedData is List) {
          data = decodedData;
        } else if (decodedData is Map && decodedData.containsKey('orders')) {
          data = decodedData['orders'];
        }

        if (!mounted) return;
        setState(() {
          buyerOrders = data.map<CraftItem>((order) {
            final product = order['productId'];
            String title = 'Artisan Craft';
            dynamic price = 0;
            String image = '';

            if (product != null && product is Map) {
              title = product['title'] ?? 'Artisan Craft';
              price = product['price'] ?? 0;
              image = product['image'] ?? '';
            }

            final int qty = order['quantity'] ?? 1;
            double unitPrice = 0.0;
            if (price is num) {
              unitPrice = price.toDouble();
            } else if (price is String) {
              unitPrice = double.tryParse(price) ?? 0.0;
            }

            return {
              'id': order['_id']?.toString() ?? '',
              'title': title,
              'image': image,
              'unitPrice': unitPrice,
              'quantity': qty,
              'totalPrice': unitPrice * qty,
              'status': order['orderStatus']?.toString() ?? 'Pending',
              'paymentMethod':
              order['paymentMethod']?.toString() ?? 'Cash on Delivery',
              'date': order['createdAt']?.toString() ?? '',
            };
          }).toList();
          isLoading = false;
        });
      } else {
        if (mounted) setState(() => isLoading = false);
      }
    } catch (e) {
      debugPrint('Order fetch error: $e');
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _cancelOrder(String orderId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Cancel Order?',
          style:
          TextStyle(fontWeight: FontWeight.w800, color: AppColors.espresso),
        ),
        content: const Text(
          'Are you sure you want to cancel this craft order?',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep Order',
                style: TextStyle(color: AppColors.textSecondary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final response = await http
          .put(Uri.parse('${ApiConstants.baseUrl}/orders/cancel/$orderId'));
      if (!mounted) return;
      if (response.statusCode == 200) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order cancelled successfully!'),
            backgroundColor: AppColors.success,
          ),
        );
        _fetchBuyerOrders();
      } else {
        final errData = jsonDecode(response.body);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errData['error'] ?? 'Cannot cancel order'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Connection Error!'),
          backgroundColor: AppColors.warning,
        ),
      );
    }
  }

  int _statusStep(String status) {
    final s = status.toLowerCase();
    if (s.contains('deliver')) return 3;
    if (s.contains('ship') || s.contains('dispatch')) return 2;
    if (s.contains('confirm') || s.contains('process') || s.contains('accept')) {
      return 1;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final content = RefreshIndicator(
      color: AppColors.terracotta,
      onRefresh: _fetchBuyerOrders,
      child: isLoading
          ? const Center(
        child: CircularProgressIndicator(color: AppColors.terracotta),
      )
          : buyerOrders.isEmpty
          ? ListView(
        children: const [
          SizedBox(height: 120),
          Icon(Icons.receipt_long_outlined,
              size: 52, color: AppColors.textSecondary),
          SizedBox(height: 12),
          Center(
            child: Text(
              'No orders yet',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.espresso,
              ),
            ),
          ),
          SizedBox(height: 4),
          Center(
            child: Text(
              'Your handcrafted orders will appear here.',
              style: TextStyle(
                fontSize: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ],
      )
          : ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: buyerOrders.length,
        itemBuilder: (context, index) {
          final order = buyerOrders[index];
          final String status = order['status'];
          final bool isCancelled = status == 'Cancelled';
          final bool isPending =
              status == 'Pending' || status == 'Paid (Card)';

          return Container(
            margin: const EdgeInsets.only(bottom: 16),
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
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      order['paymentMethod'],
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isCancelled
                            ? AppColors.danger.withValues(alpha: 0.12)
                            : AppColors.success
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        status,
                        style: TextStyle(
                          color: isCancelled
                              ? AppColors.danger
                              : AppColors.success,
                          fontWeight: FontWeight.w700,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 22, color: AppColors.border),
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        width: 68,
                        height: 68,
                        child: buildCraftImage(order['image']),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            order['title'],
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: AppColors.espresso,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Qty: ${order['quantity']}  •  Rs. ${order['unitPrice'].toStringAsFixed(0)} each',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Total: Rs. ${order['totalPrice'].toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                              color: AppColors.terracotta,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // 4-Step Visual Order Progress Bar
                if (!isCancelled) ...[
                  const SizedBox(height: 16),
                  _buildOrderStepper(_statusStep(status)),
                ],

                if (isPending) ...[
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.danger,
                        side: const BorderSide(
                            color: AppColors.danger),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 6,
                        ),
                      ),
                      onPressed: () => _cancelOrder(order['id']),
                      icon:
                      const Icon(Icons.cancel_outlined, size: 16),
                      label: const Text(
                        'Cancel Order',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );

    if (widget.isEmbeddedTab) {
      return Column(
        children: [
          Container(
            width: double.infinity,
            color: AppColors.espresso,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'My Orders',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Track your handcrafted deliveries',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(child: content),
        ],
      );
    }

    return Scaffold(
      backgroundColor: AppColors.creamBg,
      appBar: AppBar(
        title: const Text(
          'My Orders',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        backgroundColor: AppColors.espresso,
        iconTheme: const IconThemeData(color: Colors.white),
        elevation: 0,
      ),
      body: content,
    );
  }

  Widget _buildOrderStepper(int activeStep) {
    const labels = ['Placed', 'Confirmed', 'Shipped', 'Delivered'];
    return Row(
      children: List.generate(labels.length, (i) {
        final bool done = i <= activeStep;
        return Expanded(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 3,
                      color: i == 0
                          ? Colors.transparent
                          : (done ? AppColors.terracotta : AppColors.border),
                    ),
                  ),
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: done ? AppColors.terracotta : AppColors.surface,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: done ? AppColors.terracotta : AppColors.border,
                        width: 2,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      height: 3,
                      color: i == labels.length - 1
                          ? Colors.transparent
                          : (i < activeStep
                          ? AppColors.terracotta
                          : AppColors.border),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                labels[i],
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: done ? FontWeight.w700 : FontWeight.w500,
                  color: done ? AppColors.espresso : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}