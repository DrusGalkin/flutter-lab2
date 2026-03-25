import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import '../providers/product_provider.dart';
import '../screens/add_product_screen.dart';
import '../widgets/product_card.dart';
import '../models/product_model.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Product? _scannedProduct;
  bool _isScanning = false;

  @override
  Widget build(BuildContext context) {
    final productProvider = Provider.of<ProductProvider>(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Мои товары'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            onPressed: () => _startScanning(context),
            tooltip: 'Сканировать QR-код',
          ),
        ],
      ),
      body: Column(
        children: [
          if (_scannedProduct != null)
            Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Найден товар по QR-коду:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(_scannedProduct!.title),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _scannedProduct = null),
                  ),
                ],
              ),
            ),
          
          Expanded(
            child: productProvider.products.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.shopping_bag, size: 80, color: Colors.grey[400]),
                        const SizedBox(height: 16),
                        Text(
                          'Нет товаров',
                          style: TextStyle(fontSize: 18, color: Colors.grey[600]),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Нажмите + чтобы добавить товар',
                          style: TextStyle(color: Colors.grey[500]),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    itemCount: productProvider.products.length,
                    itemBuilder: (context, index) {
                      final product = productProvider.products[index];
                      return ProductCard(
                        product: product,
                        onDelete: () => _deleteProduct(context, product.id),
                        onQRCodeTap: () => _copyQRCode(product.qrCode),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _addProduct(context),
        tooltip: 'Добавить товар',
        child: const Icon(Icons.add),
      ),
    );
  }

void _startScanning(BuildContext context) {
  setState(() {
    _isScanning = true;
  });
  
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => Container(
      height: MediaQuery.of(context).size.height * 0.7,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: Column(
        children: [
          AppBar(
            title: const Text('Сканировать QR-код'),
            automaticallyImplyLeading: false,
            actions: [
              IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          Expanded(
            child: MobileScanner(
              onDetect: (BarcodeCapture capture) {  // Добавьте тип BarcodeCapture
                final barcode = capture.barcodes.first;
                if (barcode.rawValue != null) {
                  _processQRCode(barcode.rawValue!, context);
                  Navigator.pop(context);
                }
              },
            ),
          ),
        ],
      ),
    ),
  ).whenComplete(() {
    if (mounted) {
      setState(() {
        _isScanning = false;
      });
    }
  });
}

  void _processQRCode(String qrData, BuildContext context) {
    final productProvider = Provider.of<ProductProvider>(context, listen: false);
    final product = productProvider.findProductByQRCode(qrData);
    
    if (product != null) {
      setState(() {
        _scannedProduct = product;
      });
      
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Найден товар: ${product.title}'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 3),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Товар не найден! QR-код не соответствует ни одному товару'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

void _copyQRCode(String qrCode) async {
  await Clipboard.setData(ClipboardData(text: qrCode));
  
  if (mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('QR-код скопирован в буфер обмена'),
        duration: Duration(seconds: 2),
      ),
    );
  }
}

  void _addProduct(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const AddProductScreen()),
    );
  }

  void _deleteProduct(BuildContext context, String productId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить товар'),
        content: const Text('Вы уверены, что хотите удалить этот товар?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () {
              Provider.of<ProductProvider>(context, listen: false)
                  .deleteProduct(productId);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Товар удален')),
              );
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
  }
}