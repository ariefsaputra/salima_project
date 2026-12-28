import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/models/surah.dart';
import '../providers/quran_provider.dart';
import '../widgets/surah_list_item.dart';

class SurahListScreen extends ConsumerStatefulWidget {
  const SurahListScreen({super.key});

  @override
  ConsumerState<SurahListScreen> createState() => _SurahListScreenState();
}

class _SurahListScreenState extends ConsumerState<SurahListScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Surah> _filterSurahs(List<Surah> surahs) {
    final query = _query.trim().toLowerCase();

    if (query.isEmpty) return surahs;

    return surahs.where((surah) {
      return surah.nameLatin.toLowerCase().contains(query) ||
          surah.name.toLowerCase().contains(query) ||
          surah.number.toString() == query;
    }).toList();
  }


  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      try {
        await ref
            .read(quranRepositoryProvider)
            .testSurahDetail();
      } catch (error) {
        debugPrint('Test API gagal: $error');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final surahAsync = ref.watch(surahListProvider);

    return Scaffold(
      backgroundColor: AppColors.warmIvory,
      appBar: AppBar(
        backgroundColor: AppColors.warmIvory,
        elevation: 0,
        title: const Text(
          'Al-Qur\'an',
          style: TextStyle(
            color: AppColors.forestGreen,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: surahAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(
            color: AppColors.forestGreen,
          ),
        ),
        error: (error, stackTrace) => _buildError(),
        data: (surahs) {
          final filteredSurahs = _filterSurahs(surahs);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(surahs.length),
              _buildSearchField(),
              Expanded(
                child: filteredSurahs.isEmpty
                    ? _buildEmptySearch()
                    : RefreshIndicator(
                  color: AppColors.forestGreen,
                  onRefresh: () async {
                    ref.invalidate(surahListProvider);
                    await ref.read(surahListProvider.future);
                  },
                  child: ListView.separated(
                    padding: const EdgeInsets.only(
                      top: 8,
                      bottom: 24,
                    ),
                    itemCount: filteredSurahs.length,
                    separatorBuilder: (_, _) => const Divider(
                      height: 1,
                      indent: 70,
                      endIndent: 20,
                      color: AppColors.border,
                    ),
                    itemBuilder: (context, index) {
                      final surah = filteredSurahs[index];

                      return SurahListItem(
                        surah: surah,
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                '${surah.nameLatin} dipilih. '
                                    'Halaman detail surah akan kita buat berikutnya.',
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildHeader(int totalSurahs) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Baca Al-Qur\'an',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Temukan surah dan lanjutkan perjalanan tilawahmu.',
            style: TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 18),
          Text(
            '$totalSurahs Surah',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.forestGreen,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: TextField(
        controller: _searchController,
        onChanged: (value) {
          setState(() => _query = value);
        },
        decoration: InputDecoration(
          hintText: 'Cari nama atau nomor surah...',
          hintStyle: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 13,
          ),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: AppColors.textSecondary,
          ),
          suffixIcon: _query.isNotEmpty
              ? IconButton(
            onPressed: () {
              _searchController.clear();
              setState(() => _query = '');
            },
            icon: const Icon(Icons.close_rounded),
          )
              : null,
          filled: true,
          fillColor: AppColors.surface,
          contentPadding: const EdgeInsets.symmetric(vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: AppColors.forestGreen),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptySearch() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.search_off_rounded,
              size: 42,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 12),
            const Text(
              'Surah tidak ditemukan',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Coba gunakan nama atau nomor surah.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.cloud_off_rounded,
              size: 42,
              color: AppColors.textSecondary,
            ),
            const SizedBox(height: 12),
            const Text(
              'Daftar surah belum dapat dimuat.',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => ref.invalidate(surahListProvider),
              icon: const Icon(Icons.refresh),
              label: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }
}