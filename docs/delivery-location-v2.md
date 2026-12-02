# Beytei restaurant delivery location V2

This branch keeps a single selected delivery destination in the foreground app.
It does not restore legacy automatic coordinates or pricing quotes from disk.
The existing restaurant/product/menu caches, promotions, and Woo order field
names remain separate from GPS.

## Behavior
- On first launch: ask for foreground permission once; never wait for GPS to
  navigate. On later launches/resume, silently measure if permitted.
- Manual pin and named home/work addresses are stored locally per selected city.
  A manual address stays selected until the customer changes it.
- GPS is accepted only with a real measurement timestamp and estimated accuracy
  <= 50 m, age <= 60 s. Approximate locations are map hints, never order evidence.
- Menu uses the same selected point and in-memory quote as cart/checkout.
  Moving the phone while browsing does not silently replace a priced address.
- Final checkout rechecks automatic location if needed and compares price and
  movement, including measurement uncertainty. If no reliable fix exists, the
  customer can explicitly confirm a map pin. A confirmed manual pin does not
  require GPS.
- The permission recovery dialog offers settings, manual map, and later.
  Returning from settings triggers a silent acquisition. Native MapLibre
  myLocationEnabled is disabled; the independent GPS button remains available.
- The existing order submission endpoint receives the selected coordinates and
  actual GPS metadata (manual pin has no fabricated accuracy).

## Verification (not executed in the connector environment)
```sh
flutter pub get
flutter analyze lib/services/verified_delivery_location.dart lib/beytei_re/re.dart lib/pages/home_flow/sections_page_widget.dart lib/main.dart
flutter test test/verified_delivery_location_test.dart
```

## Device acceptance tests
1. Fresh install: deny location; browse sections, restaurant, legacy and modern
   market, add items, cart. No modal lock, no crash. Tap current location, deny
   again; recovery dialog offers settings and manual map.
2. Android old/approximate-only: set a pin on map without native location layer;
   confirm at sufficient zoom. Menu fee and cart/checkout fee must match for
   unchanged offer and pricing. Cancel the map: do not adopt its initial point.
3. Deny permanently, tap current location, open application settings, grant
   while-in-use, return. Reacquire without closing the current screen (assuming
   the OS has not killed the process). Verify map fallback still works.
4. Accurate permission: open sections and immediately enter a menu; products
   show while location is measured. Menu and checkout should use one quote.
5. Move several km while a cart is active: checkout offers current location or
   confirmed map; no order is sent before reviewing the new destination/price.
6. Manually select home while elsewhere; background GPS must not replace it.
   Restart the app; home address remains selectable without GPS.
7. Switch selected city, restaurant, cart coupon, joint/free-delivery campaign,
   wallet/rewards; verify the selected destination and exact final charges.
8. Compare the final Woo order's _shipping_lat/_shipping_lng with Laravel
   destination_lat/destination_lng and the driver's pin. No server change here.
9. Deny permissions mid-session or turn off GPS: cannot silently submit a stale
   automatic fix. Explicit map confirmation remains available.
10. Check slow device, network offline, map tile load failure, and application
    lifecycle transitions. Physical-device tests are required before release.
