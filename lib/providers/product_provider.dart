import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../models/product_model.dart';

class ProductProvider extends ChangeNotifier {
  ProductProvider() {
    loadProducts();
  }

  static const _storageKey = 'products';

  final List<Product> _products = [];

  List<Product> get products => List.unmodifiable(_products);

  static String buildQrCodePayload(String productId) {
    final qrData = <String, dynamic>{
      'type': 'product',
      'id': productId,
      'timestamp': DateTime.now().millisecondsSinceEpoch,
    };

    return jsonEncode(qrData);
  }

  Future<void> loadProducts() async {
    final prefs = await SharedPreferences.getInstance();
    final productsString = prefs.getString(_storageKey);

    if (productsString == null || productsString.isEmpty) {
      return;
    }

    final List<dynamic> productsList =
        jsonDecode(productsString) as List<dynamic>;
    _products
      ..clear()
      ..addAll(
        productsList
            .whereType<Map<String, dynamic>>()
            .map(Product.fromJson)
            .toList()
          ..sort((left, right) => right.createdAt.compareTo(left.createdAt)),
      );
    notifyListeners();
  }

  Future<void> saveProducts() async {
    final prefs = await SharedPreferences.getInstance();
    final productsString = jsonEncode(
      _products.map((product) => product.toJson()).toList(),
    );
    await prefs.setString(_storageKey, productsString);
  }

  Future<void> addProduct({
    String? id,
    String? qrCode,
    required String title,
    required String description,
    required double price,
    required String imageUrl,
  }) async {
    final productId = id ?? const Uuid().v4();
    final product = Product(
      id: productId,
      title: title.trim(),
      description: description.trim(),
      price: price,
      imageUrl: imageUrl,
      qrCode: qrCode ?? buildQrCodePayload(productId),
      createdAt: DateTime.now(),
    );

    _products
      ..insert(0, product)
      ..sort((left, right) => right.createdAt.compareTo(left.createdAt));
    await saveProducts();
    notifyListeners();
  }

  Product? findProductByQrCode(String qrString) {
    try {
      final qrData = jsonDecode(qrString);
      if (qrData is! Map<String, dynamic>) {
        return null;
      }

      if (qrData['type'] != 'product') {
        return null;
      }

      final productId = qrData['id'] as String?;
      if (productId == null || productId.isEmpty) {
        return null;
      }

      for (final product in _products) {
        if (product.id == productId) {
          return product;
        }
      }
    } catch (error) {
      debugPrint('QR parsing error: $error');
    }

    return null;
  }

  Future<void> deleteProduct(String id) async {
    _products.removeWhere((product) => product.id == id);
    await saveProducts();
    notifyListeners();
  }
}
