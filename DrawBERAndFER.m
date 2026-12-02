function DrawBERAndFER(DirName)
%
% Функция прорисовки кривых вероятности битовой и кадровой ошибок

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

    % Создадим два полотна и оси
    f  = cell(2, 1);
    ax = cell(2, 1);
    for k = 1:2
        f{k} = figure;
        ax{k} = axes;
        hold(ax{k}, 'on');
    end

    LegStr = cell(0); % Массив для формирования понятной легенды

    % Цикл по всем файлам
    for k = 1:length(Names)
        % Загрузка результатов (теперь грузим и Params)
        load([DirName, '\', Names{k}, '.mat'], 'Res', 'Params');
        
        % Формируем красивое имя для легенды
        sync_str = 'Sync:OFF';
        if isfield(Params, 'Sync') && ~Params.Sync.isTransparent
            sync_str = 'Sync:ON';
        end
        name_str = sprintf('%s, n0=%d, eps=%.2f', sync_str, Params.Channel.n0, Params.Channel.eps);
        LegStr{end+1} = name_str;

        % Прорисовка
        figure(f{1});
        plot(ax{1}, Res.h2dBs, Res.NumErBits ./ Res.NumTrBits, ...
            'LineWidth', 1.5, 'MarkerSize', 6, 'Marker', '.');
        figure(f{2});
        plot(ax{2}, Res.h2dBs, Res.NumErFrames ./ Res.NumTrFrames, ...
            'LineWidth', 1.5, 'MarkerSize', 6, 'Marker', '.');
    end

    for k = 1:2
        figure(f{k});
        grid on;
        set(ax{k}, 'YScale', 'log');
        
        % Устанавливаем единый диапазон по оси X для всех графиков
        xlim(ax{k}, [0, 15]); 

        if k == 1
            title('BER');
        else
            title('FER');
        end
        xlabel('{\ith}^2 (dB)');

        % Прорисовка стандартных BER (теоретических кривых)
        if k == 1
            h2dB = 0:0.1:15; % Также ограничиваем теоретические кривые этим диапазоном
            BER_qpsk = berawgn(h2dB, 'qam', 4);
            plot(ax{1}, h2dB, BER_qpsk, 'k--', 'LineWidth', 1.5);
            LegStr{end+1} = 'Theoretical QPSK'; 

            BER_16qam = berawgn(h2dB, 'qam', 16);
            plot(ax{1}, h2dB, BER_16qam, 'k:', 'LineWidth', 1.5);
            LegStr{end+1} = 'Theoretical 16-QAM';
        end

        % Добавим легенду
        legend(ax{k}, LegStr, 'Interpreter', 'none', 'Location', 'southwest');
    end
end