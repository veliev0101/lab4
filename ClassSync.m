classdef ClassSync < handle
    properties (SetAccess = private)
        isTransparent;
        sps;
        PLFramer;
        LogLanguage;
    end
    methods
        function obj = ClassSync(Params, PLFramer, LogLanguage)
            obj.isTransparent = Params.Sig.isTransparent;
            obj.sps = Params.Sig.sps;
            obj.PLFramer = PLFramer;
            obj.LogLanguage = LogLanguage;
        end
        
        function [OutData, InstChannelParams] = StepRx(obj, InData, InstChannelParams)
            if obj.isTransparent
                OutData = InData;
                return
            end
            
            % 1. Грубая оценка STO по корреляции с SoF
            best_n = 1;
            max_metric = -inf;
            SOF = obj.PLFramer.SOF_Symbols;
            
            % Перебираем от 1 до 10 отсчетов (с запасом на STO)
            for n = 1:min(10, length(InData))
                Dec = InData(n:obj.sps:end);
                if length(Dec) >= 26
                    rx_sof = Dec(1:26);
                    % Ищем максимум корреляции по модулю, чтобы CFO не влиял
                    metric = abs(sum(rx_sof .* conj(SOF)));
                    if metric > max_metric
                        max_metric = metric;
                        best_n = n;
                    end
                end
            end
            
            n_sof = best_n;
            
            % Децимация с найденной правильной фазы
            Decimated = InData(n_sof:obj.sps:end);
            
            if length(Decimated) < 26
                OutData = Decimated;
                return;
            end
            
            % 2. Грубая оценка CFO и фазы по SoF
            Rx_SOF = Decimated(1:26);
            y = Rx_SOF .* conj(SOF);
            
            % Оценка CFO по разности фаз двух половин SoF
            eps_est = angle(sum(y(14:26) .* conj(y(1:13)))) / (2*pi*13);
            phase_est = angle(sum(y));
            
            % 3. Компенсация CFO и фазы
            n = (0:length(Decimated)-1)';
            Decimated = Decimated .* exp(-1j*(2*pi*eps_est*n + phase_est));
            
            % 4. Уточнение оценки по пилотам
            pilot_idx = obj.PLFramer.PilotRelIndices;
            if ~isempty(pilot_idx) && max(pilot_idx) <= length(Decimated)
                p = Decimated(pilot_idx);
                num_p = length(p);
                
                % Ожидаемые пилоты
                amp_est = mean(abs(p));
                expected_p = repmat(obj.PLFramer.Pilot_Symbols, ceil(num_p/36), 1);
                expected_p = expected_p(1:num_p) * amp_est;
                
                y_p = p .* conj(expected_p);
                n_p = pilot_idx - 1;
                phase_p = unwrap(angle(y_p));
                
                % Линейная аппроксимация остаточных CFO и фазы
                pf = polyfit(n_p, phase_p, 1);
                eps_res = pf(1) / (2*pi);
                phase_res = pf(2);
                
                Decimated = Decimated .* exp(-1j*(2*pi*eps_res*n + phase_res));
                
                % 5. Оценка дисперсии шума по пилотам
                noise_var = mean(abs(Decimated(pilot_idx) - expected_p).^2);
                if noise_var > 0
                    InstChannelParams.Variance = noise_var;
                end
            end
            
            OutData = Decimated;
        end
    end
end