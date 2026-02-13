// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zabi/controller/quran_settings_controller.dart';
import 'package:zabi/util/app_constants.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class NearbyMosqueController extends GetxController {
  GlobalKey<FormState> nearbyMosqueFormKey = GlobalKey<FormState>();

// Get Address Variable =====>
  var location = '';
  double? latitude;
  double? longitude;
  RxString currentAddress = '--'.obs;
  late StreamSubscription<Position> streamSubscription;
  late LocationSettings locationSettings;
  RxBool isLocationDenied = false.obs;

// local variable
  var userLocation = ''.obs;
  var places = [].obs;
  RxBool isLoading = false.obs;
  List<String> splitKm = [];
  int kmToRadious = 2;

  var km = '2  KM'.obs;

  @override
  void onInit() {
    super.onInit();
    // getLocation();
    loadKmDropdownValue(km.value);
  }

  Future<void> getLocation() async {
    bool serviceEnabled = false;
    SharedPreferences prefs = await SharedPreferences.getInstance();
    LocationPermission permission;

    // Check if location services are enabled
    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      // If not enabled, prompt user to enable location services
      await Geolocator.openLocationSettings();
      return;
    }

    // Check location permission status
    permission = await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      // If permission is denied, request permission from the user
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        //   If permission is still denied, show a message to the user using GetX's Snackbar
        Get.snackbar(
          'location_permission_denied'.tr,
          "for_getting_Automatic_Prayer_Time_Nearby_Mosque_Qibla_Compass_need_to_enable_location_permission"
              .tr,
          snackPosition: SnackPosition.TOP,
          duration: const Duration(seconds: 2),
          colorText: Colors.white,
          backgroundColor: Colors.red.withOpacity(0.7),
          dismissDirection: DismissDirection.horizontal,
        );

        await prefs.setBool("isLocationDenied", true);
        bool? storedFontSize = prefs.getBool("isLocationDenied");
        if (storedFontSize != null) {
          isLocationDenied.value = storedFontSize;
        }

        return;
      }
    } else if (permission == LocationPermission.deniedForever) {
      // If permission is permanently denied, show a message to the user using GetX's Snackbar
      Get.snackbar(
        'location_Permission_Denied_Forever'.tr,
        "for_getting_Automatic_Prayer_Time_Nearby_Mosque_Qibla_Compass_need_to_enable_location_permission"
            .tr,
        snackPosition: SnackPosition.TOP,
        duration: const Duration(seconds: 4),
        colorText: Colors.white,
        backgroundColor: Colors.red.withOpacity(0.9),
        dismissDirection: DismissDirection.horizontal,
        mainButton: TextButton(
          onPressed: () {
            openAppSettings();
          },
          child: const Icon(
            Icons.add_location_outlined,
            size: 24,
            color: Colors.white,
          ),
        ),
      );
      await prefs.setBool("isLocationDenied", true);
      bool? storedFontSize = prefs.getBool("isLocationDenied");
      if (storedFontSize != null) {
        isLocationDenied.value = storedFontSize;
      }
      return;
    }

    // If permission is granted, retrieve the current position

    if (serviceEnabled) {
      try {
        Position position = await Geolocator.getCurrentPosition(
            desiredAccuracy: LocationAccuracy.high);
        userLocation.value = '${position.latitude},${position.longitude}';
        debugPrint("Location obtained: ${userLocation.value}");
        // Automatically search for nearby mosques after getting location
        await searchNearbyPlaces();
        update();
      } catch (e) {
        await prefs.setBool("isLocationDenied", true);
        bool? storedFontSize = prefs.getBool("isLocationDenied");
        if (storedFontSize != null) {
          isLocationDenied.value = storedFontSize;
        }

        Get.snackbar(
          'location_Permission_Denied_Forever'.tr,
          "for_getting_Automatic_Prayer_Time_Nearby_Mosque_Qibla_Compass_need_to_enable_location_permission"
              .tr,
          snackPosition: SnackPosition.TOP,
          duration: const Duration(seconds: 4),
          colorText: Colors.white,
          backgroundColor: Colors.red.withOpacity(0.9),
          dismissDirection: DismissDirection.horizontal,
          mainButton: TextButton(
            onPressed: () {
              openAppSettings();
            },
            child: const Icon(
              Icons.add_location_outlined,
              size: 24,
              color: Colors.white,
            ),
          ),
        );
      }
    }
  }

  Future<void> searchNearbyPlaces() async {
    // Check if location is available
    if (userLocation.value.isEmpty) {
      debugPrint("Cannot search nearby mosques: Location not available yet");
      return;
    }

    // map api key - use from AppConstants
    String apiKey = AppConstants.MAPS_API_KEY;
    
    // Fallback to backend settings if needed
    try {
      final backendKey = Get.find<SettingsController>()
              .mosqueSettingsApiData
              ?.data
              ?.googleMapKey;
      if (backendKey != null && backendKey.isNotEmpty) {
        apiKey = backendKey;
      }
    } catch (e) {
      // Use AppConstants key if backend settings not available
      debugPrint("Using AppConstants Google Maps API key");
    }
    
    SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool("isLocationDenied", false);
    bool? storedFontSize = prefs.getBool("isLocationDenied");
    if (storedFontSize != null) {
      isLocationDenied.value = storedFontSize;
    }
    
    try {
      isLoading(true);

      debugPrint("Searching nearby mosques...");
      debugPrint("Location: ${userLocation.value}");
      debugPrint("Radius: ${1000 * kmToRadious} meters");
      debugPrint("Map API key: ${apiKey.substring(0, 10)}...");
      
      var url =
          '${AppConstants.NEARBY_MOSQUE_URL}/json?location=${userLocation.value}&radius=${1000 * kmToRadious}&type=mosque&key=$apiKey';
      
      debugPrint("Making request to Google Maps API...");
      var response = await http.get(Uri.parse(url));
      debugPrint("Response status: ${response.statusCode}");
      
      var decoded = json.decode(response.body);
      debugPrint("Response body: ${response.body.substring(0, response.body.length > 200 ? 200 : response.body.length)}...");
      
      if (decoded['status'] == 'OK') {
        places.value = decoded['results'];
        debugPrint("✅ Found ${places.length} mosques nearby");
      } else {
        debugPrint("❌ Google Maps API Error: ${decoded['status']}");
        if (decoded['error_message'] != null) {
          debugPrint("Error message: ${decoded['error_message']}");
        }
        // Show error to user
        Get.snackbar(
          'nearby_mosque_error'.tr,
          decoded['error_message'] ?? 'Could not fetch nearby mosques',
          snackPosition: SnackPosition.BOTTOM,
          duration: const Duration(seconds: 3),
        );
      }
    } catch (e) {
      if (kDebugMode) {
        print("❌ Near By Mosque API Error: $e");
      }
      Get.snackbar(
        'error'.tr,
        'Failed to search nearby mosques: $e',
        snackPosition: SnackPosition.BOTTOM,
        duration: const Duration(seconds: 3),
      );
    } finally {
      isLoading(false);
    }
  }

// search by distance function
  void loadKmDropdownValue(String newValue) async {
    km.value = newValue;
    splitKm = km.split(" ");
    kmToRadious = int.parse(splitKm[0]);
    update();
  }
}
