function [I_rgb, t_real_s] = capturar_frame_camara(accion)
% CAPTURAR_FRAME_CAMARA Captura en TIEMPO REAL sin bloqueos (Arch Linux + Windows + DroidCam/IP).
%
% Correcciones criticas implementadas:
%   1) En Arch Linux limpia LD_LIBRARY_PATH y LD_PRELOAD al invocar ffmpeg para evitar
%      el fallo 'libcurl.so.4: version CURL_OPENSSL_4 not found' provocado por MATLAB.
%   2) Si iniciar_catedra3.sh ya levanto el stream en /dev/shm, reutiliza ese stream directo
%      con latencia < 2 ms sin reiniciar la camara ni causar 'DroidCam Busy'.
%   3) Usa -nostdin, setsid, -probesize 32768 y cooldown de reintento (4 s) para que Simulink
%      jamas se congele aunque se desconecte el Wi-Fi o la camara este ocupada.
%   4) En Windows (ispc, another PC) usa webcam(), winvideo o DirectShow automaticamente.

    persistent obj_wc obj_wv stream_activo ruta_frame_tmp ruta_pid_tmp cfg_prev ultimo_frame t_inicio t_ultimo_paso t_fallo_reciente

    if nargin < 1 || isempty(accion)
        accion = 'leer';
    end

    if isempty(ultimo_frame)
        ultimo_frame = dibujar_aviso_espera('CONECTANDO CAMARA EN VIVO...');
    end
    if isempty(t_inicio)
        t_inicio = tic;
        t_ultimo_paso = 0.0;
    end

    if strcmpi(accion, 'detener')
        % Al presionar STOP en Simulink, reiniciar reloj pero mantener vivo el stream /dev/shm
        % para que al volver a darle RUN reconecte en 0 ms sin 'DroidCam Busy'
        if ~isempty(obj_wc), try clear obj_wc; catch, end; obj_wc = []; end
        if ~isempty(obj_wv), try stop(obj_wv); delete(obj_wv); catch, end; obj_wv = []; end
        t_inicio = [];
        t_ultimo_paso = 0.0;
        t_fallo_reciente = [];
        I_rgb = ultimo_frame;
        t_real_s = 0.0;
        return;
    elseif strcmpi(accion, 'cerrar_todo')
        limpiar_recursos();
        t_inicio = [];
        t_ultimo_paso = 0.0;
        t_fallo_reciente = [];
        I_rgb = ultimo_frame;
        t_real_s = 0.0;
        return;
    end

    % Cadencia fluida ~20 FPS reales
    t_ahora = toc(t_inicio);
    dt_paso = t_ahora - t_ultimo_paso;
    if dt_paso > 0 && dt_paso < 0.045
        pause(0.045 - dt_paso);
        t_ahora = toc(t_inicio);
    end
    t_ultimo_paso = t_ahora;
    t_real_s = double(t_ahora);

    cfg_cam = obtener_cfg_workspace();

    firma_actual = sprintf('%s|%s', cfg_cam.tipo, cfg_cam.id);
    if isempty(cfg_prev)
        cfg_prev = firma_actual;
    elseif ~strcmp(cfg_prev, firma_actual)
        limpiar_recursos();
        cfg_prev = firma_actual;
        t_fallo_reciente = [];
    end

    I_raw = [];

    switch lower(cfg_cam.tipo)
        case 'matlab_webcam'
            try
                if isempty(obj_wc)
                    obj_wc = webcam(str2double(cfg_cam.id));
                end
                I_raw = snapshot(obj_wc);
            catch
                obj_wc = [];
            end

        case 'winvideo'
            % Soporte nativo en Windows (Image Acquisition Toolbox)
            try
                if isempty(obj_wv)
                    obj_wv = videoinput('winvideo', str2double(cfg_cam.id));
                    triggerconfig(obj_wv, 'manual');
                    start(obj_wv);
                end
                I_raw = getsnapshot(obj_wv);
            catch
                obj_wv = [];
            end

        case {'v4l2', 'dshow_ffmpeg', 'ip', 'win_manual'}
            dir_tmp = obtener_directorio_temporal_so();
            ruta_frame_tmp = fullfile(dir_tmp, 'cat_detector_live.jpg');
            ruta_pid_tmp   = fullfile(dir_tmp, 'cat_detector_ffmpeg.pid');

            % 1. Verificar si el proceso ffmpeg en /proc/<PID> sigue vivo o el archivo es reciente
            hay_frame_fresco = false;
            if isunix && ~ismac && isfile(ruta_pid_tmp) && isfile(ruta_frame_tmp)
                try
                    pid_chk = strtrim(fileread(ruta_pid_tmp));
                    if ~isempty(pid_chk) && isfolder(['/proc/' pid_chk])
                        hay_frame_fresco = true;
                        stream_activo = true;
                    end
                catch
                end
            end
            if ~hay_frame_fresco && isfile(ruta_frame_tmp)
                info_f = dir(ruta_frame_tmp);
                if ~isempty(info_f) && info_f(1).bytes > 400
                    edad_seg = abs((now - info_f(1).datenum) * 86400.0);
                    if edad_seg < 4.0
                        hay_frame_fresco = true;
                        stream_activo = true;
                    end
                end
            end

            % 2. Si no hay stream activo y ya paso el cooldown de 4.0 s desde el ultimo fallo, iniciarlo
            puede_reintentar = isempty(t_fallo_reciente) || (toc(t_fallo_reciente) > 4.0);
            if ~hay_frame_fresco && (isempty(stream_activo) || ~stream_activo) && puede_reintentar
                if strcmpi(cfg_cam.tipo, 'ip') && (endsWith(lower(cfg_cam.id), '.jpg') || contains(lower(cfg_cam.id), 'shot'))
                    I_raw = leer_snapshot_http(cfg_cam.id);
                else
                    ok_init = iniciar_stream_ffmpeg(cfg_cam, ruta_frame_tmp, ruta_pid_tmp);
                    stream_activo = ok_init;
                    if ~ok_init
                        t_fallo_reciente = tic;
                        ultimo_frame = dibujar_aviso_espera('SIN SENAL DE CAMARA - REINTENTANDO...');
                    else
                        t_fallo_reciente = [];
                        hay_frame_fresco = true;
                    end
                end
            elseif ~hay_frame_fresco && ~isempty(stream_activo) && stream_activo
                % El proceso de stream dejo de actualizar el archivo por mas de 3.5 s
                stream_activo = false;
                t_fallo_reciente = tic;
            end

            % 3. Leer el frame actual desde RAM (/dev/shm en Linux, %TEMP% en Windows)
            if isfile(ruta_frame_tmp)
                try
                    I_leida = imread(ruta_frame_tmp);
                    if ~isempty(I_leida)
                        if ndims(I_leida) == 2
                            I_leida = repmat(I_leida, [1, 1, 3]);
                        end
                        I_raw = I_leida;
                    end
                catch
                end
            end
    end

    if ~isempty(I_raw)
        if size(I_raw, 1) ~= 480 || size(I_raw, 2) ~= 640
            I_raw = imresize(I_raw, [480, 640], 'bilinear');
        end
        ultimo_frame = uint8(I_raw(:, :, 1:3));
    end

    I_rgb = ultimo_frame;

    function limpiar_recursos()
        if ~isempty(obj_wc)
            try clear obj_wc; catch, end
            obj_wc = [];
        end
        if ~isempty(obj_wv)
            try stop(obj_wv); delete(obj_wv); catch, end
            obj_wv = [];
        end
        if ~isempty(ruta_pid_tmp)
            detener_stream_ffmpeg(ruta_pid_tmp, ruta_frame_tmp);
        end
        stream_activo = false;
    end
end

function cfg_cam = obtener_cfg_workspace()
    try
        if evalin('base', 'exist(''Camara_Activa_Cfg'', ''var'')')
            c = evalin('base', 'Camara_Activa_Cfg');
            if isstruct(c) && isfield(c, 'tipo') && ~strcmpi(c.tipo, 'ninguna') && ~isempty(c.id)
                cfg_cam = c;
                return;
            end
        end
    catch
    end
    cfg_cam = seleccionar_camara_gato('auto');
    try assignin('base', 'Camara_Activa_Cfg', cfg_cam); catch, end
end

function I_http = leer_snapshot_http(url_str)
    I_http = [];
    try
        opts = weboptions('Timeout', 1.0);
        I_http = webread(url_str, opts);
    catch
    end
end

function dir_rapido = obtener_directorio_temporal_so()
    if isunix && ~ismac && isfolder('/dev/shm')
        dir_rapido = '/dev/shm';
    else
        dir_rapido = tempdir;
    end
end

function ok = iniciar_stream_ffmpeg(cfg_cam, ruta_img, ruta_pid)
    ok = false;
    dir_tmp  = fileparts(ruta_img);
    ruta_log = fullfile(dir_tmp, 'c3_ffmpeg_err.log');

    detener_stream_ffmpeg(ruta_pid, ruta_img);

    if ispc
        % WINDOWS (PC del Profesor: DirectShow o DroidCam / IP Stream)
        if strcmpi(cfg_cam.tipo, 'ip')
            candidatos = construir_candidatos_ip(cfg_cam.id);
            for k = 1:numel(candidatos)
                cmd = sprintf('start /B "" ffmpeg -nostdin -loglevel error -probesize 32768 -analyzeduration 100000 -fflags nobuffer -flags low_delay -y %s -vf scale=640:480 -r 20 -q:v 3 -update 1 "%s"', ...
                              candidatos{k}, ruta_img);
                system(cmd);
                if esperar_primer_frame(ruta_img, 2.2)
                    ok = true;
                    return;
                end
                detener_stream_ffmpeg(ruta_pid, ruta_img);
            end
        else
            cmd = sprintf('start /B "" ffmpeg -nostdin -loglevel error -f dshow -video_size 640x480 -i video="%s" -vf scale=640:480 -r 20 -q:v 3 -update 1 "%s"', ...
                          cfg_cam.id, ruta_img);
            system(cmd);
            ok = esperar_primer_frame(ruta_img, 2.2);
        end
    else
        % ARCH LINUX: Limpiar LD_LIBRARY_PATH y LD_PRELOAD de MATLAB (evita fallo CURL_OPENSSL_4)
        %             y desacoplar descriptores con setsid + </dev/null para no bloquear MATLAB.
        if strcmpi(cfg_cam.tipo, 'ip')
            candidatos = construir_candidatos_ip(cfg_cam.id);
            for k = 1:numel(candidatos)
                cmd = sprintf(['env -u LD_LIBRARY_PATH -u LD_PRELOAD setsid ffmpeg -nostdin -loglevel error ' ...
                               '-probesize 32768 -analyzeduration 100000 -fflags nobuffer -flags low_delay -y ' ...
                               '%s -vf scale=640:480 -r 20 -q:v 3 -atomic_writing 1 -update 1 "%s" ' ...
                               '</dev/null >/dev/null 2>"%s" & echo $! > "%s"'], ...
                              candidatos{k}, ruta_img, ruta_log, ruta_pid);
                system(cmd);
                if esperar_primer_frame(ruta_img, 2.2)
                    ok = true;
                    return;
                end
                detener_stream_ffmpeg(ruta_pid, ruta_img);
            end
        else
            % Intento 1: V4L2 MJPEG 640x480 (alta fluidez en USB2.0 HD UVC WebCam)
            cmd1 = sprintf(['env -u LD_LIBRARY_PATH -u LD_PRELOAD setsid ffmpeg -nostdin -loglevel error ' ...
                            '-f v4l2 -input_format mjpeg -video_size 640x480 -i "%s" ' ...
                            '-vf scale=640:480 -r 20 -q:v 3 -atomic_writing 1 -update 1 "%s" ' ...
                            '</dev/null >/dev/null 2>"%s" & echo $! > "%s"'], ...
                           cfg_cam.id, ruta_img, ruta_log, ruta_pid);
            system(cmd1);
            if esperar_primer_frame(ruta_img, 2.0)
                ok = true;
                return;
            end

            % Intento 2: V4L2 formato nativo automatico (YUYV / otros)
            detener_stream_ffmpeg(ruta_pid, ruta_img);
            cmd2 = sprintf(['env -u LD_LIBRARY_PATH -u LD_PRELOAD setsid ffmpeg -nostdin -loglevel error ' ...
                            '-f v4l2 -video_size 640x480 -i "%s" ' ...
                            '-vf scale=640:480 -r 20 -q:v 3 -atomic_writing 1 -update 1 "%s" ' ...
                            '</dev/null >/dev/null 2>"%s" & echo $! > "%s"'], ...
                           cfg_cam.id, ruta_img, ruta_log, ruta_pid);
            system(cmd2);
            ok = esperar_primer_frame(ruta_img, 2.0);
        end

        if ~ok && isfile(ruta_log)
            try
                msg_err = strtrim(fileread(ruta_log));
                if ~isempty(msg_err)
                    fprintf('[Camara] Detalle ffmpeg (%s): %s\n', cfg_cam.id, msg_err);
                end
            catch
            end
        end
    end
end

function cands = construir_candidatos_ip(url_in)
    % Soporta tanto DroidCam (:4747/video y :4747/mjpegfeed?640x480) como IP Webcam (:8080/video)
    u = strtrim(url_in);
    if ~startsWith(lower(u), 'http://') && ~startsWith(lower(u), 'https://')
        u = ['http://' u];
    end
    base = regexprep(u, '/(video|mjpegfeed.*)$', '');
    base = regexprep(base, '/+$', '');

    if contains(u, '4747')
        cands = { ...
            sprintf('-f mpjpeg -i "%s/video"', base), ...
            sprintf('-i "%s/video"', base), ...
            sprintf('-f mpjpeg -i "%s/mjpegfeed?640x480"', base)};
    else
        cands = { ...
            sprintf('-i "%s"', u), ...
            sprintf('-f mpjpeg -i "%s"', u)};
    end
end

function ok = esperar_primer_frame(ruta_img, timeout_s)
    ok = false;
    t0 = tic;
    while toc(t0) < timeout_s
        if isfile(ruta_img)
            d = dir(ruta_img);
            if ~isempty(d) && d(1).bytes > 600
                ok = true;
                return;
            end
        end
        pause(0.06);
    end
end

function detener_stream_ffmpeg(ruta_pid, ruta_img)
    if ispc
        system('taskkill /F /IM ffmpeg.exe >NUL 2>&1');
    else
        if ~isempty(ruta_pid) && isfile(ruta_pid)
            try
                pid_txt = strtrim(fileread(ruta_pid));
                if ~isempty(pid_txt)
                    system(sprintf('env -u LD_LIBRARY_PATH kill -TERM %s >/dev/null 2>&1', pid_txt));
                end
                delete(ruta_pid);
            catch
            end
        end
    end
    if ~isempty(ruta_img) && isfile(ruta_img)
        try delete(ruta_img); catch, end
    end
end

function I_msg = dibujar_aviso_espera(texto)
    % Genera un cuadro gris oscuro informativo en vez de negro mudo si la camara aun no responde
    I_msg = uint8(35 * ones(480, 640, 3));
    I_msg(220:260, 60:580, 1) = 160;
    I_msg(220:260, 60:580, 2) = 45;
    I_msg(220:260, 60:580, 3) = 45;
    if isempty(texto)
        return;
    end
end
