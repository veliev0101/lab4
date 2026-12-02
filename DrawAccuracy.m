function DrawAccuracy(DirName)
%
% Функция прорисовки точности оценок STO и CFO (RMSE)

    if nargin == 0
        DirName = 'Results';
    end

    Listing = dir(DirName);
    Names = cell(0);

    for k = 1:length(Listing)
        if ~Listing(k).isdir
            FName = Listing(k).name;
            if length(FName) > 4 && isequal(FName(end-3:end), '.mat')
                Names{end+1} = FName(1:end-4); %#ok<AGROW>
            end
        end
    end

    if isempty(Names)
        error('Не найдены файлы с результатами!');
    end

    % Создадим полотна для STO и CFO
    f1 = figure; ax1 = axes; hold(ax1, 'on');
    f2 = figure; ax2 = axes; hold(ax2, 'on');

    LegStr = cell(0);

    for k = 1:length(Names)
        load([DirName, '\', Names{k}, '.mat'], 'Res', 'Params');
        
        if isfield(Res, 'SumSqErrSTO')
            % Проверяем статус синхронизации
            is_sync_on = isfield(Params, 'Sync') && ~Params.Sync.isTransparent;
            
            % Если синхронизация выключена, ошибка оценки не имеет смысла 
            % (она равна 0, что на лог-шкале не отобразится)
            if ~is_sync_on
                continue; % Пропускаем графики для выключенной синхронизации
            end

            name_str = sprintf('n0=%d, eps=%.2f', Params.Channel.n0, Params.Channel.eps);
            LegStr{end+1} = name_str;

            % Вычисляем RMSE (добавляем eps, чтобы избежать log(0) при нулевой ошибке)
            rmse_sto = sqrt(Res.SumSqErrSTO ./ Res.NumTrFrames) + eps;
            rmse_cfo = sqrt(Res.SumSqErrCFO ./ Res.NumTrFrames) + eps;
            
            figure(f1); plot(ax1, Res.h2dBs, rmse_sto, 'LineWidth', 1.5, 'Marker', '.', 'MarkerSize', 8);
            figure(f2); plot(ax2, Res.h2dBs, rmse_cfo, 'LineWidth', 1.5, 'Marker', '.', 'MarkerSize', 8);
        end
    end

    figure(f1); 
    grid on; 
    xlim(ax1, [0, 15]); % Единый диапазон X
    title('Точность оценки STO (RMSE)'); 
    xlabel('{\ith}^2 (dB)'); 
    ylabel('RMSE STO (отсчетов)'); 
    if ~isempty(LegStr)
        legend(ax1, LegStr, 'Interpreter', 'none', 'Location', 'northeast');
    end

    figure(f2); 
    grid on; 
    xlim(ax2, [0, 15]); % Единый диапазон X
    set(ax2, 'YScale', 'log'); 
    title('Точность оценки CFO (RMSE)'); 
    xlabel('{\ith}^2 (dB)'); 
    ylabel('RMSE CFO'); 
    if ~isempty(LegStr)
        legend(ax2, LegStr, 'Interpreter', 'none', 'Location', 'northeast');
    end
end