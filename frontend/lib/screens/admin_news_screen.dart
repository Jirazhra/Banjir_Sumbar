import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../models/news_article.dart';
import '../services/admin_auth_client.dart';
import '../theme/app_theme.dart';
import '../services/report_photo_picker.dart';

class AdminNewsScreen extends StatefulWidget {
  const AdminNewsScreen({
    super.key,
    required this.client,
    required this.onSessionExpired,
  });
  final AdminAuthClient client;
  final VoidCallback onSessionExpired;

  @override
  State<AdminNewsScreen> createState() => _AdminNewsScreenState();
}

class _AdminNewsScreenState extends State<AdminNewsScreen> {
  final _search = TextEditingController();
  List<NewsArticle> _items = const [];
  String _query = '';
  String? _error;
  bool _loading = true;
  bool _expired = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_expired) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.client.fetchAdminNews();
      if (!mounted) return;
      setState(() {
        _items = items;
        _loading = false;
      });
    } on AdminAuthException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.statusCode == 401
            ? 'Sesi admin berakhir. Login kembali untuk melanjutkan.'
            : error.message;
        _expired = error.statusCode == 401;
      });
      if (error.statusCode == 401) {
        widget.onSessionExpired();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Berita admin gagal dimuat. Coba lagi.';
        });
      }
    }
  }

  List<NewsArticle> get _visible {
    final needle = _query.trim().toLowerCase();
    return _items
        .where(
          (item) =>
              needle.isEmpty ||
              '${item.title} ${item.sourceName}'.toLowerCase().contains(needle),
        )
        .toList();
  }

  Future<void> _edit({NewsArticle? item}) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AdminNewsFormScreen(
          client: widget.client,
          onSessionExpired: widget.onSessionExpired,
          article: item,
        ),
      ),
    );
    if (saved == true && mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final items = _visible;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1050),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final search = TextField(
                    key: const Key('admin-news-search'),
                    controller: _search,
                    onChanged: (value) => setState(() => _query = value),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      labelText: 'Cari judul atau sumber',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  );
                  final actions = Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton.filledTonal(
                        key: const Key('admin-news-refresh'),
                        tooltip: 'Muat ulang',
                        onPressed: _loading ? null : _load,
                        icon: const Icon(Icons.refresh),
                      ),
                      const SizedBox(width: 6),
                      FilledButton.icon(
                        key: const Key('admin-news-add'),
                        onPressed: _loading ? null : () => _edit(),
                        icon: const Icon(Icons.add),
                        label: const Text('Tambah Berita'),
                      ),
                    ],
                  );
                  return constraints.maxWidth < 560
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            search,
                            const SizedBox(height: 8),
                            actions,
                          ],
                        )
                      : Row(
                          children: [
                            Expanded(child: search),
                            const SizedBox(width: 10),
                            actions,
                          ],
                        );
                },
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        key: Key('admin-news-loading'),
                      ),
                    )
                  : _error != null
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              _error!,
                              key: const Key('admin-news-error'),
                              textAlign: TextAlign.center,
                            ),
                            if (!_expired) ...[
                              const SizedBox(height: 12),
                              FilledButton.icon(
                                key: const Key('admin-news-retry'),
                                onPressed: _load,
                                icon: const Icon(Icons.refresh),
                                label: const Text('Coba lagi'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    )
                  : items.isEmpty
                  ? Center(
                      child: Card(
                        key: const Key('admin-news-empty'),
                        child: Padding(
                          padding: const EdgeInsets.all(22),
                          child: Text(
                            _items.isEmpty ? 'Belum ada berita yang dikelola.' : 'Tidak ada berita yang cocok dengan pencarian.',
                          ),
                        ),
                      ),
                    )
                  : ListView.builder(
                      key: const Key('admin-news-list'),
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final item = items[index];
                        return Card(
                          key: Key('admin-news-${item.id}'),
                          child: ListTile(
                            leading: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: SizedBox(
                                width: 56,
                                height: 56,
                                child: Image.network(
                                  item.imageUrl.toString(),
                                  headers: item.hasUploadedImage
                                      ? widget.client.authHeaders
                                      : const {},
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) =>
                                      const Icon(
                                        Icons.image_not_supported_outlined,
                                      ),
                                ),
                              ),
                            ),
                            title: Text(
                              item.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              '${item.sourceName} • ${item.isPublished ? 'Terbit' : 'Draft'}',
                            ),
                            trailing: const Icon(Icons.edit_outlined),
                            onTap: () => _edit(item: item),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class AdminNewsFormScreen extends StatefulWidget {
  const AdminNewsFormScreen({
    super.key,
    required this.client,
    required this.onSessionExpired,
    this.article,
  });
  final AdminAuthClient client;
  final VoidCallback onSessionExpired;
  final NewsArticle? article;

  @override
  State<AdminNewsFormScreen> createState() => _AdminNewsFormScreenState();
}

class _AdminNewsFormScreenState extends State<AdminNewsFormScreen> {
  final _form = GlobalKey<FormState>();
  late final _title = TextEditingController(text: widget.article?.title);
  late final _summary = TextEditingController(text: widget.article?.summary);
  late final _image = TextEditingController(
    text: widget.article?.hasUploadedImage == true
        ? ''
        : widget.article?.imageUrl.toString(),
  );
  late final _source = TextEditingController(text: widget.article?.sourceName);
  late final _url = TextEditingController(
    text: widget.article?.articleUrl.toString(),
  );
  late String _status = widget.article?.status ?? 'draft';
  bool _saving = false;
  String? _error;
  Map<String, String> _fieldErrors = const {};
  ReportPhotoSelection? _selectedImage;
  final _picker = ImagePicker();

  @override
  void dispose() {
    for (final controller in [_title, _summary, _image, _source, _url]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _required(String? value, String field, {int max = 500}) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return '$field wajib diisi.';
    if (text.length > max) return '$field maksimal $max karakter.';
    return null;
  }

  String? _validWebUrl(String? value, String field) {
    final required = _required(value, field, max: 2048);
    if (required != null) return required;
    final uri = Uri.tryParse(value!.trim());
    if (uri == null ||
        !uri.isAbsolute ||
        !['http', 'https'].contains(uri.scheme.toLowerCase()) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        (uri.hasPort && (uri.port < 1 || uri.port > 65535))) {
      return '$field harus berupa URL http atau https yang valid.';
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving || !(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
      _fieldErrors = const {};
    });
    final payload = <String, Object?>{
      if (widget.article != null) 'id': widget.article!.id,
      'title': _title.text.trim(),
      'summary': _summary.text.trim(),
      'image_url': _selectedImage == null ? _image.text.trim() : '',
      'source_name': _source.text.trim(),
      'article_url': _url.text.trim(),
      'status': _status,
    };
    try {
      if (widget.article == null) {
        await widget.client.createNews(
          payload..remove('id'),
          image: _selectedImage,
        );
      } else {
        await widget.client.updateNews(payload, image: _selectedImage);
      }
      if (mounted) Navigator.of(context).pop(true);
    } on AdminAuthException catch (error) {
      if (!mounted) return;
      if (error.statusCode == 401) {
        widget.onSessionExpired();
        return;
      }
      setState(() {
        _error = error.message;
        _fieldErrors = error.fieldErrors;
      });
    } catch (_) {
      if (mounted) setState(() => _error = 'Berita gagal disimpan. Coba lagi.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leading: IconButton(
        key: const Key('admin-news-form-back'),
        tooltip: 'Kembali',
        onPressed: () => Navigator.of(context).maybePop(),
        icon: const Icon(Icons.arrow_back),
      ),
      title: Text(widget.article == null ? 'Tambah Berita' : 'Edit Berita'),
      backgroundColor: AppTheme.primary,
      foregroundColor: Colors.white,
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              _input(
                _title,
                'Judul',
                'admin-news-title',
                maxLength: 180,
                validator: (value) => _required(value, 'Judul', max: 180),
                errorText: _fieldErrors['title'],
              ),
              const SizedBox(height: 12),
              _input(
                _summary,
                'Ringkasan singkat',
                'admin-news-summary',
                maxLength: 600,
                maxLines: 3,
                validator: (value) => _required(value, 'Ringkasan', max: 600),
                errorText: _fieldErrors['summary'],
              ),
              const SizedBox(height: 12),
              _input(
                _image,
                'URL gambar langsung (opsional jika unggah)',
                'admin-news-image-url',
                maxLength: 2048,
                keyboardType: TextInputType.url,
                validator: (value) =>
                    _selectedImage != null ||
                        (widget.article != null &&
                            value?.trim().isEmpty == true)
                    ? null
                    : _validWebUrl(value, 'URL gambar'),
                errorText: _fieldErrors['image_url'],
                onChanged: (_) => setState(() {}),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 4, bottom: 8),
                child: Text(
                  'Masukkan URL file gambar langsung (misalnya .jpg, .png, atau .webp), bukan URL halaman artikel. Jika situs sumber menolak gambar dimuat, unggah file gambar dari perangkat.',
                ),
              ),
              _imagePreview(),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  key: const Key('admin-news-upload-image'),
                  onPressed: _saving ? null : _pickImage,
                  icon: const Icon(Icons.upload_file),
                  label: Text(
                    _selectedImage == null
                        ? 'Unggah gambar'
                        : 'Ganti gambar unggahan',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _input(
                _source,
                'Nama sumber',
                'admin-news-source',
                maxLength: 120,
                validator: (value) => _required(value, 'Nama sumber', max: 120),
                errorText: _fieldErrors['source_name'],
              ),
              const SizedBox(height: 12),
              _input(
                _url,
                'URL artikel sumber',
                'admin-news-article-url',
                maxLength: 2048,
                keyboardType: TextInputType.url,
                validator: (value) => _validWebUrl(value, 'URL artikel'),
                errorText: _fieldErrors['article_url'],
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: const Key('admin-news-status'),
                initialValue: _status,
                decoration: InputDecoration(
                  labelText: 'Status',
                  border: const OutlineInputBorder(),
                  errorText: _fieldErrors['status'],
                ),
                items: const [
                  DropdownMenuItem(value: 'draft', child: Text('Draft')),
                  DropdownMenuItem(value: 'published', child: Text('Terbit')),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _status = value ?? _status),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    key: const Key('admin-news-form-error'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 18),
              FilledButton(
                key: const Key('admin-news-save'),
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Text(
                        _status == 'published'
                            ? 'Simpan dan Terbitkan'
                            : 'Simpan Draft',
                      ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _input(
    TextEditingController controller,
    String label,
    String key, {
    int maxLength = 500,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    String? errorText,
    ValueChanged<String>? onChanged,
  }) => TextFormField(
    key: Key(key),
    controller: controller,
    keyboardType: keyboardType,
    maxLength: maxLength,
    maxLines: maxLines,
    onChanged: onChanged,
    validator: validator ?? (errorText == null ? null : (_) => errorText),
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      errorText: errorText,
    ),
  );

  Future<void> _pickImage() async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (file == null || !mounted) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() {
      _selectedImage = ReportPhotoSelection(bytes: bytes, name: file.name);
      _image.clear();
    });
  }

  Widget _imagePreview() {
    if (_selectedImage != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.memory(
          _selectedImage!.bytes,
          height: 150,
          width: double.infinity,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) =>
              const Text('Gambar unggahan tidak dapat dipratinjau.'),
        ),
      );
    }
    final uri = Uri.tryParse(
      _image.text.trim().isEmpty && widget.article?.hasUploadedImage == true
          ? widget.article!.imageUrl.toString()
          : _image.text.trim(),
    );
    if (uri == null ||
        !uri.isAbsolute ||
        !['http', 'https'].contains(uri.scheme.toLowerCase()) ||
        uri.host.isEmpty) {
      return const Text(
        'Pratinjau gambar muncul setelah URL gambar langsung diisi.',
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        height: 150,
        width: double.infinity,
        child: Image.network(
          uri.toString(),
          headers:
              widget.article?.hasUploadedImage == true &&
                  _image.text.trim().isEmpty
              ? widget.client.authHeaders
              : const {},
          fit: BoxFit.cover,
          loadingBuilder: (_, child, progress) => progress == null
              ? child
              : const Center(child: CircularProgressIndicator()),
          errorBuilder: (_, _, _) => const ColoredBox(
            color: Color(0xFFE1EAF3),
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Pratinjau gagal dimuat. Sumber gambar mungkin tidak dapat diakses browser atau menolak hotlink. Gunakan unggah gambar.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
