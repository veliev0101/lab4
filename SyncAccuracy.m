function Res = SyncAccuracy(ParamsNum, h2dBs, NumFrames)
%
% Исследование точности оценок STO, CFO, постоянной фазы и дисперсии шума
% по пилотам (задача 4). Параметры задаются непосредственно в скрипте:
% ParamsNum = 5,6,7,8 соответствуют наборам Set 5..8 из Setup.m
% (QPSK R=3/4, beta=0.20, Sps=4, Span=10, пилоты включены).
%
%   ParamsNum - номер набора (5..8), по умолчанию 5
%   h2dBs     - вектор значений h2 = Eb/N0 (дБ), по умолчанию 0:1:8
%   NumFrames - число кадров на точку, по умолчанию 200
%
% Результат сохраняется в Results/SyncAccuracy_<ParamsNum>.mat
%
% Строятся три графика:
%   1) СКО оценки CFO (epsilon) для SOF / SOF+пилоты / финальная + ГКР(SOF);
%   2) оценка дисперсии шума: sigma^2_est / N0 (среднее ± СКО) и идеал = 1;
%   3) СКО оценки постоянной фазы phi для SOF / SOF+пилоты / финальная.

    if nargin < 1 || isempty(ParamsNum), ParamsNum = 5; end
    if nargin < 2 || isempty(h2dBs),     h2dBs = 0:1:8; end
    if nargin < 3 || isempty(NumFrames), NumFrames = 200; end

    if ~isscalar(ParamsNum) || ParamsNum < 5 || ParamsNum > 8
        error('ParamsNum должен быть скаляром 5..8');
    end

    LogLanguage = 'Russian';

    % --- Параметры без ReadSetup/SetParams ---
        P = SyncAccuracyParams(ParamsNum);

    % --- Расчёт/проверка зависимых параметров ---
        P = CalcAndCheckParams(P, LogLanguage);

    % --- Объекты ---
        Objs.Encoder = ClassEncoder(P, LogLanguage);
        Objs.Mapper  = ClassMapper(P, LogLanguage);
        Objs.Sig     = ClassSig(P, LogLanguage);
        Objs.Channel = ClassChannel(P, Objs, LogLanguage);

    NumH = length(h2dBs);

    Res.h2dBs  = h2dBs;
    Res.EsN0dB = zeros(1, NumH);

    Res.PNotFoundSTO = zeros(1, NumH);

    Res.RMSE_Eps_SOF   = nan(1, NumH);
    Res.RMSE_Eps_Pilot = nan(1, NumH);
    Res.RMSE_Eps_Final = nan(1, NumH);
    Res.CRB_Eps_SOF    = zeros(1, NumH);

    Res.RMSE_Phi_SOF   = nan(1, NumH);
    Res.RMSE_Phi_Pilot = nan(1, NumH);
    Res.RMSE_Phi_Final = nan(1, NumH);

    Res.VarRatioMean = nan(1, NumH);
    Res.VarRatioStd  = nan(1, NumH);

    Res.PLSErr = zeros(1, NumH);

    Nldpc = P.Encoder.Nldpc;

    for q = 1:NumH
        h2dB = h2dBs(q);

        Er     = zeros(NumFrames, 3);
        ErPhi  = nan(NumFrames, 3);
        Vr     = zeros(NumFrames, 1);
        Valid  = false(NumFrames, 1);

        Nerr   = 0;
        PlsBad = 0;

        for f = 1:NumFrames
            Bits = randi([0 1], Nldpc, 1);
            Tx = Objs.Sig.StepTx(Objs.Mapper.StepTx(Bits));
            [Rx, ICP] = Objs.Channel.Step(Tx, h2dB);
            [~, Info] = Objs.Sig.StepRx(Rx, ICP);

            Nerr = Nerr + (Info.nHat ~= ICP.STO);

            Er(f, :) = [Info.EpsSOF, Info.EpsPilot, Info.EpsFinal] - ICP.CFO;

            ErPhi(f, :) = [ ...
                angle(exp(1j*(Info.PhiSOF   - ICP.Phase))), ...
                angle(exp(1j*(Info.PhiPilot - ICP.Phase))), ...
                angle(exp(1j*(Info.Phi      - ICP.Phase))) ];

            Vr(f)  = Info.VarEst / ICP.Variance;
            PlsBad = PlsBad + ~Info.PLSOk;
            Valid(f) = (Info.nHat == ICP.STO) && Info.PLSOk;
        end

        Res.PNotFoundSTO(q) = Nerr / NumFrames;
        Res.PLSErr(q)       = PlsBad / NumFrames;

        if any(Valid)
            m = Valid;

            Res.RMSE_Eps_SOF(q)   = sqrt(mean(Er(m,1).^2));
            Res.RMSE_Eps_Pilot(q) = sqrt(mean(Er(m,2).^2));
            Res.RMSE_Eps_Final(q) = sqrt(mean(Er(m,3).^2));

            m1 = m & ~isnan(ErPhi(:,1));
            m2 = m & ~isnan(ErPhi(:,2));
            m3 = m & ~isnan(ErPhi(:,3));

            if any(m1), Res.RMSE_Phi_SOF(q)   = sqrt(mean(ErPhi(m1,1).^2)); end
            if any(m2), Res.RMSE_Phi_Pilot(q) = sqrt(mean(ErPhi(m2,2).^2)); end
            if any(m3), Res.RMSE_Phi_Final(q) = sqrt(mean(ErPhi(m3,3).^2)); end

            Res.VarRatioMean(q) = mean(Vr(m));
            Res.VarRatioStd(q)  = std(Vr(m));
        end

        g = Objs.Channel.EsN0(h2dB);
        Res.EsN0dB(q) = 10*log10(g);

        N = 26;
        Res.CRB_Eps_SOF(q) = sqrt(3 / (2*pi^2 * g * N*(N^2-1)));

        fprintf(['h2 = %5.2f dB (Es/N0 = %5.2f dB): ', ...
            'P(STO err) = %.3f, ', ...
            'RMSE eps: SOF %.2e, pilots %.2e, final %.2e, ', ...
            'RMSE phi: SOF %.2e, pilots %.2e, final %.2e, ', ...
            'Var/N0 = %.3f (std %.3f), PLS err %.3f\n'], ...
            h2dB, Res.EsN0dB(q), Res.PNotFoundSTO(q), ...
            Res.RMSE_Eps_SOF(q), Res.RMSE_Eps_Pilot(q), ...
            Res.RMSE_Eps_Final(q), ...
            Res.RMSE_Phi_SOF(q), Res.RMSE_Phi_Pilot(q), ...
            Res.RMSE_Phi_Final(q), ...
            Res.VarRatioMean(q), Res.VarRatioStd(q), Res.PLSErr(q));
    end

    if ~isfolder('Results'), mkdir('Results'); end
    save(sprintf('Results/SyncAccuracy_%02d.mat', ParamsNum), 'Res', 'P');

    % --- График 1: СКО оценки CFO ---
    figure('Color', 'w');
    semilogy(h2dBs, Res.RMSE_Eps_SOF,   'o-', ...
             h2dBs, Res.RMSE_Eps_Pilot, 's-', ...
             h2dBs, Res.RMSE_Eps_Final, 'd-', ...
             h2dBs, Res.CRB_Eps_SOF,    'k--', 'LineWidth', 1.2);
    grid on;
    xlabel('{\ith}^2, дБ');
    ylabel('СКО(\epsilon)');
    legend('по SOF', 'SOF + пилоты', 'финальная', 'ГКР (SOF)', ...
        'Location', 'southwest');
    title('Точность оценки частотной расстройки (CFO)');

    % --- График 2: оценка дисперсии шума ---
    figure('Color', 'w');
    errorbar(h2dBs, Res.VarRatioMean, Res.VarRatioStd, 'o-', ...
        'LineWidth', 1.2, 'MarkerSize', 6);
    hold on;
    yline(1, 'k--', 'LineWidth', 1.0);
    grid on;
    xlabel('{\ith}^2, дБ');
    ylabel('\sigma^2_{est} / N_0');
    title('Оценка дисперсии шума по пилотам');
    legend('среднее \pm СКО', 'идеал = 1', 'Location', 'best');

    % --- График 3: СКО оценки постоянной фазы ---
    figure('Color', 'w');
    semilogy(h2dBs, Res.RMSE_Phi_SOF,   'o-', ...
             h2dBs, Res.RMSE_Phi_Pilot, 's-', ...
             h2dBs, Res.RMSE_Phi_Final, 'd-', 'LineWidth', 1.2);
    grid on;
    xlabel('{\ith}^2, дБ');
    ylabel('СКО(\phi), рад');
    legend('по SOF', 'SOF + пилоты', 'финальная', ...
        'Location', 'southwest');
    title('Точность оценки постоянной фазы');
end

% -------------------------------------------------------------------------
function P = SyncAccuracyParams(ParamsNum)
% Полностью самостоятельный набор параметров (без ReadSetup/SetParams).
% Соответствует наборам Set 5..8 из Setup.m: QPSK R=3/4, beta=0.20,
% Sps=4, Span=10, пилоты включены.

    P = struct();

    P.Source.NumBitsPerFrame = 1000;

    P.Encoder.isTransparent = false;
    P.Encoder.LDPCRate      = 3/4;
    P.Encoder.MaxNumIter    = 50;

    P.Interleaver.isTransparent = true;

    P.Mapper.isTransparent   = false;
    P.Mapper.Type            = 'PSK';
    P.Mapper.ModulationOrder = 4;
    P.Mapper.PhaseOffset     = pi/4;
    P.Mapper.SymbolMapping   = 'Gray';
    P.Mapper.DecisionMethod  = 'Approximate log-likelihood ratio';

    P.Sig.isTransparent = false;
    P.Sig.Sps           = 4;
    P.Sig.RollOff       = 0.2;
    P.Sig.Span          = 10;
    P.Sig.NoiseEst      = 'Pilots';
    P.Sig.SearchSymbols = 20;
    P.Sig.EpsMax        = 0.05;
    P.Sig.EpsStep       = 0.002;
    P.Sig.PilotLags     = 18;

    P.Channel.isTransparent = false;
    P.Channel.PhaseMode     = 'Random';

    switch ParamsNum
        case 5
            P.Sig.SyncMode = 'Full';
            P.Channel.STO  = 3;
            P.Channel.CFO  = 0.02;
        case 6
            P.Sig.SyncMode = 'Full';
            P.Channel.STO  = 10;
            P.Channel.CFO  = -0.01;
        case 7
            P.Sig.SyncMode = 'SOF';
            P.Channel.STO  = 3;
            P.Channel.CFO  = 0.02;
        case 8
            P.Sig.SyncMode = 'Pilot';
            P.Channel.STO  = 3;
            P.Channel.CFO  = 0.02;
    end

    P.BER    = struct();
    P.Common = struct();
end