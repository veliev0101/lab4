classdef ClassStat < handle
    properties (SetAccess = private)
        NumTrBits;
        NumTrFrames;
        NumErBits;
        NumErFrames;
        LogLanguage;
    end
    methods
        function obj = ClassStat(LogLanguage)
            obj.NumTrBits   = 0;
            obj.NumTrFrames = 0;
            obj.NumErBits   = 0;
            obj.NumErFrames = 0;
            obj.LogLanguage = LogLanguage;
        end
        function Step(obj, Frame)
            % Если длины не совпадают, кадр потерян
            if numel(Frame.TxData) ~= numel(Frame.RxData)
                obj.NumTrBits   = obj.NumTrBits + numel(Frame.TxData);
                obj.NumTrFrames = obj.NumTrFrames + 1;
                obj.NumErBits   = obj.NumErBits + numel(Frame.TxData);
                obj.NumErFrames = obj.NumErFrames + 1;
                return;
            end

            if isfield(Frame, 'EdgeBits') && Frame.EdgeBits > 0
                idx = Frame.EdgeBits+1 : numel(Frame.TxData)-Frame.EdgeBits;
                Tx = Frame.TxData(idx);
                Rx = Frame.RxData(idx);
            else
                Tx = Frame.TxData;
                Rx = Frame.RxData;
            end

            obj.NumTrBits   = obj.NumTrBits   + numel(Tx);
            obj.NumTrFrames = obj.NumTrFrames + 1;
            Buf = sum(Tx ~= Rx);
            obj.NumErBits   = obj.NumErBits   + Buf;
            obj.NumErFrames = obj.NumErFrames + sign(Buf);
        end
        function Reset(obj)
            obj.NumTrBits   = 0;
            obj.NumTrFrames = 0;
            obj.NumErBits   = 0;
            obj.NumErFrames = 0;
        end
    end
end