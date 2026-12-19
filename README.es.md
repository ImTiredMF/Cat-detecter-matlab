[English](README.md) | **Español**

# Cat-detecter-matlab

Sistema de detección y localización de gatos/objetos basado en apariencia, desarrollado en **MATLAB** y **Simulink** (compatible con **Linux** y **Windows**).

Soporta **análisis de archivos de video** (modelo Simulink con ruta relativa) y **detección en tiempo real** desde webcam o cámara IP del teléfono (DroidCam / IP Webcam).

## Requisitos

- MATLAB y Simulink (modelo guardado en `R2026b`; reconstruible mediante `construir_modelo_C3.m`)
- Computer Vision Toolbox / Image Processing Toolbox
- Opcional: `ffmpeg` en Linux para redimensionar/convertir videos a `.avi` (`<= 640×480`)

## Archivos del proyecto

- `CatDetector.slx` — Modelo Simulink autocontenido que referencia `input_video.avi` por ruta relativa.
- `panel_catedra3.m` — Menú interactivo para modo video, cámara en vivo y perfiles de apariencia.
- `subir_y_detectar_video.m` — Selector de archivo sin directorio fijo para analizar cualquier video.
- `construir_modelo_C3.m` — Construye/reconstruye `CatDetector.slx` por código.
- `gestionar_videos_gato.m` — Helper para preparar `input_video.avi` en la raíz del proyecto.
- `seleccionar_camara_gato.m` — Selección de webcam USB/integrada o cámara Wi-Fi (DroidCam `:4747` / IP Webcam `:8080`).
- `capturar_frame_camara.m` — Helper de captura de cuadros en vivo.
- `iniciar_catedra3.sh` / `lanzar_windows.bat` / `iniciar_catedra3.m` — Lanzadores multiplataforma.

## Perfiles de apariencia (sin diferencia de cuadros)

| Perfil | Descripción |
| --- | --- |
| `0` *(por defecto)* | Automático adaptativo (luminancia, color oponente y textura espacial respecto al fondo) |
| `1` | Sujeto oscuro / negro |
| `2` | Sujeto claro / blanco |
| `3` | Sujeto naranja / café / tonos cálidos |
| `4` | Sujeto gris / atigrado / texturizado |

## Inicio rápido

### Desde MATLAB (Linux o Windows)
```matlab
panel_catedra3
```
O directamente para elegir cualquier video:
```matlab
subir_y_detectar_video
```

### Desde terminal / explorador
- **Linux:** `./iniciar_catedra3.sh` (o `./iniciar_catedra3.sh /ruta/a/tu_video.mp4`)
- **Windows:** doble clic en `lanzar_windows.bat` (o arrastra un video encima)

### Ejecución directa en Simulink
Coloca tu video de prueba en la raíz como `input_video.avi` (`<= 640×480` recomendado), abre `CatDetector.slx` y pulsa **Run**.

## Notas de configuración

- Si usas cámara del celular por Wi-Fi, ingresa la IP local de tu teléfono (ej. `192.168.x.x:4747` en DroidCam o `192.168.x.x:8080` en IP Webcam) cuando el programa lo solicite.
- El repositorio no incluye videos de prueba; usa tus propios `.mp4`/`.avi` (ignorados en `.gitignore`).
