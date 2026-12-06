# eShadow

Make a shadow play on one computer. Choose from 49 puppets and 12 scenery items, move the puppets by their joints, and record a performance. You can also turn a photograph or drawing into a puppet. The studio works offline and includes English and Greek.

## Open the app

If you received a built copy, extract the **whole application folder** and open `eshadow` on Linux or `eshadow.exe` on Windows. Keep the executable beside its data and libraries. You can start playing immediately with the included artwork.

### Build from source

Install Flutter 3.47 or newer with Dart 3.13 or newer. This project was tested with Flutter 3.50.1 on Linux. On Windows, install Visual Studio with the **Desktop development with C++** workload. [Flutter installation](https://docs.flutter.dev/install) · [Linux desktop setup](https://docs.flutter.dev/platform-integration/linux/setup) · [Windows desktop setup](https://docs.flutter.dev/platform-integration/windows/setup)

On Ubuntu, install the desktop build tools. The command also installs FFmpeg for MP4 export.

```sh
sudo apt update
sudo apt install git make clang cmake ninja-build pkg-config libgtk-3-dev libstdc++-12-dev ffmpeg
```

Run these commands in a terminal or PowerShell.

```sh
git clone https://github.com/kirisaki-momotaro/eShadow-LCE-Reimagined.git
cd eShadow-LCE-Reimagined
flutter doctor -v
flutter pub get
```

| | Launch the app | Build a copy to share |
| --- | --- | --- |
| Linux | `flutter run -d linux` | `flutter build linux --release` |
| Windows | `flutter run -d windows` | `flutter build windows --release` |

The first build downloads dependencies. The background-removal model, artwork, and physics engine are included in the app. **MP4 export** uses a local FFmpeg installation with the H.264 encoder `libx264`. On Windows, add its `bin` folder to PATH and reopen eShadow. To check the installation, run `ffmpeg -version`. AVI export works without FFmpeg.

To share a build, copy the complete Linux `build/linux/x64/release/bundle/` or Windows `build/windows/x64/runner/Release/` folder for an x64 build.

## Record your first play

```mermaid
flowchart LR
    A[Choose figures and scenery] --> B[Stage]
    B --> C[Record a take]
    C --> D[Video editor]
    D -->|Record another take| B
    D --> E[Export MP4 or AVI]
```

**1. Choose your cast.** Open **Figures** and click a puppet to add it. A check mark shows which puppets are on stage. Open **Scenery** to add a backdrop or prop, then choose **Stage**. Clicking a checked card again removes that item from the stage.

![Figure library showing the bundled shadow puppets](docs/images/gallery.webp)

**2. Arrange and perform.** Click a puppet or scenery item to see its controls in the row below navigation. Use **−** and **+** to change its size. Right-click a scenery item to access its controls, including pin and rotate. Click empty space to clear the selection. The stage stays in place as you switch between items.

![Stage with a selected item and its editing controls below navigation](docs/images/stage.webp)

Drag a puppet by the head, hand, or another part. The point you grab follows your pointer while the other parts swing at their joints. When you let go, it hangs from the point you held. On a touchscreen, different fingers can hold different puppets. Open **More → Stage layers** to change what appears in front or remove an item. Use **Expand stage** to perform full-screen and **Esc** to return.

**3. Record and edit.** Press **Record**, perform the scene, then stop. The saved-take confirmation keeps the stage in place, so you can start another take immediately. Open **Video editor**. Drag either edge of a take to trim it or drag its middle to move it. Place the playhead and choose **Split here** to cut. Use the timeline’s zoom buttons to see more of the video or work closer on individual frames. Gaps play as black frames. Choose **Clear timeline** and confirm to permanently delete every take in the editor. **Record another take** takes you back to the stage, and the next recording is appended to the project.

![Video editor showing a performance preview and its editable timeline](docs/images/video-editor.webp)

Choose **Export video**, select **MP4** or **AVI**, then choose a filename. New takes target 30 fps at 960 × 540. Older 20 fps takes retain their playback speed. Exports are silent and show only the stage artwork.

## Make your own puppet

```mermaid
flowchart LR
    A[Import and crop a photo] --> B[Keep or remove background]
    B --> C[Lasso pieces]
    C --> D[Move pieces and add joints]
    D --> E[Save to Figures]
```

![Figure builder with artwork on the editing canvas](docs/images/figure-builder.webp)

1. Choose **Figures → Create a figure** and drop a JPEG or PNG onto the builder. Give the figure a name. Use **Crop photo** if needed.
2. Keep the original or choose **Remove background**. Under **Clean up**, erase leftover background or brush back a detail you want to keep. All processing happens on the device.
3. Draw around each moving piece and lift to add it to the tray. Tap a thumbnail to highlight its outline on the drawing. Use the × on that thumbnail to remove the piece and cut it again. On short windows, **Undo last cut** sits beside the tray. A one-piece puppet can use the whole image.
4. Drag pieces together and tap where they overlap to add a joint. Tap a joint to remove it. Moving a piece brings it forward. Right-click it or press and hold to send it behind the others. **Back** and **Next** preserve the draft. Save the connected puppet to your library.

To create scenery, start from **Scenery**. Import and clean up the image, then save it as a backdrop or movable prop.

## Developer commands

Run `make help` for the Linux shortcuts. `make setup` fetches Dart packages, `make dev` launches eShadow, `make test` runs the Flutter tests, `make test-cutout` exercises background removal in the native app, and `make build` creates a release bundle. On Windows, use `flutter test` or `flutter test integration_test/cutout_test.dart -d windows`. See [the contributor guide](AGENTS.md).

The bundled artwork comes from the original eShadow project. [Original assets](https://github.com/kirisaki-momotaro/eShadow-LCE/tree/73e3fb27e380cfa05fe52e8436f169e4514d60c0/eshadow-LCE-platform/Assets/StreamingAssets) · [Artwork license](assets/licenses/eShadow-LCE-LICENSE.txt)
