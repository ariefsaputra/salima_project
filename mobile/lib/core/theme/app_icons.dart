import 'package:flutter/widgets.dart';

/// Ikon Phosphor (phosphoricons.com, lisensi MIT) dari font resmi
/// `@phosphor-icons/web` 2.1.2.
///
/// Font dipakai langsung karena paket `phosphor_flutter` 2.1.0 menurunkan
/// `IconData`, yang sudah `final` di Flutter 3.50. Kode ikon lain ada di
/// `style.css` paket web tersebut.
abstract final class AppIcons {
  static const _regular = 'Phosphor';
  static const _fill = 'PhosphorFill';

  static const arrowClockwise = IconData(0xe036, fontFamily: _regular);
  static const arrowCounterClockwise = IconData(0xe038, fontFamily: _regular);
  static const arrowLeft = IconData(0xe058, fontFamily: _regular);
  static const arrowRight = IconData(0xe06c, fontFamily: _regular);
  static const bed = IconData(0xe0cc, fontFamily: _regular);
  static const bellRinging = IconData(0xe5e8, fontFamily: _regular);
  static const bookBookmark = IconData(0xe0e4, fontFamily: _regular);
  static const bookOpen = IconData(0xe0e6, fontFamily: _regular);
  static const bookOpenText = IconData(0xe8f2, fontFamily: _regular);
  static const bookmarkSimple = IconData(0xe0ea, fontFamily: _regular);
  static const calendarDots = IconData(0xe7b4, fontFamily: _regular);
  static const caretDown = IconData(0xe136, fontFamily: _regular);
  static const caretLeft = IconData(0xe138, fontFamily: _regular);
  static const caretRight = IconData(0xe13a, fontFamily: _regular);
  static const chartBar = IconData(0xe150, fontFamily: _regular);
  static const check = IconData(0xe182, fontFamily: _regular);
  static const checkCircle = IconData(0xe184, fontFamily: _regular);
  static const circle = IconData(0xe18a, fontFamily: _regular);
  static const clock = IconData(0xe19a, fontFamily: _regular);
  static const cloudSlash = IconData(0xe1b6, fontFamily: _regular);
  static const code = IconData(0xe1bc, fontFamily: _regular);
  static const compass = IconData(0xe1c8, fontFamily: _regular);
  static const downloadSimple = IconData(0xe20c, fontFamily: _regular);
  static const flag = IconData(0xe244, fontFamily: _regular);
  static const funnel = IconData(0xe266, fontFamily: _regular);
  static const gear = IconData(0xe270, fontFamily: _regular);
  static const gpsFix = IconData(0xedd6, fontFamily: _regular);
  static const graduationCap = IconData(0xe62c, fontFamily: _regular);
  static const handTap = IconData(0xec90, fontFamily: _regular);
  static const handsPraying = IconData(0xecc8, fontFamily: _regular);
  static const house = IconData(0xe2c2, fontFamily: _regular);
  static const info = IconData(0xe2ce, fontFamily: _regular);
  static const infinity = IconData(0xe634, fontFamily: _regular);
  static const listBullets = IconData(0xe2f2, fontFamily: _regular);
  static const magnet = IconData(0xe680, fontFamily: _regular);
  static const magnifyingGlass = IconData(0xe30c, fontFamily: _regular);
  static const mapPin = IconData(0xe316, fontFamily: _regular);
  static const mapTrifold = IconData(0xe31a, fontFamily: _regular);
  static const microphone = IconData(0xe326, fontFamily: _regular);
  static const moonStars = IconData(0xe58e, fontFamily: _regular);
  static const mosque = IconData(0xecee, fontFamily: _regular);
  static const play = IconData(0xe3d0, fontFamily: _regular);
  static const quotes = IconData(0xe660, fontFamily: _regular);
  static const repeat = IconData(0xe3f6, fontFamily: _regular);
  static const repeatOnce = IconData(0xe3f8, fontFamily: _regular);
  static const stack = IconData(0xe466, fontFamily: _regular);
  static const sun = IconData(0xe472, fontFamily: _regular);
  static const sunHorizon = IconData(0xe5b6, fontFamily: _regular);
  static const textAa = IconData(0xe6ee, fontFamily: _regular);
  static const textT = IconData(0xe48a, fontFamily: _regular);
  static const translate = IconData(0xe4a2, fontFamily: _regular);
  static const trash = IconData(0xe4a6, fontFamily: _regular);
  static const signOut = IconData(0xe42a, fontFamily: _regular);
  static const userCircle = IconData(0xe4c4, fontFamily: _regular);
  static const warning = IconData(0xe4e0, fontFamily: _regular);
  static const wifiHigh = IconData(0xe4ea, fontFamily: _regular);
  static const x = IconData(0xe4f6, fontFamily: _regular);

  static const bookOpenFill = IconData(0xe0e6, fontFamily: _fill);
  static const bookmarkSimpleFill = IconData(0xe0ea, fontFamily: _fill);
  static const checkCircleFill = IconData(0xe184, fontFamily: _fill);
  static const cloudSunFill = IconData(0xe540, fontFamily: _fill);
  static const graduationCapFill = IconData(0xe62c, fontFamily: _fill);
  static const houseFill = IconData(0xe2c2, fontFamily: _fill);
  static const mapPinFill = IconData(0xe316, fontFamily: _fill);
  static const moonFill = IconData(0xe330, fontFamily: _fill);
  static const mosqueFill = IconData(0xecee, fontFamily: _fill);
  static const pauseFill = IconData(0xe39e, fontFamily: _fill);
  static const playFill = IconData(0xe3d0, fontFamily: _fill);
  static const quotesFill = IconData(0xe660, fontFamily: _fill);
  static const skipBackFill = IconData(0xe5a4, fontFamily: _fill);
  static const skipForwardFill = IconData(0xe5a6, fontFamily: _fill);
  static const squaresFourFill = IconData(0xe464, fontFamily: _fill);
  static const sunFill = IconData(0xe472, fontFamily: _fill);
  static const sunHorizonFill = IconData(0xe5b6, fontFamily: _fill);
  static const userCircleFill = IconData(0xe4c4, fontFamily: _fill);
  static const moonStarsFill = IconData(0xe58e, fontFamily: _fill);
}
