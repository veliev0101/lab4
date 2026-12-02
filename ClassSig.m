classdef ClassSig < handle
    properties (SetAccess = private)
        isTransparent;
        sps;
        rolloff;
        span;
        LogLanguage;
    end
    properties (SetAccess = private)
        rrcTx;
        rrcRx;
        dlyTotal;   
    end
    methods
        function obj = ClassSig(Params, LogLanguage)
            Sig = Params.Sig;
            obj.isTransparent = Sig.isTransparent;
            obj.sps     = Sig.sps;
            obj.rolloff = Sig.rolloff;
            obj.span    = Sig.span;
            obj.LogLanguage = LogLanguage;

            if ~obj.isTransparent
                obj.rrcTx = rcosdesign(obj.rolloff, obj.span, obj.sps, 'sqrt');
                obj.rrcRx = obj.rrcTx;
                obj.dlyTotal = numel(obj.rrcTx) - 1;  
            end
        end
        
        function OutData = StepTx(obj, InData)
            if obj.isTransparent
                OutData = InData;
                return
            end
            x_up    = upsample(InData(:), obj.sps);
            
            % ДОБАВЛЯЕМ НУЛИ, чтобы фильтр не обрезал конец сигнала
            x_pad = [x_up; zeros(obj.dlyTotal, 1)];
            OutData = filter(obj.rrcTx, 1, x_pad);
        end

        function OutData = StepRx(obj, InData)
            if obj.isTransparent
                OutData = InData;
                return
            end

            y = filter(obj.rrcRx, 1, InData(:));
            startIdx = obj.dlyTotal + 1;

            if startIdx > numel(y)
                OutData = zeros(0, 1);
                return
            end

            % Возвращаем сигнал на тактовой частоте sps (без децимации)
            OutData = y(startIdx:end);
        end
    end
end