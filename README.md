# Himalayan Rally: Native Android Edition

A standalone 3D Android rally game built with **Godot 4.8**. It does not launch Chrome, a browser tab, or a WebView.

## Current build

- Landscape racing with touch steering, accelerator, brake, drift/handbrake, reset and pause.
- Three replaceable 3D vehicle assets: Himachal 4x4, Rally Pickup and Rally Hatch.
- A winding high-altitude mountain pass, textured asphalt/gravel, forest ground, pine trees, mountain silhouettes, guardrails and fog.
- Arcade rally handling, grip loss off-road, two AI rivals, chase camera, speed readout, timer and stage progress.
- Mobile renderer, ARM64 Android export preset and local assets. No runtime internet permission.

## Get the Android APK

Every push to `main` starts the **Build Android APK** workflow. When the workflow succeeds:
1. Open the repository's **Actions** tab.
2. Open the latest successful **Build Android APK** run.
3. Download the artifact named **Himalayan-Rally-Android-APK**.
4. Extract the APK from the downloaded GitHub artifact and install it on Android.

The artifact is a CI build output. This repository does not currently contain a prebuilt APK until that workflow has completed successfully.

## Controls

| Action | Touch | Keyboard |
|---|---|---|
| Steer | Left / right buttons | A / D or arrows |
| Accelerate | ACCEL | W / Up |
| Brake / reverse | BRAKE | S / Down |
| Handbrake / drift | DRIFT | Space |
| Recover vehicle | RESET | — |
| Pause | II | — |

## Upgradeable assets

```
assets/
  models/vehicles/    # GLB vehicles
  textures/           # asphalt, gravel, forest ground
scripts/
  main.gd
  vehicle_controller.gd
  world_generator.gd
tools/
  generate_assets.py  # reproducible GLB + texture generation
scenes/
  main.tscn
```

### Add or replace a vehicle

Put a `.glb` file in `assets/models/vehicles/`, then add its resource path and display name to the model arrays in `scripts/main.gd` and `scripts/vehicle_controller.gd`. Keep the vehicle facing local **-Z**, wheels near local **Y=0**, and overall length close to 4 metres for the current collider and camera.

The bundled cars are original generated game models with grouped PBR materials to reduce mobile draw calls. They are not scans or official models of real commercial vehicles. Higher-detail artist-made GLB files can replace them later without changing the driving controller.

## Local Android export

Install Godot 4.8 stable, its matching Android export templates, OpenJDK 17 and the Android SDK. Generate assets with `python3 tools/generate_assets.py`, open the project in Godot, configure the Android SDK path in Editor Settings, then export the **Android** preset.

## Performance

The project targets ARM64 and uses Godot's Mobile renderer, instanced trees and grouped vehicle materials. Real frame-rate, thermal and touch testing still needs to be done on the target device.