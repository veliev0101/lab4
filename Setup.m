% ===== Набор 1: базовая линия (n0=0, eps=0) =====
Source.NumBitsPerFrame = 1000;
Sig.isTransparent = false;  Sig.sps = 2;  Sig.rolloff = 0.20;  Sig.span = 10;
Channel.isTransparent = false;  Channel.n0 = 0;  Channel.eps = 0;
Mapper.isTransparent = false;  Mapper.ModulationOrder = 4;
Sync.isTransparent = false;

BER.BERNumRateDigits = 8;
BER.FERNumRateDigits = 5;
BER.BERPrecision = 5;
BER.h2dBInit = 0;
BER.h2dBMax = 15;

BER.MinNumTrFrames = 50;
BER.MinNumErBits   = 100;
BER.MinNumErFrames = 20;
BER.MaxNumTrBits   = 2e6;
BER.MaxNumTrFrames = 2000;

% End of Params

% ===== Набор 2: STO = 3 =====
Source.NumBitsPerFrame = 1000;
Sig.isTransparent = false;  Sig.sps = 2;  Sig.rolloff = 0.20;  Sig.span = 10;
Channel.isTransparent = false;  Channel.n0 = 3;  Channel.eps = 0;
Mapper.isTransparent = false;  Mapper.ModulationOrder = 4;
Mapper.DecisionMethod = 'Hard decision';
Sync.isTransparent = false;

BER.BERNumRateDigits = 8;
BER.FERNumRateDigits = 5;
BER.BERPrecision = 5;
BER.h2dBInit = 0;
BER.h2dBMax = 15;

BER.MinNumTrFrames = 50;
BER.MinNumErBits   = 100;
BER.MinNumErFrames = 20;
BER.MaxNumTrBits   = 2e6;
BER.MaxNumTrFrames = 2000;

% End of Params

% ===== Набор 3: CFO = 0.01 =====
Source.NumBitsPerFrame = 1000;
Sig.isTransparent = false;  Sig.sps = 2;  Sig.rolloff = 0.20;  Sig.span = 10;
Channel.isTransparent = false;  Channel.n0 = 0;  Channel.eps = 0.01;
Mapper.isTransparent = false;  Mapper.ModulationOrder = 4;
Sync.isTransparent = false;

BER.BERNumRateDigits = 8;
BER.FERNumRateDigits = 5;
BER.BERPrecision = 5;
BER.h2dBInit = 0;
BER.h2dBMax = 15;

BER.MinNumTrFrames = 50;
BER.MinNumErBits   = 100;
BER.MinNumErFrames = 20;
BER.MaxNumTrBits   = 2e6;
BER.MaxNumTrFrames = 2000;

% End of Params

% ===== Набор 4: CFO = 0.02 =====
Source.NumBitsPerFrame = 1000;
Sig.isTransparent = false;  Sig.sps = 2;  Sig.rolloff = 0.20;  Sig.span = 10;
Channel.isTransparent = false;  Channel.n0 = 0;  Channel.eps = 0.02;
Mapper.isTransparent = false;  Mapper.ModulationOrder = 4;
Sync.isTransparent = false;

BER.BERNumRateDigits = 8;
BER.FERNumRateDigits = 5;
BER.BERPrecision = 5;
BER.h2dBInit = 0;
BER.h2dBMax = 15;

BER.MinNumTrFrames = 50;
BER.MinNumErBits   = 100;
BER.MinNumErFrames = 20;
BER.MaxNumTrBits   = 2e6;
BER.MaxNumTrFrames = 2000;

% End of Params

% ===== Набор 5: STO=3, CFO=0.02 (с синхронизацией) =====
Source.NumBitsPerFrame = 1000;
Sig.isTransparent = false;  Sig.sps = 2;  Sig.rolloff = 0.20;  Sig.span = 10;
Channel.isTransparent = false;  Channel.n0 = 3;  Channel.eps = 0.02;
Mapper.isTransparent = false;  Mapper.ModulationOrder = 4;
Sync.isTransparent = false;

BER.BERNumRateDigits = 8;
BER.FERNumRateDigits = 5;
BER.BERPrecision = 5;
BER.h2dBInit = 0;
BER.h2dBMax = 15;

BER.MinNumTrFrames = 50;
BER.MinNumErBits   = 100;
BER.MinNumErFrames = 20;
BER.MaxNumTrBits   = 2e6;
BER.MaxNumTrFrames = 2000;

% End of Params

% ===== Набор 6: STO=5, CFO=-0.01 (с синхронизацией) =====
Source.NumBitsPerFrame = 1000;
Sig.isTransparent = false;  Sig.sps = 2;  Sig.rolloff = 0.20;  Sig.span = 10;
Channel.isTransparent = false;  Channel.n0 = 5;  Channel.eps = -0.01;
Mapper.isTransparent = false;  Mapper.ModulationOrder = 4;
Sync.isTransparent = false;

BER.BERNumRateDigits = 8;
BER.FERNumRateDigits = 5;
BER.BERPrecision = 5;
BER.h2dBInit = 0;
BER.h2dBMax = 15;

BER.MinNumTrFrames = 50;
BER.MinNumErBits   = 100;
BER.MinNumErFrames = 20;
BER.MaxNumTrBits   = 2e6;
BER.MaxNumTrFrames = 2000;

% End of Params

% ===== Набор 7: STO=3, CFO=0.02 (БЕЗ синхронизации) =====
Source.NumBitsPerFrame = 1000;
Sig.isTransparent = false;  Sig.sps = 2;  Sig.rolloff = 0.20;  Sig.span = 10;
Channel.isTransparent = false;  Channel.n0 = 3;  Channel.eps = 0.02;
Mapper.isTransparent = false;  Mapper.ModulationOrder = 4;
Sync.isTransparent = true; % Синхронизация отключена

BER.BERNumRateDigits = 8;
BER.FERNumRateDigits = 5;
BER.BERPrecision = 5;
BER.h2dBInit = 0;
BER.h2dBMax = 15;

BER.MinNumTrFrames = 50;
BER.MinNumErBits   = 100;
BER.MinNumErFrames = 20;
BER.MaxNumTrBits   = 2e6;
BER.MaxNumTrFrames = 2000;

% End of Params