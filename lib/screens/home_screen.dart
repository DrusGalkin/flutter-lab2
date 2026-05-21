import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../models/product_model.dart';
import '../providers/product_provider.dart';
import '../widgets/product_card.dart';
import 'add_product_screen.dart';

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
    final productProvider = context.watch<ProductProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Мои товары'),
        actions: [
          IconButton(
            onPressed: _isScanning ? null : () => _startScanning(context),
            tooltip: 'Сканировать QR-код',
            icon: const Icon(Icons.qr_code_scanner_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          if (_scannedProduct != null) _buildLastScannedCard(),
          Expanded(
            child: productProvider.products.isEmpty
                ? _buildEmptyState()
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 24),
                    itemCount: productProvider.products.length,
                    itemBuilder: (context, index) {
                      final product = productProvider.products[index];
                      return ProductCard(
                        product: product,
                        onDelete: () => _deleteProduct(context, product.id),
                        onQrCodeTap: () => _copyQrCode(product.qrCode),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addProduct(context),
        icon: const Icon(Icons.add),
        label: const Text('Добавить'),
      ),
    );
  }

  Widget _buildLastScannedCard() {
    final product = _scannedProduct!;

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFE8F4EE),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF2F855A)),
      ),
      child: Row(
        children: [
          const Icon(Icons.check_circle, color: Color(0xFF2F855A), size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Последний найденный товар',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(product.title),
                Text(
                  '${product.price.toStringAsFixed(2)} ₽',
                  style: TextStyle(color: Colors.grey[700]),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => setState(() => _scannedProduct = null),
            icon: const Icon(Icons.close),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inventory_2_outlined, size: 84, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              'Список товаров пуст',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(
              'Добавьте первый товар и получите для него QR-код.',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }

  void _startScanning(BuildContext context) {
    final controller = MobileScannerController();
    var hasProcessedScan = false;

    setState(() {
      _isScanning = true;
    });

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          height: MediaQuery.of(sheetContext).size.height * 0.78,
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            children: [
              AppBar(
                title: const Text('Сканирование QR-кода'),
                automaticallyImplyLeading: false,
                actions: [
                  IconButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Expanded(
                child: MobileScanner(
                  controller: controller,
                  errorBuilder: (context, error, child) {
                    return _ScannerErrorView(
                      message: _scannerErrorMessage(error),
                      onClose: () => Navigator.pop(sheetContext),
                    );
                  },
                  onDetect: (capture) async {
                    if (hasProcessedScan) {
                      return;
                    }

                    if (capture.barcodes.isEmpty) {
                      hasProcessedScan = true;
                      await controller.stop();
                      if (sheetContext.mounted) {
                        Navigator.pop(sheetContext);
                      }
                      _showMessage(
                        'Сканер не получил данные из QR-кода.',
                        isError: true,
                      );
                      return;
                    }

                    final rawValue = capture.barcodes.first.rawValue?.trim();
                    if (rawValue == null || rawValue.isEmpty) {
                      hasProcessedScan = true;
                      await controller.stop();
                      if (sheetContext.mounted) {
                        Navigator.pop(sheetContext);
                      }
                      _showMessage(
                        'QR-код пустой или повреждённый.',
                        isError: true,
                      );
                      return;
                    }

                    hasProcessedScan = true;
                    await controller.stop();
                    if (sheetContext.mounted) {
                      Navigator.pop(sheetContext);
                    }
                    _processQrCode(rawValue);
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Text(
                  'Наведите камеру на QR-код товара, чтобы открыть его данные.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey[700]),
                ),
              ),
            ],
          ),
        );
      },
    ).whenComplete(() {
      controller.dispose();
      if (mounted) {
        setState(() {
          _isScanning = false;
        });
      }
    });
  }

  String _scannerErrorMessage(MobileScannerException error) {
    switch (error.errorCode) {
      case MobileScannerErrorCode.permissionDenied:
        return 'Нет доступа к камере. Разрешите использование камеры и попробуйте снова.';
      case MobileScannerErrorCode.unsupported:
        return 'На этом устройстве сканирование не поддерживается или камера недоступна.';
      default:
        return 'Не удалось запустить сканер. Попробуйте снова.';
    }
  }

  Future<void> _processQrCode(String qrData) async {
    final productProvider = context.read<ProductProvider>();
    final product = productProvider.findProductByQrCode(qrData);

    if (product == null) {
      _showMessage(
        'Товар не найден. Проверьте, что QR-код относится к этому приложению.',
        isError: true,
      );
      return;
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _scannedProduct = product;
    });

    _showMessage('Товар найден: ${product.title}');
    await _showScannedProductDialog(product);
  }

  Future<void> _showScannedProductDialog(Product product) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Информация о товаре'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              product.title,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text(product.description),
            const SizedBox(height: 12),
            Text('Цена: ${product.price.toStringAsFixed(2)} ₽'),
            const SizedBox(height: 8),
            Text('ID: ${_shortProductId(product.id)}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Закрыть'),
          ),
        ],
      ),
    );
  }

  Future<void> _copyQrCode(String qrCode) async {
    await Clipboard.setData(ClipboardData(text: qrCode));
    _showMessage('QR-код скопирован в буфер обмена.');
  }

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : null,
      ),
    );
  }

  void _addProduct(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AddProductScreen()),
    );
  }

  void _deleteProduct(BuildContext context, String productId) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Удалить товар'),
        content: const Text('Вы уверены, что хотите удалить этот товар?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Отмена'),
          ),
          TextButton(
            onPressed: () {
              context.read<ProductProvider>().deleteProduct(productId);
              Navigator.pop(dialogContext);
              _showMessage('Товар удалён.');
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
  }

  String _shortProductId(String id) {
    if (id.length <= 8) {
      return id;
    }

    return '${id.substring(0, 8)}...';
  }
}

class _ScannerErrorView extends StatelessWidget {
  const _ScannerErrorView({required this.message, required this.onClose});

  final String message;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.videocam_off_outlined,
              size: 64,
              color: Colors.red,
            ),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onClose, child: const Text('Закрыть')),
          ],
        ),
      ),
    );
  }
}
