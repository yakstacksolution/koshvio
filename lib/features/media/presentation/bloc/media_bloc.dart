import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/usecases/usecase.dart';
import '../../domain/entities/media_entity.dart';
import '../../domain/usecases/delete_media.dart';
import '../../domain/usecases/get_media.dart';
import '../../domain/usecases/upload_media.dart';

// ── Events ─────────────────────────────────────────────────────────────

abstract class MediaEvent extends Equatable {
  const MediaEvent();

  @override
  List<Object?> get props => [];
}

class FetchMediaRequested extends MediaEvent {
  const FetchMediaRequested();
}

class UploadMediaRequested extends MediaEvent {
  final List<String> filePaths;
  const UploadMediaRequested(this.filePaths);

  @override
  List<Object> get props => [filePaths];
}

class DeleteMediaRequested extends MediaEvent {
  final MediaEntity item;
  const DeleteMediaRequested(this.item);

  @override
  List<Object> get props => [item];
}

class ClearMediaFeedback extends MediaEvent {
  const ClearMediaFeedback();
}

// ── State ──────────────────────────────────────────────────────────────

enum MediaStatus { initial, loading, success, failure }

class MediaState extends Equatable {
  final List<MediaEntity> items;
  final MediaStatus fetchStatus;
  final MediaStatus uploadStatus;

  /// Items created by the most recent successful upload, so the UI can
  /// auto-select them. Cleared by [ClearMediaFeedback].
  final List<MediaEntity> lastUploaded;
  final String? errorMessage;
  final String? successMessage;

  const MediaState({
    this.items = const [],
    this.fetchStatus = MediaStatus.initial,
    this.uploadStatus = MediaStatus.initial,
    this.lastUploaded = const [],
    this.errorMessage,
    this.successMessage,
  });

  MediaState copyWith({
    List<MediaEntity>? items,
    MediaStatus? fetchStatus,
    MediaStatus? uploadStatus,
    List<MediaEntity>? lastUploaded,
    String? errorMessage,
    String? successMessage,
  }) {
    return MediaState(
      items: items ?? this.items,
      fetchStatus: fetchStatus ?? this.fetchStatus,
      uploadStatus: uploadStatus ?? this.uploadStatus,
      lastUploaded: lastUploaded ?? this.lastUploaded,
      errorMessage: errorMessage,
      successMessage: successMessage,
    );
  }

  @override
  List<Object?> get props => [
    items,
    fetchStatus,
    uploadStatus,
    lastUploaded,
    errorMessage,
    successMessage,
  ];
}

// ── Bloc ───────────────────────────────────────────────────────────────

class MediaBloc extends Bloc<MediaEvent, MediaState> {
  final GetMedia getMedia;
  final UploadMedia uploadMedia;
  final DeleteMedia deleteMedia;

  MediaBloc({
    required this.getMedia,
    required this.uploadMedia,
    required this.deleteMedia,
  }) : super(const MediaState()) {
    on<FetchMediaRequested>(_onFetch);
    on<UploadMediaRequested>(_onUpload);
    on<DeleteMediaRequested>(_onDelete);
    on<ClearMediaFeedback>(_onClearFeedback);
  }

  Future<void> _onFetch(
    FetchMediaRequested event,
    Emitter<MediaState> emit,
  ) async {
    emit(state.copyWith(fetchStatus: MediaStatus.loading));
    final result = await getMedia(NoParams());
    result.fold(
      (failure) => emit(
        state.copyWith(
          fetchStatus: MediaStatus.failure,
          errorMessage: failure.message,
        ),
      ),
      (items) =>
          emit(state.copyWith(fetchStatus: MediaStatus.success, items: items)),
    );
  }

  Future<void> _onUpload(
    UploadMediaRequested event,
    Emitter<MediaState> emit,
  ) async {
    emit(state.copyWith(uploadStatus: MediaStatus.loading));
    final result = await uploadMedia(UploadMediaParams(event.filePaths));
    result.fold(
      (failure) => emit(
        state.copyWith(
          uploadStatus: MediaStatus.failure,
          errorMessage: failure.message,
        ),
      ),
      (created) => emit(
        state.copyWith(
          uploadStatus: MediaStatus.success,
          items: [...created, ...state.items],
          lastUploaded: created,
          successMessage: created.length == 1
              ? 'Media uploaded successfully.'
              : '${created.length} items uploaded successfully.',
        ),
      ),
    );
  }

  Future<void> _onDelete(
    DeleteMediaRequested event,
    Emitter<MediaState> emit,
  ) async {
    final result = await deleteMedia(DeleteMediaParams(event.item.id));
    result.fold(
      (failure) => emit(state.copyWith(errorMessage: failure.message)),
      (_) => emit(
        state.copyWith(
          items: state.items.where((item) => item.id != event.item.id).toList(),
          successMessage: 'Removed from media library.',
        ),
      ),
    );
  }

  void _onClearFeedback(ClearMediaFeedback event, Emitter<MediaState> emit) {
    emit(
      state.copyWith(
        uploadStatus: state.uploadStatus == MediaStatus.loading
            ? MediaStatus.loading
            : MediaStatus.initial,
        lastUploaded: const [],
      ),
    );
  }
}
