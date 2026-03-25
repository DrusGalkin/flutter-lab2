import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../models/product_model.dart';

class ProductProvider extends ChangeNotifier {
  List<Product> _products = [];
  
  List<Product> get products => _products;

  ProductProvider() {
    loadProducts();
  }

  Future<void> loadProducts() async {
    final prefs = await SharedPreferences.getInstance();
    final String? productsString = prefs.getString('products');
    
    if (productsString != null) {
      List<dynamic> productsList = json.decode(productsString);
      _products = productsList.map((item) => Product.fromJson(item)).toList();
      notifyListeners();
    }
  }

  Future<void> saveProducts() async {
    final prefs = await SharedPreferences.getInstance();
    final String productsString = json.encode(
      _products.map((product) => product.toJson()).toList()
    );
    await prefs.setString('products', productsString);
  }

  Future<void> addProduct({
    required String title,
    required String description,
    required double price,
    required String imageUrl,
  }) async {
    final id = const Uuid().v4();
    final qrCode = generateQRCode(id); 
    
    final product = Product(
      id: id,
      title: title,
      description: description,
      price: price,
      imageUrl: imageUrl,
      qrCode: qrCode,
      createdAt: DateTime.now(),
    );
    
    _products.add(product);
    await saveProducts();
    notifyListeners();
  }

  String generateQRCode(String productId) {
    final qrData = {
      'type': 'product',
      'id': productId,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };
    return json.encode(qrData);
  }

  Product? findProductByQRCode(String qrString) {
    try {
      final qrData = json.decode(qrString);
      if (qrData['type'] == 'product') {
        final productId = qrData['id'];
        return _products.firstWhere(
          (product) => product.id == productId,
          orElse: () => throw Exception('Product not found'),
        );
      }
    } catch (e) {
      debugPrint('Error parsing QR code: $e');
    }
    return null;
  }

  Future<void> deleteProduct(String id) async {
    _products.removeWhere((product) => product.id == id);
    await saveProducts();
    notifyListeners();
  }
}