import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final networkStatusProvider = Provider<NetworkStatus>((ref) => NetworkStatus());

class NetworkStatus {
  /// True jika HP terhubung lewat Wi-Fi atau kabel, bukan data seluler.
  Future<bool> isOnWifi() async {
    final types = await Connectivity().checkConnectivity();
    return types.contains(ConnectivityResult.wifi) ||
        types.contains(ConnectivityResult.ethernet);
  }
}
