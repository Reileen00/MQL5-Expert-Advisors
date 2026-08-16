//+------------------------------------------------------------------+
//| EMA_Crossover_EA.mq5                                             |
//| Trend-following EA with ATR risk management                      |
//+------------------------------------------------------------------+
#property strict

#include <Trade/Trade.mqh>

CTrade trade;

//--- Inputs
input int      FastEMA              = 20;
input int      SlowEMA              = 50;
input int      ATRPeriod            = 14;

input double   RiskPercent          = 1.0;
input double   ATR_SL_Multiplier    = 2.0;
input double   ATR_TP_Multiplier    = 3.0;

input int      MaxSpreadPoints      = 30;
input ulong    MagicNumber          = 20260816;

input bool     AllowBuy             = true;
input bool     AllowSell            = true;

//--- Indicator handles
int fastEMAHandle;
int slowEMAHandle;
int atrHandle;

//+------------------------------------------------------------------+
//| Expert initialization                                            |
//+------------------------------------------------------------------+
int OnInit()
{
   fastEMAHandle = iMA(
      _Symbol,
      PERIOD_CURRENT,
      FastEMA,
      0,
      MODE_EMA,
      PRICE_CLOSE
   );

   slowEMAHandle = iMA(
      _Symbol,
      PERIOD_CURRENT,
      SlowEMA,
      0,
      MODE_EMA,
      PRICE_CLOSE
   );

   atrHandle = iATR(
      _Symbol,
      PERIOD_CURRENT,
      ATRPeriod
   );

   if(fastEMAHandle == INVALID_HANDLE ||
      slowEMAHandle == INVALID_HANDLE ||
      atrHandle == INVALID_HANDLE)
   {
      Print("Failed to create indicator handles");
      return INIT_FAILED;
   }

   trade.SetExpertMagicNumber(MagicNumber);

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Expert deinitialization                                          |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   IndicatorRelease(fastEMAHandle);
   IndicatorRelease(slowEMAHandle);
   IndicatorRelease(atrHandle);
}

//+------------------------------------------------------------------+
//| Calculate position size                                          |
//+------------------------------------------------------------------+
double CalculateLotSize(double stopDistance)
{
   double balance = AccountInfoDouble(ACCOUNT_BALANCE);

   double riskMoney =
      balance * RiskPercent / 100.0;

   double tickSize =
      SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);

   double tickValue =
      SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);

   if(tickSize <= 0 || tickValue <= 0)
      return 0.0;

   double lossPerLot =
      (stopDistance / tickSize) * tickValue;

   if(lossPerLot <= 0)
      return 0.0;

   double lots =
      riskMoney / lossPerLot;

   double minLot =
      SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);

   double maxLot =
      SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX);

   double lotStep =
      SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);

   lots = MathFloor(lots / lotStep) * lotStep;

   lots = MathMax(lots, minLot);
   lots = MathMin(lots, maxLot);

   return lots;
}

//+------------------------------------------------------------------+
//| Check spread                                                     |
//+------------------------------------------------------------------+
bool SpreadOK()
{
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);

   double spread =
      (ask - bid) / _Point;

   return spread <= MaxSpreadPoints;
}

//+------------------------------------------------------------------+
//| Check if new bar                                                 |
//+------------------------------------------------------------------+
bool IsNewBar()
{
   static datetime lastBar = 0;

   datetime currentBar =
      iTime(_Symbol, PERIOD_CURRENT, 0);

   if(currentBar != lastBar)
   {
      lastBar = currentBar;
      return true;
   }

   return false;
}

//+------------------------------------------------------------------+
//| Main                                                             |
//+------------------------------------------------------------------+
void OnTick()
{
   if(!IsNewBar())
      return;

   if(!SpreadOK())
      return;

   double fast[3];
   double slow[3];
   double atr[3];

   ArraySetAsSeries(fast, true);
   ArraySetAsSeries(slow, true);
   ArraySetAsSeries(atr, true);

   if(CopyBuffer(fastEMAHandle, 0, 0, 3, fast) < 3)
      return;

   if(CopyBuffer(slowEMAHandle, 0, 0, 3, slow) < 3)
      return;

   if(CopyBuffer(atrHandle, 0, 0, 3, atr) < 3)
      return;

   // Use closed candles
   bool bullishCross =
      fast[2] <= slow[2] &&
      fast[1] > slow[1];

   bool bearishCross =
      fast[2] >= slow[2] &&
      fast[1] < slow[1];

   double atrValue = atr[1];

   if(atrValue <= 0)
      return;

   double ask =
      SymbolInfoDouble(_Symbol, SYMBOL_ASK);

   double bid =
      SymbolInfoDouble(_Symbol, SYMBOL_BID);

   //--- BUY
   if(bullishCross && AllowBuy)
   {
      if(PositionSelect(_Symbol))
         return;

      double sl =
         ask - ATR_SL_Multiplier * atrValue;

      double tp =
         ask + ATR_TP_Multiplier * atrValue;

      double stopDistance =
         ask - sl;

      double lots =
         CalculateLotSize(stopDistance);

      if(lots > 0)
      {
         trade.Buy(
            lots,
            _Symbol,
            ask,
            sl,
            tp,
            "EMA Bullish Cross"
         );
      }
   }

   //--- SELL
   if(bearishCross && AllowSell)
   {
      if(PositionSelect(_Symbol))
         return;

      double sl =
         bid + ATR_SL_Multiplier * atrValue;

      double tp =
         bid - ATR_TP_Multiplier * atrValue;

      double stopDistance =
         sl - bid;

      double lots =
         CalculateLotSize(stopDistance);

      if(lots > 0)
      {
         trade.Sell(
            lots,
            _Symbol,
            bid,
            sl,
            tp,
            "EMA Bearish Cross"
         );
      }
   }
}
