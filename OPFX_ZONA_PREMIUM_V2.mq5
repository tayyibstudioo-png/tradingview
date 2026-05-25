//+------------------------------------------------------------------+
//|                                       OPFX_ZONA_PREMIUM_V2.mq5   |
//|                   OPFX ZONA PREMIUM @OnlyProfit_Fx V2 (MQL5)     |
//|        Converted from Pine Script v6 with Daily Winrate Panel    |
//+------------------------------------------------------------------+
#property copyright "OPFX ZONA PREMIUM @OnlyProfit_Fx V2"
#property link      ""
#property version   "2.00"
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
input bool   InpShowLevels       = true;    // Show TP/SL Boxes
input bool   InpShowLabels       = true;    // Show Price Labels
input int    InpProjectionBars   = 18;      // Box Width (bars)

input group "===== Supply & Demand Zones ====="
input int    InpSwingLen           = 15;    // Swing Length (sensitivity)
input int    InpMaxZones           = 10;    // Max Zones to Display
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
input int    InpLabelFontSize      = 11;    // Label Font Size
input color  InpActiveSupplyCol    = C'255,80,80';   // Active Supply Color
input color  InpActiveDemandCol    = C'80,200,120';  // Active Demand Color
input color  InpHistoricCol        = C'120,120,120'; // Historic Zone Color
input bool   InpShowRetestMarkers  = true;  // Show Retests
input color  InpRetestBullCol      = clrLime;        // Demand Retest Color
input color  InpRetestBearCol      = clrRed;         // Supply Retest Color
input bool   InpAlertsOn           = true;  // Enable Alerts

input group "===== Dashboard (Daily Stats) ====="
input bool             InpShowDashboard  = true;                // Show Stats Panel
input ENUM_BASE_CORNER InpDashCorner     = CORNER_RIGHT_UPPER;  // Anchor Corner
input int              InpDashOffsetX    = 14;                  // Offset X (px)
input int              InpDashOffsetY    = 14;                  // Offset Y (px)
input color            InpDashBg         = C'18,22,32';         // Panel Background
input color            InpDashHeader     = C'255,200,40';       // Header Color
input color            InpDashBorder     = C'80,140,255';       // Border Color
input color            InpDashText       = clrWhite;            // Text Color
input color            InpDashWin        = clrLime;             // Win Color
input color            InpDashLoss       = C'255,90,90';        // Loss Color
input color            InpDashAccent     = C'120,200,255';      // Accent Color
input string           InpDashFont       = "Consolas";          // Font
input int              InpDashFontSize   = 9;                   // Font Size

//+==================================================================+
//|                          CONSTANTS / OBJ PREFIX                  |
//+==================================================================+
#define OBJ_PREFIX  "OPFX_V2_"
#define DASH_PREFIX "OPFX_DASH_"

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
   int     startBarShift;   // shift from latest bar at creation
   datetime startTime;
   int     retests;
   bool    broken;
   string  zoneType;        // "Supply" or "Demand"
   bool    retestCounted;
  };

struct SignalZone
  {
   string  signalLbl;
   double  top;
   double  bot;
   datetime startTime;
   bool    isUpper;          // true = SELL signal, false = BUY signal
   bool    closed;
   string  tpBox;
   string  slBox;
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
   bool    counted;          // counted into stats already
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

// Daily stats (resets each day)
datetime g_currentDay = 0;
int      g_todayTP    = 0;
int      g_todaySL    = 0;
int      g_todayTotal = 0;

// Lifetime totals (optional)
int      g_totalTP    = 0;
int      g_totalSL    = 0;
int      g_totalTrades = 0;

// Object id sequence
ulong    g_objSeq = 0;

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

double PipSize()
  {
   string sym = _Symbol;
   double point = _Point;
   int    digits = _Digits;
   if(digits == 3 || digits == 5)
      return point * 10.0;
   return point;
  }

datetime ShiftToTime(int shift)
  {
   if(shift < 0) shift = 0;
   if(shift >= Bars(_Symbol,_Period)) shift = Bars(_Symbol,_Period)-1;
   return iTime(_Symbol, _Period, shift);
  }

datetime FutureTime(int barsAhead)
  {
   return iTime(_Symbol, _Period, 0) + (datetime)((long)PeriodSeconds(_Period) * (long)barsAhead);
  }

datetime DayStart(datetime t)
  {
   MqlDateTime mt;
   TimeToStruct(t, mt);
   mt.hour = 0; mt.min = 0; mt.sec = 0;
   return StructToTime(mt);
  }

void ResetDailyIfNeeded()
  {
   datetime today = DayStart(TimeCurrent());
   if(today != g_currentDay)
     {
      g_currentDay = today;
      g_todayTP    = 0;
      g_todaySL    = 0;
      g_todayTotal = 0;
     }
  }

//+------------------------------------------------------------------+
//| Drawing helpers                                                  |
//+------------------------------------------------------------------+
string CreateRect(string tag, datetime t1, double p1, datetime t2, double p2,
                  color clr, int transparency, bool fill, int width=1)
  {
   string name = MakeName(tag);
   if(!ObjectCreate(0, name, OBJ_RECTANGLE, 0, t1, p1, t2, p2))
      return "";
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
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
                  color clr, int fontSize, ENUM_ANCHOR_POINT anchor=ANCHOR_LEFT)
  {
   string name = MakeName(tag);
   if(!ObjectCreate(0, name, OBJ_TEXT, 0, t, p))
      return "";
   ObjectSetString (0, name, OBJPROP_TEXT, txt);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, fontSize);
   ObjectSetString (0, name, OBJPROP_FONT, "Arial Bold");
   ObjectSetInteger(0, name, OBJPROP_ANCHOR, anchor);
   ObjectSetInteger(0, name, OBJPROP_BACK, false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   return name;
  }

string CreateArrow(string tag, datetime t, double p, int code, color clr, int size=2)
  {
   string name = MakeName(tag);
   if(!ObjectCreate(0, name, OBJ_ARROW, 0, t, p))
      return "";
   ObjectSetInteger(0, name, OBJPROP_ARROWCODE, code);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
   ObjectSetInteger(0, name, OBJPROP_WIDTH, size);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN, true);
   return name;
  }

color WithAlpha(color base, uchar alpha)
  {
   uint c = (uint)base;
   uint r = c & 0xFF;
   uint g = (c >> 8) & 0xFF;
   uint b = (c >> 16) & 0xFF;
   // MT5 OBJPROP_COLOR doesn't support alpha for OBJ_RECTANGLE; we approximate via color blend later.
   return (color)((alpha << 24) | (b << 16) | (g << 8) | r);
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
   double pivotVal = iHigh(_Symbol, _Period, pivotShift);
   for(int i = 1; i <= leftLen; i++)
      if(iHigh(_Symbol, _Period, pivotShift + i) > pivotVal) return false;
   for(int i = 1; i <= rightLen; i++)
      if(iHigh(_Symbol, _Period, pivotShift - i) >= pivotVal) return false;
   return true;
  }

bool IsPivotLow(int leftLen, int rightLen, int pivotShift)
  {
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
   SafeDelete(g_signals[idx].tpBox);
   SafeDelete(g_signals[idx].slBox);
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

   g_currentDay = DayStart(TimeCurrent());
   g_todayTP = 0; g_todaySL = 0; g_todayTotal = 0;

   IndicatorSetString(INDICATOR_SHORTNAME, "OPFX ZONA PREMIUM V2");

   if(InpShowDashboard)
      BuildDashboard();

   return INIT_SUCCEEDED;
  }

//+------------------------------------------------------------------+
//| OnDeinit                                                         |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
  {
   // Delete all created objects
   ObjectsDeleteAll(0, OBJ_PREFIX);
   ObjectsDeleteAll(0, DASH_PREFIX);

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
   // We compute on the most recently closed bar (shift=1).
   // Persistent state in g_trailBuyPrev / g_trailSellPrev.
   // Buffer values written via current/previous shifts.

   int prevShift = 1; // closed bar we use to build trail (Pine confirmed)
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
//| Build / process supply / demand zones (called on new bar)        |
//+------------------------------------------------------------------+
void ProcessNewSupplyDemandZones()
  {
   int swing = InpSwingLen;
   if(Bars(_Symbol,_Period) < swing*2 + 5) return;

   double atr20 = GetATR(g_hATR20, 1);
   if(atr20 <= 0.0) return;

   int pivotShift = swing; // pivot bar shift after right-side confirmation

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
         if(bars_since < InpMinZoneDistance) farEnough = false;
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
            // Try merge with last few supply zones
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
                                           InpActiveSupplyCol, 0, true, 1);
               ObjectSetInteger(0, boxName, OBJPROP_BGCOLOR, InpActiveSupplyCol);
               ObjectSetInteger(0, boxName, OBJPROP_BACK, true);

               ZoneData z;
               z.zoneObj  = boxName;
               z.infoLbl  = "";
               z.retestLbl= "";
               z.top      = ztop;
               z.bottom   = zbot;
               z.startBarShift = pivotShift;
               z.startTime= zStartTime;
               z.retests  = 0;
               z.broken   = false;
               z.zoneType = "Supply";
               z.retestCounted = false;

               int sz = ArraySize(g_zones);
               ArrayResize(g_zones, sz + 1);
               g_zones[sz] = z;

               g_lastSupplyTime = zStartTime;

               if(InpAlertsOn)
                  Alert(_Symbol + " - New Supply Zone @ " + DoubleToString(iClose(_Symbol,_Period,1), _Digits));

               // Cap arr size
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
         if(bars_since < InpMinZoneDistance) farEnough = false;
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
                                           InpActiveDemandCol, 0, true, 1);
               ObjectSetInteger(0, boxName, OBJPROP_BGCOLOR, InpActiveDemandCol);
               ObjectSetInteger(0, boxName, OBJPROP_BACK, true);

               ZoneData z;
               z.zoneObj  = boxName;
               z.infoLbl  = "";
               z.retestLbl= "";
               z.top      = ztop;
               z.bottom   = zbot;
               z.startBarShift = pivotShift;
               z.startTime= zStartTime;
               z.retests  = 0;
               z.broken   = false;
               z.zoneType = "Demand";
               z.retestCounted = false;

               int sz = ArraySize(g_zones);
               ArrayResize(g_zones, sz + 1);
               g_zones[sz] = z;

               g_lastDemandTime = zStartTime;

               if(InpAlertsOn)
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
      // Extend right edge
      ObjectSetInteger(0, g_zones[i].zoneObj, OBJPROP_TIME, 1, tEnd);

      // Retest detection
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

      // Invalidation
      if(!g_zones[i].broken)
        {
         if(g_zones[i].zoneType == "Supply")
           {
            double brk = InpInvalidationByClose ? cl : hi;
            if(brk > g_zones[i].top)
              {
               g_zones[i].broken = true;
               ObjectSetInteger(0, g_zones[i].zoneObj, OBJPROP_BGCOLOR, InpHistoricCol);
               ObjectSetInteger(0, g_zones[i].zoneObj, OBJPROP_COLOR,   InpHistoricCol);
              }
           }
         else
           {
            double brk = InpInvalidationByClose ? cl : lo;
            if(brk < g_zones[i].bottom)
              {
               g_zones[i].broken = true;
               ObjectSetInteger(0, g_zones[i].zoneObj, OBJPROP_BGCOLOR, InpHistoricCol);
               ObjectSetInteger(0, g_zones[i].zoneObj, OBJPROP_COLOR,   InpHistoricCol);
              }
           }
        }

      // Lookback culling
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

      // Visibility
      ObjectSetInteger(0, g_zones[i].zoneObj, OBJPROP_TIMEFRAMES, hide ? OBJ_NO_PERIODS : OBJ_ALL_PERIODS);

      if(hide)
        {
         if(g_zones[i].infoLbl   != "") ObjectSetInteger(0, g_zones[i].infoLbl,   OBJPROP_TIMEFRAMES, OBJ_NO_PERIODS);
         if(g_zones[i].retestLbl != "") ObjectSetInteger(0, g_zones[i].retestLbl, OBJPROP_TIMEFRAMES, OBJ_NO_PERIODS);
         continue;
        }

      // Color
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

      // Info label
      bool showThisLabel = g_zones[i].broken ? InpShowHistoricLabels : InpShowActiveLabels;
      if(showThisLabel)
        {
         string txt = (g_zones[i].zoneType == "Supply") ? "OPFX SELL ZONE" : "OPFX BUY ZONE";
         double mid = (g_zones[i].top + g_zones[i].bottom) / 2.0;
         color  lc  = g_zones[i].broken ? InpHistoricCol :
                      (g_zones[i].zoneType == "Supply" ? clrRed : clrLime);
         datetime lblTime = g_zones[i].startTime + (datetime)((long)PeriodSeconds(_Period) * 10);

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
//| Generate BUY/SELL signals (longevity pivot in zone)              |
//+------------------------------------------------------------------+
void GenerateSignals()
  {
   if(!InpShowZones) return;
   if(Bars(_Symbol,_Period) < InpLenZ + 5) return;

   bool buyEnabled  = (InpBuyATRPeriod  > 0) && (InpBuySensitivity  > 0.0);
   bool sellEnabled = (InpSellATRPeriod > 0) && (InpSellSensitivity > 0.0);

   // Compute h, l (highest/lowest of len_z)
   int idxH    = iHighest(_Symbol,_Period, MODE_HIGH, InpLenZ, 0);
   int idxL    = iLowest (_Symbol,_Period, MODE_LOW,  InpLenZ, 0);
   double h    = iHigh(_Symbol,_Period, idxH);
   double l    = iLow (_Symbol,_Period, idxL);

   int idxHp   = iHighest(_Symbol,_Period, MODE_HIGH, InpLenZ, 1);
   int idxLp   = iLowest (_Symbol,_Period, MODE_LOW,  InpLenZ, 1);
   double h_p  = iHigh(_Symbol,_Period, idxHp);
   double l_p  = iLow (_Symbol,_Period, idxLp);

   double high0 = iHigh(_Symbol,_Period, 0);
   double low0  = iLow (_Symbol,_Period, 0);
   double high1 = iHigh(_Symbol,_Period, 1);
   double low1  = iLow (_Symbol,_Period, 1);

   bool high_pivot = (high1 == h_p) && (high0 < h);
   bool low_pivot  = (low1  == l_p) && (low0  > l);

   double atr   = GetATR(g_hATR,   1);
   double atr20 = GetATR(g_hATR20, 1);
   double halfATR = atr20 * 0.5;

   // ── SELL signal ──
   if(sellEnabled && high_pivot && IsPriceInSupply(h))
     {
      datetime sigTime = iTime(_Symbol,_Period, 1);
      double   sigPrice = h;

      string lbl = MakeName("sigSELL");
      ObjectCreate(0, lbl, OBJ_TEXT, 0, sigTime, sigPrice + atr20*0.2);
      ObjectSetString (0, lbl, OBJPROP_TEXT,    "▼ SELL");
      ObjectSetInteger(0, lbl, OBJPROP_COLOR,   clrRed);
      ObjectSetInteger(0, lbl, OBJPROP_FONTSIZE, 11);
      ObjectSetString (0, lbl, OBJPROP_FONT,    "Arial Black");
      ObjectSetInteger(0, lbl, OBJPROP_ANCHOR,  ANCHOR_LOWER);
      ObjectSetInteger(0, lbl, OBJPROP_HIDDEN, true);

      SignalZone sz;
      sz.signalLbl = lbl;
      sz.top = h;
      sz.bot = h - halfATR;
      sz.startTime = sigTime;
      sz.isUpper = true;
      sz.closed  = false;
      sz.tpBox = ""; sz.slBox = "";
      sz.entryLine=""; sz.tp1Line=""; sz.tp2Line=""; sz.slLine="";
      sz.entryLbl=""; sz.tp1Lbl=""; sz.tp2Lbl=""; sz.slLbl="";
      sz.counted = false;

      double entryPrice  = iClose(_Symbol,_Period, 1);
      double stopLoss    = iHigh (_Symbol,_Period, 1);
      double takeProfit1 = entryPrice - atr * InpTPMultiplier1;
      double takeProfit2 = entryPrice - atr * InpTPMultiplier2;

      sz.entry = entryPrice;
      sz.sl    = stopLoss;
      sz.tp1   = takeProfit1;
      sz.tp2   = takeProfit2;

      if(InpShowLevels)
        {
         datetime tL = sigTime;
         datetime tR = sigTime + (datetime)((long)PeriodSeconds(_Period) * InpProjectionBars);

         sz.tpBox = CreateRect("tpb", tL, entryPrice, tR, takeProfit2, C'120,255,255', 0, true, 1);
         ObjectSetInteger(0, sz.tpBox, OBJPROP_BGCOLOR, C'40,90,90');
         ObjectSetInteger(0, sz.tpBox, OBJPROP_BACK, true);

         sz.slBox = CreateRect("slb", tL, stopLoss, tR, entryPrice, C'255,120,120', 0, true, 1);
         ObjectSetInteger(0, sz.slBox, OBJPROP_BGCOLOR, C'90,40,40');
         ObjectSetInteger(0, sz.slBox, OBJPROP_BACK, true);

         sz.entryLine = CreateLine("eln", tL, entryPrice, tR, entryPrice, clrSilver, 1, STYLE_DASH);
         sz.slLine    = CreateLine("sln", tL, stopLoss,   tR, stopLoss,   clrRed,    2, STYLE_SOLID);
         sz.tp1Line   = CreateLine("t1l", tL, takeProfit1,tR, takeProfit1,clrAqua,   1, STYLE_DASH);
         sz.tp2Line   = CreateLine("t2l", tL, takeProfit2,tR, takeProfit2,clrAqua,   1, STYLE_DASH);

         if(InpShowLabels)
           {
            sz.entryLbl = CreateText("elb", tR, entryPrice, "  ENTRY " + DoubleToString(entryPrice,_Digits),  clrSilver, 8, ANCHOR_LEFT);
            sz.slLbl    = CreateText("slb_l", tR, stopLoss,   "  SL "    + DoubleToString(stopLoss,_Digits),    clrRed,    8, ANCHOR_LEFT);
            sz.tp1Lbl   = CreateText("t1lb", tR, takeProfit1, "  TP1 "   + DoubleToString(takeProfit1,_Digits), clrAqua,   8, ANCHOR_LEFT);
            sz.tp2Lbl   = CreateText("t2lb", tR, takeProfit2, "  TP2 "   + DoubleToString(takeProfit2,_Digits), clrAqua,   8, ANCHOR_LEFT);
           }
        }

      int n = ArraySize(g_signals);
      ArrayResize(g_signals, n + 1);
      g_signals[n] = sz;

      if(InpAlertsOn) Alert(_Symbol + " OPFX SELL @ " + DoubleToString(entryPrice,_Digits));
     }

   // ── BUY signal ──
   if(buyEnabled && low_pivot && IsPriceInDemand(l))
     {
      datetime sigTime = iTime(_Symbol,_Period, 1);
      double   sigPrice = l;

      string lbl = MakeName("sigBUY");
      ObjectCreate(0, lbl, OBJ_TEXT, 0, sigTime, sigPrice - atr20*0.2);
      ObjectSetString (0, lbl, OBJPROP_TEXT,    "▲ BUY");
      ObjectSetInteger(0, lbl, OBJPROP_COLOR,   clrLime);
      ObjectSetInteger(0, lbl, OBJPROP_FONTSIZE, 11);
      ObjectSetString (0, lbl, OBJPROP_FONT,    "Arial Black");
      ObjectSetInteger(0, lbl, OBJPROP_ANCHOR,  ANCHOR_UPPER);
      ObjectSetInteger(0, lbl, OBJPROP_HIDDEN, true);

      SignalZone sz;
      sz.signalLbl = lbl;
      sz.top = l + halfATR;
      sz.bot = l;
      sz.startTime = sigTime;
      sz.isUpper = false;
      sz.closed  = false;
      sz.tpBox = ""; sz.slBox = "";
      sz.entryLine=""; sz.tp1Line=""; sz.tp2Line=""; sz.slLine="";
      sz.entryLbl=""; sz.tp1Lbl=""; sz.tp2Lbl=""; sz.slLbl="";
      sz.counted = false;

      double entryPrice  = iClose(_Symbol,_Period, 1);
      double stopLoss    = iLow  (_Symbol,_Period, 1);
      double takeProfit1 = entryPrice + atr * InpTPMultiplier1;
      double takeProfit2 = entryPrice + atr * InpTPMultiplier2;

      sz.entry = entryPrice;
      sz.sl    = stopLoss;
      sz.tp1   = takeProfit1;
      sz.tp2   = takeProfit2;

      if(InpShowLevels)
        {
         datetime tL = sigTime;
         datetime tR = sigTime + (datetime)((long)PeriodSeconds(_Period) * InpProjectionBars);

         sz.tpBox = CreateRect("tpb", tL, takeProfit2, tR, entryPrice, C'120,255,255', 0, true, 1);
         ObjectSetInteger(0, sz.tpBox, OBJPROP_BGCOLOR, C'40,90,90');
         ObjectSetInteger(0, sz.tpBox, OBJPROP_BACK, true);

         sz.slBox = CreateRect("slb", tL, entryPrice, tR, stopLoss, C'255,120,120', 0, true, 1);
         ObjectSetInteger(0, sz.slBox, OBJPROP_BGCOLOR, C'90,40,40');
         ObjectSetInteger(0, sz.slBox, OBJPROP_BACK, true);

         sz.entryLine = CreateLine("eln", tL, entryPrice, tR, entryPrice, clrSilver, 1, STYLE_DASH);
         sz.slLine    = CreateLine("sln", tL, stopLoss,   tR, stopLoss,   clrRed,    2, STYLE_SOLID);
         sz.tp1Line   = CreateLine("t1l", tL, takeProfit1,tR, takeProfit1,clrAqua,   1, STYLE_DASH);
         sz.tp2Line   = CreateLine("t2l", tL, takeProfit2,tR, takeProfit2,clrAqua,   1, STYLE_DASH);

         if(InpShowLabels)
           {
            sz.entryLbl = CreateText("elb", tR, entryPrice,  "  ENTRY " + DoubleToString(entryPrice,_Digits),  clrSilver, 8, ANCHOR_LEFT);
            sz.slLbl    = CreateText("slb_l", tR, stopLoss,    "  SL "    + DoubleToString(stopLoss,_Digits),    clrRed,    8, ANCHOR_LEFT);
            sz.tp1Lbl   = CreateText("t1lb", tR, takeProfit1,  "  TP1 "   + DoubleToString(takeProfit1,_Digits), clrAqua,   8, ANCHOR_LEFT);
            sz.tp2Lbl   = CreateText("t2lb", tR, takeProfit2,  "  TP2 "   + DoubleToString(takeProfit2,_Digits), clrAqua,   8, ANCHOR_LEFT);
           }
        }

      int n = ArraySize(g_signals);
      ArrayResize(g_signals, n + 1);
      g_signals[n] = sz;

      if(InpAlertsOn) Alert(_Symbol + " OPFX BUY @ " + DoubleToString(entryPrice,_Digits));
     }
  }

//+------------------------------------------------------------------+
//| Track signals: TP/SL hits → daily stats                          |
//+------------------------------------------------------------------+
void TrackSignals()
  {
   double hi1 = iHigh (_Symbol,_Period, 1);
   double lo1 = iLow  (_Symbol,_Period, 1);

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
        {
         g_signals[i].closed  = true;
         if(!g_signals[i].counted)
           {
            ResetDailyIfNeeded();
            g_totalTrades++;
            g_todayTotal++;
            if(tp_hit) { g_todayTP++; g_totalTP++; }
            if(sl_hit) { g_todaySL++; g_totalSL++; }
            g_signals[i].counted = true;
           }
        }
     }

   // Cleanup: keep last N signal sets visible only
   while(ArraySize(g_signals) > 12)
     RemoveSignalAt(0);
  }

//+------------------------------------------------------------------+
//| DASHBOARD                                                        |
//+------------------------------------------------------------------+
void CreateDashLabel(string id, int x, int y, string txt, color clr, int sz, string font)
  {
   string name = DASH_PREFIX + id;
   if(ObjectFind(0, name) < 0)
      ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_CORNER,        InpDashCorner);
   ObjectSetInteger(0, name, OBJPROP_ANCHOR,        ANCHOR_LEFT_UPPER);
   if(InpDashCorner == CORNER_RIGHT_UPPER || InpDashCorner == CORNER_RIGHT_LOWER)
      ObjectSetInteger(0, name, OBJPROP_ANCHOR, ANCHOR_RIGHT_UPPER);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE,     x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE,     y);
   ObjectSetString (0, name, OBJPROP_TEXT,          txt);
   ObjectSetInteger(0, name, OBJPROP_COLOR,         clr);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE,      sz);
   ObjectSetString (0, name, OBJPROP_FONT,          font);
   ObjectSetInteger(0, name, OBJPROP_BACK,          false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE,    false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN,        true);
  }

void CreateDashRect(string id, int x, int y, int w, int h, color bg, color border)
  {
   string name = DASH_PREFIX + id;
   if(ObjectFind(0, name) < 0)
      ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
   ObjectSetInteger(0, name, OBJPROP_CORNER,         InpDashCorner);
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE,      x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE,      y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE,          w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE,          h);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR,        bg);
   ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE,    BORDER_FLAT);
   ObjectSetInteger(0, name, OBJPROP_BORDER_COLOR,   border);
   ObjectSetInteger(0, name, OBJPROP_BACK,           false);
   ObjectSetInteger(0, name, OBJPROP_SELECTABLE,     false);
   ObjectSetInteger(0, name, OBJPROP_HIDDEN,         true);
   ObjectSetInteger(0, name, OBJPROP_WIDTH,          1);
  }

void BuildDashboard()
  {
   int W = 248;
   int H = 188;
   int x = InpDashOffsetX;
   int y = InpDashOffsetY;

   // Outer card (border + bg)
   CreateDashRect("BG",     x,        y,       W,     H,    InpDashBg, InpDashBorder);
   // Header bar
   CreateDashRect("HDRBG",  x + 4,    y + 4,   W - 8, 30,   C'30,40,60', InpDashBorder);
   // Divider
   CreateDashRect("DIV1",   x + 12,   y + 38,  W - 24, 1,   InpDashBorder, InpDashBorder);

   // Header text
   CreateDashLabel("HDR1",  x + 14,   y + 10,  "OPFX ZONA STATS",       InpDashHeader, InpDashFontSize + 2, InpDashFont);
   CreateDashLabel("HDR2",  x + 14,   y + 26,  "Daily Performance",     C'180,180,180', InpDashFontSize - 1, InpDashFont);

   // Rows
   int rowY = y + 48;
   int rowH = 22;

   // Row 1 - Win Rate (big)
   CreateDashLabel("LBL_WR", x + 14,   rowY,        "Win Rate",  InpDashText,  InpDashFontSize, InpDashFont);
   CreateDashLabel("VAL_WR", x + W-18, rowY - 4,    "0.00%",     InpDashWin,   InpDashFontSize + 4, InpDashFont);

   rowY += rowH + 6;
   CreateDashRect("DIV2",   x + 12,   rowY - 4,    W - 24, 1,   C'60,80,110', C'60,80,110');

   // Row 2 - Today TP
   CreateDashLabel("LBL_TP", x + 14,   rowY + 2,    "Today TP",  InpDashText, InpDashFontSize, InpDashFont);
   CreateDashLabel("VAL_TP", x + W-18, rowY + 2,    "0",         InpDashWin,  InpDashFontSize + 1, InpDashFont);

   rowY += rowH;
   // Row 3 - Today SL
   CreateDashLabel("LBL_SL", x + 14,   rowY + 2,    "Today SL",  InpDashText, InpDashFontSize, InpDashFont);
   CreateDashLabel("VAL_SL", x + W-18, rowY + 2,    "0",         InpDashLoss, InpDashFontSize + 1, InpDashFont);

   rowY += rowH;
   // Row 4 - Total today
   CreateDashLabel("LBL_TT", x + 14,   rowY + 2,    "Today Trades",   InpDashText,   InpDashFontSize, InpDashFont);
   CreateDashLabel("VAL_TT", x + W-18, rowY + 2,    "0",              InpDashAccent, InpDashFontSize + 1, InpDashFont);

   rowY += rowH + 4;
   CreateDashRect("DIV3",   x + 12,   rowY - 2,    W - 24, 1,   C'60,80,110', C'60,80,110');

   // Footer - date + brand
   CreateDashLabel("FTR1",  x + 14,   rowY + 4,    "Date: --",          C'180,180,180', InpDashFontSize - 1, InpDashFont);
   CreateDashLabel("FTR2",  x + W-18, rowY + 4,    "@OnlyProfit_Fx V2", InpDashAccent,  InpDashFontSize - 1, InpDashFont);
  }

void UpdateDashboard()
  {
   if(!InpShowDashboard) return;

   ResetDailyIfNeeded();

   double wr = (g_todayTotal > 0) ? (100.0 * g_todayTP / g_todayTotal) : 0.0;
   color  wrCol = (wr >= 50.0) ? InpDashWin : InpDashLoss;
   if(g_todayTotal == 0) wrCol = InpDashAccent;

   string wrStr = StringFormat("%.2f%%", wr);

   ObjectSetString (0, DASH_PREFIX + "VAL_WR", OBJPROP_TEXT,  wrStr);
   ObjectSetInteger(0, DASH_PREFIX + "VAL_WR", OBJPROP_COLOR, wrCol);

   ObjectSetString (0, DASH_PREFIX + "VAL_TP", OBJPROP_TEXT,  IntegerToString(g_todayTP));
   ObjectSetString (0, DASH_PREFIX + "VAL_SL", OBJPROP_TEXT,  IntegerToString(g_todaySL));
   ObjectSetString (0, DASH_PREFIX + "VAL_TT", OBJPROP_TEXT,  IntegerToString(g_todayTotal));

   MqlDateTime mt; TimeToStruct(g_currentDay, mt);
   string dateStr = StringFormat("Date: %04d-%02d-%02d", mt.year, mt.mon, mt.day);
   ObjectSetString(0, DASH_PREFIX + "FTR1", OBJPROP_TEXT, dateStr);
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

   // Clear buffers for new bar end
   if(prev_calculated == 0)
     {
      ArrayInitialize(TrailBuyBuf,  EMPTY_VALUE);
      ArrayInitialize(TrailSellBuf, EMPTY_VALUE);
     }

   // Detect new bar (process zone / signal logic only on new closed bar)
   datetime tNew = iTime(_Symbol, _Period, 0);
   bool isNewBar = (tNew != g_lastBarTime);

   if(isNewBar)
     {
      g_lastBarTime = tNew;

      // Trails (compute using closed bar)
      ComputeTrails(rates_total, close);

      // Track signals (TP/SL hits) using newly closed bar
      TrackSignals();

      // Update zones (retest, invalidate, lookback)
      UpdateZones();

      // New supply/demand pivots at shift = swing
      ProcessNewSupplyDemandZones();

      // Generate BUY/SELL signals at shift=1 confirmation
      GenerateSignals();
     }

   // Always refresh dashboard so winrate is live
   UpdateDashboard();

   ChartRedraw(0);
   return rates_total;
  }
//+------------------------------------------------------------------+
