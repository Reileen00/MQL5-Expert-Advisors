//+------------------------------------------------------------------+
//| ATR_Trailing_Manager.mq5                                         |
//+------------------------------------------------------------------+
#property strict

#include <Trade/Trade.mqh>

CTrade trade;

input int      ATRPeriod       = 14;
input double   ATRMultiplier   = 2.0;

input double   BreakEvenRR     = 1.0;
input int      BreakEvenBuffer = 5;

input ulong    MagicNumber     = 20260820;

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

   trade.SetExpertMagicNumber(
      MagicNumber
   );

   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
void OnDeinit(
   const int reason
)
{
   IndicatorRelease(
      atrHandle
   );
}

//+------------------------------------------------------------------+
void OnTick()
{
   if(!PositionSelect(_Symbol))
      return;

   double atr[1];

   ArraySetAsSeries(
      atr,
      true
   );

   if(CopyBuffer(
      atrHandle,
      0,
      0,
      1,
      atr
   ) < 1)
      return;

   double atrValue =
      atr[0];

   if(atrValue <= 0)
      return;

   long type =
      PositionGetInteger(
         POSITION_TYPE
      );

   double openPrice =
      PositionGetDouble(
         POSITION_PRICE_OPEN
      );

   double currentSL =
      PositionGetDouble(
         POSITION_SL
      );

   double currentTP =
      PositionGetDouble(
         POSITION_TP
      );

   double bid =
      SymbolInfoDouble(
         _Symbol,
         SYMBOL_BID
      );

   double ask =
      SymbolInfoDouble(
         _Symbol,
         SYMBOL_ASK
      );

   // BUY
   if(type == POSITION_TYPE_BUY)
   {
      double profitDistance =
         bid - openPrice;

      double initialRisk =
         openPrice - currentSL;

      // Break-even
      if(initialRisk > 0 &&
         profitDistance >=
         initialRisk * BreakEvenRR)
      {
         double breakEven =
            openPrice +
            BreakEvenBuffer * _Point;

         if(currentSL < breakEven)
         {
            trade.PositionModify(
               _Symbol,
               breakEven,
               currentTP
            );
         }
      }

      // ATR trailing
      double newSL =
         bid -
         ATRMultiplier * atrValue;

      if(newSL > currentSL &&
         newSL < bid)
      {
         trade.PositionModify(
            _Symbol,
            newSL,
            currentTP
         );
      }
   }

   // SELL
   if(type == POSITION_TYPE_SELL)
   {
      double profitDistance =
         openPrice - ask;

      double initialRisk =
         currentSL - openPrice;

      // Break-even
      if(initialRisk > 0 &&
         profitDistance >=
         initialRisk * BreakEvenRR)
      {
         double breakEven =
            openPrice -
            BreakEvenBuffer * _Point;

         if(currentSL == 0 ||
            currentSL > breakEven)
         {
            trade.PositionModify(
               _Symbol,
               breakEven,
               currentTP
            );
         }
      }

      // ATR trailing
      double newSL =
         ask +
         ATRMultiplier * atrValue;

      if((currentSL == 0 ||
          newSL < currentSL) &&
         newSL > ask)
      {
         trade.PositionModify(
            _Symbol,
            newSL,
            currentTP
         );
      }
   }
}
