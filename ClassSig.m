classdef ClassSig < handle
    % Формирование сигнала DVB-S2 (PLFRAME + RRC) и приём с синхронизацией.
    %   Tx: XFECFRAME -> пилоты -> PL-скремблирование -> PLHEADER -> RRC
    %   Rx: согласованный RRC -> оценка STO/CFO/phi по SOF -> уточнение по
    %       пилотам -> оценка дисперсии шума -> декодирование PLS ->
    %       выдача модуляционных символов XFECFRAME
    properties (SetAccess = private) % Переменные из параметров
        isTransparent;
        LogLanguage;
        Sps; RollOff; Span;
        SyncMode; NoiseEst;
        SearchSymbols; EpsMax; EpsStep; PilotLags;
    end
    properties (SetAccess = private) % Вычисляемые переменные
        EpsGrid;
        ModCod;
        NumSlots; NumPilotBlocks; NPL;
        SOF;            % 26 символов SOF
        PLSBank;        % 128 x 64 - все возможные PLSCODE (символы)
        PLSExpected;    % номер (0..127) передаваемого PLS
        Scr;            % последовательность PL-скремблирования
        PilotIdx;       % индексы пилотов в PLFRAME (с 1)
        DataIdx;        % индексы данных в PLFRAME (с 1)
        BodyPilotIdx;   % то же, но внутри части после PLHEADER
        BodyDataIdx;
        H;              % импульсная характеристика RRC (единичная энергия)
        NRef;           % позиция SOF при STO = 0 (отсчёты, с 0)
        Pilot0;         % значение пилота (1+j)/sqrt(2)
    end
    methods
        function obj = ClassSig(Params, LogLanguage) % Конструктор
            Sig  = Params.Sig;
            obj.isTransparent = Sig.isTransparent;
            obj.LogLanguage = LogLanguage;
            if obj.isTransparent
                return
            end
            obj.Sps = Sig.Sps; obj.RollOff = Sig.RollOff;
            obj.Span = Sig.Span; obj.SyncMode = Sig.SyncMode;
            obj.NoiseEst = Sig.NoiseEst;
            obj.SearchSymbols = Sig.SearchSymbols;
            obj.EpsMax = Sig.EpsMax; obj.EpsStep = Sig.EpsStep;
            obj.PilotLags = Sig.PilotLags;
            obj.EpsGrid = (-obj.EpsMax : obj.EpsStep : obj.EpsMax).';
            obj.ModCod = Params.Encoder.ModCodIndex;
            obj.Pilot0 = (1 + 1j)/sqrt(2);

            % RRC с единичной энергией
                h = rcosdesign(obj.RollOff, obj.Span, obj.Sps, 'sqrt');
                obj.H = h(:) / norm(h);
                obj.NRef = obj.Span * obj.Sps;

            % Структура PLFRAME: слоты по 90 символов, после каждых 16
            % слотов - пилотный блок из 36 символов (кроме совпадающего с
            % началом следующего SOF)
                Nsym = Params.Encoder.Nldpc / log2(Params.Mapper.ModulationOrder);
                obj.NumSlots = Nsym / 90;
                obj.NumPilotBlocks = floor((obj.NumSlots - 1) / 16);
                PilotB = zeros(36*obj.NumPilotBlocks, 1);
                DataB  = zeros(Nsym, 1);
                k = 0; pp = 0; dd = 0;
                for s = 1:obj.NumSlots
                    DataB(dd+1:dd+90) = k + (1:90); dd = dd + 90; k = k + 90;
                    if mod(s, 16) == 0 && s ~= obj.NumSlots
                        PilotB(pp+1:pp+36) = k + (1:36);
                        pp = pp + 36; k = k + 36;
                    end
                end
                obj.BodyPilotIdx = PilotB;
                obj.BodyDataIdx  = DataB;
                obj.PilotIdx = PilotB + 90;
                obj.DataIdx  = DataB + 90;
                obj.NPL = 90 + k;

            % Последовательность PL-скремблирования (Gold, n = 0)
                L = 2^18 - 1;
                x = zeros(L+18, 1); y = zeros(L+18, 1);
                x(1) = 1; y(1:18) = 1;
                for i = 1:L
                    x(i+18) = xor(x(i+7), x(i));
                    y(i+18) = xor(xor(y(i+10), y(i+7)), xor(y(i+5), y(i)));
                end
                z0 = mod(x(1:L) + y(1:L), 2);
                i0 = (0:k-1).';
                z1 = z0(mod(i0, L) + 1);
                z2 = z0(mod(i0 + 131072, L) + 1);
                obj.Scr = 1j .^ (z1 + 2*z2);

            % SOF = 0x18D2E82 (26 бит), pi/2-BPSK
                SofBits = dec2bin(hex2dec('18D2E82'), 26).' - '0';
                obj.SOF = PiHalfBPSK(SofBits(:));

            % PLSCODE: 7 бит (MODCOD 5, FECFRAME 1, пилоты 1) ->
            % биортогональный код (64,7) на основе RM(1,5) + скремблирование
            % последовательностью 0x719D83C953422DFA
                Seq = dec2bin(hex2dec(num2cell('719D83C953422DFA')), 4).';
                Seq = Seq(:) - '0';
                Bank = zeros(128, 64);
                i = 0:31;
                for v = 0:127
                    b = bitget(v, 7:-1:1);
                    yy = mod(b(1) + b(2)*bitget(i,1) + b(3)*bitget(i,2) ...
                        + b(4)*bitget(i,3) + b(5)*bitget(i,4) ...
                        + b(6)*bitget(i,5), 2);
                    cw = [yy, mod(yy + b(7), 2)];
                    cw = mod(cw(:) + Seq, 2);
                    Bank(v+1, :) = PiHalfBPSK(cw).';
                end
                obj.PLSBank = Bank;
                % MODCOD, normal FECFRAME (0), пилоты включены (1)
                obj.PLSExpected = obj.ModCod*4 + 0*2 + 1;
        end
        function OutData = StepTx(obj, InData)
            if obj.isTransparent
                OutData = InData;
                return
            end
            % PLHEADER
                Header = [obj.SOF; obj.PLSBank(obj.PLSExpected+1, :).'];
            % Тело PLFRAME: данные + пилоты, затем скремблирование
                Body = zeros(length(obj.Scr), 1);
                Body(obj.BodyPilotIdx) = obj.Pilot0;
                Body(obj.BodyDataIdx)  = InData(:);
                Frame = [Header; Body .* obj.Scr];
            % Повышение частоты дискретизации и RRC
                Up = zeros((obj.NPL-1)*obj.Sps + 1, 1);
                Up(1:obj.Sps:end) = Frame;
                OutData = conv(Up, obj.H);
        end
        function [OutData, Info] = StepRx(obj, InData, InstChannelParams)
            if obj.isTransparent
                OutData = InData;
                Info = InstChannelParams;
                return
            end
            Mode = obj.SyncMode;
            kk = (0:obj.NPL-1).';

            % Согласованный фильтр; запас нулей, чтобы индексы не выходили
            % за границы
                y = conv(InData(:), obj.H);
                y = [y; zeros((obj.NPL + 30)*obj.Sps, 1)];

            Eps0 = 0; Ph0 = 0; Eps = 0; Phi = 0;
            PhiSOF = 0; PhiPilot = NaN;
            EpsPilot = Eps0;

            if strcmp(Mode, 'None')
                nHat = obj.NRef;
                ysym = y(nHat + kk*obj.Sps + 1);
                yc = ysym;
                PhiSOF = 0; PhiPilot = NaN; Phi = 0;
            else
                % --- Совместная оценка STO, CFO, phi по SOF ---
                    m  = (0:25).';
                    ns = obj.NRef + (0 : obj.SearchSymbols*obj.Sps);
                    Rm = y(ns + m*obj.Sps + 1);                 % 26 x Nn
                    Z  = conj(obj.SOF) .* Rm;
                    E  = exp(-2j*pi * m * obj.EpsGrid.');       % 26 x Ne
                    C  = E.' * Z;                               % Ne x Nn
                    [~, I] = max(abs(C(:)));
                    [ie, in] = ind2sub(size(C), I);
                    nHat = ns(in);
                    Eps0 = obj.EpsGrid(ie);
                    % Параболическая интерполяция пика по оси eps, чтобы
                    % оценка не была привязана к узлам сетки
                    if ie > 1 && ie < length(obj.EpsGrid)
                        ca = abs(C(ie-1, in)); cb = abs(C(ie, in));
                        cc = abs(C(ie+1, in));
                        dl = 0.5*(ca - cc) / (ca - 2*cb + cc);
                        Eps0 = Eps0 + dl*obj.EpsStep;
                    end
                    Ph0  = angle(sum(Z(:, in) .* exp(-2j*pi*m*Eps0)));
                ysym = y(nHat + kk*obj.Sps + 1);
                Eps = Eps0;
                PhiSOF = Ph0;
                if strcmp(Mode, 'SOF')
                    Phi = Ph0;
                    PhiPilot = NaN;
                    yc = ysym .* exp(-1j*(2*pi*Eps*kk + Ph0));
                else
                    % --- Уточнение по пилотам ---
                    y1 = ysym .* exp(-1j*(2*pi*Eps0*kk + Ph0));
                    if strcmp(Mode, 'Pilot')
                        M = 1;                  % как в методичке
                    else
                        M = obj.PilotLags;
                    end
                    d = obj.Descramble(y1);
                    P = reshape(d(obj.PilotIdx), 36, []) / obj.Pilot0;
                    Tot = 0;
                    for mm = 1:M
                        Tot = Tot + sum(sum(P(mm+1:end,:) .* ...
                            conj(P(1:end-mm,:)))) / ...
                            (size(P,2) * (36 - mm));
                    end
                    Eps = Eps0 + angle(Tot) / (pi*(M+1));
                    EpsPilot = Eps;

                    % Оценка фазы по пилотам ДО финального уточнения CFO
                    dP = obj.Descramble(ysym .* exp(-2j*pi*Eps*kk));
                    PhiPilot = angle(mean(dP(obj.PilotIdx)) * conj(obj.Pilot0));

                    % --- Финальное уточнение по 4-й степени ---
                    if strcmp(Mode, 'Full')
                        d = obj.Descramble(ysym .* exp(-2j*pi*Eps*kk));
                        Nf = 2^17;
                        S = fft(d.^4, Nf);
                        J = floor(0.04*Nf);
                        cand = [1:J+1, Nf-J+1:Nf];
                        [~, ib] = max(abs(S(cand)));
                        jb = cand(ib);
                        ym = abs(S(mod(jb-2, Nf) + 1));
                        y0 = abs(S(jb));
                        yp = abs(S(mod(jb, Nf) + 1));
                        dl = 0.5*(ym - yp) / (ym - 2*y0 + yp);
                        js = jb - 1; if js > Nf/2, js = js - Nf; end
                        Eps = Eps + (js + dl) / (4*Nf);
                    end
                    % Финальная оценка постоянной фазы по пилотам
                    d = obj.Descramble(ysym .* exp(-2j*pi*Eps*kk));
                    Phi = angle(mean(d(obj.PilotIdx)) * conj(obj.Pilot0));
                    yc = ysym .* exp(-1j*(2*pi*Eps*kk + Phi));
                end
            end

            % Дескремблирование, оценка дисперсии шума по пилотам
                d = obj.Descramble(yc);
                z = d(obj.PilotIdx);
                VarEst = sum(abs(z - mean(z)).^2) / (length(z) - 1);

            % Декодирование PLS
                Score = real(conj(obj.PLSBank) * d(27:90));
                [~, ip] = max(Score);
                PLSOk = (ip - 1 == obj.PLSExpected);

            % Выход
                OutData = d(obj.DataIdx);
                if ~PLSOk && ~strcmp(Mode, 'None')
                    OutData = zeros(size(OutData)); % кадр потерян
                end
                Info.Variance = VarEst;
                if strcmp(obj.NoiseEst, 'True') || strcmp(Mode, 'None')
                    Info.Variance = InstChannelParams.Variance;
                end
                Info.VarEst   = VarEst;
                Info.nHat     = nHat - obj.NRef;
                Info.EpsSOF   = Eps0;
                Info.EpsPilot = EpsPilot;
                Info.EpsFinal = Eps;
                Info.PhiSOF   = PhiSOF;
                Info.PhiPilot = PhiPilot;
                Info.Phi      = Phi;
                Info.PLSOk    = PLSOk;
        end
        function d = Descramble(obj, y)
            % PL-дескремблирование (PLHEADER не скремблируется)
            d = y;
            d(91:end) = y(91:end) .* conj(obj.Scr);
        end
    end
end

function s = PiHalfBPSK(b)
    b = b(:); a = 1 - 2*b; k = (0:numel(b)-1).';
    s = zeros(size(a)); ev = (mod(k,2) == 0);
    s(ev)  = ( a(ev)  + 1j*a(ev))  / sqrt(2);
    s(~ev) = (-a(~ev) + 1j*a(~ev)) / sqrt(2);
end