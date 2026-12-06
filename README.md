# eShadow

eShadow is an offline shadow-puppet studio for desktop, available in English and Greek.

## Play and create

Open **Figures** to choose puppets, or **Scenery** to choose a backdrop or prop from the collection of 49 figures and 12 scenery items. Take your selection to the stage and drag a figure to perform. Selected cards stay checked. Choose a checked card again to remove that item from the stage.

Hold any part of a puppet to let it hang and swing under gravity. When you release the last finger, the point you held stays pinned to the stage and the limbs swing down under their own weight. Grab the puppet again to move the pin. Different fingers can hold different figures or different limbs of the same puppet.

Right-click or tap with two fingers to flip a figure or scenery. Shift+right-click or touch and hold scenery to pin or edit it. Its editing controls appear below the navigation bar. Click a figure or empty space to dismiss them. Scroll to resize scenery, drag with the right mouse button to turn it, or pinch and twist. Open the ellipsis beside **Record** and choose **Stage layers** to drag figures or scenery into front-to-back order or remove one from the stage.

Use the expand icon beside **Record** for a presentation. Press **Escape** or use the on-screen exit control to return. The red recording dot pulses during a take. Stopping appends the take to the video. A brief confirmation appears above the stage controls.

### Edit a performance

Open **Video editor** to play the takes in order. Drag the middle of a clip to move it or change the order. Drag either edge to trim. Other clips keep their positions when you trim, and empty stretches play and export as black frames. Move the playhead to the frame you want to split. You can extend a trimmed edge again up to the source or split boundary. Return to the stage to change the cast or scenery and record the next clip. The video project is saved on the device between sessions. New takes record at 960 × 540 with a 30 fps target. The editor also opens earlier 20 fps takes and preserves their playback speed. Exports are silent. Choose MP4 for H.264 playback or AVI for Motion JPEG. MP4 uses the local FFmpeg executable with libx264 support. Install FFmpeg on the desktop and make sure `ffmpeg -version` works from your PATH. AVI requires no external encoder. Frames come directly from the stage painter so menus, selection controls, and the recording indicator stay outside the video.

### Make a figure

1. Open **Create a figure**, drop a JPEG or PNG onto the builder, or choose **Open photo**. Give the figure a name. **Crop photo** lets you drag the frame around the part you want to keep. Reopen it and choose **Full photo** to restore the original framing.
2. Remove its background locally, then switch between **Original** and **Cutout** to compare. Choose **Clean up** to erase stray background pixels or restore detail with a brush. Adjust the brush size, undo strokes, and apply your changes. You can also keep the original or save the cutout as a transparent PNG.
3. On **Cut pieces**, drag the edge-assisted lasso around a moving piece. Lift to add it to the tray below the image, where you can remove or undo a cut. Use the whole image for a single-piece puppet.
4. On **Add joints**, drag pieces into place and tap where two pieces overlap to make a joint. Dragging a piece brings it to the front. Right-click it, or hold an exposed part on touchscreens, and choose **Send to back** to place it behind the other pieces. Tap a joint to remove it, or use **Undo last joint**. When all pieces are connected, save the figure to the library. **Back** and **Next** preserve the draft.

Scenery creation uses the first two steps and offers a full backdrop or a movable prop. Creations stay in the local application-support directory. Articulated figures store a PNG atlas and their original-format joint anchors alongside an assembled thumbnail.

The artwork and app icon come from the original eShadow project. The collection includes the playable figure definitions and four additional scenery scans. [Original assets](https://github.com/kirisaki-momotaro/eShadow-LCE/tree/73e3fb27e380cfa05fe52e8436f169e4514d60c0/eshadow-LCE-platform/Assets/StreamingAssets) · [License](assets/licenses/eShadow-LCE-LICENSE.txt)

## Run locally

Use Flutter 3.47 or newer with Dart 3.13 or newer (tested with Flutter 3.50.1). Install the native desktop toolchain for your operating system. Run `flutter doctor` to check the setup.

| Task | Linux | Windows (PowerShell) |
| --- | --- | --- |
| Install build dependencies | `make setup` | `flutter pub get` |
| Launch | `make dev` | `flutter run -d windows` |
| Test | `make test` | `flutter test` |
| Test bundled inference | `make test-cutout` | `flutter test integration_test/cutout_test.dart -d windows` |
| Release build | `make build` | `flutter build windows` |

The first development build needs internet access to obtain dependencies. The built desktop application processes images locally using the bundled U²-Netp model. Distribute the complete release bundle so the executable can find its assets and native libraries.

See [AGENTS.md](AGENTS.md) for contributor instructions and `make help` for developer commands.
