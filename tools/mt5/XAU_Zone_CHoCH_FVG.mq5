//+------------------------------------------------------------------+
//| XAU_Zone_CHoCH_FVG.mq5                                           |
//| Study indicator: HTF Supply/Demand -> CHoCH -> FVG retest (auto TF)|
//| Signals and simulated statistics only. This file contains NO     |
//| trading functions (no OrderSend / CTrade / position changes).    |
//| Not proven profitable.                                           |
//+------------------------------------------------------------------+
#property version     "1.00"
#property description "Study only: signals + simulated stats, no trading functions. Not proven profitable."
#property indicator_chart_window
#property indicator_buffers 0
#property indicator_plots   0

input double InpCapital     = 1000;  // Simulated capital (USD account)
input double InpRiskPct     = 1.0;   // Risk % per trade (max 5)
input double InpRR          = 2.0;   // TP = RR x SL distance
input double InpDailyCapPct = 3.0;   // Daily loss cap (% of day-start equity)
input double InpContract    = 0;     // Contract size (0 = broker value)
input double InpLotStep     = 0;     // Lot step (0 = broker value)
input double InpMinLot      = 0;     // Min lot (0 = broker value)
input double InpMaxLot      = 50;    // Max lot
input double InpSpread      = 0.25;  // Spread in price (fixed, USD)
input double InpCommLot     = 7.0;   // Commission per lot round trip (USD)
input double InpSlExtra     = 0.10;  // SL buffer = spread + this
input int    InpMinImp      = 2;     // H1: min consecutive impulse candles
input double InpBodyPct     = 0.5;   // H1: body >= this fraction of range
input double InpAtrMult     = 1.5;   // H1: total body >= ATR(14) x this
input int    InpMaxAgeH1    = 120;   // Max zone age (H1 bars)
input int    InpMaxZones    = 3;     // Zones kept per side (1-10)
input int    InpPivH4       = 3;     // H4 swing pivot left/right
input int    InpPivM5       = 3;     // M5 swing pivot left/right
input int    InpChochWait   = 36;    // Max M5 bars touch -> CHoCH
input int    InpRetestWait  = 24;    // Max M5 bars CHoCH -> FVG retest
input int    InpMaxBars     = 20000; // M5 bars to simulate
input bool   InpAlertPopup  = true;  // Popup alert on new signal
input bool   InpAlertPush   = false; // Push notification on new signal

#define PFX "XZC_"
#define MAXZ 10

struct Zone
  {
   double            top;
   double            bot;
   int               born;
   string            obj;
  };

Zone     g_dem[MAXZ], g_sup[MAXZ], g_zn;
int      g_nDem, g_nSup, g_maxZones, g_obj, g_next;
double   g_contract, g_step, g_min, g_risk;
datetime g_curT;
ENUM_TIMEFRAMES g_zTF, g_tTF;
// H1
datetime g_h1Last;
int      g_h1Count, g_atrN, g_nU, g_nD;
double   g_atr, g_atrSum, g_prevC, g_sU, g_sD;
bool     g_doneU, g_doneD;
// H4
datetime g_h4Last;
double   g_sh4, g_sl4;
int      g_trend;
// M5 setup
double   g_lastSH, g_lastSL, g_chochLvl, g_fvgTop, g_fvgBot;
int      g_st, g_dir, g_touchBar, g_stBar, g_fvgBar;
// Simulation
bool     g_pend, g_inPos, g_capHit, g_capNoted;
int      g_pendDir, g_posDir, g_wins, g_losses, g_day;
double   g_pendSL, g_pendTP, g_pendLot, g_posEntry, g_posSL, g_posTP, g_posLot;
double   g_eq, g_net, g_gp, g_gl, g_peak, g_maxDD, g_maxDDPct, g_dayEq, g_dayNet;
datetime g_simFrom;

//+------------------------------------------------------------------+
string TfName(ENUM_TIMEFRAMES tf) { return StringSubstr(EnumToString(tf), 7); }

int OnInit()
  {
   // zone / trend TF follow chart TF: M1 -> M15/H1, M5 -> H1/H4, M15-M30 -> H4/D1, H1-H4 -> D1/W1, D1 -> W1/MN1
   int cs = PeriodSeconds();
   g_zTF = cs <= 60 ? PERIOD_M15 : cs <= 300 ? PERIOD_H1 : cs <= 1800 ? PERIOD_H4 : cs <= 14400 ? PERIOD_D1 : cs <= 86400 ? PERIOD_W1 : PERIOD_MN1;
   g_tTF = cs <= 60 ? PERIOD_H1  : cs <= 300 ? PERIOD_H4 : cs <= 1800 ? PERIOD_D1 : cs <= 14400 ? PERIOD_W1 : PERIOD_MN1;
   g_maxZones = MathMax(1, MathMin(MAXZ, InpMaxZones));
   g_risk     = MathMax(0.0, MathMin(5.0, InpRiskPct));
   return(INIT_SUCCEEDED);
  }

void OnDeinit(const int reason)
  {
   ObjectsDeleteAll(0, PFX);
   Comment("");
  }

//+------------------------------------------------------------------+
void ResetAll()
  {
   ObjectsDeleteAll(0, PFX);
   g_nDem = 0; g_nSup = 0; g_obj = 0;
   g_contract = InpContract > 0 ? InpContract : SymbolInfoDouble(_Symbol, SYMBOL_TRADE_CONTRACT_SIZE);
   g_step     = InpLotStep  > 0 ? InpLotStep  : SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   g_min      = InpMinLot   > 0 ? InpMinLot   : SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN);
   if(g_contract <= 0) g_contract = 100;
   if(g_step <= 0)     g_step = 0.01;
   if(g_min <= 0)      g_min = 0.01;
   g_h1Last = 0; g_h1Count = 0; g_atrN = 0; g_nU = 0; g_nD = 0;
   g_atr = 0; g_atrSum = 0; g_prevC = 0; g_sU = 0; g_sD = 0;
   g_doneU = false; g_doneD = false;
   g_h4Last = 0; g_sh4 = 0; g_sl4 = 0; g_trend = 0;
   g_lastSH = 0; g_lastSL = 0; g_chochLvl = 0; g_fvgTop = 0; g_fvgBot = 0;
   g_st = 0; g_dir = 0; g_touchBar = 0; g_stBar = 0; g_fvgBar = 0;
   g_pend = false; g_inPos = false; g_capHit = false; g_capNoted = false;
   g_wins = 0; g_losses = 0; g_day = -1;
   g_eq = InpCapital; g_net = 0; g_gp = 0; g_gl = 0; g_peak = InpCapital;
   g_maxDD = 0; g_maxDDPct = 0; g_dayEq = InpCapital; g_dayNet = 0;
  }

//+------------------------------------------------------------------+
//| Drawing                                                          |
//+------------------------------------------------------------------+
string NewName(string kind) { return PFX + kind + IntegerToString(g_obj++); }

string DrawRect(datetime t1, double p1, datetime t2, double p2, color c)
  {
   string n = NewName("z");
   ObjectCreate(0, n, OBJ_RECTANGLE, 0, t1, p1, t2, p2);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_FILL, true);
   ObjectSetInteger(0, n, OBJPROP_BACK, true);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
   return n;
  }

void DrawText(datetime t, double p, string txt, color c, bool below, string tip)
  {
   string n = NewName("t");
   ObjectCreate(0, n, OBJ_TEXT, 0, t, p);
   ObjectSetString(0, n, OBJPROP_TEXT, txt);
   ObjectSetString(0, n, OBJPROP_TOOLTIP, tip == "" ? txt : tip);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_FONTSIZE, 8);
   ObjectSetInteger(0, n, OBJPROP_ANCHOR, below ? ANCHOR_UPPER : ANCHOR_LOWER);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
  }

void DrawLine(datetime t1, datetime t2, double p, color c, int style)
  {
   string n = NewName("l");
   ObjectCreate(0, n, OBJ_TREND, 0, t1, p, t2, p);
   ObjectSetInteger(0, n, OBJPROP_COLOR, c);
   ObjectSetInteger(0, n, OBJPROP_STYLE, style);
   ObjectSetInteger(0, n, OBJPROP_RAY_RIGHT, false);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
  }

void DrawArrow(datetime t, double p, bool buy)
  {
   string n = NewName("a");
   ObjectCreate(0, n, buy ? OBJ_ARROW_BUY : OBJ_ARROW_SELL, 0, t, p);
   ObjectSetInteger(0, n, OBJPROP_SELECTABLE, false);
  }

//+------------------------------------------------------------------+
//| Zones                                                            |
//+------------------------------------------------------------------+
void RetireZone(Zone &z)
  {
   ObjectMove(0, z.obj, 1, g_curT, z.bot);
   ObjectSetInteger(0, z.obj, OBJPROP_COLOR, clrDimGray);
  }

void RemoveAt(Zone &zs[], int &n, int idx)
  {
   for(int j = idx; j < n - 1; j++) zs[j] = zs[j + 1];
   n--;
  }

void AddZone(Zone &zs[], int &n, double top, double bot, datetime t0, bool isDem)
  {
   if(n >= g_maxZones)
     {
      RetireZone(zs[n - 1]);
      n--;
     }
   for(int j = n; j > 0; j--) zs[j] = zs[j - 1];
   zs[0].top  = top;
   zs[0].bot  = bot;
   zs[0].born = g_h1Count;
   zs[0].obj  = DrawRect(t0, top, g_curT, bot, isDem ? clrTeal : clrFireBrick);
   n++;
  }

void CleanZones(Zone &zs[], int &n, bool isDem, bool h1Closed, double h1c)
  {
   for(int j = n - 1; j >= 0; j--)
     {
      bool broken = h1Closed && (isDem ? h1c < zs[j].bot : h1c > zs[j].top);
      if(broken || g_h1Count - zs[j].born > InpMaxAgeH1)
        {
         RetireZone(zs[j]);
         RemoveAt(zs, n, j);
        }
     }
  }

//+------------------------------------------------------------------+
//| H1: zones from closed bars only                                  |
//+------------------------------------------------------------------+
void ProcessH1(int k, bool allowAdd)
  {
   double o = iOpen(_Symbol, g_zTF, k), h = iHigh(_Symbol, g_zTF, k);
   double l = iLow(_Symbol, g_zTF, k),  c = iClose(_Symbol, g_zTF, k);
   double tr = g_prevC > 0 ? MathMax(h - l, MathMax(MathAbs(h - g_prevC), MathAbs(l - g_prevC))) : h - l;
   g_prevC = c;
   if(g_atrN < 14)
     {
      g_atrSum += tr;
      g_atrN++;
      if(g_atrN == 14) g_atr = g_atrSum / 14.0;
     }
   else
      g_atr = (g_atr * 13.0 + tr) / 14.0;

   double rng = h - l, body = MathAbs(c - o);
   bool strong = rng > 0 && body >= InpBodyPct * rng;
   bool bull = strong && c > o, bear = strong && c < o;
   if(bull) { g_nU++; g_sU += body; }
   else     { g_nU = 0; g_sU = 0; g_doneU = false; }
   if(bear) { g_nD++; g_sD += body; }
   else     { g_nD = 0; g_sD = 0; g_doneD = false; }

   g_h1Count++;
   bool atrOk = g_atrN >= 14;
   if(bull && atrOk && g_nU >= InpMinImp && g_sU >= InpAtrMult * g_atr && !g_doneU)
     {
      g_doneU = true;
      int b = k + g_nU;
      if(allowAdd) AddZone(g_dem, g_nDem, iHigh(_Symbol, g_zTF, b), iLow(_Symbol, g_zTF, b), iTime(_Symbol, g_zTF, b), true);
     }
   if(bear && atrOk && g_nD >= InpMinImp && g_sD >= InpAtrMult * g_atr && !g_doneD)
     {
      g_doneD = true;
      int b = k + g_nD;
      if(allowAdd) AddZone(g_sup, g_nSup, iHigh(_Symbol, g_zTF, b), iLow(_Symbol, g_zTF, b), iTime(_Symbol, g_zTF, b), false);
     }
   if(allowAdd)
     {
      CleanZones(g_dem, g_nDem, true, true, c);
      CleanZones(g_sup, g_nSup, false, true, c);
     }
   g_h1Last = iTime(_Symbol, g_zTF, k);
  }

// Process every H1 bar that closed before the H1 bar containing t (same as Pine x[1] + lookahead_on)
bool SyncH1(datetime t)
  {
   int s = iBarShift(_Symbol, g_zTF, t, false);
   int bars = iBars(_Symbol, g_zTF);
   if(s < 0 || bars < 50) return false;
   s++;
   if(s >= bars) return true;
   bool first = g_h1Last == 0;
   int k = first ? MathMin(bars - 2, s + 300) : iBarShift(_Symbol, g_zTF, g_h1Last, false) - 1;
   for(; k >= s; k--) ProcessH1(k, !first);
   return true;
  }

//+------------------------------------------------------------------+
//| H4: trend from last BOS, closed bars only                        |
//+------------------------------------------------------------------+
bool IsPivH4(int p, int L, bool high)
  {
   double v = high ? iHigh(_Symbol, g_tTF, p) : iLow(_Symbol, g_tTF, p);
   for(int j = 1; j <= L; j++)
     {
      double a = high ? iHigh(_Symbol, g_tTF, p + j) : iLow(_Symbol, g_tTF, p + j);
      double b = high ? iHigh(_Symbol, g_tTF, p - j) : iLow(_Symbol, g_tTF, p - j);
      if(high  && (a >= v || b >= v)) return false;
      if(!high && (a <= v || b <= v)) return false;
     }
   return true;
  }

void ProcessH4(int k, int bars)
  {
   int L = InpPivH4, p = k + L;
   if(p + L <= bars - 1)
     {
      if(IsPivH4(p, L, true))  g_sh4 = iHigh(_Symbol, g_tTF, p);
      if(IsPivH4(p, L, false)) g_sl4 = iLow(_Symbol, g_tTF, p);
     }
   double c = iClose(_Symbol, g_tTF, k);
   if(g_sh4 > 0 && c > g_sh4)      g_trend = 1;
   else if(g_sl4 > 0 && c < g_sl4) g_trend = -1;
   g_h4Last = iTime(_Symbol, g_tTF, k);
  }

bool SyncH4(datetime t)
  {
   int s = iBarShift(_Symbol, g_tTF, t, false);
   int bars = iBars(_Symbol, g_tTF);
   if(s < 0 || bars < 2 * InpPivH4 + 10) return false;
   s++;
   if(s >= bars) return true;
   int k = g_h4Last == 0 ? MathMin(bars - 1 - 2 * InpPivH4, s + 300) : iBarShift(_Symbol, g_tTF, g_h4Last, false) - 1;
   for(; k >= s; k--) ProcessH4(k, bars);
   return true;
  }

//+------------------------------------------------------------------+
//| Simulation helpers                                               |
//+------------------------------------------------------------------+
double OpenPnl(double px)
  {
   return g_inPos ? g_posDir * (px - g_posEntry) * g_posLot * g_contract : 0.0;
  }

void CloseSim(double px, datetime t)
  {
   double pnl = g_posDir * (px - g_posEntry) * g_posLot * g_contract - (InpSpread * g_contract + InpCommLot) * g_posLot;
   g_eq += pnl;
   g_net += pnl;
   if(pnl > 0)      { g_wins++;   g_gp += pnl; }
   else if(pnl < 0) { g_losses++; g_gl -= pnl; }
   if(g_eq > g_peak) g_peak = g_eq;
   double dd = g_peak - g_eq;
   if(dd > g_maxDD) g_maxDD = dd;
   if(g_peak > 0 && dd / g_peak * 100.0 > g_maxDDPct) g_maxDDPct = dd / g_peak * 100.0;
   DrawText(t, px, (pnl >= 0 ? "TP +" : "SL ") + DoubleToString(pnl, 2) + "$", pnl >= 0 ? clrLimeGreen : clrTomato, g_posDir == -1, "");
   g_inPos = false;
  }

string Fmt(double v) { return DoubleToString(v, _Digits); }

bool IsPivM5(const double &a[], int p, int L, bool high)
  {
   for(int j = 1; j <= L; j++)
     {
      if(high  && (a[p - j] >= a[p] || a[p + j] >= a[p])) return false;
      if(!high && (a[p - j] <= a[p] || a[p + j] <= a[p])) return false;
     }
   return true;
  }

//+------------------------------------------------------------------+
//| One closed M5 bar (index i, oldest = 0)                          |
//+------------------------------------------------------------------+
bool ProcessBar(int i, const datetime &time[], const double &open[], const double &high[],
                const double &low[], const double &close[], bool live)
  {
   datetime t = time[i];
   g_curT = t;

   // 1) simulated fills: entry at this bar's open, then SL/TP (same bar both -> SL)
   if(g_pend)
     {
      g_inPos = true; g_pend = false;
      g_posDir = g_pendDir; g_posEntry = open[i];
      g_posSL = g_pendSL; g_posTP = g_pendTP; g_posLot = g_pendLot;
     }
   if(g_inPos)
     {
      bool slHit = g_posDir == 1 ? low[i] <= g_posSL : high[i] >= g_posSL;
      bool tpHit = g_posDir == 1 ? high[i] >= g_posTP : low[i] <= g_posTP;
      if(slHit)      CloseSim(g_posDir == 1 ? MathMin(open[i], g_posSL) : MathMax(open[i], g_posSL), t);
      else if(tpHit) CloseSim(g_posDir == 1 ? MathMax(open[i], g_posTP) : MathMin(open[i], g_posTP), t);
     }

   // 2) daily loss cap (server day = broker D1)
   int day = (int)(t / 86400);
   if(day != g_day)
     {
      g_day = day;
      g_dayEq = g_eq + OpenPnl(close[i]);
      g_dayNet = g_net;
      g_capNoted = false;
     }
   g_capHit = g_net - g_dayNet <= -InpDailyCapPct / 100.0 * g_dayEq;
   if(g_capHit && !g_capNoted)
     {
      g_capNoted = true;
      DrawText(t, high[i], "Daily cap hit", clrOrange, false, "Daily loss cap reached: no new signals until next server day");
     }

   // 3) higher timeframes (closed bars only)
   if(!SyncH1(t) || !SyncH4(t)) return false;

   // 4) M5 swings and FVG
   int L = InpPivM5;
   if(i >= 2 * L)
     {
      int p = i - L;
      if(IsPivM5(high, p, L, true)) g_lastSH = high[p];
      if(IsPivM5(low, p, L, false)) g_lastSL = low[p];
     }
   bool bullFvg = i >= 2 && low[i] > high[i - 2];
   bool bearFvg = i >= 2 && high[i] < low[i - 2];

   // 5) setup: touch zone -> CHoCH -> FVG retest
   bool canTrade = !g_inPos && !g_pend && !g_capHit;
   bool signal = false;
   if(g_st > 0 && g_trend != g_dir) g_st = 0;

   if(g_st == 2)
     {
      bool zoneFail = g_dir == 1 ? close[i] < g_zn.bot : close[i] > g_zn.top;
      if(zoneFail || i - g_stBar > InpRetestWait) g_st = 0;
      else if(g_fvgTop > 0 && i > g_fvgBar)
        {
         bool fvgFail = g_dir == 1 ? close[i] < g_fvgBot : close[i] > g_fvgTop;
         bool hit = g_dir == 1 ? (low[i] <= g_fvgTop && close[i] >= g_fvgBot) : (high[i] >= g_fvgBot && close[i] <= g_fvgTop);
         if(fvgFail)  g_st = 0;
         else if(hit) signal = true;
        }
     }
   else if(g_st == 1)
     {
      bool zoneFail = g_dir == 1 ? close[i] < g_zn.bot : close[i] > g_zn.top;
      double ref = g_dir == 1 ? g_lastSH : g_lastSL;
      if(zoneFail || i - g_stBar > InpChochWait) g_st = 0;
      else if(ref > 0 && (g_dir == 1 ? close[i] > ref : close[i] < ref))
        {
         g_st = 2;
         g_chochLvl = ref;
         g_stBar = i;
         DrawText(t, ref, "CHoCH", clrSilver, g_dir == 1, "");
        }
     }
   else if(canTrade && (g_trend == 1 || g_trend == -1))
     {
      bool dem = g_trend == 1;
      int n = dem ? g_nDem : g_nSup;
      for(int j = 0; j < n; j++)
        {
         Zone z;
         if(dem) z = g_dem[j];
         else    z = g_sup[j];
         if(low[i] <= z.top && high[i] >= z.bot)
           {
            g_st = 1; g_dir = g_trend; g_zn = z;
            g_touchBar = i; g_stBar = i;
            g_fvgTop = 0; g_fvgBot = 0; g_fvgBar = 0;
            RetireZone(z);
            if(dem) RemoveAt(g_dem, g_nDem, j);
            else    RemoveAt(g_sup, g_nSup, j);
            break;
           }
        }
     }

   if(g_st >= 1 && !signal && i > g_touchBar)
     {
      if(g_dir == 1 && bullFvg)        { g_fvgTop = low[i];     g_fvgBot = high[i - 2]; g_fvgBar = i; }
      else if(g_dir == -1 && bearFvg)  { g_fvgTop = low[i - 2]; g_fvgBot = high[i];     g_fvgBar = i; }
     }

   // 6) signal (bar i is closed; simulated entry at next bar open)
   if(signal)
     {
      g_st = 0;
      bool buy = g_dir == 1;
      double entry = close[i];
      double sl = buy ? g_zn.bot - InpSpread - InpSlExtra : g_zn.top + InpSpread + InpSlExtra;
      double risk = MathAbs(entry - sl);
      double tp = entry + g_dir * InpRR * risk;
      double lossPerLot = (risk + InpSpread) * g_contract + InpCommLot;
      double lot = MathMin(MathFloor(g_eq * g_risk / 100.0 / lossPerLot / g_step + 1e-9) * g_step, InpMaxLot);
      string id = buy ? "BUY" : "SELL";
      bool skip = !canTrade || lot < g_min - 1e-9;
      if(!skip)
        {
         g_pend = true; g_pendDir = g_dir; g_pendSL = sl; g_pendTP = tp; g_pendLot = lot;
        }
      string why = StringFormat("%s %s %s | %s %s | %s " + TfName(g_zTF) + " %s-%s | CHoCH %s | FVG retest %s-%s | entry~%s SL %s TP %s RR %.1f | ",
                                id, _Symbol, TfName((ENUM_TIMEFRAMES)Period()), TfName(g_tTF), buy ? "up" : "down", buy ? "Demand" : "Supply", Fmt(g_zn.bot), Fmt(g_zn.top),
                                Fmt(g_chochLvl), Fmt(g_fvgBot), Fmt(g_fvgTop), Fmt(entry), Fmt(sl), Fmt(tp), InpRR) +
                   (skip ? "not simulated: " + (canTrade ? "lot < min" : "daily cap / open trade")
                         : StringFormat("lot %.2f risk ~$%.2f target ~$%.2f", lot, lot * lossPerLot, lot * ((InpRR * risk - InpSpread) * g_contract - InpCommLot)));
      datetime t2 = t + 24 * PeriodSeconds();
      DrawArrow(t, entry, buy);
      DrawText(t, buy ? low[i] : high[i], skip ? StringFormat("%s (skip) SL %s TP %s", id, Fmt(sl), Fmt(tp))
                                               : StringFormat("%s %.2f SL %s TP %s", id, lot, Fmt(sl), Fmt(tp)), buy ? clrDeepSkyBlue : clrTomato, buy, why);
      DrawLine(t, t2, entry, clrDodgerBlue, STYLE_SOLID);
      DrawLine(t, t2, sl, clrRed, STYLE_DASH);
      DrawLine(t, t2, tp, clrLimeGreen, STYLE_DASH);
      if(live)
        {
         if(InpAlertPopup) Alert(why);
         if(InpAlertPush)  SendNotification(StringSubstr(why, 0, 255));
        }
     }
   return true;
  }

//+------------------------------------------------------------------+
void ShowStats()
  {
   int n = g_wins + g_losses;
   string s = "XAU Zone -> CHoCH -> FVG  (study: signals + simulation, no trading)\n";
   s += StringFormat("%s trend: %s | zones %s | setup: %s\n", TfName(g_tTF), g_trend == 1 ? "up" : g_trend == -1 ? "down" : "unclear",
                     TfName(g_zTF), g_st == 0 ? "idle" : g_st == 1 ? "touched zone, wait CHoCH" : "wait FVG retest");
   s += StringFormat("Simulated from %s | capital %.2f -> equity %.2f\n", TimeToString(g_simFrom, TIME_DATE), InpCapital, g_eq);
   s += StringFormat("Trades %d | Win rate %s | Profit factor %s\n", n,
                     n > 0 ? DoubleToString(100.0 * g_wins / n, 1) + "%" : "-",
                     g_gl > 0 ? DoubleToString(g_gp / g_gl, 2) : "-");
   s += StringFormat("Max drawdown %.2f (%.1f%%, closed trades) | Net %.2f\n", g_maxDD, g_maxDDPct, g_net);
   s += StringFormat("Wins %d / +%.2f / avg +%s\n", g_wins, g_gp, g_wins > 0 ? DoubleToString(g_gp / g_wins, 2) : "-");
   s += StringFormat("Losses %d / -%.2f / avg -%s\n", g_losses, g_gl, g_losses > 0 ? DoubleToString(g_gl / g_losses, 2) : "-");
   s += StringFormat("Today (closed) %.2f%s\n", g_net - g_dayNet, g_capHit ? " | STOPPED: daily cap" : "");
   s += "Same-bar SL+TP counted as SL. Not proven profitable.";
   Comment(s);
  }

//+------------------------------------------------------------------+
int OnCalculate(const int rates_total, const int prev_calculated,
                const datetime &time[], const double &open[], const double &high[],
                const double &low[], const double &close[], const long &tick_volume[],
                const long &volume[], const int &spread[])
  {
   ArraySetAsSeries(time, false);
   ArraySetAsSeries(open, false);
   ArraySetAsSeries(high, false);
   ArraySetAsSeries(low, false);
   ArraySetAsSeries(close, false);
   if(rates_total < 100) return(0);

   if(prev_calculated == 0)
     {
      ResetAll();
      g_next = MathMax(2 * InpPivM5 + 2, rates_total - 1 - InpMaxBars);
      g_simFrom = time[g_next];
     }
   int last = rates_total - 2;
   for(int i = g_next; i <= last; i++)
      if(!ProcessBar(i, time, open, high, low, close, prev_calculated > 0 && i == last))
         return(0);
   g_next = last + 1;

   for(int j = 0; j < g_nDem; j++) ObjectMove(0, g_dem[j].obj, 1, time[rates_total - 1], g_dem[j].bot);
   for(int j = 0; j < g_nSup; j++) ObjectMove(0, g_sup[j].obj, 1, time[rates_total - 1], g_sup[j].bot);
   ShowStats();
   return(rates_total);
  }
//+------------------------------------------------------------------+
