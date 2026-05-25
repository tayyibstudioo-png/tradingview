//+------------------------------------------------------------------+
//|                                       OPFX_ZONA_PREMIUM_V2.mq5   |
//|                   OPFX ZONA PREMIUM @OnlyProfit_Fx V2 (MQL5)     |
//|              Clean classic theme - last 6 trade setups           |
//+------------------------------------------------------------------+
#property copyright "OPFX ZONA PREMIUM @OnlyProfit_Fx V2"
#property link      ""
#property version   "2.10"
#property strict
#property indicator_chart_window
#property indicator_plots   2
#property indicator_buffers 2

#property indicator_label1  "Buy Trail"
#property indicator_type1   DRAW_LINE
#property indicator_color1  clrLime
#property indicator_width1  1
#property indicator_style1  STYLE_SOLID

#property indicator_label2  "Sell Trail"
#property indicator_type2   DRAW_LINE
#property indicator_color2  clrRed
#property indicator_width2  1
#property indicator_style2  STYLE_SOLID

//+==================================================================+
//|                          INPUTS                                  |
//+==================================================================+
input group "===== OPFX TASDIQ ====="
input double InpBuySensitivity   = 2.0;     // Buy Sensitivity (Multiplier)
input int    InpBuyATRPeriod     = 1;       // Buy ATR Period (0 = disable)
input double InpSellSensitivity  = 2.0;     // Sell Sensitivity (Multiplier)
input int    InpSellATRPeriod    = 1;       // Sell ATR Period (0 = disable)
input bool   InpShowTrailBuy     = false;   // Show Buy Trailing Line
input bool   InpShowTrailSell    = false;   // Show Sell Trailing Line

input group "===== OPFX Longevity Zones ====="
input bool   InpShowZones        = true;    // Show Longevity Signals
input int    InpLenZ             = 10;      // Longevity Length

input group "===== TP / SL Settings ====="
input int    InpATRLength        = 14;      // ATR Length
input double InpSLMultiplier     = 1.5;     // Stop Loss Multiplier (x ATR)
input double InpTPMultiplier1    = 2.0;     // Take Profit 1 Multiplier
input double InpTPMultiplier2    = 3.5;     // Take Profit 2 Multiplier
input bool   InpShowLevels       = true;    // Show TP/SL Levels
input bool   InpShowLabels       = true;    // Show Price Labels
input int    InpProjectionBars   = 22;      // Setup Width (bars)
input int    InpMaxSignals       = 6;       // Max Trade Setups Visible

input group "===== Supply & Demand Zones ====="
input int    InpSwingLen           = 15;    // Swing Length (sensitivity)
input int    InpMaxZones           = 6;     // Max Zones to Display
input double InpMaxZoneHeightATR   = 1.0;   // Max Zone Height (ATR Multiplier)
input double InpMinZoneHeightATR   = 1.0;   // Min Zone Height (ATR Multiplier)
input double InpForceZoneHeightATR = 1.0;   // Force Zone Height (ATR Multiplier)
input int    InpMinZoneDistance    = 44;    // Min Distance Between Zones (bars)
input bool   InpInvalidationByClose = true; // true = Close, false = Wick
input bool   InpShowHistoric       = false; // Show Broken Zones
input int    InpActiveLookback     = 1000;  // Active Zones Lookback (bars)
input int    InpHistoricBars       = 1000;  // Historic Zones Lookback (bars)
input bool   InpShowActiveLabels   = true;  // Show Active Zone Info
input bool   InpShowHistoricLabels = false; // Show Historic Zone Info
input int    InpLabelFontSize      = 9;     // Label Font Size

input group "===== Clean Classic Theme ====="
input color  InpActiveSupplyCol    = C'255,228,228';   // Supply Zone Fill (light)
input color  InpActiveDemandCol    = C'226,247,234';   // Demand Zone Fill (light)
input color  InpHistoricCol        = C'225,225,225';   // Historic Zone Fill
input color  InpSupplyEdge         = C'192,57,67';     // Supply Border / Sell Color
input color  InpDemandEdge         = C'46,139,87';     // Demand Border / Buy Color
input color  InpEntryCol           = C'120,120,120';   // Entry Line Color
input color  InpTpCol              = C'46,139,87';     // TP Line Color
input color  InpSlCol              = C'192,57,67';     // SL Line Color
input color  InpRetestBullCol      = C'46,139,87';     // Demand Retest Color
input color  InpRetestBearCol      = C'192,57,67';     // Supply Retest Color
input bool   InpShowRetestMarkers  = false;            // Show Retest Markers
input bool   InpAlertsOn           = true;             // Enable Alerts
input int    InpHistoryLookback    = 1500;             // History Bars To Scan On Load

//+==================================================================+
//|                          CONSTANTS / OBJ PREFIX                  |
//+==================================================================+
#define OBJ_PREFIX  "OPFX_V2_"

//+==================================================================+
//|                          BUFFERS                                 |
//+==================================================================+
double TrailBuyBuf[];
double TrailSellBuf[];

//+==================================================================+
//|                          STRUCTURES                              |
//+==================================================================+
struct ZoneData
  {
   string  zoneObj;
   string  infoLbl;
   string  retestLbl;
   double  top;
   double  bottom;
   datetime startTime;
   int     retests;
   bool    broken;
   string  zoneType;        // "Supply" or "Demand"
   bool    retestCounted;
  };

struct SignalZone
  {
   string  signalLbl;
   datetime startTime;
   bool    isUpper;          // true = SELL signal, false = BUY signal
   bool    closed;
   string  entryLine;
   string  tp1Line;
   string  tp2Line;
   string  slLine;
   string  entryLbl;
   string  tp1Lbl;
   string  tp2Lbl;
   string  slLbl;
   double  entry;
   double  sl;
   double  tp1;
   double  tp2;
  };

//+==================================================================+
//|                          GLOBAL STATE                            |
//+==================================================================+
ZoneData    g_zones[];
SignalZone  g_signals[];

datetime g_lastSupplyTime = 0;
datetime g_lastDemandTime = 0;
datetime g_lastBarTime    = 0;

// Trail state
double g_trailBuyPrev  = 0.0;
double g_trailSellPrev = 0.0;
bool   g_trailBuyInit  = false;
bool   g_trailSellInit = false;

// Object id sequence
ulong    g_objSeq = 0;

// Backfill flag
bool     g_historyDone = false;

//+------------------------------------------------------------------+
//| Helpers                                                          |
//+------------------------------------------------------------------+
string MakeName(const string tag)
  {
   g_objSeq++;
   return StringFormat("%s%s_%I64u", OBJ_PREFIX, tag, g_objSeq);
  }

void SafeDelete(const string name)
  {
   if(name == "" || name == NULL) return;
   if(ObjectFind(0, name) >= 0)
      ObjectDelete(0, name);
  }

datetime FutureTime(int barsAhead)
  {
   return iTime(_Symbol, _Period, 0) + (datetime)((long)PeriodSeconds(_Period) * (long)barsAhead);
  }

datetime BarsForwardFrom(datetime t, int barsAhead)
  {
   return t + (datetime)((long)PeriodSeconds(_Period) * (long)barsAhead);
  }

//+------------------------------------------------------------------+
//| Drawing helpers                                                  |
//+------------------------------------------------------------------+
string CreateRect(string tag, datetime t1, double p1, datetime t2, double p2,
                  color clr, bool fill, int width=1)
  {
   string name = MakeName(tag);
   if(!ObjectCreate(0, name, OBJ_RECTANGLE, 0, t1, p1, t2, p2))
      return "";
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_FILL, fill);
   ObjectSetInteger(0, name, OBJPROP_BACK, true);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, width);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   return name;
  }

string CreateLine(string tag, datetime t1, double p1, datetime t2, double p2,
                  color clr, int width, ENUM_LINE_STYLE style)
  {
   string name = MakeName(tag);
   if(!ObjectCreate(0, name, OBJ_TREND, 0, t1, p1, t2, p2))
      return "";
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, width);
   ObjectSetInteger(0, name, OBJPROP_STYLE, style);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetInteger(0, name, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, name, OBJPROP_RAY_LEFT, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   return name;
  }

string CreateText(string tag, datetime t, double p, string txt,
                  color clr, int fontSize, ENUM_ANCHOR_POINT anchor=ANCHOR_LEFT,
                  string font="Segoe UI")
  {
   string name = MakeName(tag);
   if(!ObjectCreate(0, name, OBJ_TEXT, 0, t, p))
      return "";
   ObjectSetString (0, name, OBJPROP_TEXT, txt);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, fontSize);
   ObjectSetString (0, name, OBJPROP_FONT, font);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR, anchor);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   return name;
  }

//+------------------------------------------------------------------+
//| ATR helper                                                       |
//+------------------------------------------------------------------+
int g_hATR = INVALID_HANDLE;
int g_hATR20 = INVALID_HANDLE;
int g_hATRBuy  = INVALID_HANDLE;
int g_hATRSell = INVALID_HANDLE;

double GetATR(int handle, int shift)
  {
   if(handle == INVALID_HANDLE) return 0.0;
   double buf[];
   if(CopyBuffer(handle, 0, shift, 1, buf) <= 0) return 0.0;
   return buf[0];
  }

//+------------------------------------------------------------------+
//| Pivot detection                                                  |
//+------------------------------------------------------------------+
bool IsPivotHigh(int leftLen, int rightLen, int pivotShift)
  {
   if(pivotShift - rightLen < 0) return false;
   if(pivotShift + leftLen >= Bars(_Symbol,_Period)) return false;
   double pivotVal = iHigh(_Symbol, _Period, pivotShift);
   for(int i = 1; i <= leftLen; i++)
      if(iHigh(_Symbol, _Period, pivotShift + i) > pivotVal) return false;
   for(int i = 1; i <= rightLen; i++)
      if(iHigh(_Symbol, _Period, pivotShift - i) >= pivotVal) return false;
   return true;
  }

bool IsPivotLow(int leftLen, int rightLen, int pivotShift)
  {
   if(pivotShift - rightLen < 0) return false;
   if(pivotShift + leftLen >= Bars(_Symbol,_Period)) return false;
   double pivotVal = iLow(_Symbol, _Period, pivotShift);
   for(int i = 1; i <= leftLen; i++)
      if(iLow(_Symbol, _Period, pivotShift + i) < pivotVal) return false;
   for(int i = 1; i <= rightLen; i++)
      if(iLow(_Symbol, _Period, pivotShift - i) <= pivotVal) return false;
   return true;
  }

//+------------------------------------------------------------------+
//| Zone array helpers                                               |
//+------------------------------------------------------------------+
bool IsPriceInDemand(double price)
  {
   for(int i = 0; i < ArraySize(g_zones); i++)
      if(g_zones[i].zoneType == "Demand" && !g_zones[i].broken)
         if(price >= g_zones[i].bottom && price <= g_zones[i].top)
            return true;
   return false;
  }

bool IsPriceInSupply(double price)
  {
   for(int i = 0; i < ArraySize(g_zones); i++)
      if(g_zones[i].zoneType == "Supply" && !g_zones[i].broken)
         if(price >= g_zones[i].bottom && price <= g_zones[i].top)
            return true;
   return false;
  }

void DeleteZoneObjects(int idx)
  {
   SafeDelete(g_zones[idx].zoneObj);
   SafeDelete(g_zones[idx].infoLbl);
   SafeDelete(g_zones[idx].retestLbl);
  }

void RemoveZoneAt(int idx)
  {
   DeleteZoneObjects(idx);
   int n = ArraySize(g_zones);
   for(int j = idx; j < n - 1; j++)
      g_zones[j] = g_zones[j+1];
   ArrayResize(g_zones, n - 1);
  }

void DeleteSignalObjects(int idx)
  {
   SafeDelete(g_signals[idx].signalLbl);
   SafeDelete(g_signals[idx].entryLine);
   SafeDelete(g_signals[idx].tp1Line);
   SafeDelete(g_signals[idx].tp2Line);
   SafeDelete(g_signals[idx].slLine);
   SafeDelete(g_signals[idx].entryLbl);
   SafeDelete(g_signals[idx].tp1Lbl);
   SafeDelete(g_signals[idx].tp2Lbl);
   SafeDelete(g_signals[idx].slLbl);
  }

void RemoveSignalAt(int idx)
  {
   DeleteSignalObjects(idx);
   int n = ArraySize(g_signals);
   for(int j = idx; j < n - 1; j++)
      g_signals[j] = g_signals[j+1];
   ArrayResize(g_signals, n - 1);
  }

void EnforceSignalCap()
  {
   while(ArraySize(g_signals) > InpMaxSignals)
      RemoveSignalAt(0);
  }

//+------------------------------------------------------------------+
//| OnInit                                                           |
//+------------------------------------------------------------------+
int OnInit()
  {
   SetIndexBuffer(0, TrailBuyBuf,  INDICATOR_DATA);
   SetIndexBuffer(1, TrailSellBuf, INDICATOR_DATA);
   PlotIndexSetDouble(0, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   PlotIndexSetDouble(1, PLOT_EMPTY_VALUE, EMPTY_VALUE);
   PlotIndexSetInteger(0, PLOT_SHOW_DATA, InpShowTrailBuy);
   PlotIndexSetInteger(1, PLOT_SHOW_DATA, InpShowTrailSell);

   g_hATR    = iATR(_Symbol, _Period, InpATRLength);
   g_hATR20  = iATR(_Symbol, _Period, 20);
   if(InpBuyATRPeriod  > 0) g_hATRBuy  = iATR(_Symbol, _Period, InpBuyATRPeriod);
   if(InpSellATRPeriod > 0) g_hATRSell = iATR(_Symbol, _Period, InpSellATRPeriod);

   ArrayResize(g_zones,   0);
   ArrayResize(g_signals, 0);

   g_historyDone = false;

   IndicatorSetString(INDICATOR_SHORTNAME, "OPFX ZONA PREMIUM V2");
   return INIT_SUCCEEDED;
  }

//+------------------------------------------------------------------+
//| OnDeinit                                                         |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   ObjectsDeleteAll(0, OBJ_PREFIX);

   if(g_hATR    != INVALID_HANDLE) IndicatorRelease(g_hATR);
   if(g_hATR20  != INVALID_HANDLE) IndicatorRelease(g_hATR20);
   if(g_hATRBuy != INVALID_HANDLE) IndicatorRelease(g_hATRBuy);
   if(g_hATRSell!= INVALID_HANDLE) IndicatorRelease(g_hATRSell);
  }

//+------------------------------------------------------------------+
//| Trailing stop computation (UT Bot)                               |
//+------------------------------------------------------------------+
void ComputeTrails(int rates_total, const double &close[])
  {
   int prevShift = 1;
   if(rates_total < 2) return;

   double srcBuy   = close[rates_total - 1 - prevShift];
   double srcBuyP1 = (rates_total - 2 - prevShift >= 0) ? close[rates_total - 2 - prevShift] : srcBuy;

   bool buyEnabled  = (InpBuyATRPeriod  > 0) && (InpBuySensitivity  > 0.0);
   bool sellEnabled = (InpSellATRPeriod > 0) && (InpSellSensitivity > 0.0);

   if(buyEnabled)
     {
      double atrBuy  = GetATR(g_hATRBuy, prevShift);
      double nLoss   = InpBuySensitivity * atrBuy;
      double trailNew;
      if(!g_trailBuyInit || g_trailBuyPrev == 0.0)
        {
         trailNew = srcBuy - nLoss;
         g_trailBuyInit = true;
        }
      else
        {
         double prev = g_trailBuyPrev;
         if(srcBuy > prev && srcBuyP1 > prev)
            trailNew = MathMax(prev, srcBuy - nLoss);
         else if(srcBuy < prev && srcBuyP1 < prev)
            trailNew = MathMin(prev, srcBuy + nLoss);
         else
            trailNew = (srcBuy > prev) ? (srcBuy - nLoss) : (srcBuy + nLoss);
        }
      g_trailBuyPrev = trailNew;
      if(InpShowTrailBuy)
         TrailBuyBuf[rates_total - 1 - prevShift] = trailNew;
     }

   if(sellEnabled)
     {
      double srcSell   = srcBuy;
      double srcSellP1 = srcBuyP1;
      double atrSell = GetATR(g_hATRSell, prevShift);
      double nLoss   = InpSellSensitivity * atrSell;
      double trailNew;
      if(!g_trailSellInit || g_trailSellPrev == 0.0)
        {
         trailNew = srcSell + nLoss;
         g_trailSellInit = true;
        }
      else
        {
         double prev = g_trailSellPrev;
         if(srcSell > prev && srcSellP1 > prev)
            trailNew = MathMax(prev, srcSell - nLoss);
         else if(srcSell < prev && srcSellP1 < prev)
            trailNew = MathMin(prev, srcSell + nLoss);
         else
            trailNew = (srcSell > prev) ? (srcSell - nLoss) : (srcSell + nLoss);
        }
      g_trailSellPrev = trailNew;
      if(InpShowTrailSell)
         TrailSellBuf[rates_total - 1 - prevShift] = trailNew;
     }
  }

//+------------------------------------------------------------------+
//| Build / process supply / demand zones                            |
//| nowShift = simulated "current bar" shift (0 = real current)      |
//+------------------------------------------------------------------+
void ProcessSupplyDemandAt(int nowShift)
  {
   int swing = InpSwingLen;
   if(Bars(_Symbol,_Period) < swing*2 + 5) return;

   int atrShift = MathMax(1, nowShift + 1);
   double atr20 = GetATR(g_hATR20, atrShift);
   if(atr20 <= 0.0) return;

   int pivotShift = nowShift + swing;
   if(pivotShift >= Bars(_Symbol,_Period) - swing) return;

   // ---- Supply pivot ----
   if(IsPivotHigh(swing, swing, pivotShift))
     {
      double ztop = iHigh(_Symbol,_Period, pivotShift);
      double zbot = iLow (_Symbol,_Period, pivotShift);
      datetime zStartTime = iTime(_Symbol,_Period, pivotShift);

      bool farEnough = true;
      if(g_lastSupplyTime > 0)
        {
         long bars_since = (long)((zStartTime - g_lastSupplyTime) / PeriodSeconds(_Period));
         if(MathAbs(bars_since) < InpMinZoneDistance) farEnough = false;
        }

      if(farEnough)
        {
         double mid = (ztop + zbot) / 2.0;
         double zoneH = ztop - zbot;

         if(zoneH < atr20 * InpForceZoneHeightATR)
           {
            double fH = atr20 * InpForceZoneHeightATR;
            ztop  = mid + fH/2.0;
            zbot  = mid - fH/2.0;
            zoneH = fH;
           }
         if(zoneH > atr20 * InpMaxZoneHeightATR)
           {
            double mH = atr20 * InpMaxZoneHeightATR;
            ztop  = mid + mH/2.0;
            zbot  = mid - mH/2.0;
            zoneH = mH;
           }

         if(zoneH >= atr20 * InpMinZoneHeightATR)
           {
            // Try merge
            bool merged = false;
            int n = ArraySize(g_zones);
            int from = MathMax(0, n - 10);
            for(int k = n - 1; k >= from; k--)
              {
               if(g_zones[k].zoneType == "Supply" && !g_zones[k].broken)
                 {
                  if(ztop >= g_zones[k].bottom && zbot <= g_zones[k].top)
                    {
                     double newTop = MathMax(ztop, g_zones[k].top);
                     double newBot = MathMin(zbot, g_zones[k].bottom);
                     g_zones[k].top    = newTop;
                     g_zones[k].bottom = newBot;
                     ObjectSetDouble(0, g_zones[k].zoneObj, OBJPROP_PRICE, 0, newTop);
                     ObjectSetDouble(0, g_zones[k].zoneObj, OBJPROP_PRICE, 1, newBot);
                     merged = true;
                     break;
                    }
                 }
              }

            if(!merged)
              {
               datetime tEnd = FutureTime(400);
               string boxName = CreateRect("supply", zStartTime, ztop, tEnd, zbot,
                                           InpActiveSupplyCol, true, 1);

               ZoneData z;
               z.zoneObj  = boxName;
               z.infoLbl  = "";
               z.retestLbl= "";
               z.top      = ztop;
               z.bottom   = zbot;
               z.startTime= zStartTime;
               z.retests  = 0;
               z.broken   = false;
               z.zoneType = "Supply";
               z.retestCounted = false;

               int sz = ArraySize(g_zones);
               ArrayResize(g_zones, sz + 1);
               g_zones[sz] = z;

               g_lastSupplyTime = zStartTime;

               if(InpAlertsOn && nowShift == 0)
                  Alert(_Symbol + " - New Supply Zone @ " + DoubleToString(iClose(_Symbol,_Period,1), _Digits));

               while(ArraySize(g_zones) > InpMaxZones * 4)
                  RemoveZoneAt(0);
              }
           }
        }
     }

   // ---- Demand pivot ----
   if(IsPivotLow(swing, swing, pivotShift))
     {
      double ztop = iHigh(_Symbol,_Period, pivotShift);
      double zbot = iLow (_Symbol,_Period, pivotShift);
      datetime zStartTime = iTime(_Symbol,_Period, pivotShift);

      bool farEnough = true;
      if(g_lastDemandTime > 0)
        {
         long bars_since = (long)((zStartTime - g_lastDemandTime) / PeriodSeconds(_Period));
         if(MathAbs(bars_since) < InpMinZoneDistance) farEnough = false;
        }

      if(farEnough)
        {
         double mid = (ztop + zbot) / 2.0;
         double zoneH = ztop - zbot;

         if(zoneH < atr20 * InpForceZoneHeightATR)
           {
            double fH = atr20 * InpForceZoneHeightATR;
            ztop  = mid + fH/2.0;
            zbot  = mid - fH/2.0;
            zoneH = fH;
           }
         if(zoneH > atr20 * InpMaxZoneHeightATR)
           {
            double mH = atr20 * InpMaxZoneHeightATR;
            ztop  = mid + mH/2.0;
            zbot  = mid - mH/2.0;
            zoneH = mH;
           }

         if(zoneH >= atr20 * InpMinZoneHeightATR)
           {
            bool merged = false;
            int n = ArraySize(g_zones);
            int from = MathMax(0, n - 10);
            for(int k = n - 1; k >= from; k--)
              {
               if(g_zones[k].zoneType == "Demand" && !g_zones[k].broken)
                 {
                  if(ztop >= g_zones[k].bottom && zbot <= g_zones[k].top)
                    {
                     double newTop = MathMax(ztop, g_zones[k].top);
                     double newBot = MathMin(zbot, g_zones[k].bottom);
                     g_zones[k].top    = newTop;
                     g_zones[k].bottom = newBot;
                     ObjectSetDouble(0, g_zones[k].zoneObj, OBJPROP_PRICE, 0, newTop);
                     ObjectSetDouble(0, g_zones[k].zoneObj, OBJPROP_PRICE, 1, newBot);
                     merged = true;
                     break;
                    }
                 }
              }

            if(!merged)
              {
               datetime tEnd = FutureTime(400);
               string boxName = CreateRect("demand", zStartTime, ztop, tEnd, zbot,
                                           InpActiveDemandCol, true, 1);

               ZoneData z;
               z.zoneObj  = boxName;
               z.infoLbl  = "";
               z.retestLbl= "";
               z.top      = ztop;
               z.bottom   = zbot;
               z.startTime= zStartTime;
               z.retests  = 0;
               z.broken   = false;
               z.zoneType = "Demand";
               z.retestCounted = false;

               int sz = ArraySize(g_zones);
               ArrayResize(g_zones, sz + 1);
               g_zones[sz] = z;

               g_lastDemandTime = zStartTime;

               if(InpAlertsOn && nowShift == 0)
                  Alert(_Symbol + " - New Demand Zone @ " + DoubleToString(iClose(_Symbol,_Period,1), _Digits));

               while(ArraySize(g_zones) > InpMaxZones * 4)
                  RemoveZoneAt(0);
              }
           }
        }
     }
  }

//+------------------------------------------------------------------+
//| Update zones each bar (retest, invalidation, visibility)         |
//+------------------------------------------------------------------+
void UpdateZones()
  {
   double atr20 = GetATR(g_hATR20, 1);
   datetime tEnd = FutureTime(400);

   double hi = iHigh (_Symbol,_Period, 1);
   double lo = iLow  (_Symbol,_Period, 1);
   double cl = iClose(_Symbol,_Period, 1);

   int activeSupply  = 0, activeDemand = 0;
   int historicSupply = 0, historicDemand = 0;

   for(int i = 0; i < ArraySize(g_zones); i++)
     {
      ObjectSetInteger(0, g_zones[i].zoneObj, OBJPROP_TIME, 1, tEnd);

      if(!g_zones[i].broken)
        {
         bool priceInZone = (hi >= g_zones[i].bottom && lo <= g_zones[i].top);
         if(priceInZone && !g_zones[i].retestCounted)
           {
            g_zones[i].retests++;
            g_zones[i].retestCounted = true;
           }
         else if(!priceInZone)
           {
            g_zones[i].retestCounted = false;
           }
        }

      if(!g_zones[i].broken)
        {
         if(g_zones[i].zoneType == "Supply")
           {
            double brk = InpInvalidationByClose ? cl : hi;
            if(brk > g_zones[i].top)
              {
               g_zones[i].broken = true;
              }
           }
         else
           {
            double brk = InpInvalidationByClose ? cl : lo;
            if(brk < g_zones[i].bottom)
              {
               g_zones[i].broken = true;
              }
           }
        }

      long ageBars = (long)((iTime(_Symbol,_Period,0) - g_zones[i].startTime) / PeriodSeconds(_Period));
      bool hide = false;
      if(g_zones[i].broken && !InpShowHistoric) hide = true;
      if(g_zones[i].broken && ageBars > InpHistoricBars) hide = true;
      if(!g_zones[i].broken && ageBars > InpActiveLookback) hide = true;

      double zoneH = g_zones[i].top - g_zones[i].bottom;
      if(g_zones[i].broken && InpShowHistoric)
        {
         if(zoneH < atr20 * InpMinZoneHeightATR) hide = true;
         if(g_zones[i].zoneType == "Supply")
           {
            if(historicSupply >= InpMaxZones) hide = true;
            else if(!hide) historicSupply++;
           }
         else
           {
            if(historicDemand >= InpMaxZones) hide = true;
            else if(!hide) historicDemand++;
           }
        }

      if(!g_zones[i].broken && !hide)
        {
         if(g_zones[i].zoneType == "Supply")
           {
            if(activeSupply >= InpMaxZones) hide = true;
            else activeSupply++;
           }
         else
           {
            if(activeDemand >= InpMaxZones) hide = true;
            else activeDemand++;
           }
        }

      ObjectSetInteger(0, g_zones[i].zoneObj, OBJPROP_TIMEFRAMES, hide ? OBJ_NO_PERIODS : OBJ_ALL_PERIODS);

      if(hide)
        {
         if(g_zones[i].infoLbl   != "") ObjectSetInteger(0, g_zones[i].infoLbl,   OBJPROP_TIMEFRAMES, OBJ_NO_PERIODS);
         if(g_zones[i].retestLbl != "") ObjectSetInteger(0, g_zones[i].retestLbl, OBJPROP_TIMEFRAMES, OBJ_NO_PERIODS);
         continue;
        }

      // Color: clean theme
      if(g_zones[i].broken)
        {
         ObjectSetInteger(0, g_zones[i].zoneObj, OBJPROP_BGCOLOR, InpHistoricCol);
         ObjectSetInteger(0, g_zones[i].zoneObj, OBJPROP_COLOR,   InpHistoricCol);
        }
      else
        {
         color zc = (g_zones[i].zoneType == "Supply") ? InpActiveSupplyCol : InpActiveDemandCol;
         ObjectSetInteger(0, g_zones[i].zoneObj, OBJPROP_BGCOLOR, zc);
         ObjectSetInteger(0, g_zones[i].zoneObj, OBJPROP_COLOR,   zc);
        }

      // Info label - subtle, classic
      bool showThisLabel = g_zones[i].broken ? InpShowHistoricLabels : InpShowActiveLabels;
      if(showThisLabel)
        {
         string txt = (g_zones[i].zoneType == "Supply") ? "SELL ZONE" : "BUY ZONE";
         double mid = (g_zones[i].top + g_zones[i].bottom) / 2.0;
         color  lc  = g_zones[i].broken ? InpHistoricCol :
                      (g_zones[i].zoneType == "Supply" ? InpSupplyEdge : InpDemandEdge);
         datetime lblTime = g_zones[i].startTime + (datetime)((long)PeriodSeconds(_Period) * 6);

         if(g_zones[i].infoLbl == "")
           {
            g_zones[i].infoLbl = CreateText("zlbl", lblTime, mid, txt, lc, InpLabelFontSize, ANCHOR_LEFT);
           }
         else
           {
            ObjectSetString (0, g_zones[i].infoLbl, OBJPROP_TEXT, txt);
            ObjectSetInteger(0, g_zones[i].infoLbl, OBJPROP_COLOR, lc);
            ObjectSetDouble (0, g_zones[i].infoLbl, OBJPROP_PRICE, mid);
            ObjectSetInteger(0, g_zones[i].infoLbl, OBJPROP_TIME,  lblTime);
            ObjectSetInteger(0, g_zones[i].infoLbl, OBJPROP_FONTSIZE, InpLabelFontSize);
            ObjectSetInteger(0, g_zones[i].infoLbl, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
           }
        }
      else if(g_zones[i].infoLbl != "")
        {
         ObjectSetInteger(0, g_zones[i].infoLbl, OBJPROP_TIMEFRAMES, OBJ_NO_PERIODS);
        }

      // Retest marker
      if(InpShowRetestMarkers && g_zones[i].retests > 0)
        {
         color rc = (g_zones[i].zoneType == "Supply") ? InpRetestBearCol : InpRetestBullCol;
         double yp = (g_zones[i].zoneType == "Supply") ? g_zones[i].top : g_zones[i].bottom;
         datetime rt = g_zones[i].startTime + (datetime)((long)PeriodSeconds(_Period) * 3);
         if(g_zones[i].retestLbl == "")
           {
            g_zones[i].retestLbl = CreateText("ret", rt, yp, "R", rc, InpLabelFontSize, ANCHOR_CENTER);
           }
         else
           {
            ObjectSetInteger(0, g_zones[i].retestLbl, OBJPROP_COLOR, rc);
            ObjectSetInteger(0, g_zones[i].retestLbl, OBJPROP_TIMEFRAMES, OBJ_ALL_PERIODS);
           }
        }
      else if(g_zones[i].retestLbl != "")
        {
         ObjectSetInteger(0, g_zones[i].retestLbl, OBJPROP_TIMEFRAMES, OBJ_NO_PERIODS);
        }
     }
  }

//+------------------------------------------------------------------+
//| Generate BUY/SELL signals at a given simulated bar shift         |
//| nowShift = 0 means real current bar; pivot tested at nowShift+1  |
//+------------------------------------------------------------------+
void GenerateSignalsAt(int nowShift)
  {
   if(!InpShowZones) return;
   if(Bars(_Symbol,_Period) < InpLenZ + 5) return;

   bool buyEnabled  = (InpBuyATRPeriod  > 0) && (InpBuySensitivity  > 0.0);
   bool sellEnabled = (InpSellATRPeriod > 0) && (InpSellSensitivity > 0.0);

   int sigShift = nowShift + 1;             // confirmed bar (closed)
   int prevShift = nowShift + 2;            // for h_p / l_p

   if(sigShift >= Bars(_Symbol,_Period)) return;

   // h, l = highest/lowest of len_z ending at nowShift
   int idxH    = iHighest(_Symbol,_Period, MODE_HIGH, InpLenZ, nowShift);
   int idxL    = iLowest (_Symbol,_Period, MODE_LOW,  InpLenZ, nowShift);
   if(idxH < 0 || idxL < 0) return;
   double h    = iHigh(_Symbol,_Period, idxH);
   double l    = iLow (_Symbol,_Period, idxL);

   int idxHp   = iHighest(_Symbol,_Period, MODE_HIGH, InpLenZ, sigShift);
   int idxLp   = iLowest (_Symbol,_Period, MODE_LOW,  InpLenZ, sigShift);
   if(idxHp < 0 || idxLp < 0) return;
   double h_p  = iHigh(_Symbol,_Period, idxHp);
   double l_p  = iLow (_Symbol,_Period, idxLp);

   double high0 = iHigh(_Symbol,_Period, nowShift);
   double low0  = iLow (_Symbol,_Period, nowShift);
   double high1 = iHigh(_Symbol,_Period, sigShift);
   double low1  = iLow (_Symbol,_Period, sigShift);

   bool high_pivot = (high1 == h_p) && (high0 < h);
   bool low_pivot  = (low1  == l_p) && (low0  > l);

   double atr   = GetATR(g_hATR,   sigShift);
   double atr20 = GetATR(g_hATR20, sigShift);
   if(atr <= 0 || atr20 <= 0) return;

   datetime sigTime = iTime(_Symbol,_Period, sigShift);

   // ── SELL signal ──
   if(sellEnabled && high_pivot && IsPriceInSupply(h))
     {
      // dedupe: skip if a signal already exists at this bar
      bool dup = false;
      for(int k=0;k<ArraySize(g_signals);k++)
         if(g_signals[k].startTime == sigTime && g_signals[k].isUpper) { dup = true; break; }
      if(!dup)
        {
         double entryPrice  = iClose(_Symbol,_Period, sigShift);
         double stopLoss    = iHigh (_Symbol,_Period, sigShift);
         double takeProfit1 = entryPrice - atr * InpTPMultiplier1;
         double takeProfit2 = entryPrice - atr * InpTPMultiplier2;

         string lbl = MakeName("sigSELL");
         ObjectCreate(0, lbl, OBJ_TEXT, 0, sigTime, stopLoss + atr20*0.15);
         ObjectSetString (0, lbl, OBJPROP_TEXT,    "SELL");
         ObjectSetInteger(0, lbl, OBJPROP_COLOR,   InpSupplyEdge);
         ObjectSetInteger(0, lbl, OBJPROP_FONTSIZE, 8);
         ObjectSetString (0, lbl, OBJPROP_FONT,    "Segoe UI Semibold");
         ObjectSetInteger(0, lbl, OBJPROP_ANCHOR,  ANCHOR_LOWER);
         ObjectSetInteger(0, lbl, OBJPROP_HIDDEN, true);

         SignalZone sz;
         sz.signalLbl = lbl;
         sz.startTime = sigTime;
         sz.isUpper = true;
         sz.closed  = false;
         sz.entryLine=""; sz.tp1Line=""; sz.tp2Line=""; sz.slLine="";
         sz.entryLbl=""; sz.tp1Lbl=""; sz.tp2Lbl=""; sz.slLbl="";

         sz.entry = entryPrice;
         sz.sl    = stopLoss;
         sz.tp1   = takeProfit1;
         sz.tp2   = takeProfit2;

         if(InpShowLevels)
           {
            datetime tL = sigTime;
            datetime tR = BarsForwardFrom(sigTime, InpProjectionBars);

            sz.entryLine = CreateLine("eln", tL, entryPrice,  tR, entryPrice,  InpEntryCol, 1, STYLE_DOT);
            sz.slLine    = CreateLine("sln", tL, stopLoss,    tR, stopLoss,    InpSlCol,    1, STYLE_SOLID);
            sz.tp1Line   = CreateLine("t1l", tL, takeProfit1, tR, takeProfit1, InpTpCol,    1, STYLE_SOLID);
            sz.tp2Line   = CreateLine("t2l", tL, takeProfit2, tR, takeProfit2, InpTpCol,    1, STYLE_DASH);

            if(InpShowLabels)
              {
               sz.entryLbl = CreateText("elb", tR, entryPrice,  " Entry " + DoubleToString(entryPrice,_Digits),  InpEntryCol, 8, ANCHOR_LEFT);
               sz.slLbl    = CreateText("slb", tR, stopLoss,    " SL "    + DoubleToString(stopLoss,_Digits),    InpSlCol,    8, ANCHOR_LEFT);
               sz.tp1Lbl   = CreateText("t1b", tR, takeProfit1, " TP1 "   + DoubleToString(takeProfit1,_Digits), InpTpCol,    8, ANCHOR_LEFT);
               sz.tp2Lbl   = CreateText("t2b", tR, takeProfit2, " TP2 "   + DoubleToString(takeProfit2,_Digits), InpTpCol,    8, ANCHOR_LEFT);
              }
           }

         int n = ArraySize(g_signals);
         ArrayResize(g_signals, n + 1);
         g_signals[n] = sz;

         if(InpAlertsOn && nowShift == 0) Alert(_Symbol + " OPFX SELL @ " + DoubleToString(entryPrice,_Digits));
         EnforceSignalCap();
        }
     }

   // ── BUY signal ──
   if(buyEnabled && low_pivot && IsPriceInDemand(l))
     {
      bool dup = false;
      for(int k=0;k<ArraySize(g_signals);k++)
         if(g_signals[k].startTime == sigTime && !g_signals[k].isUpper) { dup = true; break; }
      if(!dup)
        {
         double entryPrice  = iClose(_Symbol,_Period, sigShift);
         double stopLoss    = iLow  (_Symbol,_Period, sigShift);
         double takeProfit1 = entryPrice + atr * InpTPMultiplier1;
         double takeProfit2 = entryPrice + atr * InpTPMultiplier2;

         string lbl = MakeName("sigBUY");
         ObjectCreate(0, lbl, OBJ_TEXT, 0, sigTime, stopLoss - atr20*0.15);
         ObjectSetString (0, lbl, OBJPROP_TEXT,    "BUY");
         ObjectSetInteger(0, lbl, OBJPROP_COLOR,   InpDemandEdge);
         ObjectSetInteger(0, lbl, OBJPROP_FONTSIZE, 8);
         ObjectSetString (0, lbl, OBJPROP_FONT,    "Segoe UI Semibold");
         ObjectSetInteger(0, lbl, OBJPROP_ANCHOR,  ANCHOR_UPPER);
         ObjectSetInteger(0, lbl, OBJPROP_HIDDEN, true);

         SignalZone sz;
         sz.signalLbl = lbl;
         sz.startTime = sigTime;
         sz.isUpper = false;
         sz.closed  = false;
         sz.entryLine=""; sz.tp1Line=""; sz.tp2Line=""; sz.slLine="";
         sz.entryLbl=""; sz.tp1Lbl=""; sz.tp2Lbl=""; sz.slLbl="";

         sz.entry = entryPrice;
         sz.sl    = stopLoss;
         sz.tp1   = takeProfit1;
         sz.tp2   = takeProfit2;

         if(InpShowLevels)
           {
            datetime tL = sigTime;
            datetime tR = BarsForwardFrom(sigTime, InpProjectionBars);

            sz.entryLine = CreateLine("eln", tL, entryPrice,  tR, entryPrice,  InpEntryCol, 1, STYLE_DOT);
            sz.slLine    = CreateLine("sln", tL, stopLoss,    tR, stopLoss,    InpSlCol,    1, STYLE_SOLID);
            sz.tp1Line   = CreateLine("t1l", tL, takeProfit1, tR, takeProfit1, InpTpCol,    1, STYLE_SOLID);
            sz.tp2Line   = CreateLine("t2l", tL, takeProfit2, tR, takeProfit2, InpTpCol,    1, STYLE_DASH);

            if(InpShowLabels)
              {
               sz.entryLbl = CreateText("elb", tR, entryPrice,  " Entry " + DoubleToString(entryPrice,_Digits),  InpEntryCol, 8, ANCHOR_LEFT);
               sz.slLbl    = CreateText("slb", tR, stopLoss,    " SL "    + DoubleToString(stopLoss,_Digits),    InpSlCol,    8, ANCHOR_LEFT);
               sz.tp1Lbl   = CreateText("t1b", tR, takeProfit1, " TP1 "   + DoubleToString(takeProfit1,_Digits), InpTpCol,    8, ANCHOR_LEFT);
               sz.tp2Lbl   = CreateText("t2b", tR, takeProfit2, " TP2 "   + DoubleToString(takeProfit2,_Digits), InpTpCol,    8, ANCHOR_LEFT);
              }
           }

         int n = ArraySize(g_signals);
         ArrayResize(g_signals, n + 1);
         g_signals[n] = sz;

         if(InpAlertsOn && nowShift == 0) Alert(_Symbol + " OPFX BUY @ " + DoubleToString(entryPrice,_Digits));
         EnforceSignalCap();
        }
     }
  }

//+------------------------------------------------------------------+
//| Track signals: TP/SL hits (no daily stats)                       |
//+------------------------------------------------------------------+
void TrackSignalsAt(int nowShift)
  {
   int chkShift = MathMax(1, nowShift + 1);
   double hi1 = iHigh (_Symbol,_Period, chkShift);
   double lo1 = iLow  (_Symbol,_Period, chkShift);

   for(int i = ArraySize(g_signals) - 1; i >= 0; i--)
     {
      if(g_signals[i].closed) continue;
      bool sl_hit = false;
      bool tp_hit = false;

      if(g_signals[i].isUpper) // SELL
        {
         if(hi1 >= g_signals[i].sl) sl_hit = true;
         else if(lo1 <= g_signals[i].tp1) tp_hit = true;
        }
      else                     // BUY
        {
         if(lo1 <= g_signals[i].sl) sl_hit = true;
         else if(hi1 >= g_signals[i].tp1) tp_hit = true;
        }

      if(sl_hit || tp_hit)
         g_signals[i].closed = true;
     }
  }

//+------------------------------------------------------------------+
//| Backfill historical signals on first run                         |
//+------------------------------------------------------------------+
void BackfillHistory()
  {
   int total = Bars(_Symbol,_Period);
   if(total < InpSwingLen*2 + 10) return;

   int startShift = MathMin(InpHistoryLookback, total - InpSwingLen - 5);
   int minShift   = InpSwingLen + 1;

   // Iterate from oldest to newest. At each step, simulate "current bar = nowShift".
   for(int nowShift = startShift; nowShift >= 0; nowShift--)
     {
      ProcessSupplyDemandAt(nowShift);
      GenerateSignalsAt(nowShift);
      TrackSignalsAt(nowShift);
     }

   // Final cleanup: keep only last N signals
   EnforceSignalCap();
   UpdateZones();
  }

//+------------------------------------------------------------------+
//| OnCalculate                                                      |
//+------------------------------------------------------------------+
int OnCalculate(const int rates_total,
                const int prev_calculated,
                const datetime &time[],
                const double &open[],
                const double &high[],
                const double &low[],
                const double &close[],
                const long &tick_volume[],
                const long &volume[],
                const int &spread[])
  {
   if(rates_total < 50) return 0;

   if(prev_calculated == 0)
     {
      ArrayInitialize(TrailBuyBuf,  EMPTY_VALUE);
      ArrayInitialize(TrailSellBuf, EMPTY_VALUE);
     }

   // Backfill history once
   if(!g_historyDone)
     {
      BackfillHistory();
      g_historyDone = true;
      g_lastBarTime = iTime(_Symbol,_Period,0);
      ChartRedraw(0);
      return rates_total;
     }

   // Live: act only on a fresh closed bar
   datetime tNew = iTime(_Symbol, _Period, 0);
   bool isNewBar = (tNew != g_lastBarTime);

   if(isNewBar)
     {
      g_lastBarTime = tNew;

      ComputeTrails(rates_total, close);
      TrackSignalsAt(0);
      UpdateZones();
      ProcessSupplyDemandAt(0);
      GenerateSignalsAt(0);
      EnforceSignalCap();
     }

   ChartRedraw(0);
   return rates_total;
  }
//+------------------------------------------------------------------+
