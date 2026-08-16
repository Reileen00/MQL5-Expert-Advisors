//+------------------------------------------------------------------+
//| LondonBreakout_EA.mq5                                            |
//+------------------------------------------------------------------+
#property strict

#include <Trade/Trade.mqh>

CTrade trade;

input int    RangeStartHour      = 7;
input int    RangeStartMinute    = 0;

input int    RangeEndHour        = 8;
input int    RangeEndMinute      = 0;

input int    TradeEndHour        = 12;

input double RiskPercent         = 1.0;
input double RiskReward          = 2.0;

input int    MaxSpreadPoints     = 30;

input ulong  MagicNumber         = 20260819;

double rangeHigh = -DBL_MAX;
double rangeLow  = DBL_MAX;

bool rangeReady = false;
bool tradedToday = false;

int lastDay = -1;

//+------------------------------------------------------------------+
int OnInit()
{
   trade.SetExpertMagicNumber(MagicNumber);

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
void ResetDailyState()
{
   MqlDateTime time;
   TimeToStruct(TimeCurrent(), time);

   if(time.day != lastDay)
   {
      lastDay = time.day;

      rangeHigh = -DBL_MAX;
      rangeLow = DBL_MAX;

      rangeReady = false;
      tradedToday = false;
   }
}

//+------------------------------------------------------------------+
bool SpreadOK()
{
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

   return
      ((ask - bid) / _Point)
      <= MaxSpreadPoints;
}

//+------------------------------------------------------------------+
double CalculateLots(double stopDistance)
{
   double balance =
      AccountInfoDouble(
         ACCOUNT_BALANCE
      );

   double riskMoney =
      balance *
      RiskPercent /
      100.0;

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
      stopDistance /
      tickSize *
      tickValue;

   if(lossPerLot <= 0)
      return 0;

   double lots =
      riskMoney /
      lossPerLot;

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

   lots =
      MathMax(
         minLot,
         MathMin(maxLot, lots)
      );

   return lots;
}

//+------------------------------------------------------------------+
void OnTick()
{
   ResetDailyState();

   MqlDateTime time;
   TimeToStruct(TimeCurrent(), time);

   int currentMinutes =
      time.hour * 60 +
      time.min;

   int startMinutes =
      RangeStartHour * 60 +
      RangeStartMinute;

   int endMinutes =
      RangeEndHour * 60 +
      RangeEndMinute;

   int tradeEndMinutes =
      TradeEndHour * 60;

   // Build range
   if(currentMinutes >= startMinutes &&
      currentMinutes < endMinutes)
   {
      double high =
         iHigh(
            _Symbol,
            PERIOD_M5,
            0
         );

      double low =
         iLow(
            _Symbol,
            PERIOD_M5,
            0
         );

      if(high > rangeHigh)
         rangeHigh = high;

      if(low < rangeLow)
         rangeLow = low;

      return;
   }

   // Range finished
   if(currentMinutes >= endMinutes)
      rangeReady = true;

   if(!rangeReady)
      return;

   if(currentMinutes >= tradeEndMinutes)
      return;

   if(tradedToday)
      return;

   if(PositionSelect(_Symbol))
      return;

   if(!SpreadOK())
      return;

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

   double rangeSize =
      rangeHigh -
      rangeLow;

   if(rangeSize <= 0)
      return;

   // BUY breakout
   if(ask > rangeHigh)
   {
      double sl = rangeLow;

      double tp =
         ask +
         rangeSize * RiskReward;

      double lots =
         CalculateLots(
            ask - sl
         );

      if(lots > 0)
      {
         if(trade.Buy(
            lots,
            _Symbol,
            ask,
            sl,
            tp,
            "London Range Breakout"
         ))
         {
            tradedToday = true;
         }
      }
   }

   // SELL breakout
   else if(bid < rangeLow)
   {
      double sl = rangeHigh;

      double tp =
         bid -
         rangeSize * RiskReward;

      double lots =
         CalculateLots(
            sl - bid
         );

      if(lots > 0)
      {
         if(trade.Sell(
            lots,
            _Symbol,
            bid,
            sl,
            tp,
            "London Range Breakout"
         ))
         {
            tradedToday = true;
         }
      }
   }
}
