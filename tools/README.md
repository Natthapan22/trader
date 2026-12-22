# tools — ตัวช่วยดูจุดเข้าออก XAUUSD (เพื่อการศึกษา)

> **ยังไม่พิสูจน์ว่าทำกำไรได้** ผลย้อนหลังหรือผลจำลองไม่ได้บอกผลในอนาคต ไม่ใช่คำแนะนำการลงทุน
> เครื่องมือทั้ง 3 ตัว **บอกสัญญาณอย่างเดียว** ไม่มีคำสั่งเปิด แก้ หรือปิดออเดอร์จริง
> (TradingView ใช้ `strategy()` ซึ่งเป็น backtest ในเครื่องมือของ TradingView เอง ไม่ได้ต่อกับบัญชีโบรก · MT4/MT5 เป็น indicator ไม่มี `OrderSend` / `CTrade`)

เทคนิคเดียวในเวอร์ชันนี้มาจากโน้ตคลิป [09](../youtube/09-supply-shift-retest-30-to-1000-DYG98EAL8-E.md) "แตะโซน → Shift → Retest → เข้า" ประกอบกับ [03](../youtube/03-market-structure-choch-iMosbcfgfQ4.md), [04](../youtube/04-liquidity-fakeout-order-block-O_vRkdyjs2s.md), [05](../youtube/05-btc-55-order-block-YnAQaYKMEyM.md), [14](../youtube/14-live-fib-zones-crt-iP2dIkjWIZA.md) และ EP6–EP7 ใน [facebook-group](../facebook-group/m1-numberone.md)
ส่วนการบริหารความเสี่ยง (SL, lot, เพดานขาดทุน) **ผู้จดกำหนดเอง** เพราะคลิปไม่ได้กำหนด
ข้อควรรู้: ในไลฟ์ 14 ผู้สอนบอกเองว่าเทคนิคแนว SMC เข้ากับคู่เงินมากกว่าทอง

## ไฟล์
| เวอร์ชัน | ไฟล์ | ใช้เป็น |
|---|---|---|
| TradingView | [tradingview/xauusd_zone_choch_fvg.pine](tradingview/xauusd_zone_choch_fvg.pine) | `strategy()` สำหรับ backtest + alert |
| MT5 | [mt5/XAU_Zone_CHoCH_FVG.mq5](mt5/XAU_Zone_CHoCH_FVG.mq5) | Indicator: สัญญาณ + สถิติจำลอง |
| MT4 | [mt4/XAU_Zone_CHoCH_FVG.mq4](mt4/XAU_Zone_CHoCH_FVG.mq4) | Indicator: สัญญาณ + สถิติจำลอง |

## วิธีติดตั้ง
**TradingView**
1. เปิดกราฟ XAUUSD **M5** (เช่น OANDA:XAUUSD)
2. เปิด Pine Editor → วางโค้ดทั้งไฟล์ → Save → Add to chart
3. แท็บ Properties: ตั้ง Initial capital และ **Commission** ให้ตรงกับ input (ดูหัวข้อต้นทุน)
4. แจ้งเตือน: Create Alert → Condition เลือก strategy นี้ → "alert() function calls only"

**MT5**
1. File → Open Data Folder → `MQL5/Indicators/` → วาง `XAU_Zone_CHoCH_FVG.mq5`
2. เปิดไฟล์ใน MetaEditor → Compile (F7)
3. ลาก indicator ลงกราฟ XAUUSD **M5** · เปิด Tools → Options → Charts → Max bars ให้มากพอ และเปิดกราฟ H1/H4 ครั้งหนึ่งเพื่อโหลดประวัติ
4. แจ้งเตือนมือถือ: ใส่ MetaQuotes ID ใน Options → Notifications แล้วเปิด input `InpAlertPush`

**MT4**
1. File → Open Data Folder → `MQL4/Indicators/` → วาง `XAU_Zone_CHoCH_FVG.mq4`
2. Compile ใน MetaEditor แล้วลากลงกราฟ XAUUSD **M5** (ขั้นตอนอื่นเหมือน MT5)

**Auto TF (ทั้ง 3 เวอร์ชัน):** ใช้ได้ทุก TF — กฎด้านล่างเขียนตาม M5 แต่ TF โซน/เทรนด์เปลี่ยนตามกราฟอัตโนมัติ

| TF กราฟ | M1 | M5 | M15–M30 | H1–H4 | D1 | W1+ |
|---|---|---|---|---|---|---|
| โซน / เทรนด์ | M15 / H1 | H1 / H4 | H4 / D1 | D1 / W1 | W1 / MN1 | MN1 / MN1 (Pine 12M) |

ข้อความบนกราฟของ MT4/MT5 เป็นภาษาอังกฤษ เพราะ MetaEditor บางรุ่นอ่านไฟล์ภาษาไทยแล้วตัวอักษรเพี้ยน

## กฎที่ใช้ (เหมือนกันทั้ง 3 เวอร์ชัน) — ตัวอย่างฝั่ง BUY, SELL กลับด้าน
**1. เทรนด์ H4 (จาก BOS ล่าสุด)**
- Swing high/low = pivot ซ้าย 3 ขวา 3 แท่ง ต้องสูง/ต่ำกว่าทุกแท่งแบบเข้ม (เท่ากันไม่นับ) ใช้ได้หลังแท่งขวาปิดครบ
- แท่ง H4 ปิดเหนือ swing high ล่าสุด = ขาขึ้น · ปิดใต้ swing low ล่าสุด = ขาลง · ยังไม่มี = ไม่เทรด
- BUY เฉพาะขาขึ้น SELL เฉพาะขาลง

**2. โซน H1**
- แรงพุ่ง = แท่ง H1 สีเดียวกันติดกัน ≥ 2 แท่ง, เนื้อแต่ละแท่ง ≥ 50% ของช่วงแท่ง, เนื้อรวม ≥ 1.5 × ATR(14) (Wilder)
- Demand = แท่งก่อนแรงพุ่งขึ้น · Supply = แท่งก่อนแรงพุ่งลง · ขอบโซน = high–low ของแท่งนั้นทั้งแท่ง (รวมไส้)
- โซนหมดอายุเมื่อ: แท่ง H1 ปิดทะลุขอบฝั่งไกล · อายุเกิน 120 แท่ง H1 · ถูกแตะแล้ว 1 ครั้ง (โซนละ 1 setup) · เก็บล่าสุดฝั่งละ 3 โซน

**3. จุดเข้า M5**
1. **แตะโซน:** แท่ง M5 ซ้อนทับโซน Demand ขณะ H4 ขาขึ้น และไม่มีไม้ค้าง/ไม่ติดเพดานวัน
2. **CHoCH:** ภายใน 36 แท่ง มีแท่ง **ปิด** เหนือ swing high ล่าสุดของ M5 ที่ยืนยันแล้ว (pivot 3/3)
3. **Retest FVG:** FVG ขาขึ้น = `low[0] > high[2]` ที่เกิดหลังแตะโซน (ใช้อันล่าสุด) · ภายใน 24 แท่งหลัง CHoCH มีแท่งที่ low ลงมาแตะขอบบน FVG และปิดไม่ต่ำกว่าขอบล่าง FVG → **สัญญาณ BUY ตอนแท่งปิด**
4. เข้าที่ราคาเปิดของแท่งถัดไป
5. ยกเลิกเมื่อ: ปิดใต้ขอบล่างโซน · ปิดใต้ FVG · หมดเวลา · เทรนด์ H4 เปลี่ยน

**4. SL / TP / Lot**
- SL = ขอบล่างโซน − (spread + 0.10 USD) · SELL: ขอบบนโซน + (spread + 0.10)
- TP = ราคาเข้า ± RR × ระยะ SL (RR เริ่มต้น 2)
- Lot = ทุน × Risk% ÷ ((ระยะ SL + spread) × contract size + ค่าคอมต่อ lot) ปัดลงตาม lot step · ถ้าต่ำกว่า lot ขั้นต่ำ **เข้าที่ lot ขั้นต่ำ** (เสี่ยงจริงอาจเกิน Risk% — ดู $ เสี่ยงใน tooltip ป้าย) · ปิดไม้โชว์ป้าย TP +$ / SL -$ · Risk สูงสุด 5%
- ถือได้ทีละไม้ ไม่มีเพิ่มไม้ ไม่มี martingale ไม่มีถัวเฉลี่ย lot มาจาก Risk% อย่างเดียว

**5. เพดานขาดทุนต่อวัน**
- ขาดทุนของไม้ที่ปิดแล้วในวันนั้น ≥ 3% ของ equity ต้นวัน → หยุดให้สัญญาณจนถึงวันใหม่
- วัน = แท่ง D1 ของ symbol (TradingView) / วันตามเวลาเซิร์ฟเวอร์โบรก (MT4/MT5)

**ไม่ repaint**
- ข้อมูล H1/H4 ใช้เฉพาะแท่งที่ **ปิดก่อน** แท่ง H1/H4 ที่ M5 ปัจจุบันอยู่ (Pine: `request.security(x[1], lookahead_on)` · MT: `iBarShift(...) + 1`)
- Pivot ใช้หลังยืนยันเท่านั้น · สัญญาณและ alert ประเมินเฉพาะแท่ง M5 ที่ปิดแล้ว

## ค่าตั้งหลัก
| ค่า | เริ่มต้น | หมายเหตุ |
|---|---|---|
| Risk % | 1 | สูงสุด 5 |
| RR (TP) | 2 | |
| เพดานขาดทุน/วัน | 3% | |
| Contract size | 100 (TV) / ของโบรก (MT, ใส่ 0) | oz ต่อ 1 lot |
| Spread | 0.25 USD | ค่าคงที่ |
| Commission | 7 USD/lot ไป-กลับ | |
| SL buffer | spread + 0.10 | |
| Pivot H4 / M5 | 3 / 3 | |
| รอ CHoCH / retest | 36 / 24 แท่ง M5 | |

## ต้นทุน (spread + commission)
- **TradingView:** `strategy()` ต้องใช้ค่าคงที่ จึงตั้ง commission = 0.16 USD ต่อ contract (1 oz) ต่อข้าง = (0.25 × 100 + 7) ÷ 2 ÷ 100 ถ้าเปลี่ยน spread / commission / contract size ใน input **ต้องคำนวณใหม่แล้วแก้ในแท็บ Properties** ด้วย
- **MT4/MT5:** หักต้นทุนในการจำลองทุกไม้ = (spread × contract size + commission) × lot

## สมมติฐานและข้อจำกัด
- บัญชีเป็น USD และ XAUUSD มีราคาเป็น USD (กำไร/ขาดทุน = ส่วนต่างราคา × lot × contract size)
- Spread คงที่ ไม่ได้ใช้ spread จริงตามเวลา (ช่วงข่าว/เปิดตลาด spread กว้างกว่านี้มาก)
- TP คำนวณจากราคาปิดแท่งสัญญาณ แต่เข้าที่ราคาเปิดแท่งถัดไป RR จริงจึงคลาดได้เล็กน้อย
- แท่งเดียวชนทั้ง SL และ TP: **MT4/MT5 นับเป็น SL** · TradingView ใช้วิธีเดาลำดับราคาของตัวเอง (เปิด Bar Magnifier ได้ถ้ามี) ผลสองฝั่งจึงอาจต่างกัน
- Max drawdown ของ MT4/MT5 คิดจาก equity หลังปิดแต่ละไม้ ไม่รวมขาดทุนระหว่างถือ จึงอาจน้อยกว่าของ TradingView
- ทุนจำลองใน MT4/MT5 มาจาก input `InpCapital` (ไม่ได้อ่านจากบัญชี) lot ที่โชว์จึงอิงทุนจำลอง ตั้งให้เท่าทุนจริงถ้าจะใช้อ้างอิง
- ข้อมูลย้อนหลังของแต่ละโบรก/ฟีดต่างกัน (เวลาเปิดแท่ง D1, ราคา) ผลของ 3 เวอร์ชันจึงไม่เท่ากันเป๊ะ
- ช่วงต้นประวัติ ATR และโครงสร้างยังไม่นิ่ง (MT วอร์มอัพ H1/H4 ย้อนหลัง 300 แท่ง)
- ยังไม่มีตัวกรองข่าว (FOMC/NFP) และยังไม่มีเทคนิคอื่นจากโน้ต (เคลียร์ไส้, Fibonacci, CRT ฯลฯ)

## สถานะการทดสอบ
- **ยังไม่ได้ compile ทั้ง 3 ไฟล์** และยังไม่ได้รัน backtest/จำลองบนข้อมูลจริง (เครื่องที่เขียนไม่มี TradingView Pine compiler หรือ MetaEditor)
- ตรวจแล้วเฉพาะ: ค้นข้อความยืนยันว่าไม่มีฟังก์ชันเทรด (`OrderSend`, `CTrade` ฯลฯ) ใน MQL และไฟล์ MT4/MT5 ต่างกันเฉพาะส่วน API (`#property strict`, `OBJPROP_FILL`, `OBJPROP_RAY`)
- ถ้า compile แล้วมี error ให้เปิด issue พร้อมข้อความ error
