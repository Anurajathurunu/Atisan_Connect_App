class ApiConstants {


static const String baseUrl = 'http://10.209.161.79:5002/api';

// Auth Endpoints
  static const String login = '$baseUrl/auth/login';
  static const String register = '$baseUrl/auth/register';

  // Product Endpoints

  static const String products = '$baseUrl/products';
  static const String addProduct = '$baseUrl/products';

  //product calculation
  static const String sellerStats = '$baseUrl/seller/stats';

  //send order list
  static const String orders = '$baseUrl/orders';
}