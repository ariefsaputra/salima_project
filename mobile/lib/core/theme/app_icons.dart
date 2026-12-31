import 'package:flutter/widgets.dart';

/// Ikon khas Salima. Gambarnya ada di `tool/icons/icons.mjs`, dan fontnya
/// dibuat dengan `tool/icons/build_fonts.py`.
///
/// Untuk versi dua warna, pakai `DuotoneIcon` dengan ikon garis dari sini.
abstract final class AppIcons {
  static const _line = 'SalimaIcons';
  static const _fill = 'SalimaIconsFill';

  static const arrowClockwise = IconData(0xe03d, fontFamily: _line);
  static const arrowCounterClockwise = IconData(0xe03e, fontFamily: _line);
  static const arrowLeft = IconData(0xe03b, fontFamily: _line);
  static const arrowRight = IconData(0xe03c, fontFamily: _line);
  static const bed = IconData(0xe030, fontFamily: _line);
  static const bellRinging = IconData(0xe00e, fontFamily: _line);
  static const bookOpen = IconData(0xe015, fontFamily: _line);
  static const bookOpenText = IconData(0xe016, fontFamily: _line);
  static const bookmarkSimple = IconData(0xe00b, fontFamily: _line);
  static const calendarDots = IconData(0xe00a, fontFamily: _line);
  static const caretDown = IconData(0xe03a, fontFamily: _line);
  static const caretLeft = IconData(0xe038, fontFamily: _line);
  static const caretRight = IconData(0xe039, fontFamily: _line);
  static const chartBar = IconData(0xe00c, fontFamily: _line);
  static const check = IconData(0xe040, fontFamily: _line);
  static const checkCircle = IconData(0xe042, fontFamily: _line);
  static const circle = IconData(0xe041, fontFamily: _line);
  static const clock = IconData(0xe005, fontFamily: _line);
  static const cloudSlash = IconData(0xe02a, fontFamily: _line);
  static const cloudSun = IconData(0xe012, fontFamily: _line);
  static const code = IconData(0xe035, fontFamily: _line);
  static const dawn = IconData(0xe00f, fontFamily: _line);
  static const downloadSimple = IconData(0xe028, fontFamily: _line);
  static const flag = IconData(0xe019, fontFamily: _line);
  static const funnel = IconData(0xe01f, fontFamily: _line);
  static const gear = IconData(0xe02f, fontFamily: _line);
  static const gpsFix = IconData(0xe02c, fontFamily: _line);
  static const graduationCap = IconData(0xe003, fontFamily: _line);
  static const handTap = IconData(0xe01e, fontFamily: _line);
  static const handsPraying = IconData(0xe007, fontFamily: _line);
  static const house = IconData(0xe000, fontFamily: _line);
  static const info = IconData(0xe031, fontFamily: _line);
  static const infinity = IconData(0xe034, fontFamily: _line);
  static const kaaba = IconData(0xe006, fontFamily: _line);
  static const listBullets = IconData(0xe020, fontFamily: _line);
  static const magnet = IconData(0xe033, fontFamily: _line);
  static const magnifyingGlass = IconData(0xe018, fontFamily: _line);
  static const mapPin = IconData(0xe02b, fontFamily: _line);
  static const mapTrifold = IconData(0xe02d, fontFamily: _line);
  static const microphone = IconData(0xe027, fontFamily: _line);
  static const moonStars = IconData(0xe014, fontFamily: _line);
  static const mosque = IconData(0xe002, fontFamily: _line);
  static const play = IconData(0xe021, fontFamily: _line);
  static const quotes = IconData(0xe01a, fontFamily: _line);
  static const quran = IconData(0xe001, fontFamily: _line);
  static const repeat = IconData(0xe025, fontFamily: _line);
  static const repeatOnce = IconData(0xe026, fontFamily: _line);
  static const signOut = IconData(0xe037, fontFamily: _line);
  static const squaresFour = IconData(0xe00d, fontFamily: _line);
  static const stack = IconData(0xe01b, fontFamily: _line);
  static const sun = IconData(0xe011, fontFamily: _line);
  static const sunrise = IconData(0xe010, fontFamily: _line);
  static const sunset = IconData(0xe013, fontFamily: _line);
  static const tafsir = IconData(0xe009, fontFamily: _line);
  static const tasbih = IconData(0xe008, fontFamily: _line);
  static const textAa = IconData(0xe01c, fontFamily: _line);
  static const textT = IconData(0xe01d, fontFamily: _line);
  static const translate = IconData(0xe017, fontFamily: _line);
  static const trash = IconData(0xe036, fontFamily: _line);
  static const user = IconData(0xe004, fontFamily: _line);
  static const warning = IconData(0xe032, fontFamily: _line);
  static const wifiHigh = IconData(0xe029, fontFamily: _line);
  static const x = IconData(0xe03f, fontFamily: _line);

  static const bookmarkSimpleFill = IconData(0xe00b, fontFamily: _fill);
  static const checkCircleFill = IconData(0xe042, fontFamily: _fill);
  static const graduationCapFill = IconData(0xe003, fontFamily: _fill);
  static const houseFill = IconData(0xe000, fontFamily: _fill);
  static const mapPinFill = IconData(0xe02b, fontFamily: _fill);
  static const mosqueFill = IconData(0xe002, fontFamily: _fill);
  static const pauseFill = IconData(0xe022, fontFamily: _fill);
  static const playFill = IconData(0xe021, fontFamily: _fill);
  static const quotesFill = IconData(0xe01a, fontFamily: _fill);
  static const quranFill = IconData(0xe001, fontFamily: _fill);
  static const skipBackFill = IconData(0xe023, fontFamily: _fill);
  static const skipForwardFill = IconData(0xe024, fontFamily: _fill);
  static const userFill = IconData(0xe004, fontFamily: _fill);
}
