function panel_catedra3()
% PANEL_CATEDRA3 Panel principal: Subida libre de video (Pauta PDF) + Camara en Tiempo Real.
%
% Cat Detector (MATLAB/Simulink) — Catedra 3 PDI
%
% Modos soportados:
%   A) MODO SUBIR / ELEGIR VIDEO SIN DIRECTORIO FIJO (Cumple instrucciones del PDF):
%      - Selecciona cualquier video desde cualquier ubicacion del PC (explorador nativo)
%      - Ajusta automaticamente a <= 640x480 y actualiza 'input_video.avi'
%        junto al .slx usando 'From Multimedia File' UNICAMENTE con ruta relativa.
%      - Incluye deteccion automatica de apariencia por defecto (Perfil 0) y perfiles manuales [1-4].
%   B) MODO CAMARA EN TIEMPO REAL:
%      - Webcam integrada o USB del PC (Arch Linux V4L2 / Windows webcam-winvideo)
%      - Camara del celular en vivo (USB Webcam o Wi-Fi IP Webcam / DroidCam)

    dir_proy = fileparts(mfilename('fullpath'));
    if ~isempty(dir_proy)
        cd(dir_proy);
        addpath(dir_proy);
    end

    inicializar_variables_base();

    nombres_perfil = { ...
        '0: Automatico Adaptativo (detecta gato oscuro, claro, naranja o atigrado)', ...
        '1: Oscuro / Negro (objeto o gato oscuro sobre fondo mas claro)', ...
        '2: Claro / Blanco (objeto o gato blanco/crema sobre fondo medio u oscuro)', ...
        '3: Naranja / Cafe / Calido (cromaticidad calida HSV)', ...
        '4: Gris / Atigrado / Manchado (contraste respecto al fondo + textura)'};

    umb_sugerido = [0.22, 0.34, 0.72, 0.22, 0.20];

    salir = false;
    while ~salir
        modo_act = obtener_modo_actual();
        cfg_v    = obtener_video_cfg_actual();
        cfg_c    = evalin('base', 'Camara_Activa_Cfg');
        perfil   = min(max(round(evalin('base', 'Perfil_Gato')), 0), 4);
        umb      = evalin('base', 'Umbral_Principal');
        sig_g    = evalin('base', 'Sigma_Gauss_C3');
        area_mn  = evalin('base', 'Area_Min_Px');

        if strcmpi(modo_act, 'camara')
            modo_lbl = 'CAMARA EN TIEMPO REAL (En vivo)';
            def_op   = '4';
        else
            modo_lbl = 'VIDEO PREGRABADO (From Multimedia File — Ruta relativa PDF)';
            def_op   = '1';
        end

        fprintf('\n========================================================================\n');
        fprintf('  SISTEMA PDI CATEDRA 3 — Cat Detector (MATLAB/Simulink)\n');
        fprintf('  Sistema Operativo : %s\n', obtener_nombre_so());
        fprintf('  Modo seleccionado : %s\n', modo_lbl);
        fprintf('  Video activo PDF  : %s [origen: %s | %dx%d | %.1f s]\n', ...
            cfg_v.archivo_rel, cfg_v.origen_nombre, cfg_v.ancho, cfg_v.alto, cfg_v.duracion_s);
        fprintf('  Camara en vivo    : %s\n', cfg_c.nombre);
        fprintf('  Perfil apariencia : %s\n', nombres_perfil{perfil + 1});
        fprintf('  Parametros PDI    : Umbral = %.2f | Sigma = %.2f | Area_Min = %d px^2\n', ...
            umb, sig_g, round(area_mn));
        fprintf('========================================================================\n');
        fprintf('  --- MODO VIDEO (Cumple PDF: sin directorio fijo -> ruta relativa) ---\n');
        fprintf('  [1] SUBIR / ELEGIR CUALQUIER VIDEO DEL PC Y DETECTAR GATO\n');
        fprintf('  [2] Ejecutar deteccion con el video activo actual (%s)\n', cfg_v.origen_nombre);
        fprintf('  [3] Elegir un video de la biblioteca opcional ("videos/")\n');
        fprintf('\n');
        fprintf('  --- MODO CAMARA EN TIEMPO REAL (En vivo) ---\n');
        fprintf('  [4] INICIAR DETECCION EN TIEMPO REAL AHORA (%s)\n', cfg_c.nombre);
        fprintf('  [5] Elegir camara del PC / USB (/dev/video0, USB o Celular por USB)\n');
        fprintf('  [6] Conectar camara del CELULAR por Wi-Fi (IP Webcam / DroidCam)\n');
        fprintf('\n');
        fprintf('  --- PARAMETROS Y VALIDACION PDI ---\n');
        fprintf('  [7] Cambiar perfil de apariencia [0=Auto, 1-4=Manual] o ajustar Umbral/Filtro\n');
        fprintf('  [0] Salir (deja .slx guardado en Modo Video PDF listo para entregar)\n');
        fprintf('------------------------------------------------------------------------\n');

        op = strtrim(input(sprintf('  Elige una opcion [0-7] (Enter = %s): ', def_op), 's'));
        if isempty(op)
            op = def_op;
        end

        switch op
            case '1'
                [cfg_sub, ok_sub] = gestionar_videos_gato('cargar_directo');
                if ok_sub
                    assignin('base', 'Modo_Entrada_C3', 'video');
                    fprintf('\n  Perfil de apariencia para analizar el video subido:\n');
                    fprintf('    [Enter / 0] Automatico Adaptativo (Recomendado — detecta cualquier gato)\n');
                    fprintf('    [1] Oscuro/Negro  [2] Claro/Blanco  [3] Naranja/Calido  [4] Gris/Atigrado\n');
                    op_p = strtrim(input('  Elige perfil [Enter = 0 Automatico]: ', 's'));
                    if isempty(op_p)
                        p_elegido = 0;
                    else
                        p_num = str2double(op_p);
                        if ~isnan(p_num) && p_num >= 0 && p_num <= 4
                            p_elegido = round(p_num);
                        else
                            p_elegido = 0;
                        end
                    end
                    assignin('base', 'Perfil_Gato', p_elegido);
                    assignin('base', 'Umbral_Principal', umb_sugerido(p_elegido + 1));

                    construir_modelo_C3('video', cfg_sub.archivo_rel, cfg_sub.duracion_s, true);
                    lanzar_simulacion_video(cfg_sub);
                end

            case '2'
                assignin('base', 'Modo_Entrada_C3', 'video');
                [cfg_v, ~] = gestionar_videos_gato('asegurar_inicial');
                construir_modelo_C3('video', cfg_v.archivo_rel, cfg_v.duracion_s, true);
                lanzar_simulacion_video(cfg_v);

            case '3'
                [cfg_nuevo, ok_sel] = gestionar_videos_gato('elegir');
                if ok_sel
                    assignin('base', 'Modo_Entrada_C3', 'video');
                    construir_modelo_C3('video', cfg_nuevo.archivo_rel, cfg_nuevo.duracion_s, true);
                    ej = lower(strtrim(input('  Ejecutar deteccion con este video ahora? [S/n] (Enter = S): ', 's')));
                    if isempty(ej) || strcmp(ej, 's') || strcmp(ej, 'si') || strcmp(ej, 'y')
                        lanzar_simulacion_video(cfg_nuevo);
                    end
                end

            case '4'
                assignin('base', 'Modo_Entrada_C3', 'camara');
                construir_modelo_C3('camara', '', inf, false);
                lanzar_deteccion_tiempo_real();

            case '5'
                capturar_frame_camara('cerrar_todo');
                cfg_cam = seleccionar_camara_gato('pc');
                assignin('base', 'Camara_Activa_Cfg', cfg_cam);
                assignin('base', 'Modo_Entrada_C3', 'camara');

            case '6'
                capturar_frame_camara('cerrar_todo');
                cfg_cam = seleccionar_camara_gato('celular');
                assignin('base', 'Camara_Activa_Cfg', cfg_cam);
                assignin('base', 'Modo_Entrada_C3', 'camara');

            case '7'
                fprintf('\n  Perfiles de Apariencia (Problema A — 100%% sin diferencia de cuadros):\n');
                for p = 0:4
                    fprintf('    (%d) %s\n', p, nombres_perfil{p + 1});
                end
                np = str2double(strtrim(input('  Elige perfil [0-4] (Enter mantiene actual): ', 's')));
                if ~isnan(np) && np >= 0 && np <= 4
                    p_sel = round(np);
                    assignin('base', 'Perfil_Gato', p_sel);
                    assignin('base', 'Umbral_Principal', umb_sugerido(p_sel + 1));
                    fprintf('  -> Perfil %d activo (Umbral sugerido = %.2f)\n', p_sel, umb_sugerido(p_sel + 1));
                end
                nu = str2double(strtrim(input('  Ajustar Umbral_Principal [0.05 - 0.95] (Enter mantiene): ', 's')));
                if ~isnan(nu) && nu >= 0.05 && nu <= 0.95
                    assignin('base', 'Umbral_Principal', nu);
                end
                ns = str2double(strtrim(input('  Sigma del filtro Gaussiano 5x5 [0.4 - 4.0] (Enter mantiene): ', 's')));
                if ~isnan(ns) && ns >= 0.3 && ns <= 5.0
                    assignin('base', 'Sigma_Gauss_C3', ns);
                    assignin('base', 'H_gauss', crear_gaussiano_2d(5, ns));
                    fprintf('  -> Filtro Gaussiano actualizado (sigma = %.2f)\n', ns);
                end
                na = str2double(strtrim(input('  Area minima del objeto en px^2 [150 - 25000] (Enter mantiene): ', 's')));
                if ~isnan(na) && na >= 100 && na <= 50000
                    assignin('base', 'Area_Min_Px', round(na));
                end

                % Persistir los nuevos parametros por defecto en el .slx de entrega
                cfg_v = obtener_video_cfg_actual();
                construir_modelo_C3('video', cfg_v.archivo_rel, cfg_v.duracion_s, true);

            case '0'
                capturar_frame_camara('cerrar_todo');
                % Asegurar que el archivo .slx en disco quede siempre guardado en Modo Video PDF
                cfg_v = obtener_video_cfg_actual();
                mdl_nom = 'CatDetector';
                if bdIsLoaded(mdl_nom)
                    blks_mm = find_system(mdl_nom, 'SearchDepth', 1, 'Name', 'From Multimedia File');
                    if isempty(blks_mm)
                        construir_modelo_C3('video', cfg_v.archivo_rel, cfg_v.duracion_s, true);
                    end
                end
                salir = true;

            otherwise
                fprintf('  Opcion no valida.\n');
        end
    end
end

function inicializar_variables_base()
    definir_si_no_existe('Modo_Entrada_C3', 'video');
    definir_si_no_existe('Perfil_Gato', 0);
    definir_si_no_existe('Umbral_Principal', 0.22);
    definir_si_no_existe('Sigma_Gauss_C3', 1.2);
    definir_si_no_existe('Area_Min_Px', 900);
    definir_si_no_existe('Area_Max_Px', 115000);
    definir_si_no_existe('Vel_Mov_PxS', 18.0);
    definir_si_no_existe('Vel_Desc_PxS', 7.5);
    definir_si_no_existe('Tiempo_Descanso_S', 3.0);
    definir_si_no_existe('Ts_Video', 0.05);
    definir_si_no_existe('H_gauss', crear_gaussiano_2d(5, 1.2));

    gestionar_videos_gato('asegurar_inicial');

    if ~evalin('base', 'exist(''Camara_Activa_Cfg'', ''var'')')
        assignin('base', 'Camara_Activa_Cfg', seleccionar_camara_gato('auto'));
    end
end

function m = obtener_modo_actual()
    m = 'video';
    try
        if evalin('base', 'exist(''Modo_Entrada_C3'', ''var'')')
            v = evalin('base', 'Modo_Entrada_C3');
            if ischar(v) || isstring(v)
                m = char(v);
            end
        end
    catch
    end
end

function cfg_v = obtener_video_cfg_actual()
    try
        if evalin('base', 'exist(''Video_Activo_Cfg'', ''var'')')
            c = evalin('base', 'Video_Activo_Cfg');
            if isstruct(c) && isfield(c, 'archivo_rel') && isfile(c.ruta_abs)
                cfg_v = c;
                return;
            end
        end
    catch
    end
    [cfg_v, ~] = gestionar_videos_gato('asegurar_inicial');
end

function definir_si_no_existe(nombre_var, valor_def)
    if ~evalin('base', sprintf('exist(''%s'', ''var'')', nombre_var))
        assignin('base', nombre_var, valor_def);
    end
end

function H_g = crear_gaussiano_2d(tam, sigma)
    r = floor(tam / 2);
    [xg, yg] = meshgrid(-r:r, -r:r);
    H_g = single(exp(-(xg.^2 + yg.^2) / (2 * sigma^2)));
    H_g = H_g / sum(H_g(:));
end

function lanzar_simulacion_video(cfg_v)
    mdl = 'CatDetector';
    open_system(mdl);
    fprintf('\n[MODO VIDEO PDF] Reproduciendo "%s" (origen: %s, %.1f s)...\n', ...
        cfg_v.archivo_rel, cfg_v.origen_nombre, cfg_v.duracion_s);
    fprintf('                 Bloque activo: From Multimedia File (ruta relativa).\n');
    fprintf('                 Presiona STOP en Simulink si deseas detener antes del final.\n');
    set_param(mdl, 'SimulationCommand', 'start');
    pause(0.4);
    while bdIsLoaded(mdl) && any(strcmp(get_param(mdl, 'SimulationStatus'), {'initializing', 'running', 'updating'}))
        drawnow;
        pause(0.2);
    end
    fprintf('[OK] Reproduccion y analisis de video finalizados.\n');
end

function lanzar_deteccion_tiempo_real()
    mdl = 'CatDetector';
    open_system(mdl);
    set_param(mdl, 'StopTime', 'inf');
    fprintf('\n[EN VIVO] Detectando en tiempo real en Simulink...\n');
    fprintf('          Para detener o volver al menu, presiona STOP en Simulink.\n');
    set_param(mdl, 'SimulationCommand', 'start');
    pause(0.5);
    while bdIsLoaded(mdl) && any(strcmp(get_param(mdl, 'SimulationStatus'), {'initializing', 'running', 'updating'}))
        drawnow;
        pause(0.2);
    end
    capturar_frame_camara('detener');
end

function s = obtener_nombre_so()
    if ispc
        s = 'Windows (Compatible PC Profesor)';
    elseif ismac
        s = 'macOS';
    else
        s = 'Arch Linux';
    end
end
