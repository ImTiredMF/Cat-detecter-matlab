function [cfg_cam] = seleccionar_camara_gato(modo)
% SELECCIONAR_CAMARA_GATO Selector multiplataforma de camara en tiempo real.
% Compatible con Windows (another PC: ispc), Arch Linux (isunix) y DroidCam / IP Webcam.

    if nargin < 1 || isempty(modo)
        modo = 'pc';
    end
    if islogical(modo)
        if modo, modo = 'auto'; else, modo = 'pc'; end
    end

    lista = descubrir_camaras_sistema();

    if strcmpi(modo, 'auto')
        if ~isempty(lista)
            cfg_cam = lista(1);
        else
            cfg_cam = struct('tipo', 'ninguna', 'id', '', 'nombre', 'Sin camara detectada');
        end
        return;
    end

    if strcmpi(modo, 'celular')
        fprintf('\n====================================================================\n');
        fprintf('  CONECTAR CAMARA DEL CELULAR EN VIVO (DroidCam o IP Webcam)\n');
        fprintf('====================================================================\n');
        fprintf('  - En DroidCam el puerto por defecto es 4747 (ej: 192.168.x.x:4747)\n');
        fprintf('  - En IP Webcam el puerto por defecto es 8080 (ej: 192.168.x.x:8080)\n');
        fprintf('  IMPORTANTE: Cierra pestañas del navegador que tengan abierta la IP\n');
        fprintf('              para evitar el bloqueo "DroidCam Busy".\n');
        fprintf('--------------------------------------------------------------------\n');

        entrada = strtrim(input('  Escribe la IP o IP:PUERTO del celular: ', 's'));
        if isempty(entrada)
            if ~isempty(lista)
                cfg_cam = lista(1);
            else
                cfg_cam = struct('tipo', 'ninguna', 'id', '', 'nombre', 'Sin camara');
            end
            return;
        end

        url_final = normalizar_url_celular(entrada);
        cfg_cam = struct('tipo', 'ip', 'id', url_final, 'nombre', ['Celular en Vivo (' url_final ')']);
        fprintf('  -> Celular configurado: %s\n', url_final);
        return;
    end

    fprintf('\n====================================================================\n');
    if ispc
        so_txt = 'WINDOWS (Compatible PC Profesor)';
    elseif ismac
        so_txt = 'macOS';
    else
        so_txt = 'ARCH LINUX';
    end
    fprintf('  CAMARAS EN TIEMPO REAL DETECTADAS (%s)\n', so_txt);
    fprintf('====================================================================\n');

    for k = 1:numel(lista)
        fprintf('  [%d] %s\n', k, lista(k).nombre);
    end
    idx_cel = numel(lista) + 1;
    idx_man = numel(lista) + 2;
    fprintf('  [%d] Conectar camara del CELULAR por Wi-Fi (DroidCam / IP Webcam)\n', idx_cel);
    fprintf('  [%d] Ingresar dispositivo manualmente\n', idx_man);
    fprintf('--------------------------------------------------------------------\n');

    def_op = 1;
    if isempty(lista), def_op = idx_cel; end
    op_txt = strtrim(input(sprintf('  Elige camara [1-%d] (Enter = %d): ', idx_man, def_op), 's'));
    op_num = str2double(op_txt);
    if isnan(op_num) || isempty(op_txt)
        op_num = def_op;
    end

    if op_num >= 1 && op_num <= numel(lista)
        cfg_cam = lista(op_num);
    elseif op_num == idx_cel
        cfg_cam = seleccionar_camara_gato('celular');
        return;
    else
        id_man = strtrim(input('  Identificador de camara (/dev/videoX, IP:PUERTO o nombre): ', 's'));
        if contains(id_man, '.') && (contains(id_man, ':') || startsWith(lower(id_man), 'http') || ~startsWith(id_man, '/'))
            url_f = normalizar_url_celular(id_man);
            cfg_cam = struct('tipo', 'ip', 'id', url_f, 'nombre', ['Celular IP (' url_f ')']);
        elseif ispc
            cfg_cam = struct('tipo', 'win_manual', 'id', id_man, 'nombre', ['Camara Windows (' id_man ')']);
        else
            cfg_cam = struct('tipo', 'v4l2', 'id', id_man, 'nombre', ['Camara V4L2 (' id_man ')']);
        end
    end
end

function url_ok = normalizar_url_celular(entrada)
    % No abre conexiones previas con webread para NO bloquear DroidCam ("DroidCam Busy")
    s = strtrim(entrada);
    s = regexprep(s, '^https?://', '');
    s = regexprep(s, '/+$', '');

    % Si no especifico puerto (ej: solo escribio 192.168.x.x), asumir 4747 (DroidCam)
    sin_ruta = regexprep(s, '/.*$', '');
    if ~contains(sin_ruta, ':')
        s = [sin_ruta ':4747/video'];
    elseif ~contains(s, '/')
        s = [s '/video'];
    end
    url_ok = ['http://' s];
end

function lista = descubrir_camaras_sistema()
    lista = struct('tipo', {}, 'id', {}, 'nombre', {});

    if exist('webcamlist', 'file') == 2
        try
            nombres_wc = webcamlist;
            for i = 1:numel(nombres_wc)
                lista(end+1) = struct( ... %#ok<AGROW>
                    'tipo',   'matlab_webcam', ...
                    'id',     num2str(i), ...
                    'nombre', sprintf('%s [MATLAB webcam #%d]', nombres_wc{i}, i));
            end
        catch
        end
    end

    if ispc
        if exist('imaqhwinfo', 'file') == 2
            try
                info_wv = imaqhwinfo('winvideo');
                for i = 1:numel(info_wv.DeviceInfo)
                    dev_i = info_wv.DeviceInfo(i);
                    lista(end+1) = struct( ... %#ok<AGROW>
                        'tipo',   'winvideo', ...
                        'id',     num2str(dev_i.DeviceID), ...
                        'nombre', sprintf('%s [Windows winvideo ID=%d]', dev_i.DeviceName, dev_i.DeviceID));
                end
            catch
            end
        end

        [st_ff, out_ff] = system('ffmpeg -hide_banner -list_devices true -f dshow -i dummy 2>&1');
        if st_ff == 0 || ~isempty(out_ff)
            tokens = regexp(out_ff, '"([^"]+)"\s*\(video\)', 'tokens');
            for i = 1:numel(tokens)
                nom_ds = tokens{i}{1};
                lista(end+1) = struct( ... %#ok<AGROW>
                    'tipo',   'dshow_ffmpeg', ...
                    'id',     nom_ds, ...
                    'nombre', sprintf('%s [Windows DirectShow]', nom_ds));
            end
        end
    end

    if isunix && ~ismac
        sys_v4l2 = '/sys/class/video4linux';
        if isfolder(sys_v4l2)
            nodos = dir(fullfile(sys_v4l2, 'video*'));
            nums = zeros(1, numel(nodos));
            for i = 1:numel(nodos)
                tok = regexp(nodos(i).name, '\d+$', 'match', 'once');
                nums(i) = str2double(tok);
            end
            [~, ord] = sort(nums);
            nodos = nodos(ord);

            for i = 1:numel(nodos)
                dev_name = nodos(i).name;
                dev_path = ['/dev/' dev_name];
                if ~exist(dev_path, 'file')
                    continue;
                end

                f_idx = fullfile(sys_v4l2, dev_name, 'index');
                if isfile(f_idx)
                    idx_val = str2double(strtrim(fileread(f_idx)));
                    if ~isnan(idx_val) && idx_val > 0
                        continue;
                    end
                end

                f_nom = fullfile(sys_v4l2, dev_name, 'name');
                if isfile(f_nom)
                    etiqueta = strtrim(fileread(f_nom));
                else
                    etiqueta = 'Camara V4L2';
                end

                lista(end+1) = struct( ... %#ok<AGROW>
                    'tipo',   'v4l2', ...
                    'id',     dev_path, ...
                    'nombre', sprintf('%s (%s)', etiqueta, dev_path));
            end
        end
    end
end
