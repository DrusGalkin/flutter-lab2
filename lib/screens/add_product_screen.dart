import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:uuid/uuid.dart';

import '../providers/product_provider.dart';

class AddProductScreen extends StatefulWidget {
  const AddProductScreen({super.key});

  @override
  State<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends State<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _picker = ImagePicker();
  final _draftProductId = const Uuid().v4();
  late final String _draftQrCode = ProductProvider.buildQrCodePayload(
    _draftProductId,
  );

  XFile? _selectedImage;
  Uint8List? _webImage;
  String? _savedImagePath;
  bool _isSaving = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final pickedFile = await _picker.pickImage(
        source: source,
        imageQuality: 90,
      );

      if (pickedFile == null) {
        return;
      }

      Uint8List? webImage;
      String storedPath;

      if (kIsWeb) {
        webImage = await pickedFile.readAsBytes();
        storedPath = 'data:image/png;base64,${base64Encode(webImage)}';
      } else {
        storedPath = await _storeImage(pickedFile);
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _selectedImage = pickedFile;
        _webImage = webImage;
        _savedImagePath = storedPath;
      });
    } catch (error) {
      debugPrint('Image picking error: $error');
      _showSnackBar('Не удалось получить изображение. Попробуйте ещё раз.');
    }
  }

  Future<String> _storeImage(XFile image) async {
    final directory = await getApplicationDocumentsDirectory();
    final imagesDirectory = Directory(
      '${directory.path}${Platform.pathSeparator}product_images',
    );

    if (!await imagesDirectory.exists()) {
      await imagesDirectory.create(recursive: true);
    }

    final fileName = '${DateTime.now().millisecondsSinceEpoch}_${image.name}';
    final savedFile = await File(
      image.path,
    ).copy('${imagesDirectory.path}${Platform.pathSeparator}$fileName');

    return savedFile.path;
  }

  Future<void> _saveProduct() async {
    final formState = _formKey.currentState;
    if (formState == null || !formState.validate()) {
      return;
    }

    if (_savedImagePath == null) {
      _showSnackBar('Добавьте изображение товара.');
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final productProvider = context.read<ProductProvider>();
      await productProvider.addProduct(
        id: _draftProductId,
        qrCode: _draftQrCode,
        title: _titleController.text,
        description: _descriptionController.text,
        price: _parsePrice(_priceController.text),
        imageUrl: _savedImagePath!,
      );

      if (!mounted) {
        return;
      }

      _showSnackBar('Товар создан, QR-код сохранён.');
      Navigator.pop(context);
    } catch (error) {
      debugPrint('Saving product error: $error');
      _showSnackBar('Не удалось сохранить товар.');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  double _parsePrice(String value) {
    return double.parse(value.replaceAll(',', '.').trim());
  }

  void _showSnackBar(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _buildImagePreview() {
    if (_selectedImage == null) {
      return Container(
        height: 220,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFFE7ECEA),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFC2D0CB)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add_photo_alternate_outlined,
              size: 56,
              color: Colors.grey[700],
            ),
            const SizedBox(height: 12),
            Text(
              'Нажмите, чтобы добавить фото товара',
              style: TextStyle(color: Colors.grey[700]),
            ),
          ],
        ),
      );
    }

    return Container(
      height: 220,
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFC2D0CB)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: kIsWeb && _webImage != null
            ? Image.memory(
                _webImage!,
                fit: BoxFit.cover,
                width: double.infinity,
              )
            : Image.file(
                File(_savedImagePath!),
                fit: BoxFit.cover,
                width: double.infinity,
                errorBuilder: (_, __, ___) => Container(
                  color: Colors.grey[300],
                  child: const Icon(Icons.broken_image_outlined, size: 56),
                ),
              ),
      ),
    );
  }

  Widget _buildQrPreview() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'QR-код товара',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Код уже сформирован по уникальному идентификатору и будет привязан к товару после сохранения.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: Colors.grey[700]),
          ),
          const SizedBox(height: 20),
          Center(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFD7DFDC)),
              ),
              child: QrImageView(
                data: _draftQrCode,
                version: QrVersions.auto,
                size: 180,
                backgroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showImagePickerDialog() {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Выберите источник изображения'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Галерея'),
              onTap: () {
                Navigator.pop(dialogContext);
                _pickImage(ImageSource.gallery);
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Камера'),
              onTap: () {
                Navigator.pop(dialogContext);
                _pickImage(ImageSource.camera);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Добавить товар')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: _showImagePickerDialog,
                  child: _buildImagePreview(),
                ),
                const SizedBox(height: 20),
                _buildQrPreview(),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    labelText: 'Название товара',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.inventory_2_outlined),
                  ),
                  textInputAction: TextInputAction.next,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Введите название товара';
                    }

                    if (value.trim().length < 2) {
                      return 'Название должно быть не короче 2 символов';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _descriptionController,
                  decoration: const InputDecoration(
                    labelText: 'Описание',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.description_outlined),
                  ),
                  maxLines: 3,
                  textInputAction: TextInputAction.next,
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Введите описание товара';
                    }

                    if (value.trim().length < 5) {
                      return 'Описание должно быть не короче 5 символов';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _priceController,
                  decoration: const InputDecoration(
                    labelText: 'Цена',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.currency_ruble),
                  ),
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Введите цену';
                    }

                    final parsedPrice = double.tryParse(
                      value.replaceAll(',', '.').trim(),
                    );

                    if (parsedPrice == null) {
                      return 'Введите корректную цену';
                    }

                    if (parsedPrice <= 0) {
                      return 'Цена должна быть больше нуля';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton(
                    onPressed: _isSaving ? null : _saveProduct,
                    child: _isSaving
                        ? const SizedBox(
                            height: 22,
                            width: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.4),
                          )
                        : const Text('Сохранить товар'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
