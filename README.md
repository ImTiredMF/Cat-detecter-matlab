**English** | [Español](README.es.md)

# Cat-detecter-matlab

Appearance-based object/cat detection and localization system built with **MATLAB** and **Simulink** (compatible with **Linux** and **Windows**).

Supports both **video file analysis** (relative-path Simulink model) and **real-time webcam / mobile IP camera** detection (DroidCam or IP Webcam).

## Requirements

- MATLAB & Simulink (model saved with `R2026b`; rebuildable via `construir_modelo_C3.m`)
- Computer Vision Toolbox / Image Processing Toolbox (for Simulink vision blocks)
- Optional: `ffmpeg` on Linux for automatic video resizing/conversion to `<= 640×480` `.avi`

## Project Files

- `CatDetector.slx` — Self-contained Simulink model referencing `input_video.avi` by relative path.
- `panel_catedra3.m` — Interactive CLI/menu launcher for video mode, live camera mode, and appearance profiles.
- `subir_y_detectar_video.m` — Opens a file picker to analyze any video without a fixed directory.
- `construir_modelo_C3.m` — Programmatically builds/rebuilds `CatDetector.slx`.
- `gestionar_videos_gato.m` — Helper to convert/prepare `input_video.avi` in the project root.
- `seleccionar_camara_gato.m` — Selects USB/built-in webcam or mobile Wi-Fi stream (DroidCam `:4747` / IP Webcam `:8080`).
- `capturar_frame_camara.m` — Live frame capture helper.
- `iniciar_catedra3.sh` / `lanzar_windows.bat` / `iniciar_catedra3.m` — Cross-platform launchers.

## Appearance Profiles (no frame differencing)

| Profile | Description |
| --- | --- |
| `0` *(default)* | Automatic adaptive (luminance, opponent color, and spatial texture vs. background) |
| `1` | Dark / black subject |
| `2` | Light / white subject |
| `3` | Orange / brown / warm tones |
| `4` | Gray / tabby / textured subject |

## Quick Start

### Inside MATLAB (Linux or Windows)
```matlab
panel_catedra3
```
Or jump straight to selecting any video file:
```matlab
subir_y_detectar_video
```

### From Terminal / Explorer
- **Linux:** `./iniciar_catedra3.sh` (or `./iniciar_catedra3.sh /path/to/your_video.mp4`)
- **Windows:** Double-click `lanzar_windows.bat` (or drag a video file onto it)

### Direct Simulink Run
Place your test clip in the repository root as `input_video.avi` (`<= 640×480` recommended), open `CatDetector.slx`, and click **Run**.

## Configuration Notes

- If using a phone camera over Wi-Fi, enter your own phone's local address (e.g., `192.168.x.x:4747` for DroidCam or `192.168.x.x:8080` for IP Webcam) when prompted.
- No sample videos are included in the repository; provide your own `.mp4`/`.avi` files (ignored by `.gitignore`).
