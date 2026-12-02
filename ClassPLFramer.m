classdef ClassPLFramer < handle
    properties (SetAccess = private)
        isTransparent;
        SOF_Symbols;
        Pilot_Symbols;
        DataRelIndices;
        PilotRelIndices;
        LogLanguage;
    end
    methods
        function obj = ClassPLFramer(Params, LogLanguage)
            obj.isTransparent = Params.Sig.isTransparent;
            obj.LogLanguage = LogLanguage;
            
            % SoF (26 бит) по стандарту DVB-S2: 18D2E82_hex
            % 01100011010010111010000010
            bits = [0;1;1;0;0;0;1;1;0;1;0;0;1;0;1;1;1;0;1;0;0;0;0;0;1;0];
            
            % Модуляция pi/2-BPSK для SoF
            obj.SOF_Symbols = (1-2*bits) .* exp(1j*pi/2*(0:25)');
            
            % Пилотный блок: 36 символов (фаза pi/4)
            obj.Pilot_Symbols = ones(36, 1) * exp(1j*pi/4);
            
            if obj.isTransparent
                return;
            end
            
            % Расчет индексов для вставки пилотов
            L = Params.Source.NumBitsPerFrame / log2(Params.Mapper.ModulationOrder);
            L = floor(L);
            block_size = 100; % Вставляем пилоты каждые 100 символов
            
            obj.DataRelIndices = [];
            obj.PilotRelIndices = [];
            curr = 26; % Начинаем после SoF
            
            for k = 1:block_size:L
                idx = k:min(k+block_size-1, L);
                obj.DataRelIndices = [obj.DataRelIndices; (curr+1:curr+length(idx))'];
                curr = curr + length(idx);
                
                % Вставляем пилот, если это не последний блок данных
                if k + block_size <= L
                    obj.PilotRelIndices = [obj.PilotRelIndices; (curr+1:curr+36)'];
                    curr = curr + 36;
                end
            end
        end
        
        function OutData = StepTx(obj, InData)
            if obj.isTransparent
                OutData = InData;
                return;
            end
            
            OutData = obj.SOF_Symbols;
            L = length(InData);
            block_size = 100;
            
            for k = 1:block_size:L
                idx = k:min(k+block_size-1, L);
                OutData = [OutData; InData(idx)];
                
                if k + block_size <= L
                    OutData = [OutData; obj.Pilot_Symbols];
                end
            end
        end
        
        function OutData = StepRx(obj, InData)
            if obj.isTransparent
                OutData = InData;
                return;
            end
            
            % Извлекаем только данные, отбрасывая SoF и пилоты
            if length(InData) < max(obj.DataRelIndices)
                % Кадр потерян при синхронизации
                OutData = zeros(length(obj.DataRelIndices), 1);
            else
                OutData = InData(obj.DataRelIndices);
            end
        end
    end
end