#!/usr/bin/env bash
# ==============================================================================
# iniciar_catedra3.sh — Lanzador Dual (Cat Detector (MATLAB/Simulink))
# Soporta:
#   1) SUBIR / ELEGIR CUALQUIER VIDEO DEL PC Y DETECTAR GATO (Sin directorio fijo -> Ruta relativa PDF)
#   2) EJECUTAR VIDEO ENTREGABLE ACTUAL O ELEGIR DE BIBLIOTECA OPCIONAL (input_video.avi)
#   3) MODO CAMARA EN TIEMPO REAL (Webcam Laptop /dev/video* o DroidCam / IP Webcam)
#   4) Panel interactivo completo en MATLAB (panel_catedra3)
#
# Tambien admite pasar un video directo por argumento:
#   ./iniciar_catedra3.sh /cualquier/ruta/mi_video_gato.mp4
# ==============================================================================

set -euo pipefail

PROYECTO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
VIDEOS_DIR="${PROYECTO_DIR}/videos"
ENTREGABLE_AVI="${PROYECTO_DIR}/input_video.avi"
REGISTRO_VID="${VIDEOS_DIR}/.video_origen_activo.txt"

LIVE_JPG="/dev/shm/cat_detector_live.jpg"
LIVE_PID="/dev/shm/cat_detector_ffmpeg.pid"
LIVE_ERR="/dev/shm/c3_ffmpeg_err.log"

mkdir -p "${VIDEOS_DIR}"

limpiar_stream() {
    if [[ -f "${LIVE_PID}" ]]; then
        local pid_old
        pid_old="$(cat "${LIVE_PID}" 2>/dev/null || true)"
        if [[ -n "${pid_old}" ]]; then
            kill -TERM "${pid_old}" 2>/dev/null || true
        fi
        rm -f "${LIVE_PID}"
    fi
    rm -f "${LIVE_JPG}" "${LIVE_ERR}"
}

trap limpiar_stream EXIT INT TERM

# Autodetectar MATLAB R2026b
if [[ -x "${HOME}/MATLAB/R2026b/bin/matlab" ]]; then
    MATLAB_BIN="${HOME}/MATLAB/R2026b/bin/matlab"
elif [[ -x "${HOME}/.local/bin/matlab" ]]; then
    MATLAB_BIN="${HOME}/.local/bin/matlab"
elif command -v matlab >/dev/null 2>&1; then
    MATLAB_BIN="$(command -v matlab)"
else
    echo "[ERROR] No se encontró MATLAB instalado." >&2
    exit 1
fi

export QT_QPA_PLATFORM=xcb
unset QT_QPA_PLATFORM_PLUGIN_PATH QT_PLUGIN_PATH SESSION_MANAGER
if [[ -z "${DISPLAY:-}" && -e /tmp/.X11-unix/X0 ]]; then
    export DISPLAY=:0
fi
mkdir -p "${HOME}/Documents/MATLAB" 2>/dev/null || true
export MATLAB_PREFDIR="${MATLAB_PREFDIR:-/tmp/matlab_prefs_${USER}}"
mkdir -p "${MATLAB_PREFDIR}" 2>/dev/null || true

listar_videos_carpeta() {
    VID_FILES=()
    shopt -s nullglob nocaseglob
    for f in "${VIDEOS_DIR}"/*.{mp4,avi,mov,mkv,webm,m4v,wmv}; do
        [[ -f "$f" ]] && VID_FILES+=("$f")
    done
    shopt -u nullglob nocaseglob
}

preparar_video_pdf() {
    local origen="$1"
    local base_nom
    base_nom="$(basename "${origen}")"
    local tmp_avi="${ENTREGABLE_AVI}.tmp.avi"

    if [[ "$(realpath "${origen}")" == "$(realpath -m "${ENTREGABLE_AVI}")" ]] && [[ -f "${ENTREGABLE_AVI}" ]]; then
        echo "  [OK] Usando video activo en raíz: input_video.avi"
        return 0
    fi

    echo "  -> Preparando '${base_nom}' a <= 640x480 junto al .slx (ruta relativa PDF)..."
    if ffmpeg -nostdin -loglevel error -y -i "${origen}" -an \
        -vf "scale='min(640,iw)':'min(480,ih)':force_original_aspect_ratio=decrease,scale=trunc(iw/2)*2:trunc(ih/2)*2" \
        -r 20 -c:v mjpeg -pix_fmt yuvj420p -q:v 3 "${tmp_avi}"; then
        mv -f "${tmp_avi}" "${ENTREGABLE_AVI}"
        echo "${base_nom}" > "${REGISTRO_VID}"
        echo "  [OK] Video convertido en raíz: input_video.avi (sin rutas absolutas)"
        return 0
    else
        rm -f "${tmp_avi}"
        echo "  [ERROR] No se pudo convertir el archivo de video."
        return 1
    fi
}

seleccionar_video_cualquier_ruta() {
    local ruta_elegida=""
    if [[ -n "${DISPLAY:-}" ]] && command -v zenity >/dev/null 2>&1; then
        echo "  -> Abriendo explorador de archivos (elige cualquier video de tu PC)..."
        ruta_elegida="$(zenity --file-selection \
            --title="Selecciona cualquier video para detectar el gato" \
            --filename="${HOME}/" \
            --file-filter="Videos (*.mp4 *.avi *.mov *.mkv *.webm *.m4v *.wmv) | *.mp4 *.MP4 *.avi *.AVI *.mov *.MOV *.mkv *.MKV *.webm *.WEBM *.m4v *.M4V *.wmv *.WMV" \
            --file-filter="Todos los archivos | *" 2>/dev/null || true)"
    fi

    if [[ -z "${ruta_elegida}" ]]; then
        read -e -r -p "  Escribe o arrastra aquí la ruta de cualquier video (Enter cancela): " ruta_elegida
        ruta_elegida="${ruta_elegida#\'}"
        ruta_elegida="${ruta_elegida%\'}"
        ruta_elegida="${ruta_elegida#\"}"
        ruta_elegida="${ruta_elegida%\"}"
        ruta_elegida="${ruta_elegida#file://}"
        ruta_elegida="${ruta_elegida//%20/ }"
        [[ "${ruta_elegida}" == "~/"* ]] && ruta_elegida="${HOME}/${ruta_elegida:2}"
    fi

    if [[ -z "${ruta_elegida}" ]]; then
        echo "  [Cancelado] No se seleccionó archivo."
        return 1
    fi
    if [[ ! -f "${ruta_elegida}" ]]; then
        echo "  [ERROR] No existe el archivo: ${ruta_elegida}"
        return 1
    fi

    preparar_video_pdf "${ruta_elegida}"
}

pedir_perfil_gato() {
    echo ""
    echo "  Perfil de apariencia del gato / objeto (100% apariencia, sin resta de cuadros):"
    echo "     [0] Automático Adaptativo (Por defecto — detecta oscuro, claro, naranja o atigrado)"
    echo "     [1] Oscuro / Negro"
    echo "     [2] Claro / Blanco"
    echo "     [3] Naranja / Café / Cálido"
    echo "     [4] Gris / Atigrado / Manchado"
    read -r -p "  Perfil [Enter = 0 Automático]: " OP_PERF
    OP_PERF="${OP_PERF:-0}"
    case "${OP_PERF}" in
        1) PERFIL_GATO=1; UMBRAL_P="0.34" ;;
        2) PERFIL_GATO=2; UMBRAL_P="0.72" ;;
        3) PERFIL_GATO=3; UMBRAL_P="0.22" ;;
        4) PERFIL_GATO=4; UMBRAL_P="0.20" ;;
        *) PERFIL_GATO=0; UMBRAL_P="0.22" ;;
    esac
}

ejecutar_simulink_video() {
    local dur_s
    dur_s="$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 "${ENTREGABLE_AVI}" 2>/dev/null || echo "15.0")"
    [[ -z "${dur_s}" ]] && dur_s="15.0"

    echo ""
    echo "[ARRANCANDO] Abriendo Simulink con 'From Multimedia File' -> input_video.avi ..."
    echo "========================================================================"

    local matlab_cmd="cd('${PROYECTO_DIR}'); addpath('${PROYECTO_DIR}'); \
Modo_Entrada_C3 = 'video'; Perfil_Gato = ${PERFIL_GATO}; Umbral_Principal = ${UMBRAL_P}; \
[cfg_v_init, ~] = gestionar_videos_gato('asegurar_inicial'); \
construir_modelo_C3('video', 'input_video.avi', ${dur_s}, true); \
open_system('CatDetector'); \
set_param('CatDetector','SimulationCommand','start'); \
fprintf('\n[MODO VIDEO PDF] Ejecutando input_video.avi (ruta relativa). Escribe subir_y_detectar_video o panel_catedra3 en MATLAB si deseas cargar otro video.\n');"

    "${MATLAB_BIN}" -softwareopengl -sd "${PROYECTO_DIR}" -r "${matlab_cmd}"
    exit 0
}

# Si se pasó un archivo de video como argumento directo en la terminal: ./iniciar_catedra3.sh /ruta/video.mp4
if [[ $# -ge 1 && -f "$1" ]]; then
    echo "========================================================================"
    echo "  CARGA DIRECTA DE VIDEO: $1"
    echo "========================================================================"
    PERFIL_GATO="${2:-0}"
    case "${PERFIL_GATO}" in
        1) UMBRAL_P="0.34" ;;
        2) UMBRAL_P="0.72" ;;
        3) UMBRAL_P="0.22" ;;
        4) UMBRAL_P="0.20" ;;
        *) PERFIL_GATO=0; UMBRAL_P="0.22" ;;
    esac
    if preparar_video_pdf "$1"; then
        ejecutar_simulink_video
    else
        exit 1
    fi
fi

# Detectar cámaras V4L2 reales de captura (index == 0)
declare -a CAM_DEVS=()
declare -a CAM_NAMES=()
for sys_node in /sys/class/video4linux/video*; do
    [[ -e "${sys_node}" ]] || continue
    dev_base="$(basename "${sys_node}")"
    dev_path="/dev/${dev_base}"
    [[ -e "${dev_path}" ]] || continue
    if [[ -f "${sys_node}/index" ]]; then
        idx_val="$(cat "${sys_node}/index" 2>/dev/null || echo 0)"
        [[ "${idx_val}" == "0" ]] || continue
    fi
    cam_label="$(cat "${sys_node}/name" 2>/dev/null || echo "Camara V4L2")"
    CAM_DEVS+=("${dev_path}")
    CAM_NAMES+=("${cam_label} (${dev_path})")
done

esperar_frame_ok() {
    local intentos=30
    for ((k=1; k<=intentos; k++)); do
        if [[ -s "${LIVE_JPG}" ]]; then
            local sz
            sz="$(stat -c%s "${LIVE_JPG}" 2>/dev/null || echo 0)"
            if (( sz > 600 )); then
                return 0
            fi
        fi
        sleep 0.1
    done
    return 1
}

iniciar_v4l2_nativo() {
    local dev="$1"
    limpiar_stream
    echo "  -> Conectando con webcam local ${dev} ..."
    setsid ffmpeg -nostdin -loglevel error -f v4l2 -input_format mjpeg -video_size 640x480 -i "${dev}" \
        -vf scale=640:480 -r 20 -q:v 3 -atomic_writing 1 -update 1 "${LIVE_JPG}" \
        </dev/null >/dev/null 2>"${LIVE_ERR}" &
    echo $! > "${LIVE_PID}"
    if esperar_frame_ok; then
        return 0
    fi
    limpiar_stream
    setsid ffmpeg -nostdin -loglevel error -f v4l2 -video_size 640x480 -i "${dev}" \
        -vf scale=640:480 -r 20 -q:v 3 -atomic_writing 1 -update 1 "${LIVE_JPG}" \
        </dev/null >/dev/null 2>"${LIVE_ERR}" &
    echo $! > "${LIVE_PID}"
    esperar_frame_ok
}

iniciar_celular_nativo() {
    local raw_in="$1"
    raw_in="${raw_in#http://}"
    raw_in="${raw_in#https://}"
    raw_in="${raw_in%/}"

    local host_port="${raw_in%%/*}"
    local candidatos=()

    if [[ "${host_port}" != *:* ]]; then
        candidatos+=(
            "-f mpjpeg -i http://${host_port}:4747/video"
            "-i http://${host_port}:4747/video"
            "-f mpjpeg -i http://${host_port}:4747/mjpegfeed?640x480"
            "-i http://${host_port}:8080/video"
        )
        CEL_URL_FINAL="http://${host_port}:4747/video"
    elif [[ "${raw_in}" == *":4747"* ]]; then
        candidatos+=(
            "-f mpjpeg -i http://${host_port}/video"
            "-i http://${host_port}/video"
            "-f mpjpeg -i http://${host_port}/mjpegfeed?640x480"
        )
        CEL_URL_FINAL="http://${host_port}/video"
    else
        local full_u="http://${raw_in}"
        [[ "${raw_in}" != */* ]] && full_u="http://${raw_in}/video"
        candidatos+=(
            "-i ${full_u}"
            "-f mpjpeg -i ${full_u}"
        )
        CEL_URL_FINAL="${full_u}"
    fi

    for args_in in "${candidatos[@]}"; do
        limpiar_stream
        echo "  -> Probando stream celular (${args_in##* }) ..."
        # shellcheck disable=SC2086
        setsid ffmpeg -nostdin -loglevel error -probesize 32768 -analyzeduration 100000 \
            -fflags nobuffer -flags low_delay -y ${args_in} \
            -vf scale=640:480 -r 20 -q:v 3 -atomic_writing 1 -update 1 "${LIVE_JPG}" \
            </dev/null >/dev/null 2>"${LIVE_ERR}" &
        echo $! > "${LIVE_PID}"
        if esperar_frame_ok; then
            CEL_URL_FINAL="${args_in##* }"
            return 0
        fi
    done
    return 1
}

ACT_ORIG="$(cat "${REGISTRO_VID}" 2>/dev/null || echo "input_video.avi")"

echo "========================================================================"
echo "  SISTEMA PDI CÁTEDRA 3 — Cat Detector (MATLAB/Simulink)"
echo "========================================================================"
echo "  ¿En qué modo deseas iniciar?"
echo "     [1] SUBIR / ELEGIR CUALQUIER VIDEO DEL PC Y DETECTAR GATO (Explorador de archivos)"
echo "     [2] Ejecutar video activo (${ACT_ORIG}) o elegir de 'videos/'"
echo "     [3] CÁMARA EN TIEMPO REAL (Webcam PC/USB o Celular DroidCam/IP Webcam)"
echo "     [4] Abrir panel interactivo completo en MATLAB (panel_catedra3)"
echo "------------------------------------------------------------------------"
read -r -p "  Elige modo [Enter = 1]: " MODO_OP
MODO_OP="${MODO_OP:-1}"

if [[ "${MODO_OP}" == "4" ]]; then
    MATLAB_CMD="cd('${PROYECTO_DIR}'); addpath('${PROYECTO_DIR}'); panel_catedra3;"
    "${MATLAB_BIN}" -softwareopengl -sd "${PROYECTO_DIR}" -r "${MATLAB_CMD}"
    exit 0
fi

# MODO 1: SUBIR / ELEGIR CUALQUIER VIDEO DEL PC SIN DIRECTORIO ESPECÍFICO
if [[ "${MODO_OP}" == "1" ]]; then
    echo ""
    echo "========================================================================"
    echo "  MODO SUBIR VIDEO LIBRE -> RUTA RELATIVA JUNTO AL .SLX (Pauta PDF)"
    echo "========================================================================"
    if seleccionar_video_cualquier_ruta; then
        pedir_perfil_gato
        ejecutar_simulink_video
    else
        exit 0
    fi
fi

# MODO 2: EJECUTAR VIDEO ACTIVO O ELEGIR DE BIBLIOTECA OPCIONAL videos/
if [[ "${MODO_OP}" == "2" ]]; then
    while true; do
        listar_videos_carpeta
        ACT_ORIG="$(cat "${REGISTRO_VID}" 2>/dev/null || echo "input_video.avi")"
        echo ""
        echo "========================================================================"
        echo "  VIDEO ENTREGABLE ACTIVO Y BIBLIOTECA OPCIONAL"
        echo "========================================================================"
        echo "     [A] Ejecutar de inmediato el video activo en raíz (${ACT_ORIG})"
        if [[ ${#VID_FILES[@]} -gt 0 ]]; then
            echo "------------------------------------------------------------------------"
            for idx_v in "${!VID_FILES[@]}"; do
                num_v=$((idx_v + 1))
                nom_v="$(basename "${VID_FILES[$idx_v]}")"
                marca=" "
                [[ "${nom_v}" == "${ACT_ORIG}" ]] && marca="*"
                info_v="$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height:format=duration -of csv=p=0 "${VID_FILES[$idx_v]}" 2>/dev/null | tr ',' ' ' || true)"
                echo "     [${num_v}]${marca} ${nom_v}  (${info_v})"
            done
        fi
        echo "------------------------------------------------------------------------"
        echo "     [S] Buscar otro archivo de video en cualquier carpeta del PC"
        echo "------------------------------------------------------------------------"
        read -r -p "  Opción [Enter = A]: " OP_VID
        OP_VID="${OP_VID:-A}"

        if [[ "${OP_VID}" == "A" || "${OP_VID}" == "a" ]]; then
            if [[ -f "${ENTREGABLE_AVI}" ]]; then
                break
            elif [[ ${#VID_FILES[@]} -gt 0 ]] && preparar_video_pdf "${VID_FILES[0]}"; then
                break
            else
                echo "  [!] No hay video activo en raíz. Selecciona uno con [S]."
            fi
        elif [[ "${OP_VID}" == "S" || "${OP_VID}" == "s" ]]; then
            if seleccionar_video_cualquier_ruta; then
                break
            fi
        elif [[ "${OP_VID}" =~ ^[0-9]+$ ]] && (( OP_VID >= 1 && OP_VID <= ${#VID_FILES[@]} )); then
            sel_path="${VID_FILES[$((OP_VID - 1))]}"
            if preparar_video_pdf "${sel_path}"; then
                break
            fi
        else
            echo "  [!] Opción inválida."
        fi
    done

    pedir_perfil_gato
    ejecutar_simulink_video
fi

# MODO 3: CÁMARA EN TIEMPO REAL
CAM_TIPO="v4l2"
CAM_ID="${CAM_DEVS[0]:-/dev/video0}"
CAM_NOMBRE="${CAM_NAMES[0]:-Camara V4L2 (/dev/video0)}"
CEL_URL_FINAL=""

while true; do
    echo ""
    echo "========================================================================"
    echo "  MODO TIEMPO REAL — Selección de Cámara en Vivo"
    echo "========================================================================"
    if [[ ${#CAM_DEVS[@]} -gt 0 ]]; then
        for i in "${!CAM_DEVS[@]}"; do
            num=$((i + 1))
            echo "     [${num}] ${CAM_NAMES[$i]}"
        done
    fi
    IDX_CEL=$(( ${#CAM_DEVS[@]} + 1 ))
    echo "     [${IDX_CEL}] DroidCam / IP Webcam desde mi CELULAR (Wi-Fi)"
    echo "------------------------------------------------------------------------"
    read -r -p "  Opción [Enter = 1]: " OP_CAM
    OP_CAM="${OP_CAM:-1}"

    if [[ "${OP_CAM}" == "${IDX_CEL}" ]]; then
        echo ""
        echo "  En tu celular abre DroidCam (puerto 4747) o IP Webcam (puerto 8080)."
        echo "  (Asegúrate de NO tener esa IP abierta en el navegador para evitar 'DroidCam Busy')"
        read -r -p "  Escribe la IP o IP:PUERTO del celular (ej. 192.168.x.x:4747): " CEL_IP
        if [[ -z "${CEL_IP}" ]]; then
            echo "  [!] Debes escribir una IP válida."
            continue
        fi
        if iniciar_celular_nativo "${CEL_IP}"; then
            CAM_TIPO="ip"
            CAM_ID="${CEL_URL_FINAL}"
            CAM_NOMBRE="Celular en Vivo (${CEL_URL_FINAL})"
            echo "  [OK] ¡Celular conectado y recibiendo cuadros en tiempo real!"
            break
        else
            echo "  [ERROR] No se pudo recibir video del celular."
            [[ -s "${LIVE_ERR}" ]] && echo "          Detalle: $(head -n 2 "${LIVE_ERR}")"
            echo ""
        fi
    elif [[ "${OP_CAM}" =~ ^[0-9]+$ ]] && (( OP_CAM >= 1 && OP_CAM <= ${#CAM_DEVS[@]} )); then
        idx=$((OP_CAM - 1))
        CAM_ID="${CAM_DEVS[$idx]}"
        CAM_NOMBRE="${CAM_NAMES[$idx]}"
        if iniciar_v4l2_nativo "${CAM_ID}"; then
            CAM_TIPO="v4l2"
            echo "  [OK] ¡Webcam ${CAM_ID} conectada y transmitiendo en vivo!"
            break
        else
            echo "  [ERROR] No se pudo abrir ${CAM_ID}."
            [[ -s "${LIVE_ERR}" ]] && echo "          Detalle: $(head -n 2 "${LIVE_ERR}")"
            echo ""
        fi
    else
        echo "  [!] Opción inválida."
    fi
done

pedir_perfil_gato

echo ""
echo "[ARRANCANDO] Stream en vivo activo en RAM -> Abriendo Simulink..."
echo "========================================================================"

MATLAB_CMD="cd('${PROYECTO_DIR}'); addpath('${PROYECTO_DIR}'); \
Modo_Entrada_C3 = 'camara'; \
Camara_Activa_Cfg = struct('tipo','${CAM_TIPO}','id','${CAM_ID}','nombre','${CAM_NOMBRE}'); \
Perfil_Gato = ${PERFIL_GATO}; Umbral_Principal = ${UMBRAL_P}; \
construir_modelo_C3('camara', '', inf, false); \
open_system('CatDetector'); \
set_param('CatDetector','StopTime','inf'); \
set_param('CatDetector','SimulationCommand','start'); \
fprintf('\n[EN VIVO] Deteccion corriendo. Al presionar STOP en Simulink puedes escribir panel_catedra3 en MATLAB.\n');"

"${MATLAB_BIN}" -softwareopengl -sd "${PROYECTO_DIR}" -r "${MATLAB_CMD}"
