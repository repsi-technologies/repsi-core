import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/api/api_error.dart';
import '../../../core/providers/api_provider.dart';
import '../../../shared/models/member_model.dart';
import '../services/member_service.dart';

import '../../../l10n/l10n.dart';
class MemberListState {
  final bool isLoading;
  final List<MemberModel> members;
  final String searchQuery;
  final String selectedStatusFilter; // ALL, ACTIVE, EXPIRING, EXPIRED
  final String? section; // member section key; null = every section
  final String? errorMessage;
  final bool hasMore;
  final bool isLoadingMore;

  const MemberListState({
    this.hasMore = false,
    this.isLoadingMore = false,
    this.isLoading = false,
    this.members = const [],
    this.searchQuery = '',
    this.selectedStatusFilter = 'ALL',
    this.section,
    this.errorMessage,
  });

  MemberListState copyWith({
    bool? isLoading,
    List<MemberModel>? members,
    String? searchQuery,
    String? selectedStatusFilter,
    String? errorMessage,
    bool clearError = false,
    String? section,
    bool clearSection = false,
    bool? hasMore,
    bool? isLoadingMore,
  }) {
    return MemberListState(
      hasMore: hasMore ?? this.hasMore,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isLoading: isLoading ?? this.isLoading,
      members: members ?? this.members,
      searchQuery: searchQuery ?? this.searchQuery,
      selectedStatusFilter: selectedStatusFilter ?? this.selectedStatusFilter,
      section: clearSection ? null : (section ?? this.section),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final memberServiceProvider = Provider<MemberService>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return MemberService(apiClient: apiClient);
});

class MemberListNotifier extends StateNotifier<MemberListState> {
  final MemberService _service;

  MemberListNotifier({required MemberService service})
      : _service = service,
        super(const MemberListState()) {
    fetchMembers();
  }

  Future<void> fetchMembers() async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final list = await _service.getMembers(
        search: state.searchQuery,
        status: state.selectedStatusFilter,
        section: state.section,
        limit: _pageSize,
      );
      state = state.copyWith(isLoading: false, members: list, hasMore: list.length == _pageSize);
    } on ApiError catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: L10n.current.errorLoadMembers);
    }
  }

  static const _pageSize = 50;

  /// Appends the next page; a full page means there may be more.
  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    state = state.copyWith(isLoadingMore: true);
    try {
      final next = await _service.getMembers(
        search: state.searchQuery,
        status: state.selectedStatusFilter,
        section: state.section,
        skip: state.members.length,
        limit: _pageSize,
      );
      state = state.copyWith(
        isLoadingMore: false,
        members: [...state.members, ...next],
        hasMore: next.length == _pageSize,
      );
    } catch (_) {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
    fetchMembers();
  }

  void setSection(String? section) {
    state = section == null ? state.copyWith(clearSection: true) : state.copyWith(section: section);
    fetchMembers();
  }

  void setStatusFilter(String status) {
    state = state.copyWith(selectedStatusFilter: status);
    fetchMembers();
  }

  /// Throws [ApiError] so the form can show the server's reason ("already registered in your gym").
  Future<MemberModel> addMember(Map<String, dynamic> data) async {
    final newMember = await _service.createMember(data);
    state = state.copyWith(members: [newMember, ...state.members]);
    return newMember;
  }

  /// A change made elsewhere (a new photo) shown in the list without a refetch.
  void replace(MemberModel member) {
    state = state.copyWith(members: [for (final m in state.members) m.id == member.id ? member : m]);
  }

  Future<bool> updateMember(String id, Map<String, dynamic> data) async {
    try {
      final updated = await _service.updateMember(id, data);
      final updatedList = state.members.map((m) => m.id == id ? updated : m).toList();
      state = state.copyWith(members: updatedList);
      return true;
    } catch (e) {
      return false;
    }
  }

  Future<bool> deleteMember(String id) async {
    try {
      await _service.deleteMember(id);
      final updatedList = state.members.where((m) => m.id != id).toList();
      state = state.copyWith(members: updatedList);
      return true;
    } catch (e) {
      return false;
    }
  }
}

final memberListProvider = StateNotifierProvider<MemberListNotifier, MemberListState>((ref) {
  final service = ref.watch(memberServiceProvider);
  return MemberListNotifier(service: service);
});
