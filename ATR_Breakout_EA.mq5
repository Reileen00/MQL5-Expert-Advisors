//+------------------------------------------------------------------+
//| ATR_Breakout_EA.mq5                                              |
//+------------------------------------------------------------------+
#property strict

#include <Trade/Trade.mqh>

CTrade trade;

input int      LookbackBars       = 20;
input int      ATRPeriod          = 14;

input double   BreakoutATR        = 0.5;
input double   SL_ATR             = 2.0;
input double   TP_ATR             = 4.0;

input double   RiskPercent        = 1.0;
input int      MaxSpreadPoints    = 30;

input ulong    MagicNumber        = 20260818;

int atrHandle;

//+------------------------------------------------------------------+
int OnInit()
{
   atrHandle =
      iATR(
         _Symbol,
         PERIOD_CURRENT,
         ATRPeriod
      );

   if(atrHandle == INVALID_HANDLE)
      return INIT_FAILED;

   trade.SetExpertMagicNumber(MagicNumber);

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   IndicatorRelease(atrHandle);
}

//+------------------------------------------------------------------+
bool IsNewBar()
{
   static datetime lastBar = 0;

   datetime current =
      iTime(
         _Symbol,
         PERIOD_CURRENT,
         0
      );

   if(current != lastBar)
   {
      lastBar = current;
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

   return
      ((ask - bid) / _Point)
      <= MaxSpreadPoints;
}

//+------------------------------------------------------------------+
double HighestHigh()
{
   double highest = -DBL_MAX;

   for(int i = 2; i < LookbackBars + 2; i++)
   {
      double high =
         iHigh(
            _Symbol,
            PERIOD_CURRENT,
            i
         );

      if(high > highest)
         highest = high;
   }

   return highest;
}

//+------------------------------------------------------------------+
double LowestLow()
{
   double lowest = DBL_MAX;

   for(int i = 2; i < LookbackBars + 2; i++)
   {
      double low =
         iLow(
            _Symbol,
            PERIOD_CURRENT,
            i
         );

      if(low < lowest)
         lowest = low;
   }

   return lowest;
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

   return MathMax(
      minLot,
      MathMin(maxLot, lots)
   );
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

   double atr[2];

   ArraySetAsSeries(atr, true);

   if(CopyBuffer(
      atrHandle,
      0,
      0,
      2,
      atr
   ) < 2)
      return;

   double atrValue = atr[1];

   if(atrValue <= 0)
      return;

   double high =
      HighestHigh();

   double low =
      LowestLow();

   double close =
      iClose(
         _Symbol,
         PERIOD_CURRENT,
         1
      );

   double buyTrigger =
      high + BreakoutATR * atrValue;

   double sellTrigger =
      low - BreakoutATR * atrValue;

   double ask =
      SymbolInfoDouble(
         _Symbol,
         SYMBOL_ASK
      );

   double bid =
      SymbolInfoDouble(
         _Symbol,
         SYMBOL_BID
      );

   // BUY BREAKOUT
   if(close > buyTrigger)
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
            "ATR Breakout Buy"
         );
      }
   }

   // SELL BREAKOUT
   else if(close < sellTrigger)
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
            "ATR Breakout Sell"
         );
      }
   }
}
