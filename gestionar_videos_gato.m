function [res, ok] = gestionar_videos_gato(accion, arg1)
% GESTIONAR_VIDEOS_GATO Gestor de carga libre de videos y preparacion PDF con ruta relativa.
%
% Cat Detector (MATLAB/Simulink) — Catedra 3 PDI
%
% Acciones:
%   'cargar_directo'   -> Abre el explorador de archivos en cualquier carpeta del PC (o usa arg1),
%                         sin requerir un directorio especifico, convierte a <= 640x480 MJPEG AVI
%                         y deja listo 'input_video.avi' junto al .slx (ruta relativa).
%   'asegurar_inicial' -> Garantiza que exista input_video.avi en la raiz junto al .slx.
%   'listar'           -> Lista videos opcionales disponibles en la subcarpeta videos/.
%   'subir'            -> Abre selector de archivos, guarda copia opcional en videos/ y prepara.
%   'elegir'           -> Muestra menu interactivo de videos en videos/ y prepara el elegido.
%   'preparar'         -> Normaliza (<= 640x480, MJPEG AVI multiplataforma) y copia a la raiz
%                         como 'input_video.avi' para el bloque From Multimedia File.

    if nargin < 1 || isempty(accion)
        accion = 'cargar_directo';
    end
    if nargin < 2
        arg1 = '';
    end

    dir_proy   = fileparts(mfilename('fullpath'));
    dir_videos = fullfile(dir_proy, 'videos');
    if ~isfolder(dir_videos)
        mkdir(dir_videos);
    end

    nombre_entregable = 'input_video.avi';
    ruta_entregable   = fullfile(dir_proy, nombre_entregable);
    ruta_registro     = fullfile(dir_videos, '.video_origen_activo.txt');

    res = struct();
    ok  = false;

    switch lower(strtrim(accion))
        case 'listar'
            res = listar_archivos_videos(dir_videos);
            ok  = ~isempty(res);
            return;

        case 'asegurar_inicial'
            if ~isfile(ruta_entregable)
                lista_v = listar_archivos_videos(dir_videos);
                if isempty(lista_v)
                    ruta_demo = fullfile(dir_videos, 'demo_validacion_gato.avi');
                    generar_video_demo_matlab(ruta_demo);
                    lista_v = listar_archivos_videos(dir_videos);
                end
                if ~isempty(lista_v)
                    [res, ok] = gestionar_videos_gato('preparar', lista_v(1).ruta);
                    return;
                end
            end
            res = construir_cfg_video_activo(ruta_entregable, nombre_entregable, ruta_registro);
            guardar_cfg_en_workspace(res);
            ok = isfile(ruta_entregable);
            return;

        case {'cargar_directo', 'subir_directo'}
            ruta_sel = limpiar_ruta_ingresada(arg1);
            if isempty(ruta_sel)
                fprintf('\n====================================================================\n');
                fprintf('  CARGAR / SUBIR VIDEO DESDE CUALQUIER UBICACION DEL COMPUTADOR\n');
                fprintf('  (Sin directorio fijo -> prepara ruta relativa junto al .slx)\n');
                fprintf('====================================================================\n');
                ruta_sel = seleccionar_archivo_usuario('Selecciona cualquier video para detectar el gato');
            end
            if isempty(ruta_sel)
                fprintf('  [Cancelado] No se selecciono ningun archivo de video.\n');
                return;
            end
            if ~isfile(ruta_sel)
                fprintf('  [ERROR] El archivo indicado no existe: %s\n', ruta_sel);
                return;
            end
            [res, ok] = gestionar_videos_gato('preparar', ruta_sel);
            return;

        case 'subir'
            fprintf('\n====================================================================\n');
            fprintf('  IMPORTAR COPIA DE VIDEO A BIBLIOTECA OPCIONAL "videos/"\n');
            fprintf('====================================================================\n');
            ruta_sel = seleccionar_archivo_usuario('Selecciona un video para guardar en videos/');
            if isempty(ruta_sel)
                fprintf('  [Cancelado] No se selecciono ningun archivo.\n');
                return;
            end
            if ~isfile(ruta_sel)
                fprintf('  [ERROR] El archivo indicado no existe: %s\n', ruta_sel);
                return;
            end

            [~, nom_base, ext_in] = fileparts(ruta_sel);
            if isempty(ext_in)
                ext_in = '.mp4';
            end
            nom_limpio = regexprep(nom_base, '[^a-zA-Z0-9_\-\.]', '_');
            if isempty(nom_limpio)
                nom_limpio = 'video_subido';
            end
            ruta_dest = fullfile(dir_videos, [nom_limpio, lower(ext_in)]);

            if ~strcmp(obtener_ruta_canonica(ruta_sel), obtener_ruta_canonica(ruta_dest))
                % Si ya existe uno con igual nombre, preguntar o versionar limpio
                if isfile(ruta_dest)
                    resp_ow = lower(strtrim(input(sprintf('  "%s" ya existe en videos/. Sobrescribir? [S/n]: ', [nom_limpio, lower(ext_in)]), 's')));
                    if strcmp(resp_ow, 'n') || strcmp(resp_ow, 'no')
                        marca = datestr(now, 'HHMMSS'); %#ok<TNOW1,DATST>
                        ruta_dest = fullfile(dir_videos, sprintf('%s_%s%s', nom_limpio, marca, lower(ext_in)));
                    end
                end
                copyfile(ruta_sel, ruta_dest, 'f');
                fprintf('  [OK] Archivo guardado en subcarpeta videos/: %s\n', obtener_nombre_archivo(ruta_dest));
            else
                fprintf('  [OK] Archivo ya ubicado en videos/: %s\n', obtener_nombre_archivo(ruta_dest));
            end

            [res, ok] = gestionar_videos_gato('preparar', ruta_dest);
            return;

        case 'elegir'
            lista_v = listar_archivos_videos(dir_videos);
            origen_act = leer_origen_activo(ruta_registro);

            fprintf('\n====================================================================\n');
            fprintf('  SELECCIONAR VIDEO PREGRABADO (Subcarpeta: videos/)\n');
            fprintf('====================================================================\n');
            if isempty(lista_v)
                fprintf('  (Aun no hay videos en la subcarpeta "videos/")\n');
            else
                for k = 1:numel(lista_v)
                    marca_act = ' ';
                    if strcmpi(lista_v(k).nombre, origen_act)
                        marca_act = '*';
                    end
                    fprintf('  [%d]%s %-30s (%s | %.2f MB)\n', ...
                        k, marca_act, lista_v(k).nombre, lista_v(k).resumen, lista_v(k).tam_mb);
                end
                fprintf('      (* = video actualmente cargado en input_video.avi)\n');
            end
            fprintf('--------------------------------------------------------------------\n');
            fprintf('  [S] Subir / importar un nuevo archivo de video desde el PC a "videos/"\n');
            fprintf('  [0] Cancelar / Volver al menu\n');
            fprintf('--------------------------------------------------------------------\n');

            def_txt = '1';
            if isempty(lista_v)
                def_txt = 'S';
            end
            op_v = strtrim(input(sprintf('  Elige una opcion (Enter = %s): ', def_txt), 's'));
            if isempty(op_v)
                op_v = def_txt;
            end

            if strcmpi(op_v, '0')
                return;
            elseif strcmpi(op_v, 's')
                [res, ok] = gestionar_videos_gato('subir');
                return;
            else
                idx = str2double(op_v);
                if ~isnan(idx) && idx >= 1 && idx <= numel(lista_v)
                    [res, ok] = gestionar_videos_gato('preparar', lista_v(round(idx)).ruta);
                    return;
                else
                    fprintf('  [!] Opcion no valida.\n');
                    return;
                end
            end

        case 'preparar'
            ruta_in = strtrim(arg1);
            if isempty(ruta_in) || ~isfile(ruta_in)
                fprintf('  [ERROR] No se encontro el video a preparar: %s\n', ruta_in);
                return;
            end

            info_in = obtener_info_video(ruta_in);
            nom_origen = obtener_nombre_archivo(ruta_in);
            fprintf('\n  -> Preparando video "%s" segun requisitos del PDF...\n', nom_origen);
            if info_in.ancho > 0 && info_in.alto > 0
                if info_in.ancho > 640 || info_in.alto > 480
                    fprintf('     Resolucion original %dx%d -> ajustando proporcionalmente a <= 640x480 px.\n', ...
                        info_in.ancho, info_in.alto);
                else
                    fprintf('     Resolucion %dx%d px (cumple <= 640x480 px).\n', info_in.ancho, info_in.alto);
                end
            end
            if info_in.duracion_s > 0 && (info_in.duracion_s < 10.0 || info_in.duracion_s > 30.5)
                fprintf('     [Nota PDF] Duracion %.1f s (el PDF recomienda entre 10 y 30 s para la entrega).\n', ...
                    info_in.duracion_s);
            end

            ok_conv = convertir_a_avi_compatible(ruta_in, ruta_entregable, info_in);
            if ~ok_conv
                fprintf('  [ERROR] No fue posible convertir "%s" a formato compatible.\n', nom_origen);
                return;
            end

            try
                fid = fopen(ruta_registro, 'w');
                if fid > 0
                    fprintf(fid, '%s\n', nom_origen);
                    fclose(fid);
                end
            catch
            end

            res = construir_cfg_video_activo(ruta_entregable, nombre_entregable, ruta_registro);
            guardar_cfg_en_workspace(res);
            ok = true;

            fprintf('  [OK] Video activo listo en carpeta raiz:\n');
            fprintf('       Archivo relativo (.slx) : %s\n', res.archivo_rel);
            fprintf('       Formato / Resolucion    : %dx%d px @ %.1f fps | Duracion: %.1f s\n', ...
                res.ancho, res.alto, res.fps, res.duracion_s);
            return;

        otherwise
            error('Accion desconocida en gestionar_videos_gato: %s', accion);
    end
end

%% ========================================================================
%  FUNCIONES AUXILIARES MULTIPLATAFORMA (Arch Linux + Windows)
%% ========================================================================

function lista = listar_archivos_videos(dir_videos)
    exts_validas = {'.mp4', '.avi', '.mov', '.mkv', '.webm', '.m4v', '.wmv'};
    entradas = dir(dir_videos);
    lista = struct('nombre', {}, 'ruta', {}, 'tam_mb', {}, 'ancho', {}, 'alto', {}, ...
                   'fps', {}, 'duracion_s', {}, 'resumen', {});

    % Orden alfabetico consistente
    [~, ord] = sort(lower({entradas.name}));
    entradas = entradas(ord);

    for i = 1:numel(entradas)
        if entradas(i).isdir
            continue;
        end
        nom = entradas(i).name;
        if startsWith(nom, '.')
            continue;
        end
        [~, ~, ext] = fileparts(nom);
        if ~any(strcmpi(ext, exts_validas))
            continue;
        end
        ruta_f = fullfile(dir_videos, nom);
        inf_v  = obtener_info_video(ruta_f);
        if inf_v.ancho > 0 && inf_v.duracion_s > 0
            res_txt = sprintf('%dx%d, %.1f s', inf_v.ancho, inf_v.alto, inf_v.duracion_s);
        else
            res_txt = 'Video';
        end
        lista(end+1) = struct( ... %#ok<AGROW>
            'nombre',     nom, ...
            'ruta',       ruta_f, ...
            'tam_mb',     double(entradas(i).bytes) / (1024 * 1024), ...
            'ancho',      inf_v.ancho, ...
            'alto',       inf_v.alto, ...
            'fps',        inf_v.fps, ...
            'duracion_s', inf_v.duracion_s, ...
            'resumen',    res_txt);
    end
end

function ruta_sel = seleccionar_archivo_usuario(titulo_dlg)
    if nargin < 1 || isempty(titulo_dlg)
        titulo_dlg = 'Selecciona cualquier archivo de video para detectar el gato';
    end
    ruta_sel = '';
    dir_ini  = obtener_directorio_inicial_selector();

    if ispc
        % Windows (PC del Profesor / Grupo): Explorador nativo sin atar a carpeta fija
        if feature('ShowFigureWindows')
            try
                fprintf('  Abriendo explorador de archivos (o cierra la ventana para pegar una ruta)...\n');
                [nom_f, dir_f] = uigetfile( ...
                    {'*.mp4;*.avi;*.mov;*.mkv;*.webm;*.m4v;*.wmv', ...
                     'Archivos de Video (*.mp4, *.avi, *.mov, *.mkv, *.webm)'; ...
                     '*.*', 'Todos los archivos (*.*)'}, ...
                    titulo_dlg, dir_ini);
                if ~isequal(nom_f, 0) && ~isequal(dir_f, 0)
                    ruta_sel = fullfile(dir_f, nom_f);
                    guardar_ultimo_directorio_selector(dir_f);
                    return;
                end
            catch
            end
        end
    else
        % Arch Linux / Unix: Selector grafico nativo (zenity) o respaldo uigetfile
        tiene_display = ~isempty(getenv('DISPLAY')) || ~isempty(getenv('WAYLAND_DISPLAY'));
        if tiene_display && ~ismac && system('env -u LD_LIBRARY_PATH -u LD_PRELOAD which zenity >/dev/null 2>&1') == 0
            dir_esc = strrep(fullfile(dir_ini, filesep), '"', '\"');
            tit_esc = strrep(titulo_dlg, '"', '\"');
            cmd_zen = sprintf(['env -u LD_LIBRARY_PATH -u LD_PRELOAD zenity --file-selection ', ...
                '--title="%s" --filename="%s" ', ...
                '--file-filter="Videos (*.mp4 *.avi *.mov *.mkv *.webm *.m4v *.wmv) | *.mp4 *.MP4 *.avi *.AVI *.mov *.MOV *.mkv *.MKV *.webm *.WEBM *.m4v *.M4V *.wmv *.WMV" ', ...
                '--file-filter="Todos los archivos | *" 2>/dev/null'], tit_esc, dir_esc);
            fprintf('  Abriendo explorador de archivos del sistema (o cancela para escribir una ruta)...\n');
            [st_z, out_z] = system(cmd_zen);
            if st_z == 0 && ~isempty(strtrim(out_z))
                lineas_z = splitlines(strtrim(out_z));
                cand_z   = strtrim(lineas_z{end});
                if isfile(cand_z)
                    ruta_sel = cand_z;
                    guardar_ultimo_directorio_selector(fileparts(cand_z));
                    return;
                end
            end
        elseif feature('ShowFigureWindows')
            try
                fprintf('  Abriendo selector de archivos (o cierra la ventana para pegar una ruta)...\n');
                [nom_f, dir_f] = uigetfile( ...
                    {'*.mp4;*.avi;*.mov;*.mkv;*.webm;*.m4v;*.wmv', ...
                     'Archivos de Video (*.mp4, *.avi, *.mov, *.mkv, *.webm)'; ...
                     '*.*', 'Todos los archivos (*.*)'}, ...
                    titulo_dlg, dir_ini);
                if ~isequal(nom_f, 0) && ~isequal(dir_f, 0)
                    ruta_sel = fullfile(dir_f, nom_f);
                    guardar_ultimo_directorio_selector(dir_f);
                    return;
                end
            catch
            end
        end
    end

    fprintf('  Ingresa o pega la ruta de cualquier archivo de video (Enter para cancelar):\n');
    ruta_in  = strtrim(input('  Ruta: ', 's'));
    ruta_sel = limpiar_ruta_ingresada(ruta_in);
    if ~isempty(ruta_sel) && isfile(ruta_sel)
        guardar_ultimo_directorio_selector(fileparts(ruta_sel));
    end
end

function ruta_limpia = limpiar_ruta_ingresada(ruta_raw)
    ruta_limpia = '';
    if isempty(ruta_raw)
        return;
    end
    ruta_limpia = strtrim(char(ruta_raw));
    ruta_limpia = regexprep(ruta_limpia, '^[''"]|[''"]$', '');
    if startsWith(ruta_limpia, 'file://')
        ruta_limpia = extractAfter(ruta_limpia, 'file://');
        ruta_limpia = strrep(ruta_limpia, '%20', ' ');
    end
    if startsWith(ruta_limpia, '~/') && ~ispc
        ruta_limpia = fullfile(getenv('HOME'), ruta_limpia(3:end));
    end
end

function dir_ini = obtener_directorio_inicial_selector()
    dir_ini = '';
    try
        if isappdata(0, 'C3_Ultimo_Dir_Video')
            d_prev = getappdata(0, 'C3_Ultimo_Dir_Video');
            if ischar(d_prev) && ~isempty(d_prev) && isfolder(d_prev)
                dir_ini = d_prev;
                return;
            end
        end
    catch
    end
    if ispc
        dir_home = getenv('USERPROFILE');
    else
        dir_home = getenv('HOME');
    end
    if ~isempty(dir_home) && isfolder(dir_home)
        dir_ini = dir_home;
    else
        dir_ini = pwd;
    end
end

function guardar_ultimo_directorio_selector(dir_sel)
    try
        if ~isempty(dir_sel) && isfolder(dir_sel)
            setappdata(0, 'C3_Ultimo_Dir_Video', char(dir_sel));
        end
    catch
    end
end

function info = obtener_info_video(ruta_video)
    info = struct('ancho', 0, 'alto', 0, 'fps', 20.0, 'duracion_s', 0.0);

    % 1. Intentar con ffprobe (soporta H.264/HEVC/MP4/MKV/MOV incluso en Linux sin GStreamer)
    cmd_probe = construir_comando_ffprobe(ruta_video);
    [st, out] = system(cmd_probe);
    if st == 0 && ~isempty(strtrim(out))
        lineas = splitlines(strtrim(out));
        for k = 1:numel(lineas)
            lin = strtrim(lineas{k});
            if startsWith(lin, 'width=')
                v = str2double(extractAfter(lin, 'width='));
                if ~isnan(v) && v > 0, info.ancho = round(v); end
            elseif startsWith(lin, 'height=')
                v = str2double(extractAfter(lin, 'height='));
                if ~isnan(v) && v > 0, info.alto = round(v); end
            elseif startsWith(lin, 'r_frame_rate=')
                fr_str = extractAfter(lin, 'r_frame_rate=');
                partes = split(fr_str, '/');
                if numel(partes) == 2
                    num_f = str2double(partes{1});
                    den_f = str2double(partes{2});
                    if ~isnan(num_f) && ~isnan(den_f) && den_f > 0 && (num_f / den_f) > 0.5
                        info.fps = num_f / den_f;
                    end
                else
                    v = str2double(fr_str);
                    if ~isnan(v) && v > 0.5, info.fps = v; end
                end
            elseif startsWith(lin, 'duration=')
                v = str2double(extractAfter(lin, 'duration='));
                if ~isnan(v) && v > 0, info.duracion_s = v; end
            end
        end
        if info.ancho > 0 && info.alto > 0 && info.duracion_s > 0
            return;
        end
    end

    % 2. Respaldo puro MATLAB con VideoReader (Windows Media Foundation / MJPEG AVI)
    try
        vr = VideoReader(ruta_video);
        info.ancho      = vr.Width;
        info.alto       = vr.Height;
        if vr.FrameRate > 0.5
            info.fps    = vr.FrameRate;
        end
        if vr.Duration > 0
            info.duracion_s = vr.Duration;
        end
    catch
    end
end

function cmd = construir_comando_ffprobe(ruta_v)
    ruta_esc = strrep(ruta_v, '"', '\"');
    if ispc
        cmd = sprintf('ffprobe -v error -select_streams v:0 -show_entries stream=width,height,r_frame_rate:format=duration -of default=noprint_wrappers=1 "%s" 2>NUL', ruta_esc);
    else
        cmd = sprintf('env -u LD_LIBRARY_PATH -u LD_PRELOAD ffprobe -v error -select_streams v:0 -show_entries stream=width,height,r_frame_rate:format=duration -of default=noprint_wrappers=1 "%s" 2>/dev/null', ruta_esc);
    end
end

function ok = convertir_a_avi_compatible(ruta_in, ruta_out, info_in)
    ok = false;

    % Si ya es el mismo archivo destino y es valido, mantener
    if strcmp(obtener_ruta_canonica(ruta_in), obtener_ruta_canonica(ruta_out))
        ok = isfile(ruta_out);
        return;
    end

    % FPS objetivo limpio (20 fps por defecto, o conservar si esta entre 12 y 25 fps enteros)
    fps_out = 20;
    if info_in.fps >= 12 && info_in.fps <= 25
        fps_out = round(info_in.fps);
    end

    ruta_tmp = [ruta_out '.tmp.avi'];
    if isfile(ruta_tmp)
        try delete(ruta_tmp); catch, end
    end

    % Metodo 1: FFmpeg -> Motion JPEG AVI <= 640x480 sin barras negras (compatible 100% Windows + Linux)
    vf_expr = 'scale=''min(640,iw)'':''min(480,ih)'':force_original_aspect_ratio=decrease,scale=trunc(iw/2)*2:trunc(ih/2)*2';
    if ispc
        cmd_ff = sprintf('ffmpeg -nostdin -loglevel error -y -i "%s" -an -vf "%s" -r %d -c:v mjpeg -pix_fmt yuvj420p -q:v 3 "%s"', ...
            ruta_in, vf_expr, fps_out, ruta_tmp);
    else
        cmd_ff = sprintf('env -u LD_LIBRARY_PATH -u LD_PRELOAD ffmpeg -nostdin -loglevel error -y -i "%s" -an -vf "%s" -r %d -c:v mjpeg -pix_fmt yuvj420p -q:v 3 "%s"', ...
            ruta_in, vf_expr, fps_out, ruta_tmp);
    end

    [st_ff, ~] = system(cmd_ff);
    if st_ff == 0 && isfile(ruta_tmp)
        d = dir(ruta_tmp);
        if ~isempty(d) && d(1).bytes > 2048
            movefile(ruta_tmp, ruta_out, 'f');
            ok = true;
            return;
        end
    end
    if isfile(ruta_tmp)
        try delete(ruta_tmp); catch, end
    end

    % Metodo 2: Respaldo 100% nativo MATLAB (ej. PC Windows sin FFmpeg instalado)
    try
        vr = VideoReader(ruta_in);
        w_in = vr.Width;
        h_in = vr.Height;
        esc = min([1.0, 640.0 / max(w_in, 1), 480.0 / max(h_in, 1)]);
        w_out = max(2, 2 * floor((w_in * esc) / 2));
        h_out = max(2, 2 * floor((h_in * esc) / 2));

        vw = VideoWriter(ruta_tmp, 'Motion JPEG AVI');
        vw.Quality = 90;
        if vr.FrameRate >= 10 && vr.FrameRate <= 30
            vw.FrameRate = round(vr.FrameRate);
        else
            vw.FrameRate = 20;
        end
        open(vw);
        while hasFrame(vr)
            fr = readFrame(vr);
            if size(fr, 1) ~= h_out || size(fr, 2) ~= w_out
                fr = imresize(fr, [h_out, w_out], 'bilinear');
            end
            if size(fr, 3) == 1
                fr = repmat(fr, [1, 1, 3]);
            end
            writeVideo(vw, uint8(fr(:, :, 1:3)));
        end
        close(vw);
        movefile(ruta_tmp, ruta_out, 'f');
        ok = true;
    catch
        if isfile(ruta_tmp)
            try delete(ruta_tmp); catch, end
        end
    end
end

function cfg = construir_cfg_video_activo(ruta_entregable, nombre_rel, ruta_registro)
    inf_v = obtener_info_video(ruta_entregable);
    if inf_v.ancho <= 0, inf_v.ancho = 640; end
    if inf_v.alto <= 0, inf_v.alto = 480; end
    if inf_v.fps <= 0.5, inf_v.fps = 20.0; end
    if inf_v.duracion_s <= 0.2, inf_v.duracion_s = 15.0; end

    origen = leer_origen_activo(ruta_registro);
    if isempty(origen)
        origen = nombre_rel;
    end

    cfg = struct( ...
        'archivo_rel',   nombre_rel, ...
        'ruta_abs',      ruta_entregable, ...
        'origen_nombre', origen, ...
        'ancho',         inf_v.ancho, ...
        'alto',          inf_v.alto, ...
        'fps',           inf_v.fps, ...
        'duracion_s',    inf_v.duracion_s);
end

function guardar_cfg_en_workspace(cfg)
    try
        assignin('base', 'Video_Activo_Cfg', cfg);
        assignin('base', 'Ts_Video', 1.0 / max(cfg.fps, 1.0));
        assignin('base', 'Duracion_Video_S', max(cfg.duracion_s, 1.0));
    catch
    end
end

function orig = leer_origen_activo(ruta_registro)
    orig = '';
    if isfile(ruta_registro)
        try
            orig = strtrim(fileread(ruta_registro));
        catch
        end
    end
end

function nom = obtener_nombre_archivo(ruta)
    [~, b, e] = fileparts(ruta);
    nom = [b, e];
end

function rc = obtener_ruta_canonica(ruta)
    rc = ruta;
    try
        [st, info] = fileattrib(ruta);
        if st == 1 && isfield(info, 'Name')
            rc = info.Name;
        end
    catch
    end
end

function generar_video_demo_matlab(ruta_out)
    % Crea un video sintetico de validacion (15 s, 640x480, 20 fps) con los 3 escenarios del PDF:
    %   1) 0-5 s  : Gato oscuro caminando (MOVIENDOSE)
    %   2) 5-11 s : Gato detenido y echado (QUIETO -> DESCANSANDO)
    %   3) 11-15 s: Gato fuera de cuadro (NO DETECTADO)
    fps = 20;
    n_frames = 15 * fps;
    vw = VideoWriter(ruta_out, 'Motion JPEG AVI');
    vw.FrameRate = fps;
    vw.Quality = 90;
    open(vw);

    [xx, yy] = meshgrid(1:640, 1:480);
    fondo = zeros(480, 640, 3, 'uint8');
    fondo(:, :, 1) = uint8(205 - 0.04 * yy);
    fondo(:, :, 2) = uint8(198 - 0.04 * yy);
    fondo(:, :, 3) = uint8(182 - 0.03 * yy);
    fondo(330:480, :, 1) = 175;
    fondo(330:480, :, 2) = 160;
    fondo(330:480, :, 3) = 138;

    for k = 1:n_frames
        t = (k - 1) / fps;
        fr = fondo;
        dibujar = true;
        if t < 5.0
            cx = 110 + (390 - 110) * (t / 5.0);
            cy = 345 + 6 * sin(2 * pi * 1.5 * t);
            rx = 52; ry = 34;
        elseif t < 11.0
            cx = 390;
            cy = 352;
            rx = 64; ry = 32;
        elseif t < 12.2
            cx = 390 + (700 - 390) * ((t - 11.0) / 1.2);
            cy = 352;
            rx = 54; ry = 34;
        else
            dibujar = false;
            cx = -100; cy = -100; rx = 10; ry = 10;
        end

        if dibujar
            cuerpo = (((xx - cx) / rx).^2 + ((yy - cy) / ry).^2) <= 1.0;
            cabeza = (((xx - (cx + 0.75 * rx)) / 24).^2 + ((yy - (cy - 0.55 * ry)) / 22).^2) <= 1.0;
            masc = cuerpo | cabeza;
            for c = 1:3
                canal = fr(:, :, c);
                canal(masc) = uint8(28 + 4 * c);
                fr(:, :, c) = canal;
            end
        end
        writeVideo(vw, fr);
    end
    close(vw);
end
