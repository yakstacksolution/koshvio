import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/koshvio_theme.dart';
import '../../../core/utils/app_utils.dart';
import '../../../core/widgets/custom_button.dart';
import '../../../core/widgets/koshvio_dialog.dart';
import '../../../core/services/cloudinary_service.dart';
import '../../media/data/datasources/media_remote_data_source.dart';
import '../../media/data/repositories/media_repository_impl.dart';
import '../../media/domain/entities/media_entity.dart';
import '../../media/domain/usecases/delete_media.dart';
import '../../media/domain/usecases/get_media.dart';
import '../../media/domain/usecases/upload_media.dart';
import '../../media/presentation/bloc/media_bloc.dart';

class UploadRef {
  const UploadRef({this.id, required this.name, required this.remoteUrl});

  final String? id;
  final String name;
  final String remoteUrl;
}

Future<List<UploadRef>?> showVendorMediaLibrarySheet({
  required BuildContext context,
  required List<String> allowedExtensions,
  required bool allowMultiple,
  String title = 'Media Library',
  String subtitle = 'Select saved media or add new files for this section.',
  List<UploadRef> initiallySelected = const <UploadRef>[],
}) {
  return showModalBottomSheet<List<UploadRef>>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => SafeArea(
      top: false,
      bottom: true,
      child: MediaLibrarySheet(
        title: title,
        subtitle: subtitle,
        allowedExtensions: allowedExtensions,
        allowMultiple: allowMultiple,
        initiallySelected: initiallySelected,
      ),
    ),
  );
}

class MediaLibrarySheet extends StatefulWidget {
  const MediaLibrarySheet({
    super.key,
    required this.title,
    required this.subtitle,
    required this.allowedExtensions,
    required this.allowMultiple,
    required this.initiallySelected,
  });

  final String title;
  final String subtitle;
  final List<String> allowedExtensions;
  final bool allowMultiple;
  final List<UploadRef> initiallySelected;

  @override
  State<MediaLibrarySheet> createState() => _MediaLibrarySheetState();
}

class _MediaLibrarySheetState extends State<MediaLibrarySheet> {
  late final MediaBloc _mediaBloc;
  final Map<String, UploadRef> _selectedItems = <String, UploadRef>{};
  final Set<String> _knownRemoteKeys = <String>{};
  _LibraryFilter _filter = _LibraryFilter.all;
  bool _isAdding = false;
  bool _isCapturing = false;
  List<UploadRef> _pendingUploadFiles = const <UploadRef>[];

  @override
  void initState() {
    super.initState();
    _selectedItems.addEntries(
      widget.initiallySelected.map(
        (UploadRef item) => MapEntry(_itemKey(item), item),
      ),
    );
    _mediaBloc = MediaBloc(
      getMedia: GetMedia(_buildRepository()),
      uploadMedia: UploadMedia(_buildRepository()),
      deleteMedia: DeleteMedia(_buildRepository()),
    )..add(const FetchMediaRequested());
  }

  MediaRepositoryImpl _buildRepository() {
    return MediaRepositoryImpl(
      MediaRemoteDataSourceImpl(
        auth: FirebaseAuth.instance,
        firestore: FirebaseFirestore.instance,
        cloudinary: CloudinaryService(),
      ),
    );
  }

  @override
  void dispose() {
    _mediaBloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final Set<String> allowed = widget.allowedExtensions
        .map((String item) => item.toLowerCase())
        .toSet();

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Container(
        height: size.height * 0.85,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: BlocProvider<MediaBloc>.value(
          value: _mediaBloc,
          child: BlocListener<MediaBloc, MediaState>(
            listener: _onMediaStateChanged,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Column(
                children: <Widget>[
                  Container(
                    width: 64,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Expanded(
                    child: BlocBuilder<MediaBloc, MediaState>(
                      builder: (BuildContext context, MediaState mediaState) {
                        final List<UploadRef> libraryItems =
                            _buildLibraryItems(
                                  remoteItems: mediaState.items,
                                  allowedExtensions: allowed,
                                )
                                .where(
                                  (_LibraryItem item) =>
                                      _matchesFilter(item.file),
                                )
                                .map((item) => item.file)
                                .toList();

                        return Column(
                          children: <Widget>[
                            _CompactHeader(
                              title: widget.title,
                              subtitle: widget.subtitle,
                              itemCount: libraryItems.length,
                              selectedCount: _selectedItems.length,
                            ),
                            const SizedBox(height: 12),
                            _CompactActionRow(
                              activeFilter: _filter,
                              onFilterChanged: (value) =>
                                  setState(() => _filter = value),
                              onAddImages:
                                  _visibleImageExtensions(allowed).isEmpty
                                  ? null
                                  : () => _handleAddImagesFromGallery(
                                      allowMultiple: widget.allowMultiple,
                                    ),
                              onAddFiles:
                                  _visibleDocumentExtensions(allowed).isEmpty
                                  ? null
                                  : () => _handleAddFiles(
                                      _visibleDocumentExtensions(
                                        allowed,
                                      ).toList(),
                                      allowMultiple: true,
                                    ),
                              onAddFromCamera:
                                  _visibleImageExtensions(allowed).isEmpty
                                  ? null
                                  : _handleAddImageFromCamera,
                              isAddingImages: _isAdding,
                              isCapturing: _isCapturing,
                            ),
                            const SizedBox(height: 12),
                            Expanded(
                              child: _buildContent(
                                mediaState,
                                libraryItems,
                                allowed,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _BottomSelectionBar(
                              allowMultiple: widget.allowMultiple,
                              selectionCount: _selectedItems.length,
                              onConfirm: _selectedItems.isEmpty
                                  ? null
                                  : _submitSelection,
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    MediaState mediaState,
    List<UploadRef> libraryItems,
    Set<String> allowed,
  ) {
    if (mediaState.fetchStatus == MediaStatus.loading && libraryItems.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (libraryItems.isEmpty) {
      return _CompactEmptyState(
        onAddTap: _isAdding
            ? null
            : () => _handleAddFiles(allowed.toList(), allowMultiple: true),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.only(bottom: 10),
      itemCount: libraryItems.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemBuilder: (BuildContext context, int index) {
        final UploadRef entry = libraryItems[index];
        final bool isSelected = _selectedItems.containsKey(_itemKey(entry));

        return _CompactMediaCard(
          item: entry,
          isSelected: isSelected,
          onTap: () => _toggleSelection(entry),
          onRemove: entry.id != null ? () => _removeItem(entry) : null,
        );
      },
    );
  }

  void _onMediaStateChanged(BuildContext context, MediaState state) {
    final List<MediaEntity> newlyAddedRemote = _diffNewRemoteItems(state.items);
    _rememberRemoteItems(state.items);

    if (state.fetchStatus == MediaStatus.failure &&
        state.errorMessage != null &&
        state.errorMessage!.trim().isNotEmpty) {
      AppUtils.showSnackBar(context, MsgType.error, state.errorMessage!);
      _mediaBloc.add(const ClearMediaFeedback());
      return;
    }

    if (state.uploadStatus == MediaStatus.failure &&
        state.errorMessage != null &&
        state.errorMessage!.trim().isNotEmpty) {
      AppUtils.showSnackBar(context, MsgType.error, state.errorMessage!);
      _mediaBloc.add(const ClearMediaFeedback());
      setState(() {
        _isAdding = false;
        _isCapturing = false;
        _pendingUploadFiles = const <UploadRef>[];
      });
      return;
    }

    if (state.uploadStatus == MediaStatus.success &&
        _pendingUploadFiles.isNotEmpty) {
      final List<UploadRef> createdRefs = newlyAddedRemote
          .map(
            (MediaEntity item) =>
                UploadRef(id: item.id, name: item.name, remoteUrl: item.url),
          )
          .toList();

      setState(() {
        if (!widget.allowMultiple) {
          _selectedItems
            ..clear()
            ..addEntries(
              createdRefs.isNotEmpty
                  ? <MapEntry<String, UploadRef>>[
                      MapEntry(_itemKey(createdRefs.first), createdRefs.first),
                    ]
                  : <MapEntry<String, UploadRef>>[],
            );
        } else {
          for (final UploadRef ref in createdRefs) {
            _selectedItems[_itemKey(ref)] = ref;
          }
        }
        _pendingUploadFiles = const <UploadRef>[];
        _isAdding = false;
        _isCapturing = false;
      });

      if (state.successMessage != null &&
          state.successMessage!.trim().isNotEmpty) {
        AppUtils.showSnackBar(context, MsgType.success, state.successMessage!);
      }
      _mediaBloc.add(const ClearMediaFeedback());
    }
  }

  List<MediaEntity> _diffNewRemoteItems(List<MediaEntity> items) {
    return items
        .where(
          (MediaEntity item) => !_knownRemoteKeys.contains(_remoteKey(item)),
        )
        .toList();
  }

  void _rememberRemoteItems(List<MediaEntity> items) {
    for (final MediaEntity item in items) {
      _knownRemoteKeys.add(_remoteKey(item));
    }
  }

  String _remoteKey(MediaEntity item) {
    final String id = item.id.trim();
    if (id.isNotEmpty) return 'id:$id';
    return 'url:${item.url.trim()}';
  }

  bool _matchesFilter(UploadRef item) {
    switch (_filter) {
      case _LibraryFilter.all:
        return true;
      case _LibraryFilter.images:
        return _isImageFile(item);
      case _LibraryFilter.files:
        return !_isImageFile(item);
    }
  }

  void _toggleSelection(UploadRef item) {
    final String key = _itemKey(item);
    setState(() {
      if (!widget.allowMultiple) {
        _selectedItems
          ..clear()
          ..[key] = item;
        return;
      }

      if (_selectedItems.containsKey(key)) {
        _selectedItems.remove(key);
      } else {
        _selectedItems[key] = item;
      }
    });
  }

  Future<void> _handleAddFiles(
    List<String> extensions, {
    required bool allowMultiple,
  }) async {
    setState(() => _isAdding = true);

    try {
      final FilePickerResult? picked = await FilePicker.pickFiles(
        allowMultiple: allowMultiple,
        type: FileType.custom,
        allowedExtensions: extensions,
      );

      final List<UploadRef> files =
          picked?.paths
              .whereType<String>()
              .map(
                (String path) =>
                    UploadRef(name: path.split('/').last, remoteUrl: path),
              )
              .toList() ??
          const <UploadRef>[];

      if (!mounted) return;
      await _confirmAndUpload(files);
    } catch (_) {
      if (!mounted) return;
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Could not select files. Please try again.',
      );
      setState(() => _isAdding = false);
    }
  }

  Future<void> _handleAddImagesFromGallery({
    required bool allowMultiple,
  }) async {
    setState(() => _isAdding = true);

    try {
      final ImagePicker picker = ImagePicker();
      final List<XFile> pickedImages = allowMultiple
          ? await picker.pickMultiImage(imageQuality: 90)
          : <XFile>[
              if (await picker.pickImage(
                    source: ImageSource.gallery,
                    imageQuality: 90,
                  )
                  case final XFile image)
                image,
            ];

      if (!mounted) return;
      await _confirmAndUpload(
        pickedImages
            .map(
              (XFile image) =>
                  UploadRef(name: image.name, remoteUrl: image.path),
            )
            .toList(),
      );
    } catch (_) {
      if (!mounted) return;
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Could not select image. Please try again.',
      );
      setState(() => _isAdding = false);
    }
  }

  Future<void> _handleAddImageFromCamera() async {
    setState(() => _isCapturing = true);

    try {
      final ImagePicker picker = ImagePicker();
      final XFile? photo = await picker.pickImage(
        source: ImageSource.camera,
        imageQuality: 90,
      );

      if (!mounted) return;
      await _confirmAndUpload(
        photo == null
            ? const <UploadRef>[]
            : <UploadRef>[UploadRef(name: photo.name, remoteUrl: photo.path)],
        isCamera: true,
      );
    } catch (_) {
      if (!mounted) return;
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Could not open camera. Please try again.',
      );
      setState(() => _isCapturing = false);
    }
  }

  Future<void> _confirmAndUpload(
    List<UploadRef> files, {
    bool isCamera = false,
  }) async {
    if (!mounted) return;

    if (files.isEmpty) {
      setState(() {
        _isAdding = false;
        if (isCamera) _isCapturing = false;
      });
      return;
    }

    final List<UploadRef> uploadableFiles = files
        .where((UploadRef item) => _isLocalPath(item.remoteUrl))
        .toList();
    if (uploadableFiles.length != files.length) {
      AppUtils.showSnackBar(
        context,
        MsgType.error,
        'Selected file is not accessible from this device.',
      );
      setState(() {
        _isAdding = false;
        if (isCamera) _isCapturing = false;
      });
      return;
    }

    final bool confirmed = await _confirmUpload(uploadableFiles);
    if (!mounted) return;

    if (!confirmed) {
      setState(() {
        _isAdding = false;
        if (isCamera) _isCapturing = false;
      });
      return;
    }

    setState(() {
      _pendingUploadFiles = uploadableFiles;
    });
    _mediaBloc.add(
      UploadMediaRequested(
        uploadableFiles.map((UploadRef item) => item.remoteUrl).toList(),
      ),
    );
  }

  Future<bool> _confirmUpload(List<UploadRef> files) async {
    final bool isSingle = files.length == 1;
    final String fileLabel = isSingle
        ? files.first.name
        : '${files.length} files';
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return KoshvioDialog(
          title: 'Upload media',
          icon: Icons.cloud_upload_outlined,
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Upload'),
            ),
          ],
          child: Text(
            isSingle
                ? 'Do you want to upload "$fileLabel" to media library?'
                : 'Do you want to upload $fileLabel to media library?',
          ),
        );
      },
    );
    return result ?? false;
  }

  Future<void> _removeItem(UploadRef item) async {
    if (item.id == null) {
      _selectedItems.remove(_itemKey(item));
      setState(() {});
      return;
    }

    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return KoshvioDialog(
          title: 'Remove from media library',
          icon: Icons.delete_outline_rounded,
          accentColor: AppColors.danger,
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Remove'),
            ),
          ],
          child: Text(
            'Do you want to remove "${item.name}" from your saved collection?',
          ),
        );
      },
    );

    if (confirmed != true) return;

    _mediaBloc.add(
      DeleteMediaRequested(
        MediaEntity(
          id: item.id!,
          name: item.name,
          url: item.remoteUrl,
          publicId: '',
          createdAt: null,
        ),
      ),
    );
    setState(() => _selectedItems.remove(_itemKey(item)));
  }

  void _submitSelection() {
    Navigator.of(context).pop(_selectedItems.values.toList());
  }

  List<_LibraryItem> _buildLibraryItems({
    required List<MediaEntity> remoteItems,
    required Set<String> allowedExtensions,
  }) {
    final Map<String, _LibraryItem> entries = <String, _LibraryItem>{};

    for (final MediaEntity item in remoteItems) {
      final UploadRef upload = UploadRef(
        id: item.id,
        name: item.name,
        remoteUrl: item.url,
      );
      if (!_matchesAllowedExtensions(upload, allowedExtensions)) continue;
      entries[_itemKey(upload)] = _LibraryItem(file: upload, canRemove: true);
    }

    return entries.values.toList();
  }
}

class _LibraryItem {
  const _LibraryItem({required this.file, required this.canRemove});

  final UploadRef file;
  final bool canRemove;
}

class _CompactHeader extends StatelessWidget {
  const _CompactHeader({
    required this.title,
    required this.subtitle,
    required this.itemCount,
    required this.selectedCount,
  });

  final String title;
  final String subtitle;
  final int itemCount;
  final int selectedCount;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.secondary,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.photo_outlined,
              color: Colors.white,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: KoshvioTheme.getTextTheme(context).bodyTextSmall
                      ?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: KoshvioTheme.getTextTheme(
                    context,
                  ).bodyTextSmall?.copyWith(color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                '$itemCount items',
                style: KoshvioTheme.getTextTheme(context).bodyTextSmall
                    ?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
              ),
              const SizedBox(height: 4),
              Text(
                '$selectedCount selected',
                style: KoshvioTheme.getTextTheme(context).bodyTextSmall
                    ?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: AppColors.secondary,
                    ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CompactActionRow extends StatelessWidget {
  const _CompactActionRow({
    required this.activeFilter,
    required this.onFilterChanged,
    required this.onAddImages,
    required this.onAddFiles,
    required this.onAddFromCamera,
    required this.isAddingImages,
    required this.isCapturing,
  });

  final _LibraryFilter activeFilter;
  final ValueChanged<_LibraryFilter> onFilterChanged;
  final VoidCallback? onAddImages;
  final VoidCallback? onAddFiles;
  final VoidCallback? onAddFromCamera;
  final bool isAddingImages;
  final bool isCapturing;

  @override
  Widget build(BuildContext context) {
    final bool isLoading = isAddingImages || isCapturing;
    final bool hasAnyOption =
        onAddImages != null || onAddFiles != null || onAddFromCamera != null;
    final bool disabled = isLoading || !hasAnyOption;

    return Row(
      children: <Widget>[
        Expanded(
          child: CustomButton(
            text: 'Add Media',
            icon: Icons.add_photo_alternate_outlined,
            onPressed: disabled
                ? null
                : onAddImages ?? onAddFromCamera ?? onAddFiles,
            isLoading: isLoading,
            backgroundColor: AppColors.primary,
          ),
        ),
        const SizedBox(width: 10),
        _FilterMenuButton(
          activeFilter: activeFilter,
          onSelected: onFilterChanged,
        ),
      ],
    );
  }
}

class _FilterMenuButton extends StatelessWidget {
  const _FilterMenuButton({
    required this.activeFilter,
    required this.onSelected,
  });

  final _LibraryFilter activeFilter;
  final ValueChanged<_LibraryFilter> onSelected;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_LibraryFilter>(
      tooltip: 'Filter',
      onSelected: onSelected,
      itemBuilder: (BuildContext context) {
        return _LibraryFilter.values.map((_LibraryFilter filter) {
          final bool active = filter == activeFilter;
          return PopupMenuItem<_LibraryFilter>(
            value: filter,
            child: Row(
              children: <Widget>[
                Icon(
                  active
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_off_rounded,
                  size: 18,
                  color: active ? AppColors.secondary : AppColors.textSecondary,
                ),
                const SizedBox(width: 10),
                Text(
                  filter.label,
                  style: TextStyle(
                    color: active ? AppColors.primary : AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          );
        }).toList();
      },
      child: Container(
        height: 42,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.filter_list_rounded,
              size: 18,
              color: AppColors.primary,
            ),
            const SizedBox(width: 6),
            Text(
              activeFilter.label,
              style: KoshvioTheme.getTextTheme(context).bodyTextSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactEmptyState extends StatelessWidget {
  const _CompactEmptyState({required this.onAddTap});

  final VoidCallback? onAddTap;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                color: AppColors.border,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.perm_media_rounded,
                color: AppColors.textSecondary,
                size: 28,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'No media found',
              style: KoshvioTheme.getTextTheme(context).bodyTextLarge?.copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Add images or files to your library.',
              textAlign: TextAlign.center,
              style: KoshvioTheme.getTextTheme(
                context,
              ).bodyTextSmall?.copyWith(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            CustomButton(text: 'Add Media', onPressed: onAddTap),
          ],
        ),
      ),
    );
  }
}

class _CompactMediaCard extends StatelessWidget {
  const _CompactMediaCard({
    required this.item,
    required this.isSelected,
    required this.onTap,
    required this.onRemove,
  });

  final UploadRef item;
  final bool isSelected;
  final VoidCallback onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final bool isImage = _isImageFile(item);
    final bool remote = _isRemoteUrl(item.remoteUrl);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Ink(
          decoration: BoxDecoration(
            color: AppColors.card,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: isSelected ? AppColors.primary : AppColors.border,
            ),
          ),
          child: Stack(
            children: <Widget>[
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: isImage
                      ? remote
                            ? Image.network(
                                item.remoteUrl,
                                fit: BoxFit.cover,
                                cacheWidth: 300,
                                loadingBuilder: (context, child, progress) {
                                  if (progress == null) return child;
                                  return const Center(
                                    child: CircularProgressIndicator(),
                                  );
                                },
                                errorBuilder: (context, error, stackTrace) =>
                                    _placeholder(),
                              )
                            : Image.file(
                                File(item.remoteUrl),
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) =>
                                    _placeholder(),
                              )
                      : _placeholder(),
                ),
              ),
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.secondary : Colors.white,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: isSelected ? Colors.white : AppColors.border,
                      width: 1.4,
                    ),
                  ),
                  child: Icon(
                    isSelected ? Icons.check_rounded : Icons.circle_outlined,
                    size: 14,
                    color: isSelected ? Colors.white : AppColors.textSecondary,
                  ),
                ),
              ),
              if (onRemove != null)
                Positioned(
                  top: 8,
                  left: 8,
                  child: GestureDetector(
                    onTap: onRemove,
                    child: Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(
                        color: const Color.fromRGBO(0, 0, 0, 0.55),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Icon(
                        Icons.delete_outline,
                        size: 14,
                        color: Colors.white,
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

  Widget _placeholder() {
    return Container(
      color: AppColors.border,
      alignment: Alignment.center,
      child: Icon(_fileIcon(item), size: 28, color: AppColors.primary),
    );
  }
}

class _BottomSelectionBar extends StatelessWidget {
  const _BottomSelectionBar({
    required this.allowMultiple,
    required this.selectionCount,
    required this.onConfirm,
  });

  final bool allowMultiple;
  final int selectionCount;
  final VoidCallback? onConfirm;

  @override
  Widget build(BuildContext context) {
    final String titleText = selectionCount == 0
        ? 'No media selected'
        : '$selectionCount item${selectionCount == 1 ? '' : 's'} selected';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              titleText,
              style: KoshvioTheme.getTextTheme(context).bodyTextSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          SizedBox(
            height: 40,
            width: 156,
            child: CustomButton(
              text: allowMultiple ? 'Use Selected' : 'Use Item',
              icon: Icons.arrow_forward_rounded,
              onPressed: onConfirm,
              minHeight: 40,
              minWidth: 0,
              fontSize: 12,
              verticalPadding: 0,
            ),
          ),
        ],
      ),
    );
  }
}

enum _LibraryFilter {
  all('All'),
  images('Images'),
  files('Files');

  const _LibraryFilter(this.label);
  final String label;
}

bool _matchesAllowedExtensions(UploadRef item, Set<String> allowedExtensions) {
  return allowedExtensions.contains(_extensionFor(item));
}

bool _isImageFile(UploadRef item) {
  const Set<String> imageExtensions = <String>{
    'png',
    'jpg',
    'jpeg',
    'webp',
    'gif',
  };
  return imageExtensions.contains(_extensionFor(item));
}

Set<String> _visibleImageExtensions(Set<String> allowed) {
  return allowed.where((String item) {
    return const <String>{'png', 'jpg', 'jpeg', 'webp', 'gif'}.contains(item);
  }).toSet();
}

Set<String> _visibleDocumentExtensions(Set<String> allowed) {
  return allowed.where((String item) {
    return !_visibleImageExtensions(allowed).contains(item);
  }).toSet();
}

String _extensionFor(UploadRef item) {
  final String rawPath = item.remoteUrl.trim().isEmpty
      ? item.name
      : item.remoteUrl.trim();
  final String path = rawPath.split('?').first.toLowerCase();
  final int index = path.lastIndexOf('.');
  if (index == -1 || index == path.length - 1) return '';
  return path.substring(index + 1);
}

String _itemKey(UploadRef item) {
  if (item.id != null) return 'id:${item.id}';
  final String remoteUrl = item.remoteUrl.trim();
  if (remoteUrl.isNotEmpty) {
    return _isRemoteUrl(remoteUrl) ? 'remote:$remoteUrl' : 'local:$remoteUrl';
  }
  return 'name:${item.name}';
}

bool _isRemoteUrl(String value) {
  final String path = value.trim().toLowerCase();
  return path.startsWith('http://') || path.startsWith('https://');
}

bool _isLocalPath(String value) {
  final String path = value.trim();
  if (path.isEmpty || _isRemoteUrl(path)) return false;
  return File(path).existsSync();
}

IconData _fileIcon(UploadRef item) {
  switch (_extensionFor(item)) {
    case 'pdf':
      return Icons.picture_as_pdf_rounded;
    case 'doc':
    case 'docx':
      return Icons.description_rounded;
    case 'xls':
    case 'xlsx':
      return Icons.table_chart_rounded;
    case 'ppt':
    case 'pptx':
      return Icons.slideshow_rounded;
    case 'zip':
    case 'rar':
      return Icons.folder_zip_rounded;
    default:
      return Icons.insert_drive_file_rounded;
  }
}
