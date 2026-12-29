const _days = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Ahad'];

const _months = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

String dayName(DateTime date) => _days[date.weekday - 1];

/// Contoh: "29 Desember 2026".
String dateLabel(DateTime date) =>
    '${date.day} ${_months[date.month - 1]} ${date.year}';
