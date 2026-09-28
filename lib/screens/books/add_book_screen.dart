import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../../supabase_client.dart';
import '../../models/book.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_snackbar.dart';
import '../../services/book_service.dart';
import '../../utils/constants.dart';

class AddBookScreen extends StatefulWidget {
  final Book? existingBook;
  const AddBookScreen({super.key, this.existingBook});

  @override
  State<AddBookScreen> createState() => _AddBookScreenState();
}

class _AddBookScreenState extends State<AddBookScreen> {
  late TextEditingController _titleController;
  late TextEditingController _authorController;

  late TextEditingController _descriptionController;
  late TextEditingController _copiesController;
  late TextEditingController _publisherController;
  late TextEditingController _yearController;
  late TextEditingController _languageController;
  late TextEditingController _pagesController;
  late TextEditingController _priceController;

  late TextEditingController _isbnController;
  late TextEditingController _locationController;

  Uint8List? _imageBytes;
  String? _imageName;
  String? _existingCoverUrl;
  bool _isSaving = false;

  static const List<String> categoryOptions = AppConstants.bookCategories;

  String? _selectedCategory;

  bool get _isEditMode => widget.existingBook != null;

  @override
  void initState() {
    super.initState();
    final book = widget.existingBook;
    _titleController = TextEditingController(text: book?.title ?? '');
    _authorController = TextEditingController(text: book?.author ?? '');
    _selectedCategory =
        (book?.category != null && categoryOptions.contains(book!.category))
        ? book.category
        : null;
    _descriptionController = TextEditingController(
      text: book?.description ?? '',
    );
    _copiesController = TextEditingController(
      text: (book?.totalCopies ?? 1).toString(),
    );
    _publisherController = TextEditingController(text: book?.publisher ?? '');
    _yearController = TextEditingController(
      text: book?.yearPublished?.toString() ?? '',
    );
    _languageController = TextEditingController(text: book?.language ?? '');
    _pagesController = TextEditingController(
      text: book?.pages?.toString() ?? '',
    );
    _priceController = TextEditingController(
      text: book?.price?.toString() ?? '',
    );
    _existingCoverUrl = book?.coverUrl;
    _isbnController = TextEditingController(text: book?.isbn ?? '');
    _locationController = TextEditingController(text: book?.location ?? '');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _authorController.dispose();
    _descriptionController.dispose();
    _copiesController.dispose();
    _publisherController.dispose();
    _yearController.dispose();
    _languageController.dispose();
    _pagesController.dispose();
    _priceController.dispose();
    _isbnController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    // Compress the image before uploading to save bandwidth and storage
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70, // Compresses image heavily without noticeable quality loss for book covers
      maxWidth: 800,    // Scales down massive 4K phone photos
    );
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      setState(() {
        _imageBytes = bytes;
        _imageName = picked.name;
      });
    }
  }

  Future<String?> _uploadImage() async {
    if (_imageBytes == null) {
      return _existingCoverUrl; // no new image picked, keep old one
    }

    final fileExt = _imageName!.split('.').last;
    final fileName = '${DateTime.now().millisecondsSinceEpoch}.$fileExt';
    await supabase.storage
        .from('book-covers')
        .uploadBinary(fileName, _imageBytes!);
    final newUrl = supabase.storage.from('book-covers').getPublicUrl(fileName);

    // Clean up the old cover now that the new one uploaded successfully
    if (_isEditMode && _existingCoverUrl != null) {
      await BookService.deleteCoverImage(_existingCoverUrl);
    }

    return newUrl;
  }

  Future<void> _saveBook() async {
    if (_titleController.text.trim().isEmpty ||
        _authorController.text.trim().isEmpty) {
      AppSnackbar.showInfo(context, 'Title and author are required');
      return;
    }
    if (_selectedCategory == null) {
      AppSnackbar.showInfo(context, 'Please select a category');
      return;
    }

    setState(() => _isSaving = true);
    try {
      final coverUrl = await _uploadImage();
      final copies = int.tryParse(_copiesController.text) ?? 1;

      final bookData = {
        'title': _titleController.text.trim(),
        'author': _authorController.text.trim(),
        'category': _selectedCategory,
        'description': _descriptionController.text.trim(),
        'cover_url': coverUrl,
        'total_copies': copies,
        'isbn': _isbnController.text.trim(),
        'location': _locationController.text.trim(),
        'publisher': _publisherController.text.trim(),
        'year_published': int.tryParse(_yearController.text.trim()),
        'language': _languageController.text.trim(),
        'pages': int.tryParse(_pagesController.text.trim()),
        'price': double.tryParse(_priceController.text.trim()) ?? 0,
      };

      await BookService.saveBook(
        existingId: _isEditMode ? widget.existingBook!.id : null,
        data: bookData,
      );

      if (mounted) {
        await AppSnackbar.showSuccess(
          context,
          _isEditMode ? 'Book updated!' : 'Book added!',
        );
        if (mounted) Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) AppSnackbar.showError(context, e);
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    int maxLines = 1,
    TextInputType? keyboardType,
    String? hint,
    bool required = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              text: label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
              children: required
                  ? [
                      const TextSpan(
                        text: ' *',
                        style: TextStyle(color: AppColors.red),
                      ),
                    ]
                  : [],
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: controller,
            maxLines: maxLines,
            keyboardType: keyboardType,
            decoration: InputDecoration(hintText: hint),
          ),
        ],
      ),
    );
  }

  Widget _categoryDropdown() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text.rich(
            TextSpan(
              text: 'Category',
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
              children: [
                const TextSpan(
                  text: ' *',
                  style: TextStyle(color: AppColors.red),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<String>(
                value: _selectedCategory,
                isExpanded: true,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                hint: const Text(
                  'Select a category',
                  style: TextStyle(color: Colors.grey, fontSize: 14),
                ),
                items: categoryOptions
                    .map(
                      (cat) => DropdownMenuItem(value: cat, child: Text(cat)),
                    )
                    .toList(),
                onChanged: (value) => setState(() => _selectedCategory = value),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(_isEditMode ? 'Edit Book' : 'Add Book')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: GestureDetector(
                onTap: _pickImage,
                child: Container(
                  height: 170,
                  width: 120,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _imageBytes != null
                      ? Image.memory(_imageBytes!, fit: BoxFit.cover)
                      : (_existingCoverUrl != null
                            ? Image.network(
                                _existingCoverUrl!,
                                fit: BoxFit.cover,
                              )
                            : const Center(
                                child: Icon(
                                  Icons.add_a_photo_outlined,
                                  size: 32,
                                  color: AppColors.textSecondary,
                                ),
                              )),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                'Tap to change cover',
                style: TextStyle(fontSize: 12, color: Colors.grey[500]),
              ),
            ),
            const SizedBox(height: 24),

            _field(
              'Title',
              _titleController,
              hint: 'e.g. The Hobbit',
              required: true,
            ),
            _field(
              'Author',
              _authorController,
              hint: 'e.g. J.R.R. Tolkien',
              required: true,
            ),
            _categoryDropdown(),
            _field(
              'Description',
              _descriptionController,
              maxLines: 3,
              hint: 'A short summary of what this book is about',
            ),
            _field(
              'Total Copies',
              _copiesController,
              keyboardType: TextInputType.number,
              hint: 'e.g. 3',
            ),
            _field('ISBN', _isbnController, hint: 'e.g. 978-0-13-468599-1'),
            _field(
              'Publisher',
              _publisherController,
              hint: 'e.g. HarperCollins',
            ),
            _field(
              'Year Published',
              _yearController,
              keyboardType: TextInputType.number,
              hint: 'e.g. 2018',
            ),
            _field(
              'Language',
              _languageController,
              hint: 'e.g. English, Khmer',
            ),
            _field(
              'Pages',
              _pagesController,
              keyboardType: TextInputType.number,
              hint: 'e.g. 320',
            ),
            _field(
              'Shelf Location',
              _locationController,
              hint: 'e.g. Section A, Shelf 3',
            ),
            _field(
              'Replacement price (\$)',
              _priceController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              hint: 'e.g. 15.00',
            ),

            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: _isSaving
                  ? const Center(child: CircularProgressIndicator())
                  : ElevatedButton(
                      onPressed: _saveBook,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: Text(
                        _isEditMode ? 'Update Book' : 'Save Book',
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
