//+------------------------------------------------------------------+
//| RSI_MeanReversion_EA.mq5                                         |
//+------------------------------------------------------------------+
#property strict

#include <Trade/Trade.mqh>

CTrade trade;

input int      RSIPeriod       = 14;
input double   Oversold        = 30.0;
input double   Overbought      = 70.0;

input int      ATRPeriod       = 14;
input double   SL_ATR          = 2.0;
input double   TP_ATR          = 2.5;

input double   RiskPercent     = 1.0;
input int      MaxSpreadPoints = 30;

input ulong    MagicNumber     = 20260817;

int rsiHandle;
int atrHandle;

//+------------------------------------------------------------------+
int OnInit()
{
   rsiHandle = iRSI(
      _Symbol,
      PERIOD_CURRENT,
      RSIPeriod,
      PRICE_CLOSE
   );

   atrHandle = iATR(
      _Symbol,
      PERIOD_CURRENT,
      ATRPeriod
   );

   if(rsiHandle == INVALID_HANDLE ||
      atrHandle == INVALID_HANDLE)
   {
      return INIT_FAILED;
   }

   trade.SetExpertMagicNumber(MagicNumber);

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   IndicatorRelease(rsiHandle);
   IndicatorRelease(atrHandle);
}

//+------------------------------------------------------------------+
bool IsNewBar()
{
   static datetime lastBar = 0;

   datetime bar =
      iTime(_Symbol, PERIOD_CURRENT, 0);

   if(bar != lastBar)
   {
      lastBar = bar;
      return true;
   }

   return false;
}

//+------------------------------------------------------------------+
bool SpreadOK()
{
   double ask =
      SymbolInfoDouble(_Symbol, SYMBOL_ASK);

   double bid =
      SymbolInfoDouble(_Symbol, SYMBOL_BID);

   return ((ask - bid) / _Point)
          <= MaxSpreadPoints;
}

//+------------------------------------------------------------------+
double CalculateLots(double stopDistance)
{
   double balance =
      AccountInfoDouble(ACCOUNT_BALANCE);

   double riskMoney =
      balance * RiskPercent / 100.0;

   double tickSize =
      SymbolInfoDouble(
         _Symbol,
         SYMBOL_TRADE_TICK_SIZE
      );

   double tickValue =
      SymbolInfoDouble(
         _Symbol,
         SYMBOL_TRADE_TICK_VALUE
      );

   if(tickSize <= 0 || tickValue <= 0)
      return 0;

   double lossPerLot =
      stopDistance / tickSize * tickValue;

   if(lossPerLot <= 0)
      return 0;

   double lots =
      riskMoney / lossPerLot;

   double minLot =
      SymbolInfoDouble(
         _Symbol,
         SYMBOL_VOLUME_MIN
      );

   double maxLot =
      SymbolInfoDouble(
         _Symbol,
         SYMBOL_VOLUME_MAX
      );

   double step =
      SymbolInfoDouble(
         _Symbol,
         SYMBOL_VOLUME_STEP
      );

   lots =
      MathFloor(lots / step) * step;

   lots = MathMax(lots, minLot);
   lots = MathMin(lots, maxLot);

   return lots;
}

//+------------------------------------------------------------------+
void OnTick()
{
   if(!IsNewBar())
      return;

   if(!SpreadOK())
      return;

   if(PositionSelect(_Symbol))
      return;

   double rsi[3];
   double atr[3];

   ArraySetAsSeries(rsi, true);
   ArraySetAsSeries(atr, true);

   if(CopyBuffer(rsiHandle, 0, 0, 3, rsi) < 3)
      return;

   if(CopyBuffer(atrHandle, 0, 0, 3, atr) < 3)
      return;

   double currentRSI = rsi[1];
   double previousRSI = rsi[2];

   double atrValue = atr[1];

   if(atrValue <= 0)
      return;

   double ask =
      SymbolInfoDouble(_Symbol, SYMBOL_ASK);

   double bid =
      SymbolInfoDouble(_Symbol, SYMBOL_BID);

   // RSI crosses back above oversold
   bool buySignal =
      previousRSI < Oversold &&
      currentRSI >= Oversold;

   // RSI crosses back below overbought
   bool sellSignal =
      previousRSI > Overbought &&
      currentRSI <= Overbought;

   // BUY
   if(buySignal)
   {
      double sl =
         ask - SL_ATR * atrValue;

      double tp =
         ask + TP_ATR * atrValue;

      double lots =
         CalculateLots(ask - sl);

      if(lots > 0)
      {
         trade.Buy(
            lots,
            _Symbol,
            ask,
            sl,
            tp,
            "RSI Mean Reversion Buy"
         );
      }
   }

   // SELL
   if(sellSignal)
   {
      double sl =
         bid + SL_ATR * atrValue;

      double tp =
         bid - TP_ATR * atrValue;

      double lots =
         CalculateLots(sl - bid);

      if(lots > 0)
      {
         trade.Sell(
            lots,
            _Symbol,
            bid,
            sl,
            tp,
            "RSI Mean Reversion Sell"
         );
      }
   }
}
