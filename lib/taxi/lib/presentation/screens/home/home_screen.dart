import '../../../core/route/route.dart';
import 'dart:io';
import 'package:cosmetic_store/taxi/lib/core/utils/dimensions.dart';
import 'package:cosmetic_store/taxi/lib/core/utils/my_color.dart';
import 'package:cosmetic_store/taxi/lib/data/controller/home/home_controller.dart';
import 'package:cosmetic_store/taxi/lib/data/controller/location/app_location_controller.dart';
import 'package:cosmetic_store/taxi/lib/data/repo/home/home_repo.dart';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cosmetic_store/taxi/lib/presentation/components/divider/custom_spacer.dart';
import 'package:cosmetic_store/taxi/lib/presentation/screens/dashboard/dashboard_background.dart';
import 'package:cosmetic_store/taxi/lib/presentation/screens/home/widgets/home_app_bar.dart';
import 'package:cosmetic_store/taxi/lib/presentation/screens/home/widgets/home_body.dart';

import 'widgets/location_pickup_widget.dart';

class HomeScreen extends StatefulWidget {
  final GlobalKey<ScaffoldState>? dashBoardScaffoldKey;

  const HomeScreen({super.key, this.dashBoardScaffoldKey});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  double appBarSize = 90.0;
  String? _announcedRide;

  void _offerToResume(HomeController controller) {
    final ride = controller.runningRide;
    if (!mounted || ModalRoute.of(context)?.isCurrent != true ||
        !['2', '3'].contains(ride.status) || ride.id == null || ride.id == _announcedRide) return;
    _announcedRide = ride.id;
    ModalRoute<dynamic>? sheetRoute;
    bool continuing = false;
    showModalBottomSheet<bool>(
      context: context, showDragHandle: true, useSafeArea: true,
      builder: (sheet) {
        sheetRoute = ModalRoute.of(sheet);
        return Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          CircleAvatar(backgroundColor: MyColor.primaryColor, child: const Icon(Icons.local_taxi, color: Colors.white)),
          const SizedBox(height: 12),
          Text('لديك رحلة نشطة', style: Theme.of(sheet).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(ride.status == '2' ? 'السائق بطريقه إلى موقع الصعود' : 'تابع موقع السائق ومسار رحلتك'),
          const SizedBox(height: 18),
          FilledButton.icon(onPressed: () {
            if (continuing || sheetRoute?.isCurrent != true) return;
            continuing = true;
            Navigator.of(sheet).pop(true);
          },
              icon: const Icon(Icons.navigation_outlined), label: const Text('استمرار')),
        ]),
      );
      },
    ).then((open) async {
      await sheetRoute?.completed;
      if (open != true || !mounted || controller.runningRide.id != ride.id) return;
      await Get.toNamed(RouteHelper.rideDetailsScreen, arguments: ride.id);
      if (mounted) controller.loadData(shouldLoad: false);
    });
  }

  @override
  void initState() {
    Get.put(HomeRepo(apiClient: Get.find()));
    Get.put(AppLocationController());
    final controller = Get.put(
      HomeController(homeRepo: Get.find(), appLocationController: Get.find()),
    );
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    WidgetsBinding.instance.addPostFrameCallback((timeStamp) {
      controller.initialData(shouldLoad: true).then((_) => _offerToResume(controller));
      // جلب الخصومات المتاحة عند فتح الشاشة
      controller.getAvailableCoupons();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      final controller = Get.find<HomeController>();
      controller.loadData(shouldLoad: false).then((_) => _offerToResume(controller));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void openDrawer() {
    if (widget.dashBoardScaffoldKey != null) {
      widget.dashBoardScaffoldKey?.currentState?.openEndDrawer();
    }
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<HomeController>(
      builder: (controller) {
        return DashboardBackground(
          child: Scaffold(
            extendBody: true,
            backgroundColor: MyColor.transparentColor,
            extendBodyBehindAppBar: false,
            appBar: PreferredSize(
              preferredSize: Size.fromHeight(appBarSize),
              child: HomeScreenAppBar(
                controller: controller,
                openDrawer: openDrawer,
              ),
            ),
            body: Stack(
              children: [
                RefreshIndicator(
                  color: MyColor.primaryColor,
                  backgroundColor: MyColor.colorWhite,
                  onRefresh: () async {
                    controller.initialData(shouldLoad: true);
                    controller.getAvailableCoupons();
                  },
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: Dimensions.space16),
                    physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
                    child: Column(
                      children: [
                        if (['2', '3'].contains(controller.runningRide.status))
                          Card(
                            elevation: 4,
                            clipBehavior: Clip.antiAlias,
                            margin: const EdgeInsets.only(top: 8, bottom: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: MyColor.primaryColor,
                                child: const Icon(Icons.local_taxi, color: Colors.white),
                              ),
                              title: const Text('لديك رحلة نشطة'),
                              subtitle: Text(controller.runningRide.status == '2'
                                  ? 'السائق بطريقه إليك · تابع موقعه' : 'رحلتك جارية · تابع المسار'),
                              trailing: const Icon(Icons.arrow_forward_ios, size: 17),
                              onTap: () async {
                                await Get.toNamed(RouteHelper.rideDetailsScreen, arguments: controller.runningRide.id);
                                if (mounted) controller.loadData(shouldLoad: false);
                              },
                            ),
                          ),
                        LocationPickUpHomeWidget(controller: controller),
                        spaceDown(Dimensions.space20),

                        // هنا يتم استدعاء HomeBody (الشاشة التي تحتوي على البحث عن سائق)
                        HomeBody(controller: controller),

                        spaceDown(Dimensions.space20),
                      ],
                    ),
                  ),
                ),

                // زر الرجوع الخاص بالآيفون
                if (Platform.isIOS)
                  Positioned(
                    right: 0,
                    top: MediaQuery.of(context).size.height * 0.4,
                    child: GestureDetector(
                      onTap: () {
                        Navigator.of(context, rootNavigator: true).pop();
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 20),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade800.withOpacity(0.7),
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(20),
                            bottomLeft: Radius.circular(20),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.2),
                              blurRadius: 5,
                              offset: const Offset(-2, 0),
                            )
                          ],
                        ),
                        child: const Icon(
                          Icons.arrow_forward_ios,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}