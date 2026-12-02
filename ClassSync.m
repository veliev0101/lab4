classdef ClassSync < handle
    % Временная и частотная синхронизация приёмника DVB-S2.
    %
    % Алгоритм (на входе сигнал после согласованного RRC-фильтра, sps отсчётов
    % на символ):
    %   1. Совместный поиск (n, eps) по SoF: максимум |C(n, eps)|, где
    %          C(n, eps) = sum_m r_m(n) * conj(SOF[m]) * exp(-j*2*pi*eps*m),
    %          r_m(n) = y[n + m*sps],  m = 0..25.
    %      Результат - оценка STO (n_est) и грубая оценка CFO.
    %   2. Уточнение CFO по всем известным символам (SoF + пилоты): максимум
    %      периодограммы |sum_k z_k * exp(-j*2*pi*eps*m_k)| в окне вокруг
    %      грубой оценки. Базой служит весь кадр, поэтому фазовый набег на
    %      конце кадра оценивается точно. Постоянная фаза - arg той же суммы.
    %   3. Компенсация CFO и фазы во всём кадре.
    %   4. Оценка дисперсии шума по пилотам: сумма |z_i - mean(z)|^2 / (Np-1).
    %
    % Необязательные поля Params.Sync (можно задать в Setup.m):
    %   MaxSTO  - максимальная STO в отсчётах, поиск n0 = 0..MaxSTO (по умолч. 9)
    %   EpsMax  - полуширина сетки грубого поиска CFO (по умолч. 0.05)
    %   EpsStep - шаг сетки грубого поиска CFO        (по умолч. 0.002)
    %   EpsWin  - полуширина окна уточнения CFO       (по умолч. 0.02)
    properties (SetAccess = private)
        isTransparent;
        sps;
        PLFramer;
        MaxSTO;
        EpsMax;
        EpsStep;
        EpsWin;
        LogLanguage;
    end
    methods
        function obj = ClassSync(Params, PLFramer, LogLanguage)
            % Читаем параметр isTransparent для синхронизации из Params.Sync,
            % если его нет, берем из Params.Sig
            if isfield(Params, 'Sync') && isfield(Params.Sync, 'isTransparent')
                obj.isTransparent = Params.Sync.isTransparent;
            else
                obj.isTransparent = Params.Sig.isTransparent;
            end
            obj.sps = Params.Sig.sps;
            obj.PLFramer = PLFramer;
            obj.LogLanguage = LogLanguage;

            % Параметры поиска (значения по умолчанию)
            obj.MaxSTO  = 9;
            obj.EpsMax  = 0.05;
            obj.EpsStep = 0.002;
            obj.EpsWin  = 0.02;
            if isfield(Params, 'Sync')
                if isfield(Params.Sync, 'MaxSTO')
                    obj.MaxSTO = Params.Sync.MaxSTO;
                end
                if isfield(Params.Sync, 'EpsMax')
                    obj.EpsMax = Params.Sync.EpsMax;
                end
                if isfield(Params.Sync, 'EpsStep')
                    obj.EpsStep = Params.Sync.EpsStep;
                end
                if isfield(Params.Sync, 'EpsWin')
                    obj.EpsWin = Params.Sync.EpsWin;
                end
            end
        end

        function [OutData, InstChannelParams] = StepRx(obj, InData, InstChannelParams)
            InData = InData(:);

            if obj.isTransparent
                % Без синхронизации выполняем только децимацию до символьной
                % скорости с фиксированной фазой (отсчёт 1). STO и CFO не
                % компенсируются.
                OutData = InData(1:obj.sps:end);
                return
            end

            SOF  = obj.PLFramer.SOF_Symbols(:);
            LSof = numel(SOF);
            m    = (0:LSof-1).';

            % ---------------------------------------------------------------
            % 1. Совместный поиск (n, eps) по SoF
            % ---------------------------------------------------------------
            EpsGrid = -obj.EpsMax : obj.EpsStep : obj.EpsMax;      % 1 x Ne
            E = exp(-1j*2*pi*m*EpsGrid);                           % LSof x Ne

            BestMetric = -inf;
            BestN      = 0;
            BestEps    = 0;
            for n0 = 0:obj.MaxSTO
                idx = 1 + n0 + (0:LSof-1).' * obj.sps;             % LSof x 1
                if idx(end) > numel(InData)
                    break;
                end
                r = InData(idx);
                C = abs((r .* conj(SOF)).' * E);                   % 1 x Ne
                [Cmax, k] = max(C);
                if Cmax > BestMetric
                    BestMetric = Cmax;
                    BestN      = n0;
                    BestEps    = EpsGrid(k);
                end
            end

            if isinf(BestMetric)
                % Кадр слишком короткий для поиска SoF
                InstChannelParams.n_est   = 0;
                InstChannelParams.eps_est = 0;
                OutData = InData(1:obj.sps:end);
                return
            end

            % Оценка STO (в отсчётах) и децимация с найденной фазы
            InstChannelParams.n_est = BestN;
            Decimated = InData(1+BestN : obj.sps : end);

            if numel(Decimated) < LSof
                InstChannelParams.eps_est = BestEps;
                OutData = Decimated;
                return
            end

            % ---------------------------------------------------------------
            % 2. Уточнение CFO и оценка фазы по известным символам (SoF + пилоты)
            % ---------------------------------------------------------------
            PilotIdx = obj.PLFramer.PilotRelIndices(:);
            isPilots = ~isempty(PilotIdx) && (max(PilotIdx) <= numel(Decimated));

            if isPilots
                PilotSym  = obj.PLFramer.Pilot_Symbols(:);
                NumBlocks = floor(numel(PilotIdx) / numel(PilotSym));
                PilotRef  = repmat(PilotSym, NumBlocks, 1);
                KnownPos  = [m; PilotIdx - 1];       % номера символов от начала SoF
                KnownRef  = [SOF; PilotRef];
            else
                KnownPos  = m;
                KnownRef  = SOF;
            end
            z    = Decimated(KnownPos + 1) .* conj(KnownRef);
            Span = max(KnownPos);

            if isPilots
                % Грубый проход по окну вокруг оценки по SoF
                EpsC = (BestEps - obj.EpsWin) : (1/(4*Span)) : (BestEps + obj.EpsWin);
                Pc   = abs(exp(-1j*2*pi*EpsC(:)*KnownPos.') * z);
                [~, k] = max(Pc);
                Eps1 = EpsC(k);

                % Точный проход вокруг найденного максимума
                EpsF = (Eps1 - 1/(2*Span)) : (1/(40*Span)) : (Eps1 + 1/(2*Span));
                Pf   = abs(exp(-1j*2*pi*EpsF(:)*KnownPos.') * z);
                [~, k] = max(Pf);
                EpsHat = EpsF(k);
            else
                EpsHat = BestEps;
            end

            % Постоянная фаза: аргумент корреляции после снятия CFO
            PhiHat = angle(sum(z .* exp(-1j*2*pi*EpsHat*KnownPos)));

            InstChannelParams.eps_est = EpsHat;

            % ---------------------------------------------------------------
            % 3. Компенсация CFO и фазы во всём кадре
            % ---------------------------------------------------------------
            n = (0:numel(Decimated)-1).';
            Decimated = Decimated .* exp(-1j*(2*pi*EpsHat*n + PhiHat));

            % ---------------------------------------------------------------
            % 4. Оценка дисперсии шума по пилотам
            % ---------------------------------------------------------------
            if isPilots
                zp = Decimated(PilotIdx);
                Np = numel(zp);
                if Np > 1
                    NoiseVar = sum(abs(zp - mean(zp)).^2) / (Np - 1);
                    if NoiseVar > 0
                        InstChannelParams.Variance = NoiseVar;
                    end
                end
            end

            OutData = Decimated;
        end
    end
end
