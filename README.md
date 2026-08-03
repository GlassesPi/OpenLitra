# OpenLitra

An experimental native SwiftUI controller for the Logitech Litra Beam LX on
iOS and macOS.

## Current milestone

The app performs transport discovery and exposes white-light controls:

- macOS locates the connected light through `IOHIDManager` using Logitech
  vendor ID `0x046D` and product ID `0xB903`, discovers the runtime feature
  index for HID++ feature `0x1990`, and reads the current light state.
- iOS scans for the light with CoreBluetooth, connects, and records its GATT
  services, characteristics, and Report Reference descriptors.
- Shared code constructs Logitech HID++ 2.0 extended reports for illumination
  feature `0x1990`.

On macOS, controls are enabled after the initial read-only state query succeeds.
The app can then change white-light power, brightness, and colour temperature.
The iOS transport remains in discovery mode until its HID Report
characteristics have been verified on a physical iPhone.

## Run

Open `OpenLitra.xcodeproj` in Xcode and select either **My Mac** or a connected
iPhone. On iPhone, put the Beam LX into pairing mode and ensure Logi Tune is not
actively holding the connection during the first test.

The iOS probe is intended to answer the key feasibility question: whether iOS
exposes the HID-over-GATT Report characteristics (`0x2A4D`) and their Report
Reference descriptors (`0x2908`) to CoreBluetooth.

## Tests

The unit tests verify the exact 20-byte HID++ report layout for:

- discovering feature `0x1990` through the HID++ root feature;
- white-light power;
- brightness in big-endian lumens;
- colour temperature in big-endian Kelvin.
