function Main(FirstParamsNum, Step4ParamsNum, LogLanguage)
    clc;
    close all;

    if ~(nargin >= 0 && nargin <= 3)
        error('Количество входных переменных Main должно быть 0, 1, 2 или 3.');
    end
    if nargin <= 2
        LogLanguage = 'Russian';
    else
        if ~(strcmp(LogLanguage, 'Russian') || strcmp(LogLanguage, 'English'))
            error('Недопустимое значение LogLanguage.');
        end
    end
    if nargin == 0
        FirstParamsNum = 1; Step4ParamsNum = 1;
    elseif nargin == 1
        Step4ParamsNum = 1;
    end

    Params = ReadSetup(LogLanguage);
    NumParams = length(Params);
    if nargin == 1
        kVals = FirstParamsNum;
    else
        kVals = FirstParamsNum : Step4ParamsNum : NumParams;
    end
    if (min(kVals) < 1) || (max(kVals) > NumParams)
        error('Недопустимое значение номера набора параметров');
    end

    for k = kVals
        Params{k} = SetParams(Params{k}, k, LogLanguage);
        Params{k} = CalcAndCheckParams(Params{k}, LogLanguage);
        [Objs, Ruler] = PrepareObjects(Params{k}, k, NumParams, LogLanguage);
        Ruler.StartParallel();
        Ruler.ResetRandStreams();

        while ~Ruler.isStop
            if Ruler.NumWorkers > 1
                parfor n = 1:Ruler.NumWorkers
                    Objs{n} = LoopFun(Objs{n}, Ruler, n, Params{k});
                end
            else
                Objs{1} = LoopFun(Objs{1}, Ruler, 1, Params{k});
            end
            isPointFinished = Ruler.Step(Objs);
            if isPointFinished
                Ruler.Saves(Objs, Params{k});
            end
        end

        if isequal(k, kVals(end))
            Ruler.StopParallel();
        end
        DeleteObjects(Objs, Ruler);
    end
end

function Objs = LoopFun(inObjs, Ruler, WorkerNum, Params)
    Objs = inObjs;

    % Сколько краевых бит отбросить в статистике:
    % 2 (края) * span (символов) * log2M (бит/символ)
        if ~Params.Sig.isTransparent
            EdgeBits = 2 * Params.Sig.span * log2(Params.Mapper.ModulationOrder);
        else
            EdgeBits = 0;
        end

    for k = 1:Ruler.OneWorkerNumOneIterFrames(WorkerNum)
        % Передатчик
            Frame.TxData       = Objs.Source.Step();
            Frame.TxEncData    = Objs.Encoder.StepTx(Frame.TxData);
            Frame.TxIntData    = Objs.Interleaver.StepTx(Frame.TxEncData);
            Frame.TxModSymbols = Objs.Mapper.StepTx(Frame.TxIntData);
            
            % Добавление PLHEADER (SoF) и пилотов
            Frame.TxPLFrame    = Objs.PLFramer.StepTx(Frame.TxModSymbols);
            % Формирование сигнала (RRC)
            Frame.TxSignal     = Objs.Sig.StepTx(Frame.TxPLFrame);

        % Канал
            [Frame.RxSignal, InstChannelParams] = Objs.Channel.Step(...
                Frame.TxSignal, Ruler.h2dB);

        % Приёмник
            % Согласованный фильтр (возвращает сигнал на тактовой частоте sps)
            Frame.RxFiltered   = Objs.Sig.StepRx(Frame.RxSignal);
            
            % Синхронизация: поиск SoF, компенсация STO, CFO, фазы и оценка шума
            [Frame.RxSynced, InstChannelParams] = Objs.Sync.StepRx(...
                Frame.RxFiltered, InstChannelParams);
                
            % Извлечение данных (отбрасываем SoF и пилоты)
            Frame.RxModSymbols = Objs.PLFramer.StepRx(Frame.RxSynced);
            
            % Демодуляция и декодирование
            Frame.RxIntData    = Objs.Mapper.StepRx(...
                Frame.RxModSymbols, InstChannelParams);
            Frame.RxEncData    = Objs.Interleaver.StepRx(Frame.RxIntData);
            Frame.RxData       = Objs.Encoder.StepRx(Frame.RxEncData);

        % Краевые биты для статистики
            Frame.EdgeBits = EdgeBits;

        Objs.Stat.Step(Frame);
    end
end