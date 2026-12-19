function ok = subir_y_detectar_video(ruta_video, perfil_opcional)
% SUBIR_Y_DETECTAR_VIDEO Modo directo para elegir cualquier video del PC y detectar al gato.
%
% Cat Detector (MATLAB/Simulink) — Catedra 3 PDI
%
% Uso:
%   subir_y_detectar_video()
%       Abre de inmediato el explorador de archivos del sistema (sin depender de
%       ningun directorio especifico), normaliza el video elegido a <= 640x480 px
%       junto al .slx como 'input_video.avi' (ruta relativa segun PDF),
%       activa por defecto la deteccion automatica por apariencia (Perfil_Gato = 0)
%       y ejecuta la simulacion en Simulink.
%
%   subir_y_detectar_video('/cualquier/ruta/video.mp4')
%       Carga directamente el archivo indicado y lanza la deteccion.
%
%   subir_y_detectar_video('/cualquier/ruta/video.mp4', perfil_id)
%       Permite fijar opcionalmente el perfil (0=Auto, 1=Oscuro, 2=Claro, 3=Naranja, 4=Atigrado).

    dir_proy = fileparts(mfilename('fullpath'));
    if ~isempty(dir_proy)
        cd(dir_proy);
        addpath(dir_proy);
    end

    if nargin < 1
        ruta_video = '';
    end

    [cfg_v, ok] = gestionar_videos_gato('cargar_directo', ruta_video);
    if ~ok
        return;
    end

    assignin('base', 'Modo_Entrada_C3', 'video');

    if nargin >= 2 && ~isempty(perfil_opcional) && isnumeric(perfil_opcional) && ~isnan(perfil_opcional)
        p_sel = min(max(round(double(perfil_opcional)), 0), 4);
        umb_tabla = [0.22, 0.34, 0.72, 0.22, 0.20];
        assignin('base', 'Perfil_Gato', p_sel);
        assignin('base', 'Umbral_Principal', umb_tabla(p_sel + 1));
    elseif ~evalin('base', 'exist(''Perfil_Gato'', ''var'')')
        assignin('base', 'Perfil_Gato', 0);
        assignin('base', 'Umbral_Principal', 0.22);
    end

    construir_modelo_C3('video', cfg_v.archivo_rel, cfg_v.duracion_s, true);

    mdl = 'CatDetector';
    open_system(mdl);
    fprintf('\n[MODO VIDEO PDF] Detectando gato en "%s" (origen: %s | %dx%d | %.1f s)...\n', ...
        cfg_v.archivo_rel, cfg_v.origen_nombre, cfg_v.ancho, cfg_v.alto, cfg_v.duracion_s);
    fprintf('                 Bloque From Multimedia File con ruta relativa sin directorio fijo.\n');
    set_param(mdl, 'SimulationCommand', 'start');
    pause(0.4);
    while bdIsLoaded(mdl) && any(strcmp(get_param(mdl, 'SimulationStatus'), {'initializing', 'running', 'updating'}))
        drawnow;
        pause(0.2);
    end
    fprintf('[OK] Analisis del video finalizado.\n');
end
