//+------------------------------------------------------------------+
//|                                                     WebhookEA.mq5 |
//|                                              Developed by Cl0ner 
//|                                       Nima zare => 09386937883
//+------------------------------------------------------------------+
#property copyright "Cl0ner"
#property version   "1.00"
#property strict
#include <Trade/Trade.mqh>
#include <Trade/PositionInfo.mqh>

CTrade trade;
CPositionInfo position_info;

// پارامترهای سود دلاری
input group "=== پارامترهای سود دلاری ==="
input double BuyLot = 0.01;            // حجم پایه برای محاسبه سود خرید
input double BuyDollar = 10.0;         // سود دلاری برای هر واحد حجم خرید
input double SellLot = 0.01;           // حجم پایه برای محاسبه سود فروش
input double SellDollar = 10.0;        // سود دلاری برای هر واحد حجم فروش
input double MaxBuyLoss = 100.0;       // حداکثر برآیند ضرر دلاری برای خرید
input double MaxSellLoss = 100.0;      // حداکثر برآیند ضرر دلاری برای فروش
input bool AllowTradingAfterMaxLoss = true; // باز کردن معامله بعد از حدضرر کلی (بله/خیر)

// منطق سود و ضرر انعطاف‌پذیر
input group "=== منطق سود و ضرر خرید ==="
input bool BuyProfitByLot = true;      // سود خرید بر اساس لات (true) یا ثابت (false)
input bool BuyLossByLot = true;        // ضرر خرید بر اساس لات (true) یا ثابت (false)
input double BuyFixedProfit = 50.0;    // سود ثابت دلاری برای خرید
input double BuyLossLot = 0.01;        // حجم پایه برای محاسبه ضرر خرید
input double BuyLossDollar = 10.0;     // ضرر دلاری برای هر واحد حجم خرید

input group "=== منطق سود و ضرر فروش ==="
input bool SellProfitByLot = true;     // سود فروش بر اساس لات (true) یا ثابت (false)
input bool SellLossByLot = true;       // ضرر فروش بر اساس لات (true) یا ثابت (false)
input double SellFixedProfit = 50.0;   // سود ثابت دلاری برای فروش
input double SellLossLot = 0.01;       // حجم پایه برای محاسبه ضرر فروش
input double SellLossDollar = 10.0;    // ضرر دلاری برای هر واحد حجم فروش

// === تنظیمات استفاده از اهداف قیمتی ===
input bool useTargets = true;          // اگر true باشد از tp/stop استفاده می‌شود؛ اگر false فقط منطق دلاری اعمال می‌شود
// === تنظیم استفاده از سیگنال‌های green/red برای شروع ===
input bool useGreenRedSignals = true;  // اگر true باشد از سیگنال‌های green/red برای شروع استفاده می‌شود، اگر false مستقیم از buy/sell استفاده می‌شود

// === تنظیمات بیداری طلایی ===
enum SignalRoutingOption
{
    SIGNAL_SOURCE_ARAMESH_ONLY = 0,
    SIGNAL_SOURCE_GOLDEN_ONLY = 1,
    SIGNAL_SOURCE_BOTH = 2
};

enum GoldenTPSLModeOption
{
    GOLDEN_TPSL_FROM_INDICATOR = 0,
    GOLDEN_TPSL_FIXED_DOLLAR = 1
};

input group "=== بیداری طلایی ==="
input SignalRoutingOption GoldenSignalRouting = SIGNAL_SOURCE_BOTH;        // انتخاب منبع سیگنال
input GoldenTPSLModeOption GoldenTPHandlingBuy  = GOLDEN_TPSL_FROM_INDICATOR; // حد سود بیداری خرید (اندیکاتور/دلاری)
input GoldenTPSLModeOption GoldenTPHandlingSell = GOLDEN_TPSL_FROM_INDICATOR; // حد سود بیداری فروش (اندیکاتور/دلاری)
input GoldenTPSLModeOption GoldenSLHandlingBuy  = GOLDEN_TPSL_FROM_INDICATOR; // حد ضرر بیداری خرید (اندیکاتور/دلاری)
input GoldenTPSLModeOption GoldenSLHandlingSell = GOLDEN_TPSL_FROM_INDICATOR; // حد ضرر بیداری فروش (اندیکاتور/دلاری)
input double GoldenFixedBuyLot = 0.1;        // حجم ثابت برای معاملات خرید بیداری طلایی
input double GoldenFixedSellLot = 0.1;       // حجم ثابت برای معاملات فروش بیداری طلایی
input double GoldenFixedBuyProfit = 50.0;    // سود ثابت دلاری برای بیداری خرید
input double GoldenFixedSellProfit = 50.0;   // سود ثابت دلاری برای بیداری فروش
input double GoldenFixedBuyLoss = 50.0;      // ضرر ثابت دلاری برای بیداری خرید
input double GoldenFixedSellLoss = 50.0;     // ضرر ثابت دلاری برای بیداری فروش
input bool GoldenMartingale = false;         // مارتینگل بیداری (بله: هر تعداد سیگنال، خیر: فقط یک معامله همزمان)

// === تنظیمات فایل‌های تنظیمات ===
input string BuySettingsFile = "buy.set";    // فایل تنظیمات برای معاملات خرید
input string SellSettingsFile = "sell.set";  // فایل تنظیمات برای معاملات فروش

// === مدیریت تنبیه ===
input int PunishTimeMinutes = 0;       // تایم تنبیه به دقیقه؛ در صورت ضرر پک، تا این مدت معامله نکن

// پارامترهای راند 1
input group "=== پارامترهای راند 1 ==="
input double InitialLotBuy = 0.1;      // حجم اولیه معاملات خرید در راند 1
input double StepDownLotBuy = 0.01;    // افزایش حجم معاملات خرید در راند 1
input double InitialLotSell = 0.1;     // حجم اولیه معاملات فروش در راند 1
input double StepDownLotSell = 0.01;   // افزایش حجم معاملات فروش در راند 1
input double BuyStepDistance1 = 10.23; // فاصله دلاری بین معاملات خرید در راند 1
input double SellStepDistance1 = 10.23;// فاصله دلاری بین معاملات فروش در راند 1
input int MaxBuyTrades = 5;            // حداکثر تعداد معاملات خرید مجاز در راند 1
input int MaxSellTrades = 5;           // حداکثر تعداد معاملات فروش مجاز در راند 1
input double BuyDistance = 10.23;      // فاصله دلاری برای معاملات خرید در راند 1
input double SellDistance = 10.23;     // فاصله دلاری برای معاملات فروش در راند 1


// پارامترهای راند 2
input group "=== پارامترهای راند 2 ==="
input double InitialLotBuy2 = 0.1;     // حجم اولیه معاملات خرید در راند 2
input double StepDownLotBuy2 = 0.01;   // افزایش حجم معاملات خرید در راند 2
input double InitialLotSell2 = 0.1;    // حجم اولیه معاملات فروش در راند 2
input double StepDownLotSell2 = 0.01;  // افزایش حجم معاملات فروش در راند 2
input double BuyStepDistance2 = 10.23; // فاصله دلاری بین معاملات خرید در راند 2
input double SellStepDistance2 = 10.23;// فاصله دلاری بین معاملات فروش در راند 2
input int MaxBuyTrades2 = 5;           // حداکثر تعداد معاملات خرید مجاز در راند 2
input int MaxSellTrades2 = 5;          // حداکثر تعداد معاملات فروش مجاز در راند 2
input double BuyDistance2 = 10.23;     // فاصله دلاری برای معاملات خرید در راند 2
input double SellDistance2 = 10.23;    // فاصله دلاری برای معاملات فروش در راند 2

// پارامترهای راند 3
input group "=== پارامترهای راند 3 ==="
input double InitialLotBuy3 = 0.1;     // حجم اولیه معاملات خرید در راند 3
input double StepDownLotBuy3 = 0.01;   // افزایش حجم معاملات خرید در راند 3
input double InitialLotSell3 = 0.1;    // حجم اولیه معاملات فروش در راند 3
input double StepDownLotSell3 = 0.01;  // افزایش حجم معاملات فروش در راند 3
input double BuyStepDistance3 = 10.23; // فاصله دلاری بین معاملات خرید در راند 3
input double SellStepDistance3 = 10.23;// فاصله دلاری بین معاملات فروش در راند 3
input int MaxBuyTrades3 = 5;           // حداکثر تعداد معاملات خرید مجاز در راند 3
input int MaxSellTrades3 = 5;          // حداکثر تعداد معاملات فروش مجاز در راند 3
input double BuyDistance3 = 10.23;     // فاصله دلاری برای معاملات خرید در راند 3
input double SellDistance3 = 10.23;    // فاصله دلاری برای معاملات فروش در راند 3

// پارامترهای راند 4
input group "=== پارامترهای راند 4 ==="
input double InitialLotBuy4 = 0.1;     // حجم اولیه معاملات خرید در راند 4
input double StepDownLotBuy4 = 0.01;   // افزایش حجم معاملات خرید در راند 4
input double InitialLotSell4 = 0.1;    // حجم اولیه معاملات فروش در راند 4
input double StepDownLotSell4 = 0.01;  // افزایش حجم معاملات فروش در راند 4
input double BuyStepDistance4 = 10.23; // فاصله دلاری بین معاملات خرید در راند 4
input double SellStepDistance4 = 10.23;// فاصله دلاری بین معاملات فروش در راند 4
input int MaxBuyTrades4 = 5;           // حداکثر تعداد معاملات خرید مجاز در راند 4
input int MaxSellTrades4 = 5;          // حداکثر تعداد معاملات فروش مجاز در راند 4
input double BuyDistance4 = 10.23;     // فاصله دلاری برای معاملات خرید در راند 4
input double SellDistance4 = 10.23;    // فاصله دلاری برای معاملات فروش در راند 4

// پارامترهای راند 5
input group "=== پارامترهای راند 5 ==="
input double InitialLotBuy5 = 0.1;     // حجم اولیه معاملات خرید در راند 5
input double StepDownLotBuy5 = 0.01;   // افزایش حجم معاملات خرید در راند 5
input double InitialLotSell5 = 0.1;    // حجم اولیه معاملات فروش در راند 5
input double StepDownLotSell5 = 0.01;  // افزایش حجم معاملات فروش در راند 5
input double BuyStepDistance5 = 10.23; // فاصله دلاری بین معاملات خرید در راند 5
input double SellStepDistance5 = 10.23;// فاصله دلاری بین معاملات فروش در راند 5
input int MaxBuyTrades5 = 5;           // حداکثر تعداد معاملات خرید مجاز در راند 5
input int MaxSellTrades5 = 5;          // حداکثر تعداد معاملات فروش مجاز در راند 5
input double BuyDistance5 = 10.23;     // فاصله دلاری برای معاملات خرید در راند 5
input double SellDistance5 = 10.23;    // فاصله دلاری برای معاملات فروش در راند 5

enum SignalSourceType
{
    SOURCE_TYPE_ARAMESH = 0,
    SOURCE_TYPE_GOLDEN = 1
};

struct TrendInfo
{
    string symbol;   
    string order;
    int pack;
    string ticket;
    double tp[];
    double stop[];
    int tpHit[];
    SignalSourceType source;
};
TrendInfo trends[];

// Simplified lot tracking variables
double currentLotBuy;
double currentLotSell;

input double comision = 1.0; //کمیسیون به ازای یک صدم
input double darsad = 0.25; // درصد کاهش
input string FilePath = "orders.txt";  // مسیر فایل ورودی
input string OutputFilePath = "orders_status.txt"; // مسیر فایل خروجی
input string SignalFilePath = "signals.txt";  // مسیر فایل سیگنال‌ها

input group "=== روش بستن معاملات ==="
enum CloseModeEnum
{
    CLOSEMODE_SEQUENTIAL = 0,   // بستن ترتیبی
    CLOSEMODE_ASYNC = 1         // بستن غیرهمزمان برای نزدیک‌تر شدن قیمت بسته‌شدن‌ها
};
input CloseModeEnum CloseMode = CLOSEMODE_SEQUENTIAL;

// محدودیت زمانی برای باز کردن معاملات
input group "=== محدودیت زمانی معاملات ==="
input string StartTradingTime = "03:00";  // ساعت شروع (فرمت: HH:MM یا HHMM مثل 2222 یا 3:30)
input string EndTradingTime = "15:00";    // ساعت پایان (فرمت: HH:MM یا HHMM مثل 2222 یا 15:30)

// متغیرهای داخلی برای ذخیره ساعت و دقیقه
int startHour = 3;
int startMinute = 0;
int endHour = 15;
int endMinute = 0;

// متغیر برای ذخیره آخرین زمان بررسی شده (به دقیقه)
datetime lastCheckedTime = 0;

double tp_values[];
double stop_values[];

datetime punishCooldownUntil = 0; // تا این زمان معامله‌ای باز نشود در حالت تنبیه

// اجازه باز کردن معامله خرید
bool canOpenBuy = false;
// اجازه باز کردن معامله فروش
bool canOpenSell = false;

// توقف کامل معاملات پس از رسیدن به حد ضرر کلی (در صورت انتخاب کاربر)
bool tradingStoppedAfterMaxLoss = false;

// متغیرهای ذخیره تنظیمات بارگذاری شده
struct LoadedSettings
{
    double InitialLotBuy;
    double StepDownLotBuy;
    double InitialLotSell;
    double StepDownLotSell;
    double BuyStepDistance1;
    double SellStepDistance1;
    int MaxBuyTrades;
    int MaxSellTrades;
    double BuyDistance;
    double SellDistance;
    double InitialLotBuy2;
    double StepDownLotBuy2;
    double InitialLotSell2;
    double StepDownLotSell2;
    double BuyStepDistance2;
    double SellStepDistance2;
    int MaxBuyTrades2;
    int MaxSellTrades2;
    double BuyDistance2;
    double SellDistance2;
    double InitialLotBuy3;
    double StepDownLotBuy3;
    double InitialLotSell3;
    double StepDownLotSell3;
    double BuyStepDistance3;
    double SellStepDistance3;
    int MaxBuyTrades3;
    int MaxSellTrades3;
    double BuyDistance3;
    double SellDistance3;
    double InitialLotBuy4;
    double StepDownLotBuy4;
    double InitialLotSell4;
    double StepDownLotSell4;
    double BuyStepDistance4;
    double SellStepDistance4;
    int MaxBuyTrades4;
    int MaxSellTrades4;
    double BuyDistance4;
    double SellDistance4;
    double InitialLotBuy5;
    double StepDownLotBuy5;
    double InitialLotSell5;
    double StepDownLotSell5;
    double BuyStepDistance5;
    double SellStepDistance5;
    int MaxBuyTrades5;
    int MaxSellTrades5;
    double BuyDistance5;
    double SellDistance5;
    double BuyLot;
    double BuyDollar;
    double SellLot;
    double SellDollar;
    double MaxBuyLoss;
    double MaxSellLoss;
    bool BuyProfitByLot;
    bool BuyLossByLot;
    double BuyFixedProfit;
    double BuyLossLot;
    double BuyLossDollar;
    bool SellProfitByLot;
    bool SellLossByLot;
    double SellFixedProfit;
    double SellLossLot;
    double SellLossDollar;
    double comision;
    double darsad;
    bool useTargets;
    int PunishTimeMinutes;
};

LoadedSettings currentBuySettings;
LoadedSettings currentSellSettings;
LoadedSettings activeSettings;

//+------------------------------------------------------------------+
//| Initialize activeSettings with input parameters                  |
//+------------------------------------------------------------------+
void InitializeActiveSettingsFromInputs()
{
    activeSettings.InitialLotBuy = InitialLotBuy;
    activeSettings.StepDownLotBuy = StepDownLotBuy;
    activeSettings.InitialLotSell = InitialLotSell;
    activeSettings.StepDownLotSell = StepDownLotSell;
    activeSettings.BuyStepDistance1 = BuyStepDistance1;
    activeSettings.SellStepDistance1 = SellStepDistance1;
    activeSettings.MaxBuyTrades = MaxBuyTrades;
    activeSettings.MaxSellTrades = MaxSellTrades;
    activeSettings.BuyDistance = BuyDistance;
    activeSettings.SellDistance = SellDistance;
    activeSettings.InitialLotBuy2 = InitialLotBuy2;
    activeSettings.StepDownLotBuy2 = StepDownLotBuy2;
    activeSettings.InitialLotSell2 = InitialLotSell2;
    activeSettings.StepDownLotSell2 = StepDownLotSell2;
    activeSettings.BuyStepDistance2 = BuyStepDistance2;
    activeSettings.SellStepDistance2 = SellStepDistance2;
    activeSettings.MaxBuyTrades2 = MaxBuyTrades2;
    activeSettings.MaxSellTrades2 = MaxSellTrades2;
    activeSettings.BuyDistance2 = BuyDistance2;
    activeSettings.SellDistance2 = SellDistance2;
    activeSettings.InitialLotBuy3 = InitialLotBuy3;
    activeSettings.StepDownLotBuy3 = StepDownLotBuy3;
    activeSettings.InitialLotSell3 = InitialLotSell3;
    activeSettings.StepDownLotSell3 = StepDownLotSell3;
    activeSettings.BuyStepDistance3 = BuyStepDistance3;
    activeSettings.SellStepDistance3 = SellStepDistance3;
    activeSettings.MaxBuyTrades3 = MaxBuyTrades3;
    activeSettings.MaxSellTrades3 = MaxSellTrades3;
    activeSettings.BuyDistance3 = BuyDistance3;
    activeSettings.SellDistance3 = SellDistance3;
    activeSettings.InitialLotBuy4 = InitialLotBuy4;
    activeSettings.StepDownLotBuy4 = StepDownLotBuy4;
    activeSettings.InitialLotSell4 = InitialLotSell4;
    activeSettings.StepDownLotSell4 = StepDownLotSell4;
    activeSettings.BuyStepDistance4 = BuyStepDistance4;
    activeSettings.SellStepDistance4 = SellStepDistance4;
    activeSettings.MaxBuyTrades4 = MaxBuyTrades4;
    activeSettings.MaxSellTrades4 = MaxSellTrades4;
    activeSettings.BuyDistance4 = BuyDistance4;
    activeSettings.SellDistance4 = SellDistance4;
    activeSettings.InitialLotBuy5 = InitialLotBuy5;
    activeSettings.StepDownLotBuy5 = StepDownLotBuy5;
    activeSettings.InitialLotSell5 = InitialLotSell5;
    activeSettings.StepDownLotSell5 = StepDownLotSell5;
    activeSettings.BuyStepDistance5 = BuyStepDistance5;
    activeSettings.SellStepDistance5 = SellStepDistance5;
    activeSettings.MaxBuyTrades5 = MaxBuyTrades5;
    activeSettings.MaxSellTrades5 = MaxSellTrades5;
    activeSettings.BuyDistance5 = BuyDistance5;
    activeSettings.SellDistance5 = SellDistance5;
    activeSettings.BuyLot = BuyLot;
    activeSettings.BuyDollar = BuyDollar;
    activeSettings.SellLot = SellLot;
    activeSettings.SellDollar = SellDollar;
    activeSettings.MaxBuyLoss = MaxBuyLoss;
    activeSettings.MaxSellLoss = MaxSellLoss;
    activeSettings.BuyProfitByLot = BuyProfitByLot;
    activeSettings.BuyLossByLot = BuyLossByLot;
    activeSettings.BuyFixedProfit = BuyFixedProfit;
    activeSettings.BuyLossLot = BuyLossLot;
    activeSettings.BuyLossDollar = BuyLossDollar;
    activeSettings.SellProfitByLot = SellProfitByLot;
    activeSettings.SellLossByLot = SellLossByLot;
    activeSettings.SellFixedProfit = SellFixedProfit;
    activeSettings.SellLossLot = SellLossLot;
    activeSettings.SellLossDollar = SellLossDollar;
    activeSettings.comision = comision;
    activeSettings.darsad = darsad;
    activeSettings.useTargets = useTargets;
    activeSettings.PunishTimeMinutes = PunishTimeMinutes;
}

//+------------------------------------------------------------------+
//| Load settings from .set file                                     |
//+------------------------------------------------------------------+
bool LoadSettingsFromFile(string filename, LoadedSettings &settings)
{
    int file_handle = FileOpen(filename, FILE_READ | FILE_ANSI);
    if(file_handle == INVALID_HANDLE)
    {
        Print("Error: Cannot open settings file: ", filename);
        return false;
    }
    
    // Initialize with default values
    settings.InitialLotBuy = InitialLotBuy;
    settings.StepDownLotBuy = StepDownLotBuy;
    settings.InitialLotSell = InitialLotSell;
    settings.StepDownLotSell = StepDownLotSell;
    settings.BuyStepDistance1 = BuyStepDistance1;
    settings.SellStepDistance1 = SellStepDistance1;
    settings.MaxBuyTrades = MaxBuyTrades;
    settings.MaxSellTrades = MaxSellTrades;
    settings.BuyDistance = BuyDistance;
    settings.SellDistance = SellDistance;
    settings.InitialLotBuy2 = InitialLotBuy2;
    settings.StepDownLotBuy2 = StepDownLotBuy2;
    settings.InitialLotSell2 = InitialLotSell2;
    settings.StepDownLotSell2 = StepDownLotSell2;
    settings.BuyStepDistance2 = BuyStepDistance2;
    settings.SellStepDistance2 = SellStepDistance2;
    settings.MaxBuyTrades2 = MaxBuyTrades2;
    settings.MaxSellTrades2 = MaxSellTrades2;
    settings.BuyDistance2 = BuyDistance2;
    settings.SellDistance2 = SellDistance2;
    settings.InitialLotBuy3 = InitialLotBuy3;
    settings.StepDownLotBuy3 = StepDownLotBuy3;
    settings.InitialLotSell3 = InitialLotSell3;
    settings.StepDownLotSell3 = StepDownLotSell3;
    settings.BuyStepDistance3 = BuyStepDistance3;
    settings.SellStepDistance3 = SellStepDistance3;
    settings.MaxBuyTrades3 = MaxBuyTrades3;
    settings.MaxSellTrades3 = MaxSellTrades3;
    settings.BuyDistance3 = BuyDistance3;
    settings.SellDistance3 = SellDistance3;
    settings.InitialLotBuy4 = InitialLotBuy4;
    settings.StepDownLotBuy4 = StepDownLotBuy4;
    settings.InitialLotSell4 = InitialLotSell4;
    settings.StepDownLotSell4 = StepDownLotSell4;
    settings.BuyStepDistance4 = BuyStepDistance4;
    settings.SellStepDistance4 = SellStepDistance4;
    settings.MaxBuyTrades4 = MaxBuyTrades4;
    settings.MaxSellTrades4 = MaxSellTrades4;
    settings.BuyDistance4 = BuyDistance4;
    settings.SellDistance4 = SellDistance4;
    settings.InitialLotBuy5 = InitialLotBuy5;
    settings.StepDownLotBuy5 = StepDownLotBuy5;
    settings.InitialLotSell5 = InitialLotSell5;
    settings.StepDownLotSell5 = StepDownLotSell5;
    settings.BuyStepDistance5 = BuyStepDistance5;
    settings.SellStepDistance5 = SellStepDistance5;
    settings.MaxBuyTrades5 = MaxBuyTrades5;
    settings.MaxSellTrades5 = MaxSellTrades5;
    settings.BuyDistance5 = BuyDistance5;
    settings.SellDistance5 = SellDistance5;
    settings.BuyLot = BuyLot;
    settings.BuyDollar = BuyDollar;
    settings.SellLot = SellLot;
    settings.SellDollar = SellDollar;
    settings.MaxBuyLoss = MaxBuyLoss;
    settings.MaxSellLoss = MaxSellLoss;
    settings.BuyProfitByLot = BuyProfitByLot;
    settings.BuyLossByLot = BuyLossByLot;
    settings.BuyFixedProfit = BuyFixedProfit;
    settings.BuyLossLot = BuyLossLot;
    settings.BuyLossDollar = BuyLossDollar;
    settings.SellProfitByLot = SellProfitByLot;
    settings.SellLossByLot = SellLossByLot;
    settings.SellFixedProfit = SellFixedProfit;
    settings.SellLossLot = SellLossLot;
    settings.SellLossDollar = SellLossDollar;
    settings.comision = comision;
    settings.darsad = darsad;
    settings.useTargets = useTargets;
    settings.PunishTimeMinutes = PunishTimeMinutes;
    
    Print("=== Loading settings from file: ", filename, " ===");
    Print("Default values before loading:");
    Print("  InitialLotBuy: ", settings.InitialLotBuy);
    Print("  InitialLotSell: ", settings.InitialLotSell);
    Print("  MaxBuyTrades: ", settings.MaxBuyTrades);
    Print("  MaxSellTrades: ", settings.MaxSellTrades);
    
    while(!FileIsEnding(file_handle))
    {
        string line = FileReadString(file_handle);
        if(line == "") continue;
        
        string parts[];
        if(StringSplit(line, '=', parts) == 2)
        {
            // حذف فضاهای خالی از ابتدا و انتهای نام پارامتر و مقدار
            string paramName = parts[0];
            string paramValue = parts[1];
            
            // حذف فضاهای خالی از ابتدا
            while(StringLen(paramName) > 0 && StringGetCharacter(paramName, 0) == ' ')
            {
                paramName = StringSubstr(paramName, 1);
            }
            while(StringLen(paramValue) > 0 && StringGetCharacter(paramValue, 0) == ' ')
            {
                paramValue = StringSubstr(paramValue, 1);
            }
            
            // حذف فضاهای خالی از انتها
            while(StringLen(paramName) > 0 && StringGetCharacter(paramName, StringLen(paramName)-1) == ' ')
            {
                paramName = StringSubstr(paramName, 0, StringLen(paramName)-1);
            }
            while(StringLen(paramValue) > 0 && StringGetCharacter(paramValue, StringLen(paramValue)-1) == ' ')
            {
                paramValue = StringSubstr(paramValue, 0, StringLen(paramValue)-1);
            }
            
            Print("  Parsing: ", paramName, " = ", paramValue);
            
            // Parse parameter values based on name
            if(paramName == "InitialLotBuy") 
            {
                settings.InitialLotBuy = StringToDouble(paramValue);
                Print("    -> Updated InitialLotBuy to: ", settings.InitialLotBuy);
            }
            else if(paramName == "StepDownLotBuy") 
            {
                settings.StepDownLotBuy = StringToDouble(paramValue);
                Print("    -> Updated StepDownLotBuy to: ", settings.StepDownLotBuy);
            }
            else if(paramName == "InitialLotSell") 
            {
                settings.InitialLotSell = StringToDouble(paramValue);
                Print("    -> Updated InitialLotSell to: ", settings.InitialLotSell);
            }
            else if(paramName == "StepDownLotSell") 
            {
                settings.StepDownLotSell = StringToDouble(paramValue);
                Print("    -> Updated StepDownLotSell to: ", settings.StepDownLotSell);
            }
            else if(paramName == "BuyStepDistance1") settings.BuyStepDistance1 = StringToDouble(paramValue);
            else if(paramName == "SellStepDistance1") settings.SellStepDistance1 = StringToDouble(paramValue);
            else if(paramName == "MaxBuyTrades") 
            {
                settings.MaxBuyTrades = (int)StringToInteger(paramValue);
                Print("    -> Updated MaxBuyTrades to: ", settings.MaxBuyTrades);
            }
            else if(paramName == "MaxSellTrades") 
            {
                settings.MaxSellTrades = (int)StringToInteger(paramValue);
                Print("    -> Updated MaxSellTrades to: ", settings.MaxSellTrades);
            }
            else if(paramName == "BuyDistance") settings.BuyDistance = StringToDouble(paramValue);
            else if(paramName == "SellDistance") settings.SellDistance = StringToDouble(paramValue);
            else if(paramName == "InitialLotBuy2") settings.InitialLotBuy2 = StringToDouble(paramValue);
            else if(paramName == "StepDownLotBuy2") settings.StepDownLotBuy2 = StringToDouble(paramValue);
            else if(paramName == "InitialLotSell2") settings.InitialLotSell2 = StringToDouble(paramValue);
            else if(paramName == "StepDownLotSell2") settings.StepDownLotSell2 = StringToDouble(paramValue);
            else if(paramName == "BuyStepDistance2") settings.BuyStepDistance2 = StringToDouble(paramValue);
            else if(paramName == "SellStepDistance2") settings.SellStepDistance2 = StringToDouble(paramValue);
            else if(paramName == "MaxBuyTrades2") settings.MaxBuyTrades2 = (int)StringToInteger(paramValue);
            else if(paramName == "MaxSellTrades2") settings.MaxSellTrades2 = (int)StringToInteger(paramValue);
            else if(paramName == "BuyDistance2") settings.BuyDistance2 = StringToDouble(paramValue);
            else if(paramName == "SellDistance2") settings.SellDistance2 = StringToDouble(paramValue);
            else if(paramName == "InitialLotBuy3") settings.InitialLotBuy3 = StringToDouble(paramValue);
            else if(paramName == "StepDownLotBuy3") settings.StepDownLotBuy3 = StringToDouble(paramValue);
            else if(paramName == "InitialLotSell3") settings.InitialLotSell3 = StringToDouble(paramValue);
            else if(paramName == "StepDownLotSell3") settings.StepDownLotSell3 = StringToDouble(paramValue);
            else if(paramName == "BuyStepDistance3") settings.BuyStepDistance3 = StringToDouble(paramValue);
            else if(paramName == "SellStepDistance3") settings.SellStepDistance3 = StringToDouble(paramValue);
            else if(paramName == "MaxBuyTrades3") settings.MaxBuyTrades3 = (int)StringToInteger(paramValue);
            else if(paramName == "MaxSellTrades3") settings.MaxSellTrades3 = (int)StringToInteger(paramValue);
            else if(paramName == "BuyDistance3") settings.BuyDistance3 = StringToDouble(paramValue);
            else if(paramName == "SellDistance3") settings.SellDistance3 = StringToDouble(paramValue);
            else if(paramName == "InitialLotBuy4") settings.InitialLotBuy4 = StringToDouble(paramValue);
            else if(paramName == "StepDownLotBuy4") settings.StepDownLotBuy4 = StringToDouble(paramValue);
            else if(paramName == "InitialLotSell4") settings.InitialLotSell4 = StringToDouble(paramValue);
            else if(paramName == "StepDownLotSell4") settings.StepDownLotSell4 = StringToDouble(paramValue);
            else if(paramName == "BuyStepDistance4") settings.BuyStepDistance4 = StringToDouble(paramValue);
            else if(paramName == "SellStepDistance4") settings.SellStepDistance4 = StringToDouble(paramValue);
            else if(paramName == "MaxBuyTrades4") settings.MaxBuyTrades4 = (int)StringToInteger(paramValue);
            else if(paramName == "MaxSellTrades4") settings.MaxSellTrades4 = (int)StringToInteger(paramValue);
            else if(paramName == "BuyDistance4") settings.BuyDistance4 = StringToDouble(paramValue);
            else if(paramName == "SellDistance4") settings.SellDistance4 = StringToDouble(paramValue);
            else if(paramName == "InitialLotBuy5") settings.InitialLotBuy5 = StringToDouble(paramValue);
            else if(paramName == "StepDownLotBuy5") settings.StepDownLotBuy5 = StringToDouble(paramValue);
            else if(paramName == "InitialLotSell5") settings.InitialLotSell5 = StringToDouble(paramValue);
            else if(paramName == "StepDownLotSell5") settings.StepDownLotSell5 = StringToDouble(paramValue);
            else if(paramName == "BuyStepDistance5") settings.BuyStepDistance5 = StringToDouble(paramValue);
            else if(paramName == "SellStepDistance5") settings.SellStepDistance5 = StringToDouble(paramValue);
            else if(paramName == "MaxBuyTrades5") settings.MaxBuyTrades5 = (int)StringToInteger(paramValue);
            else if(paramName == "MaxSellTrades5") settings.MaxSellTrades5 = (int)StringToInteger(paramValue);
            else if(paramName == "BuyDistance5") settings.BuyDistance5 = StringToDouble(paramValue);
            else if(paramName == "SellDistance5") settings.SellDistance5 = StringToDouble(paramValue);
            else if(paramName == "BuyLot") settings.BuyLot = StringToDouble(paramValue);
            else if(paramName == "BuyDollar") settings.BuyDollar = StringToDouble(paramValue);
            else if(paramName == "SellLot") settings.SellLot = StringToDouble(paramValue);
            else if(paramName == "SellDollar") settings.SellDollar = StringToDouble(paramValue);
            else if(paramName == "MaxBuyLoss") settings.MaxBuyLoss = StringToDouble(paramValue);
            else if(paramName == "MaxSellLoss") settings.MaxSellLoss = StringToDouble(paramValue);
            else if(paramName == "BuyProfitByLot") settings.BuyProfitByLot = (StringToInteger(paramValue) != 0);
            else if(paramName == "BuyLossByLot") settings.BuyLossByLot = (StringToInteger(paramValue) != 0);
            else if(paramName == "BuyFixedProfit") settings.BuyFixedProfit = StringToDouble(paramValue);
            else if(paramName == "BuyLossLot") settings.BuyLossLot = StringToDouble(paramValue);
            else if(paramName == "BuyLossDollar") settings.BuyLossDollar = StringToDouble(paramValue);
            else if(paramName == "SellProfitByLot") settings.SellProfitByLot = (StringToInteger(paramValue) != 0);
            else if(paramName == "SellLossByLot") settings.SellLossByLot = (StringToInteger(paramValue) != 0);
            else if(paramName == "SellFixedProfit") settings.SellFixedProfit = StringToDouble(paramValue);
            else if(paramName == "SellLossLot") settings.SellLossLot = StringToDouble(paramValue);
            else if(paramName == "SellLossDollar") settings.SellLossDollar = StringToDouble(paramValue);
            else if(paramName == "comision") settings.comision = StringToDouble(paramValue);
            else if(paramName == "darsad") settings.darsad = StringToDouble(paramValue);
            else if(paramName == "useTargets") settings.useTargets = (StringToInteger(paramValue) != 0);
            else if(paramName == "PunishTimeMinutes") settings.PunishTimeMinutes = (int)StringToInteger(paramValue);
        }
    }
    
    FileClose(file_handle);
    Print("=== Settings loaded successfully from: ", filename, " ===");
    Print("Final values after loading:");
    Print("  InitialLotBuy: ", settings.InitialLotBuy);
    Print("  InitialLotSell: ", settings.InitialLotSell);
    Print("  MaxBuyTrades: ", settings.MaxBuyTrades);
    Print("  MaxSellTrades: ", settings.MaxSellTrades);
    Print("  BuyStepDistance1: ", settings.BuyStepDistance1);
    Print("  SellStepDistance1: ", settings.SellStepDistance1);
    Print("  BuyDistance: ", settings.BuyDistance);
    Print("  SellDistance: ", settings.SellDistance);
    Print("===============================================");
    return true;
}

//+------------------------------------------------------------------+
//| Expert initialization function                                   |
//+------------------------------------------------------------------+
//+------------------------------------------------------------------+
//| تبدیل رشته زمان به ساعت و دقیقه                                 |
//+------------------------------------------------------------------+
void ParseTimeString(string timeStr, int &hour, int &minute)
{
    hour = 0;
    minute = 0;
    
    // حذف فاصله‌ها
    StringReplace(timeStr, " ", "");
    
    // اگر فرمت HH:MM باشد
    int colonPos = StringFind(timeStr, ":");
    if(colonPos > 0)
    {
        string hourStr = StringSubstr(timeStr, 0, colonPos);
        string minuteStr = StringSubstr(timeStr, colonPos + 1);
        hour = (int)StringToInteger(hourStr);
        minute = (int)StringToInteger(minuteStr);
    }
    // اگر فرمت HHMM باشد (مثلاً 2222 یعنی 22:22)
    else if(StringLen(timeStr) == 4)
    {
        string hourStr = StringSubstr(timeStr, 0, 2);
        string minuteStr = StringSubstr(timeStr, 2, 2);
        hour = (int)StringToInteger(hourStr);
        minute = (int)StringToInteger(minuteStr);
    }
    // اگر فقط عدد وارد شده (ساعت)
    else
    {
        hour = (int)StringToInteger(timeStr);
        minute = 0;
    }
    
    // بررسی محدودیت‌ها
    if(hour < 0 || hour > 23) hour = 0;
    if(minute < 0 || minute > 59) minute = 0;
}

int OnInit()
{
    // Initialize lot sizes for round 1
    currentLotBuy = InitialLotBuy;
    currentLotSell = InitialLotSell;
    
    // ریست توقف معاملات پس از حد ضرر کلی
    tradingStoppedAfterMaxLoss = false;
    
    // تبدیل زمان‌های ورودی به ساعت و دقیقه
    ParseTimeString(StartTradingTime, startHour, startMinute);
    ParseTimeString(EndTradingTime, endHour, endMinute);
    
    Print("Start Trading Time: ", IntegerToString(startHour), ":", IntegerToString(startMinute));
    Print("End Trading Time: ", IntegerToString(endHour), ":", IntegerToString(endMinute));
    
    // مقداردهی اولیه زمان بررسی شده
    lastCheckedTime = TimeCurrent();
    
    // Initialize activeSettings with input parameters (not from .set files)
    InitializeActiveSettingsFromInputs();
    
    Print("=== EA Initialized with Input Settings ===");
    Print("Using input parameters until green/red signals are received");
    Print("Initial settings:");
    Print("  InitialLotBuy: ", activeSettings.InitialLotBuy);
    Print("  InitialLotSell: ", activeSettings.InitialLotSell);
    Print("  MaxBuyTrades: ", activeSettings.MaxBuyTrades);
    Print("  MaxSellTrades: ", activeSettings.MaxSellTrades);
    Print("==========================================");
    
    return(INIT_SUCCEEDED);
}

//+------------------------------------------------------------------+
//| Get lot size parameters for current round                        |
//+------------------------------------------------------------------+
void GetLotSizeParameters(int round, double &initialLotBuy, double &stepDownLotBuy, 
                         double &initialLotSell, double &stepDownLotSell,
                         double &buyStepDistance, double &sellStepDistance, LoadedSettings &settings)
{
    switch(round)
    {
        case 1:
            initialLotBuy = settings.InitialLotBuy;
            stepDownLotBuy = settings.StepDownLotBuy;
            initialLotSell = settings.InitialLotSell;
            stepDownLotSell = settings.StepDownLotSell;
            buyStepDistance = settings.BuyStepDistance1;
            sellStepDistance = settings.SellStepDistance1;
            break;
        case 2:
            initialLotBuy = settings.InitialLotBuy2;
            stepDownLotBuy = settings.StepDownLotBuy2;
            initialLotSell = settings.InitialLotSell2;
            stepDownLotSell = settings.StepDownLotSell2;
            buyStepDistance = settings.BuyStepDistance2;
            sellStepDistance = settings.SellStepDistance2;
            break;
        case 3:
            initialLotBuy = settings.InitialLotBuy3;
            stepDownLotBuy = settings.StepDownLotBuy3;
            initialLotSell = settings.InitialLotSell3;
            stepDownLotSell = settings.StepDownLotSell3;
            buyStepDistance = settings.BuyStepDistance3;
            sellStepDistance = settings.SellStepDistance3;
            break;
        case 4:
            initialLotBuy = settings.InitialLotBuy4;
            stepDownLotBuy = settings.StepDownLotBuy4;
            initialLotSell = settings.InitialLotSell4;
            stepDownLotSell = settings.StepDownLotSell4;
            buyStepDistance = settings.BuyStepDistance4;
            sellStepDistance = settings.SellStepDistance4;
            break;
        case 5:
        default:
            initialLotBuy = settings.InitialLotBuy5;
            stepDownLotBuy = settings.StepDownLotBuy5;
            initialLotSell = settings.InitialLotSell5;
            stepDownLotSell = settings.StepDownLotSell5;
            buyStepDistance = settings.BuyStepDistance5;
            sellStepDistance = settings.SellStepDistance5;
            break;
    }
}

//+------------------------------------------------------------------+
//| Expert deinitialization function                                 |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
}

//+------------------------------------------------------------------+
//| Expert tick function                                             |
//+------------------------------------------------------------------+
void OnTick()
{
    // اگر کاربر اجازه معامله پس از حد ضرر کلی را نداده و توقف فعال شده، هیچ کاری انجام نده
    if(!AllowTradingAfterMaxLoss && tradingStoppedAfterMaxLoss)
    {
        return;
    }

    CheckSignals();
    CheckDollarProfitTargets();
    
    // بررسی اینکه آیا تازه وارد بازه معاملاتی شده‌ایم و پاک کردن فایل سیگنال‌های قدیمی
    CheckAndClearFileOnTradingStart();
	
    // بررسی اینکه آیا خارج از بازه معاملاتی هستیم و سیگنالی آمده است
    // اگر خارج از بازه معاملاتی هستیم و فایل محتوا دارد، فایل را پاک می‌کنیم
    if(!IsInTimeRangeOnly() && !HasAnyOpenPositions())
    {
        // بررسی اینکه آیا فایل محتوا دارد
        int check_file_handle = FileOpen(FilePath, FILE_READ | FILE_ANSI);
        if(check_file_handle != INVALID_HANDLE)
        {
            bool hasContent = false;
            while(!FileIsEnding(check_file_handle))
            {
                string line = FileReadString(check_file_handle);
                if(StringLen(line) > 0)
                {
                    hasContent = true;
                    break;
                }
            }
            FileClose(check_file_handle);
            
            // اگر فایل محتوا دارد، آن را پاک می‌کنیم
            if(hasContent)
            {
                int clear_file_handle = FileOpen(FilePath, FILE_WRITE | FILE_ANSI);
                if(clear_file_handle != INVALID_HANDLE)
                {
                    FileWrite(clear_file_handle, "");
                    FileClose(clear_file_handle);
                    MqlDateTime dt;
                    TimeToStruct(TimeCurrent(), dt);
                    Print("Outside trading hours - Signal received, cleared orders.txt file. Time: ", 
                          IntegerToString(dt.hour), ":", IntegerToString(dt.min));
                }
            }
        }
        
        // خارج از بازه زمانی و هیچ معامله‌ای باز نیست، معامله جدیدی باز نمی‌کنیم
        return;
    }
	
    // بررسی اینکه آیا الان در بازه زمانی مجاز برای باز کردن معاملات هستیم
    if(!IsWithinTradingHours())
    {
        // خارج از بازه زمانی، معامله جدیدی باز نمی‌کنیم
        return;
    }
    
    // بررسی محتویات فایل
    int file_handle = FileOpen(FilePath, FILE_READ | FILE_ANSI);
    int output_file_handle = FileOpen(OutputFilePath, FILE_READ | FILE_WRITE | FILE_ANSI);
    string trend_prev = "";
    string symbol_prev = "";
    string order_type_prev = "";

    int indexesBuy[];
    int indexesSell[];
    if (file_handle != INVALID_HANDLE)
    {
        while (!FileIsEnding(file_handle))
        {
            string orderData = FileReadString(file_handle);
            
            if (orderData != "")
            {
                Print("salam"+orderData);
                for(int i = ArraySize(trends) - 1; i >= 0; i--)
                {    
                    ulong ticket = StringToInteger(trends[i].ticket);
                    if(!PositionSelectByTicket(ticket))
                    {
                        Print("Removing closed position from trends: ", trends[i].ticket);
                        ArrayRemove(trends, i);
                    }
                }

                ArrayResize(tp_values, 0);
                ArrayResize(stop_values, 0);
                string orderDetails[];
                int parts = StringSplit(orderData, ',', orderDetails);

                if (parts >= 2)
                {
                    string symbol = orderDetails[0];
                    string orderType = orderDetails[1];
                    SignalSourceType signalSource = SOURCE_TYPE_ARAMESH;
                    
                    bool hasTP = false;
                    bool hasSL = false;
                    ArrayResize(indexesBuy, 0);
                    ArrayResize(indexesSell, 0);

                    for (int i = 2; i < parts; i++)
                    {
                        string part = orderDetails[i];
                        if (StringLen(part) == 0)
                            continue;

                        if (StringGetCharacter(part, StringLen(part) - 1) == ';')
                            part = StringSubstr(part, 0, StringLen(part) - 1);

                        if (StringFind(part, "source:") == 0)
                        {
                            string sourceValue = StringSubstr(part, 7);
                            // حذف ; از انتها در صورت وجود
                            if(StringLen(sourceValue) > 0 && StringGetCharacter(sourceValue, StringLen(sourceValue) - 1) == ';')
                                sourceValue = StringSubstr(sourceValue, 0, StringLen(sourceValue) - 1);
                            
                            // تبدیل به lowercase به صورت دستی
                            string lower = "";
                            for(int k = 0; k < StringLen(sourceValue); k++)
                            {
                                ushort ch = StringGetCharacter(sourceValue, k);
                                if(ch >= 'A' && ch <= 'Z')
                                    ch = ch + 32; // تبدیل به lowercase
                                lower = lower + ShortToString(ch);
                            }
                            
                            if (lower == "golden")
                                signalSource = SOURCE_TYPE_GOLDEN;
                            else
                                signalSource = SOURCE_TYPE_ARAMESH;
                        }
                        else if (StringFind(part, "tp:") == 0)
                        {
                            string tpString = StringSubstr(part, 3);
                            string tpParts[];
                            int tpCount = StringSplit(tpString, ';', tpParts);
                            
                            for (int j = 0; j < tpCount; j++)
                            {
                                double tpValue = StringToDouble(tpParts[j]);
                                if (tpValue > 0.0)
                                {
                                    ArrayResize(tp_values, ArraySize(tp_values) + 1);
                                    tp_values[ArraySize(tp_values) - 1] = tpValue;
                                    hasTP = true;
                                }
                            }
                        }
                        else if (StringFind(part, "stop:") == 0)
                        {
                            string stopString = StringSubstr(part, 5);
                            string stopParts[];
                            int stopCount = StringSplit(stopString, ';', stopParts);

                            for (int j = 0; j < stopCount; j++)
                            {
                                double stopValue = StringToDouble(stopParts[j]);
                                if (stopValue > 0.0)
                                {
                                    ArrayResize(stop_values, ArraySize(stop_values) + 1);
                                    stop_values[ArraySize(stop_values) - 1] = stopValue;
                                    hasSL = true;
                                }
                            }
                        }
                    }

                    bool allowGoldenSignals = (GoldenSignalRouting == SIGNAL_SOURCE_GOLDEN_ONLY || GoldenSignalRouting == SIGNAL_SOURCE_BOTH);
                    bool allowArameshSignals = (GoldenSignalRouting == SIGNAL_SOURCE_ARAMESH_ONLY || GoldenSignalRouting == SIGNAL_SOURCE_BOTH);

                    if (signalSource == SOURCE_TYPE_GOLDEN && !allowGoldenSignals)
                        continue;
                    if (signalSource == SOURCE_TYPE_ARAMESH && !allowArameshSignals)
                        continue;

                    string normalizedSymbol = symbol;
                    if (StringSubstr(Symbol(), StringLen(Symbol()) - 1, 1) == ".")
                    {
                        normalizedSymbol = symbol + ".";
                    }
                    if (StringFind(Symbol(), normalizedSymbol) >= 0)
                    {
                        symbol = Symbol();
                        double sl = hasSL && ArraySize(stop_values) > 0 ? stop_values[0] : 0;
                        double tp = hasTP && ArraySize(tp_values) > 0 ? tp_values[0] : 0;
                        double lotSize = 0.1;
                        bool success = false;

                        if (orderType == "buy" || orderType == "sell")
                        {
                            // Get current round number
                            int currentRound = 1;
                            if(orderType == "buy")
                            {
                                int openBuyTrades = GetOpenBuyTradesCount(symbol);
                                currentRound = (openBuyTrades / activeSettings.MaxBuyTrades) + 1;
                                if(currentRound > 5) currentRound = 5;
                            }
                            else if(orderType == "sell")
                            {
                                int openSellTrades = GetOpenSellTradesCount(symbol);
                                currentRound = (openSellTrades / activeSettings.MaxSellTrades) + 1;
                                if(currentRound > 5) currentRound = 5;
                            }

                            // Get lot size parameters for current round
                            double initialLotBuy, stepDownLotBuy, initialLotSell, stepDownLotSell;
                            double buyStepDistance, sellStepDistance;
                            LoadedSettings currentSettings = activeSettings;
                            GetLotSizeParameters(currentRound, initialLotBuy, stepDownLotBuy, initialLotSell, stepDownLotSell, buyStepDistance, sellStepDistance, currentSettings);

                            Print("canOpenBuy : "+canOpenBuy);
                            Print("Using activeSettings for trade execution:");
                            Print("  InitialLotBuy: ", activeSettings.InitialLotBuy);
                            Print("  MaxBuyTrades: ", activeSettings.MaxBuyTrades);

                            // برای بیداری طلایی، بررسی‌های CanOpenBuyTrade را نادیده می‌گیریم
                            bool canOpenBuyTrade = false;
                            if(signalSource == SOURCE_TYPE_GOLDEN)
                            {
                                if(GoldenMartingale)
                                {
                                    // مارتینگل: فقط نباید سمت مخالف باز باشد
                                    canOpenBuyTrade = !HasOpenPositions(symbol, POSITION_TYPE_SELL);
                                }
                                else
                                {
                                    // بدون مارتینگل: علاوه بر سمت مخالف، نباید بیداری BUY دیگری باز باشد
                                    canOpenBuyTrade = !HasOpenPositions(symbol, POSITION_TYPE_SELL) && !HasOpenGoldenPosition(symbol, POSITION_TYPE_BUY);
                                }
                                Print("Golden signal - canOpenBuyTrade (martingale=", GoldenMartingale, ")");
                            }
                            else
                            {
                                // برای aramesh، فقط بررسی می‌کنیم که sell باز نباشد (buy می‌تواند باز باشد)
                                canOpenBuyTrade = !HasOpenPositions(symbol, POSITION_TYPE_SELL) && CanOpenBuyTrade(symbol);
                            }

                            if (orderType == "buy" && canOpenBuyTrade)
                            {
                                Print("buy shod");
                                FindSymbolIndexesBuy(symbol, indexesBuy, 1, signalSource);
                                Print("Buy indexes: ", ArraySize(indexesBuy));
                                
                                if(ArraySize(indexesBuy) > 0)
                                {   
                                    // اگر سیگنال از بیداری طلایی است، از حجم ثابت استفاده کن
                                    if(signalSource == SOURCE_TYPE_GOLDEN)
                                    {
                                        lotSize = GoldenFixedBuyLot;
                                    }
                                    else
                                    {
                                        lotSize = currentLotBuy;
                                    }
                                    
                                    if(useTargets && hasTP)
                                    {
                                    for(int i = 0; i < ArraySize(indexesBuy); i++)
                                    {
                                        int idx = indexesBuy[i];
                                        if (i == ArraySize(indexesBuy) - 1){
                                            if (ArraySize(trends[idx].tp) > 0){
                                                Print("before tp: ", trends[idx].tp[0]);
                                                Print("current tp: ", tp);
                                                if (tp < trends[idx].tp[0]){
                                                    double totalProfit = CalculateTotalProfitForPack(1);
                                                    Print("total profit: ", totalProfit);
                                                    if (totalProfit > 0)
                                                    {
                                                        ArrayResize(trends[idx].tp, ArraySize(tp_values));
                                                        ArrayResize(trends[idx].tpHit, ArraySize(tp_values));
                                                        ArrayResize(trends[idx].stop, ArraySize(stop_values));
                                                        
                                                        for (int j = 0; j < ArraySize(tp_values); j++)
                                                        {
                                                            trends[idx].tp[j] = tp_values[j];
                                                            if (trends[idx].tpHit[j] == false){
                                                                trends[idx].tpHit[j] = false;
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                    }
                                }
                                else
                                {
                                    Print("No matching symbol and pack found for buy.");
                                    // اگر سیگنال از بیداری طلایی است، از حجم ثابت استفاده کن
                                    if(signalSource == SOURCE_TYPE_GOLDEN)
                                    {
                                        lotSize = GoldenFixedBuyLot;
                                    }
                                    else
                                    {
                                        currentLotBuy = initialLotBuy;
                                        lotSize = currentLotBuy;
                                    }
                                }
                                
                                // برای بیداری طلایی از حجم ثابت استفاده می‌کنیم و منطق افزایش حجم را اعمال نمی‌کنیم
                                if(signalSource != SOURCE_TYPE_GOLDEN)
                                {
                                    double maxVolume = 0.0;
                                    for (int i = 0; i < PositionsTotal(); i++)
                                    {
                                        if (PositionGetSymbol(i) == symbol && PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY)
                                        {
                                            double volume = PositionGetDouble(POSITION_VOLUME);
                                            if (volume > maxVolume)
                                            {
                                                maxVolume = volume;
                                            }
                                        }
                                    }

                                    if (lotSize <= maxVolume)
                                    {
                                        lotSize = maxVolume + stepDownLotBuy;
                                    }
                                }
                                Print("lotSize : "+lotSize);
                                if (trade.Buy(lotSize, symbol, 0, 0, 0))
                                {
                                    Print("Buy lot size: ", lotSize);
                                    int ticket = trade.ResultOrder(); 
                                    Print("Order Done"); 
                                    AddTradeToTrend(symbol, orderType, ticket, tp_values, stop_values, signalSource);
                                    success = true;
                                    
                                    // برای بیداری طلایی حجم را افزایش نمی‌دهیم
                                    if(signalSource != SOURCE_TYPE_GOLDEN)
                                    {
                                        currentLotBuy += stepDownLotBuy;
                                        currentLotBuy = NormalizeDouble(currentLotBuy, 2);
                                    }
                                }
                                else
                                {
                                   Print("no buy");
                                }
                                
                                Print("Buy Lot Size After: ", currentLotBuy);
                            }
                            
                            // برای بیداری طلایی، بررسی‌های CanOpenSellTrade را نادیده می‌گیریم
                            bool canOpenSellTrade = false;
                            if(signalSource == SOURCE_TYPE_GOLDEN)
                            {
                                if(GoldenMartingale)
                                {
                                    // مارتینگل: فقط نباید سمت مخالف باز باشد
                                    canOpenSellTrade = !HasOpenPositions(symbol, POSITION_TYPE_BUY);
                                }
                                else
                                {
                                    // بدون مارتینگل: علاوه بر سمت مخالف، نباید بیداری SELL دیگری باز باشد
                                    canOpenSellTrade = !HasOpenPositions(symbol, POSITION_TYPE_BUY) && !HasOpenGoldenPosition(symbol, POSITION_TYPE_SELL);
                                }
                                Print("Golden signal - canOpenSellTrade (martingale=", GoldenMartingale, ")");
                            }
                            else
                            {
                                // برای aramesh، فقط بررسی می‌کنیم که buy باز نباشد (sell می‌تواند باز باشد)
                                canOpenSellTrade = !HasOpenPositions(symbol, POSITION_TYPE_BUY) && CanOpenSellTrade(symbol);
                            }
                            
                            if (orderType == "sell" && canOpenSellTrade)
                            {
                                Print("sell shod");
                                Print("Using activeSettings for sell trade execution:");
                                Print("  InitialLotSell: ", activeSettings.InitialLotSell);
                                Print("  MaxSellTrades: ", activeSettings.MaxSellTrades);
                                FindSymbolIndexesSell(symbol, indexesSell, 2, signalSource);
                                Print("Sell indexes: ", ArraySize(indexesSell));
                                
                                if (ArraySize(indexesSell) > 0)
                                {
                                    // اگر سیگنال از بیداری طلایی است، از حجم ثابت استفاده کن
                                    if(signalSource == SOURCE_TYPE_GOLDEN)
                                    {
                                        lotSize = GoldenFixedSellLot;
                                    }
                                    else
                                    {
                                        lotSize = currentLotSell;
                                    }
                                    
                                    if(useTargets && hasTP)
                                    {
                                    for (int i = 0; i < ArraySize(indexesSell); i++)
                                    {
                                        int idx = indexesSell[i];
                                        if (i == ArraySize(indexesSell) - 1)
                                        {
                                            if (ArraySize(trends[idx].tp) > 0){
                                                Print("before tp: ", trends[idx].tp[0]);
                                                Print("current tp: ", tp);
                                                if (tp > trends[idx].tp[0])
                                                {
                                                    double totalProfit = CalculateTotalProfitForPack(2);
                                                    Print("total profit: ", totalProfit);
                                                    if (totalProfit > 0)
                                                    {
                                                        ArrayResize(trends[idx].tp, ArraySize(tp_values));
                                                        ArrayResize(trends[idx].tpHit, ArraySize(tp_values));
                                                        ArrayResize(trends[idx].stop, ArraySize(stop_values));
                                                        
                                                        for (int j = 0; j < ArraySize(tp_values); j++)
                                                        {
                                                            trends[idx].tp[j] = tp_values[j];
                                                            if (trends[idx].tpHit[j] == false){
                                                                trends[idx].tpHit[j] = false;
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                    }
                                }
                                else
                                {
                                    Print("No matching symbol and pack found for sell.");
                                    // اگر سیگنال از بیداری طلایی است، از حجم ثابت استفاده کن
                                    if(signalSource == SOURCE_TYPE_GOLDEN)
                                    {
                                        lotSize = GoldenFixedSellLot;
                                    }
                                    else
                                    {
                                        currentLotSell = initialLotSell;
                                        lotSize = currentLotSell;
                                    }
                                }
                                
                                // برای بیداری طلایی از حجم ثابت استفاده می‌کنیم و منطق افزایش حجم را اعمال نمی‌کنیم
                                if(signalSource != SOURCE_TYPE_GOLDEN)
                                {
                                    double maxVolume = 0.0;
                                    for (int i = 0; i < PositionsTotal(); i++)
                                    {
                                        if (PositionGetSymbol(i) == symbol && PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_SELL)
                                        {
                                            double volume = PositionGetDouble(POSITION_VOLUME);
                                            if (volume > maxVolume)
                                            {
                                                maxVolume = volume;
                                            }
                                        }
                                    }

                                    if (lotSize <= maxVolume)
                                    {
                                        lotSize = maxVolume + stepDownLotSell;
                                    }
                                }

                                if (trade.Sell(lotSize, symbol, 0, 0, 0))
                                {
                                    Print("Sell lot size: ", lotSize);
                                    int ticket = trade.ResultOrder();
                                    Print("Order Done"); 
                                    AddTradeToTrend(symbol, orderType, ticket, tp_values, stop_values, signalSource);
                                    success = true;
                                    
                                    // برای بیداری طلایی حجم را افزایش نمی‌دهیم
                                    if(signalSource != SOURCE_TYPE_GOLDEN)
                                    {
                                        currentLotSell += stepDownLotSell;
                                        currentLotSell = NormalizeDouble(currentLotSell, 2);
                                    }
                                }
                                else
                                {
                                   Print("no sell");
                                }
                                
                                Print("Sell Lot Size After: ", currentLotSell);
                            }

                            if (success)
                            {
                                FileWrite(output_file_handle, orderData + ",done,open");
                            }
                            else
                            {
                                Print("Failed to open order for " + orderData + GetLastError());
                                if (useTargets)
                                {
                                    if (!hasSL)
                                        Print("Problem with stop loss values.");
                                    if (!hasTP)
                                        Print("Problem with take profit values.");
                                }
                            }
                        }
                        else if(orderType == "buy_exit" || orderType == "sell_exit" || orderType == "buy_stop" || orderType == "sell_stop")
                        {
                            HandleIndicatorExit(symbol, orderType, signalSource);
                            FileWrite(output_file_handle, orderData + ",processed");
                        }
                    }
                }
            }
        }
        if(useTargets){
            checkStop();
            checkTp();
        }
        FileClose(file_handle);
        FileClose(output_file_handle);
        
        // پاک کردن محتوای فایل orders.txt
        int clear_file_handle = FileOpen(FilePath, FILE_WRITE | FILE_ANSI);
        if (clear_file_handle != INVALID_HANDLE)
        {
            FileWrite(clear_file_handle, "");
            FileClose(clear_file_handle);
        }
        else
        {
            Print("Error: Failed to clear orders file.");
        }
    }
    else
    {
        Print("Error: Failed to open file. Check the file path and permissions.");
    }
}

void OnTradeTransaction(const MqlTradeTransaction &trans, const MqlTradeRequest &request, const MqlTradeResult &result)
{
    if(trans.type == TRADE_TRANSACTION_DEAL_ADD)
    {
        // بررسی نوع معامله که نشان دهد یک موقعیت بسته شده است
        if(trans.deal_type == DEAL_TYPE_SELL || trans.deal_type == DEAL_TYPE_BUY)
        {
           ulong ticket = StringToInteger(trans.position);
           // بررسی اینکه آیا معامله با این ticket دیگر باز نیست
           Print("ulong "+ticket);
           if(!PositionSelectByTicket(ticket)) // موقعیت دیگر باز نیست
           {
              Print(trans.position);
              int where = 0;
              int sourceFilter = -1;
               for (int i = ArraySize(trends) - 1; i >= 0 ; i--)
              {
                  if(trends[i].ticket == trans.position){
                    int pack = trends[i].pack;
                    sourceFilter = (int)trends[i].source;
                    Print("Close All Position");
                    Print("Trend Pack: "+trends[i].pack);
                    Print("Trend Ticket : "+trends[i].ticket);

                    // بررسی سود/ضرر معامله بسته شده
                    double dealProfit = 0.0;
                    if(HistorySelectByPosition(ticket))
                    {
                        int deals = HistoryDealsTotal();
                        for(int j = 0; j < deals; j++)
                        {
                            ulong dealTicket = HistoryDealGetTicket(j);
                            if(HistoryDealGetInteger(dealTicket, DEAL_POSITION_ID) == ticket)
                            {
                                dealProfit += HistoryDealGetDouble(dealTicket, DEAL_PROFIT);
                            }
                        }
                    }
                    
                    // اگر معامله با ضرر بسته شده، تنبیه فعال شود
                    if(dealProfit < 0 && PunishTimeMinutes > 0)
                    {
                        punishCooldownUntil = TimeCurrent() + (PunishTimeMinutes * 60);
                        Print("Punishment cooldown active for ", PunishTimeMinutes, " minutes due to individual trade loss. Deal Profit: ", dealProfit);
                    }

                    if(pack == 1)
                    {
                        canOpenBuy = false;
                        Print("Resetting canOpenBuy to false after closing Buy position");
                    }
                    else if(pack == 2)
                    {
                        canOpenSell = false;
                        Print("Resetting canOpenSell to false after closing Sell position");
                    }

                    ArrayRemove(trends,i,1);
                    where = pack;
                  }
                  
              }
              if (where != 0){
                 CloseAllPositionsForPack(where, sourceFilter);
              }
           }
        }
    }
}

bool IsLineProcessed(string orderData, int output_file_handle)
{
    // از ابتدای فایل شروع به خواندن می‌کنیم
    FileSeek(output_file_handle, 0, SEEK_SET);
    
    while (!FileIsEnding(output_file_handle))
    {
        string processedLine = FileReadString(output_file_handle);
        if (processedLine == orderData + ",done,open")
        {
            return true;
        }
    }
    return false;
}

void FindSymbolIndexesBuy(string symbol, int& indexesBuy[], int pack, int sourceFilter = -1)
{
    for(int i = 0; i < ArraySize(trends); i++)
    {
        if(trends[i].symbol == symbol && trends[i].pack == pack && (sourceFilter == -1 || trends[i].source == sourceFilter))
        {
            ArrayResize(indexesBuy, ArraySize(indexesBuy) + 1);
            indexesBuy[ArraySize(indexesBuy) - 1] = i;
        }
    }
}

void FindSymbolIndexesSell(string symbol, int& indexesSell[], int pack, int sourceFilter = -1)
{
    for(int i = 0; i < ArraySize(trends); i++)
    {
        if(trends[i].symbol == symbol && trends[i].pack == pack && (sourceFilter == -1 || trends[i].source == sourceFilter))
        {
            ArrayResize(indexesSell, ArraySize(indexesSell) + 1);
            indexesSell[ArraySize(indexesSell) - 1] = i;
        }
    }
}

void AddTradeToTrend(string symbol, string orderType, int ticket, double &tp_values[], double &stop_values[], SignalSourceType source)
{
    TrendInfo newTrend;
    newTrend.symbol = symbol;
    newTrend.order = orderType;
    newTrend.ticket = IntegerToString(ticket);
    newTrend.source = source;
    if(useTargets)
    {
        ArrayResize(newTrend.tp, ArraySize(tp_values));
        ArrayResize(newTrend.tpHit, ArraySize(tp_values));
        ArrayResize(newTrend.stop, 1);
    }
    else
    {
        ArrayResize(newTrend.tp, 0);
        ArrayResize(newTrend.tpHit, 0);
        ArrayResize(newTrend.stop, 0);
    }
    
    // Simplified pack assignment: 1 for buy, 2 for sell
    if (orderType == "buy") {
        newTrend.pack = 1;
    }
    else if (orderType == "sell") {
        newTrend.pack = 2;
    }

    if(useTargets)
    {
        for(int i = 0; i < ArraySize(tp_values); i++)
        {
            newTrend.tp[i] = tp_values[i];
            newTrend.tpHit[i] = false;
        }
        if(ArraySize(newTrend.stop) > 0)
            newTrend.stop[0] = 0.0;
    }
    
    ArrayResize(trends, ArraySize(trends) + 1);
    trends[ArraySize(trends) - 1] = newTrend;

    // After opening a trade, disable the opposite side to avoid simultaneous buy/sell
    if(newTrend.pack == 1)
    {
        canOpenSell = false;
    }
    else if(newTrend.pack == 2)
    {
        canOpenBuy = false;
    }
}

double CalculateTotalProfitForPack(int pack, int sourceFilter = -1)
{
    double totalProfit = 0.0;

    for(int i = 0; i < ArraySize(trends); i++)
    {
        Print(trends[i].pack);
        Print(pack);
        if(trends[i].pack == pack && (sourceFilter == -1 || trends[i].source == sourceFilter))
        {
            // گرفتن اطلاعات معامله با استفاده از ticket
            ulong ticket = StringToInteger(trends[i].ticket);
            Print(ticket);
            if (PositionSelectByTicket(ticket))
            {
                double profit = PositionGetDouble(POSITION_PROFIT);
                double volume = PositionGetDouble(POSITION_VOLUME);
                double zarb = volume / 0.01;
                double com = zarb * comision;
                double profits = profit - com;
                totalProfit += profits;
            }
        }
    }

    return totalProfit;
}

void checkTp()
{
   if(!useTargets) return;
   double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID); // قیمت فعلی

   for(int i = 0; i < ArraySize(trends); i++)
   {
      ulong ticket = StringToInteger(trends[i].ticket);
      if (PositionSelectByTicket(ticket)) // بررسی معامله‌ای با ticket
      {
         int pack = trends[i].pack; // بسته مرتبط با معامله

         // ابتدا tpLevels را بدون مقداردهی تعریف می‌کنیم
         double tpLevels[];

         // بررسی کنیم که آیا حد سودهایی در معامله وجود دارد
         if (ArraySize(trends[i].tp) > 0) // بررسی وجود حد سودها
         {
            // تغییر اندازه tpLevels به اندازه تعداد حد سودهای معامله
            ArrayResize(tpLevels, ArraySize(trends[i].tp));
            
            // کپی کردن مقادیر حد سودها به tpLevels
            for (int k = 0; k < ArraySize(trends[i].tp); k++)
            {
               tpLevels[k] = trends[i].tp[k]; // کپی کردن حد سودها
            }

            // چک کردن اگر قیمت به یک حد سود رسیده باشد
            for(int tpIndex = 0; tpIndex < ArraySize(tpLevels); tpIndex++)
            {
               bool isLastTP = (tpIndex == ArraySize(tpLevels) - 1); // بررسی اگر آخرین TP است
               ArrayResize(trends[i].tpHit, tpIndex + 1);
               if (!trends[i].tpHit[tpIndex]) // اگر هنوز به این TP نرسیده‌ایم
               {

               if (pack == 1 && currentPrice >= tpLevels[tpIndex]) // فقط برای خرید
               {
                  double newStopLevel;

                  // بررسی اینکه آیا حد ضرر فعلی وجود ندارد
                  double currentSL = trends[i].stop[0];
                  
                  if (currentSL == 0.0)
                  {
                     // اگر بار اول است و حد ضرر ندارد، حد ضرر را با تابع CalculateTotalProfitForPackWhereZero تنظیم می‌کنیم
                     newStopLevel = CalculateTotalProfitForPackWhereZero(pack);
                     Print("First time TP hit, setting SL to zero-profit level: ", DoubleToString(newStopLevel, 2));
                  }
                  else
                  {
                     if (tpIndex == 0){
                        newStopLevel = CalculateTotalProfitForPackWhereZero(pack);
                     }else{
                        newStopLevel = tpLevels[tpIndex - 1]; 
                     }
                  }
                  // بروزرسانی حد ضرر برای تمام معاملات آن پک
                  for (int j = 0; j < ArraySize(trends); j++)
                  {
                     Print("StopLoss : "+newStopLevel);
                     if (trends[j].pack == pack) // معاملات متعلق به همان پک
                     {
                        double totalp = 0.0;
                        ulong tkt = StringToInteger(trends[j].ticket);
                        if (PositionSelectByTicket(tkt))
                        {
                                 currentSL = PositionGetDouble(POSITION_SL); // گرفتن حد ضرر فعلی

                                 double volume = PositionGetDouble(POSITION_VOLUME); 
                                 ArrayResize(trends[j].stop, 1);
                                 trends[j].stop[0] = newStopLevel;
                                 // بستن کل حجم معامله در صورت رسیدن به TP آخر
                                 if (isLastTP)
                                 {
                                    totalp = CalculateTotalProfitForPack(trends[j].pack);
                                    if (totalp > 0){
                                       bool closeResult = trade.PositionClose(tkt); // بستن کل معامله
                                       if (closeResult)
                                          Print("Full position closed for ticket: ", tkt);
                                       else
                                          Print("Failed to close full position for ticket: ", tkt);
                                    }
                                    
                                 }
                                 else
                                 {
                                            totalp = CalculateTotalProfitForPack(trends[j].pack);
                                            if (totalp > 0){
                                               double currentVolume = PositionGetDouble(POSITION_VOLUME); // گرفتن حجم فعلی معامله
                                               double minVolume = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN); // حداقل حجم مجاز
                                               double volumeToClose = NormalizeDouble(volume * darsad, 2);
                                               Print("current : "+volume);
                                               Print("min : " +minVolume);
                                               Print("voloume to close : "+volumeToClose);
                                               // اگر حجم باقی‌مانده کمتر از حداقل حجم بود، به جای 25 درصد حداقل حجم را کم کن
                                               if (volumeToClose < minVolume)
                                               {
                                                   volumeToClose = minVolume; // به اندازه حداقل حجم معامله کن
                                               }
                                               if(volumeToClose < volume){
                                                  Print(volumeToClose);
                                                  bool closeResult = trade.PositionClosePartial(tkt, volumeToClose); // بستن بخشی از معامله
                                                  if (closeResult)
                                                      Print(volumeToClose, " of volume closed for ticket: ", tkt);
                                                  else
                                                      Print("Failed to close partial volume for ticket: ", tkt);
                                               }
                                               
                                            }
                                            
                                 }
                                 Print("stop is : "+trends[j].stop[0]);
                                 for (int s = 0; s < ArraySize(trends); s++){
                                        if (trends[s].pack == pack){
                                            ArrayResize(trends[s].tpHit, tpIndex + 1);
                                            trends[s].tpHit[tpIndex] = true;
                                        }
                                     }
                                 
                                 

                           
                        }
                     }
                  }
               }
               else if (pack == 2 && currentPrice <= tpLevels[tpIndex]) // فقط برای فروش
               {
                  double newStopLevel;
                  double temporarySL = currentPrice + 2000 * _Point;
                  // بررسی اینکه آیا حد ضرر فعلی وجود ندارد
                  double currentSL = trends[i].stop[0];
                  if (currentSL == 0.0)
                  {
                     // اگر بار اول است و حد ضرر ندارد، حد ضرر را با تابع CalculateTotalProfitForPackWhereZero تنظیم می‌کنیم
                     newStopLevel = CalculateTotalProfitForPackWhereZero(pack);
                     Print("First time TP hit, setting SL to zero-profit level: ", DoubleToString(newStopLevel, 2));
                  }
                  else
                  {
                     // اگر قبلاً حد ضرر داشت، حد ضرر را به سطح TP قبلی تنظیم می‌کنیم
                     if (tpIndex == 0){
                        newStopLevel = CalculateTotalProfitForPackWhereZero(pack);
                     }else{
                        newStopLevel = tpLevels[tpIndex - 1]; 
                     }
                     
                  }
                  // بروزرسانی حد ضرر برای تمام معاملات آن پک
                  for (int j = 0; j < ArraySize(trends); j++)
                  {
                     Print("StopLoss : "+newStopLevel);
                     if (trends[j].pack == pack)
                     {
                        double totalp = 0.0;
                        ulong tkt = StringToInteger(trends[j].ticket);
                        if (PositionSelectByTicket(tkt))
                        {
                           currentSL = PositionGetDouble(POSITION_SL); // گرفتن حد ضرر فعلی
                                double volume = PositionGetDouble(POSITION_VOLUME); 
                                ArrayResize(trends[j].stop, 1);
                                trends[j].stop[0] = newStopLevel;
                                 if (isLastTP)
                                 {
                                    totalp = CalculateTotalProfitForPack(trends[j].pack);
                                    if (totalp > 0){
                                       bool closeResult = trade.PositionClose(tkt); // بستن کل معامله
                                       if (closeResult)
                                          Print("Full position closed for ticket: ", tkt);
                                       else
                                          Print("Failed to close full position for ticket: ", tkt);
                                    }
                                    
                                 }
                                 else
                                 {
                                            totalp = CalculateTotalProfitForPack(trends[j].pack);
                                            if (totalp > 0){
                                               double currentVolume = PositionGetDouble(POSITION_VOLUME); // گرفتن حجم فعلی معامله
                                               double minVolume = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN); // حداقل حجم مجاز
                                               double volumeToClose = NormalizeDouble(volume * darsad, 2);
                                               Print("current : "+volume);
                                               Print("min : " +minVolume);
                                               Print("voloume to close : "+volumeToClose);
                                               // اگر حجم باقی‌مانده کمتر از حداقل حجم بود، به جای 25 درصد حداقل حجم را کم کن
                                               if (volumeToClose < minVolume)
                                               {
                                                   volumeToClose = minVolume; // به اندازه حداقل حجم معامله کن
                                               }
                                               if(volumeToClose < volume){
                                                  Print(volumeToClose);
                                                  bool closeResult = trade.PositionClosePartial(tkt, volumeToClose); // بستن بخشی از معامله
                                                  if (closeResult)
                                                      Print(volumeToClose, " of volume closed for ticket: ", tkt);
                                                  else
                                                      Print("Failed to close partial volume for ticket: ", tkt);
                                                  }
                                               
                                            }
                                     }
                                     Print("stop is : "+trends[j].stop[0]);
                                     for (int s = 0; s < ArraySize(trends); s++){
                                        if (trends[s].pack == pack){
                                            ArrayResize(trends[s].tpHit, tpIndex + 1);
                                            trends[s].tpHit[tpIndex] = true;
                                        }
                                     }
                                
                           
                        }
                     }
                  }
               }
               }
            }
         }
      }
   }
}

double CalculateTotalProfitForPackWhereZero(int pack, int sourceFilter = -1)
{
    double totalVolume = 0.0;
    double weightedPriceSum = 0.0;
    double point = SymbolInfoDouble(_Symbol, SYMBOL_POINT); // ارزش هر پی

    for(int i = 0; i < ArraySize(trends); i++)
    {
        Print(trends[i].pack);
        Print(pack);
        if(trends[i].pack == pack && (sourceFilter == -1 || trends[i].source == sourceFilter))
        {
            // گرفتن اطلاعات معامله با استفاده از ticket
            ulong ticket = StringToInteger(trends[i].ticket);
            if (PositionSelectByTicket(ticket))
            {
                double openPrice = PositionGetDouble(POSITION_PRICE_OPEN); // قیمت ورود
                double volume = PositionGetDouble(POSITION_VOLUME);         // حجم معامله
                int type = PositionGetInteger(POSITION_TYPE);               // نوع معامله (خرید/فروش)

                // محاسبه سهم هر معامله برای مجموع سود
                if(type == POSITION_TYPE_BUY)
                {
                    weightedPriceSum += openPrice * volume; // برای خرید
                }
                else if(type == POSITION_TYPE_SELL)
                {
                    weightedPriceSum += (2 * SymbolInfoDouble(_Symbol, SYMBOL_BID) - openPrice) * volume;
                }

                totalVolume += volume;
            }
        }
    }

    if(totalVolume > 0)
    {
        double zeroProfitPrice = weightedPriceSum / totalVolume;
        Print("The price for zero total profit: ", DoubleToString(zeroProfitPrice, 2));
        return zeroProfitPrice;
    }
    else
    {
        Print("No positions found for the selected pack.");
        return 0;
    }
}

bool CloseAllPositionsForPackAdvanced(int pack, int sourceFilter = -1)
{
    double packProfitBefore = CalculateTotalProfitForPack(pack, sourceFilter); // محاسبه نتیجه پک قبل از بستن
    bool closedAny = false;
    // First attempt to close positions from trends array
    for (int i = 0; i < ArraySize(trends); i++)
    {
        if (trends[i].pack == pack && (sourceFilter == -1 || trends[i].source == sourceFilter))
        {
            ulong ticket = StringToInteger(trends[i].ticket);

            if (PositionSelectByTicket(ticket))
            {
                double lotSize = PositionGetDouble(POSITION_VOLUME);
                if(trade.PositionClose(ticket, lotSize))
                {
                    Print("Closed position for ticket: ", ticket);
                    closedAny = true;
                }
                else
                {
                    Print("Failed to close position for ticket: ", ticket, " error: ", GetLastError());
                }
            }
        }
    }
    
    // Additional check to ensure all positions are closed with source filter
    for (int i = PositionsTotal() - 1; i >= 0; i--)
    {
        if (PositionGetSymbol(i) == _Symbol)
        {
            ENUM_POSITION_TYPE posType = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
            
            // Check if position type matches the pack (1 for buy, 2 for sell)
            if ((pack == 1 && posType == POSITION_TYPE_BUY) || 
                (pack == 2 && posType == POSITION_TYPE_SELL))
            {
                ulong ticket = PositionGetTicket(i);
                // بررسی اینکه آیا ticket متعلق به source مورد نظر است
                if(IsTicketFromSource(ticket, sourceFilter))
                {
                    double lotSize = PositionGetDouble(POSITION_VOLUME);
                    if(trade.PositionClose(ticket, lotSize))
                    {
                        Print("Closed remaining position for ticket: ", ticket, " (source filter: ", sourceFilter, ")");
                        closedAny = true;
                    }
                    else
                    {
                        Print("Failed to close remaining position for ticket: ", ticket, " error: ", GetLastError());
                    }
                }
            }
        }
    }
    
    // بازنشانی حجم معاملات پس از بستن همه پوزیشن‌های یک پک
    bool hasRemaining = HasOpenPositionsForPack(pack, sourceFilter);

    if (closedAny && !hasRemaining)
    {
        if (pack == 1)
        {
            currentLotBuy = InitialLotBuy;
            Print("Reset Buy Lot Size to initial value: ", currentLotBuy);
        }
        else if (pack == 2)
        {
            currentLotSell = InitialLotSell;
            Print("Reset Sell Lot Size to initial value: ", currentLotSell);
        }
    }
    
    // فعال‌سازی تنبیه در صورت ضرر پک
    if (closedAny && !hasRemaining && PunishTimeMinutes > 0 && packProfitBefore < 0)
    {
        punishCooldownUntil = TimeCurrent() + (PunishTimeMinutes * 60);
        Print("Punishment cooldown active for ", PunishTimeMinutes, " minutes due to pack loss. Pack: ", pack);
    }

    return closedAny;
}

bool CloseAllPositionsForPackAsync(int pack, int sourceFilter = -1)
{
    double packProfitBefore = CalculateTotalProfitForPack(pack, sourceFilter);
    bool closedAny = false;
    ulong tickets[];

    // جمع‌آوری تیکت‌ها بر اساس trends و فیلتر منبع
    for (int i = 0; i < ArraySize(trends); i++)
    {
        if (trends[i].pack == pack && (sourceFilter == -1 || trends[i].source == sourceFilter))
        {
            ulong ticket = StringToInteger(trends[i].ticket);
            ArrayResize(tickets, ArraySize(tickets) + 1);
            tickets[ArraySize(tickets) - 1] = ticket;
        }
    }

    // در صورت نبود تیکت، از لیست تمام پوزیشن‌ها با فیلتر source استفاده کن
    if (ArraySize(tickets) == 0)
    {
        for (int i = PositionsTotal() - 1; i >= 0; i--)
        {
            if (PositionGetSymbol(i) == _Symbol)
            {
                ENUM_POSITION_TYPE posType = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
                if ((pack == 1 && posType == POSITION_TYPE_BUY) ||
                    (pack == 2 && posType == POSITION_TYPE_SELL))
                {
                    ulong ticket = PositionGetTicket(i);
                    // بررسی اینکه آیا ticket متعلق به source مورد نظر است
                    if(IsTicketFromSource(ticket, sourceFilter))
                    {
                        ArrayResize(tickets, ArraySize(tickets) + 1);
                        tickets[ArraySize(tickets) - 1] = ticket;
                    }
                }
            }
        }
    }

    if (ArraySize(tickets) == 0)
    {
        Print("No positions found for pack ", pack, " (source filter: ", sourceFilter, ") to close asynchronously.");
        return false;
    }

    trade.SetAsyncMode(true);
    for (int j = 0; j < ArraySize(tickets); j++)
    {
        ulong tkt = tickets[j];
        if (PositionSelectByTicket(tkt))
        {
            double lotSize = PositionGetDouble(POSITION_VOLUME);
            if (trade.PositionClose(tkt, lotSize))
            {
                closedAny = true;
            }
            else
            {
                Print("Failed to close position asynchronously. Ticket: ", tkt, " Error: ", GetLastError());
            }
        }
    }
    trade.SetAsyncMode(false);

    // انتظار برای بسته شدن پوزیشن‌ها
    ulong start = GetTickCount64();
    while (true)
    {
        int remaining = 0;
        for (int k = 0; k < ArraySize(tickets); k++)
        {
            if (PositionSelectByTicket(tickets[k]))
                remaining++;
        }
        if (remaining == 0)
            break;
        if (GetTickCount64() - start > 3000)
        {
            Print("Async close timeout for pack ", pack, ". Remaining positions: ", remaining);
            break;
        }
        Sleep(50);
    }

    // تلاش برای بستن پوزیشن‌های باقی‌مانده با فیلتر source
    for (int i = PositionsTotal() - 1; i >= 0; i--)
    {
        if (PositionGetSymbol(i) == _Symbol)
        {
            ENUM_POSITION_TYPE posType = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
            if ((pack == 1 && posType == POSITION_TYPE_BUY) ||
                (pack == 2 && posType == POSITION_TYPE_SELL))
            {
                ulong ticket = PositionGetTicket(i);
                // بررسی اینکه آیا ticket متعلق به source مورد نظر است
                if(IsTicketFromSource(ticket, sourceFilter))
                {
                    double lotSize = PositionGetDouble(POSITION_VOLUME);
                    if (trade.PositionClose(ticket, lotSize))
                    {
                        Print("Closed remaining position after async attempt. Ticket: ", ticket, " (source filter: ", sourceFilter, ")");
                        closedAny = true;
                    }
                    else
                    {
                        Print("Failed to close remaining position after async attempt. Ticket: ", ticket, " Error: ", GetLastError());
                    }
                }
            }
        }
    }

    bool hasRemaining = HasOpenPositionsForPack(pack, sourceFilter);

    if (closedAny && !hasRemaining)
    {
        if (pack == 1)
        {
            currentLotBuy = InitialLotBuy;
            Print("Reset Buy Lot Size to initial value: ", currentLotBuy);
        }
        else if (pack == 2)
        {
            currentLotSell = InitialLotSell;
            Print("Reset Sell Lot Size to initial value: ", currentLotSell);
        }
    }

    if (closedAny && !hasRemaining && PunishTimeMinutes > 0 && packProfitBefore < 0)
    {
        punishCooldownUntil = TimeCurrent() + (PunishTimeMinutes * 60);
        Print("Punishment cooldown active for ", PunishTimeMinutes, " minutes due to pack loss. Pack: ", pack);
    }

    return closedAny;
}

bool CloseAllPositionsForPack(int pack, int sourceFilter = -1)
{
    if (CloseMode == CLOSEMODE_ASYNC)
        return CloseAllPositionsForPackAsync(pack, sourceFilter);
    return CloseAllPositionsForPackAdvanced(pack, sourceFilter);
}

bool HasOpenPositionsForPack(int pack, int sourceFilter = -1)
{
    for(int i = 0; i < ArraySize(trends); i++)
    {
        if(trends[i].pack == pack && (sourceFilter == -1 || trends[i].source == sourceFilter))
        {
            ulong ticket = StringToInteger(trends[i].ticket);
            if(PositionSelectByTicket(ticket))
                return true;
        }
    }
    return false;
}

//+------------------------------------------------------------------+
//| بررسی اینکه آیا یک ticket متعلق به source خاصی است یا نه      |
//+------------------------------------------------------------------+
bool IsTicketFromSource(ulong ticket, int sourceFilter)
{
    if(sourceFilter == -1)
        return true; // اگر فیلتر -1 باشد، همه را قبول می‌کنیم
    
    string ticketStr = IntegerToString(ticket);
    for(int i = 0; i < ArraySize(trends); i++)
    {
        if(trends[i].ticket == ticketStr)
        {
            return (trends[i].source == sourceFilter);
        }
    }
    return false; // اگر ticket در trends پیدا نشد، false برمی‌گردانیم
}

void HandleIndicatorExit(const string symbol, const string orderType, SignalSourceType source)
{
    int targetPack = (orderType == "buy_exit" || orderType == "buy_stop") ? 1 : 2;
    
    // انتخاب مود مدیریت TP و SL بر اساس نوع (بای/سل) برای سیگنال‌های GOLDEN
    GoldenTPSLModeOption goldenTPMode = (targetPack == 1) ? GoldenTPHandlingBuy : GoldenTPHandlingSell;
    GoldenTPSLModeOption goldenSLMode = (targetPack == 1) ? GoldenSLHandlingBuy : GoldenSLHandlingSell;

    // اگر TP یا SL در حالت دلاری ثابت است، خروج اندیکاتوری نادیده گرفته می‌شود
    if(source == SOURCE_TYPE_GOLDEN && (goldenTPMode != GOLDEN_TPSL_FROM_INDICATOR || goldenSLMode != GOLDEN_TPSL_FROM_INDICATOR))
    {
        Print("Ignoring indicator exit for golden source because fixed TP/SL mode is active.");
        return;
    }

    bool closed = false;

    for(int i = ArraySize(trends) - 1; i >= 0; i--)
    {
        if(trends[i].pack == targetPack && trends[i].source == source && trends[i].symbol == symbol)
        {
            ulong ticket = StringToInteger(trends[i].ticket);
            if(PositionSelectByTicket(ticket))
            {
                double lotSize = PositionGetDouble(POSITION_VOLUME);
                if(trade.PositionClose(ticket, lotSize))
                {
                    Print("Closed position due to indicator exit/stop. Ticket: ", ticket, " Type: ", orderType);
                    closed = true;
                }
                else
                {
                    Print("Failed to close position due to indicator exit/stop. Ticket: ", ticket, " Error: ", GetLastError());
                }
            }
        }
    }

    if(closed)
    {
        if(!HasOpenPositionsForPack(targetPack, source))
        {
            if(targetPack == 1)
            {
                currentLotBuy = InitialLotBuy;
                Print("Reset Buy Lot Size to initial value after indicator exit: ", currentLotBuy);
            }
            else if(targetPack == 2)
            {
                currentLotSell = InitialLotSell;
                Print("Reset Sell Lot Size to initial value after indicator exit: ", currentLotSell);
            }
        }
    }
    else
    {
        Print("No matching positions found for indicator exit/stop. Symbol: ", symbol, " Type: ", orderType);
    }
}

void checkStop(){
   if(!useTargets) return;
   double currentPrice = SymbolInfoDouble(_Symbol, SYMBOL_BID); // قیمت فع

   for(int i = 0; i < ArraySize(trends); i++)
   {
      ulong ticket = StringToInteger(trends[i].ticket);
      if (PositionSelectByTicket(ticket)) // بررسی معامله‌ای با ticket
      {
         int pack = trends[i].pack; // بسته مرتبط با معامله
         double totalp = 0.0;
         // بررسی کنیم که آیا حد سودهایی در معامله وجود دارد
         if (ArraySize(trends[i].stop) > 0) // بررسی وجود حد سودها
         {
            if (pack == 1 && currentPrice <= trends[i].stop[0]) // فقط برای خرید
            {
                                    totalp = CalculateTotalProfitForPack(1);
                                    if (totalp > 0){
                                       bool closeResult = trade.PositionClose(ticket); // بستن کل معامله
                                       if (closeResult)
                                          Print("Full position closed for ticket: ", trends[i].ticket);
                                       else
                                          Print("Failed to close full position for ticket: ", trends[i].ticket);
                                    }  
                                    
            }
            if (pack == 2 && currentPrice >= trends[i].stop[0]) // فقط برای فروش
            {
                                    totalp = CalculateTotalProfitForPack(2);
                                    if (totalp > 0){
                                       bool closeResult = trade.PositionClose(ticket); // بستن کل معامله
                                       if (closeResult)
                                          Print("Full position closed for ticket: ", trends[i].ticket);
                                       else
                                          Print("Failed to close full position for ticket: ", trends[i].ticket);
                                    }
                                    
            }
         }
       }
       
    }
}

bool HasOpenPositions(string symbol, ENUM_POSITION_TYPE positionType)
{
    for(int i = 0; i < PositionsTotal(); i++)
    {
        if(PositionGetSymbol(i) == symbol && PositionGetInteger(POSITION_TYPE) == positionType)
            return true;
    }
    return false;
}

//+------------------------------------------------------------------+
//| بررسی اینکه آیا معامله golden از نوع خاصی باز است یا نه        |
//+------------------------------------------------------------------+
bool HasOpenGoldenPosition(string symbol, ENUM_POSITION_TYPE positionType)
{
    for(int i = 0; i < ArraySize(trends); i++)
    {
        if(trends[i].symbol == symbol && trends[i].source == SOURCE_TYPE_GOLDEN)
        {
            ulong ticket = StringToInteger(trends[i].ticket);
            if(PositionSelectByTicket(ticket))
            {
                ENUM_POSITION_TYPE posType = (ENUM_POSITION_TYPE)PositionGetInteger(POSITION_TYPE);
                if(posType == positionType)
                {
                    return true;
                }
            }
        }
    }
    return false;
}

//+------------------------------------------------------------------+
//| بررسی اینکه آیا معامله‌ای باز است |
//+------------------------------------------------------------------+
bool HasAnyOpenPositions()
{
    // بررسی اینکه آیا معامله‌ای در trends باز است
    for(int i = 0; i < ArraySize(trends); i++)
    {
        ulong ticket = StringToInteger(trends[i].ticket);
        if(PositionSelectByTicket(ticket))
        {
            return true;
        }
    }
    return false;
}

//+------------------------------------------------------------------+
//| بررسی اینکه آیا الان در بازه زمانی خالص هستیم (بدون در نظر گرفتن معاملات باز) |
//+------------------------------------------------------------------+
bool IsInTimeRangeOnly()
{
    MqlDateTime dt;
    TimeToStruct(TimeCurrent(), dt);
    int currentHour = dt.hour;
    int currentMinute = dt.min;
    
    // تبدیل زمان فعلی به دقیقه از ابتدای روز
    int currentTimeInMinutes = currentHour * 60 + currentMinute;
    
    // تبدیل زمان شروع به دقیقه از ابتدای روز
    int startTimeInMinutes = startHour * 60 + startMinute;
    
    // تبدیل زمان پایان به دقیقه از ابتدای روز
    int endTimeInMinutes = endHour * 60 + endMinute;
    
    // اگر زمان شروع کمتر از زمان پایان باشد (مثلاً 03:00 تا 15:30)
    if(startTimeInMinutes < endTimeInMinutes)
    {
        if(currentTimeInMinutes >= startTimeInMinutes && currentTimeInMinutes < endTimeInMinutes)
            return true;
    }
    // اگر زمان شروع بیشتر از زمان پایان باشد (مثلاً 22:22 تا 03:00 - از شب تا صبح)
    else if(startTimeInMinutes > endTimeInMinutes)
    {
        if(currentTimeInMinutes >= startTimeInMinutes || currentTimeInMinutes < endTimeInMinutes)
            return true;
    }
    // اگر زمان شروع و پایان برابر باشند (کل 24 ساعت)
    else
    {
        return true;
    }
    
    return false;
}

//+------------------------------------------------------------------+
//| بررسی اینکه آیا الان در بازه زمانی مجاز برای باز کردن معاملات هستیم |
//| اگر خارج از بازه معاملاتی هستیم اما معامله‌ای باز است، اجازه باز کردن معامله جدید می‌دهیم |
//+------------------------------------------------------------------+
bool IsWithinTradingHours()
{
    // اگر در بازه معاملاتی هستیم، اجازه باز کردن معامله جدید می‌دهیم
    if(IsInTimeRangeOnly())
        return true;
    
    // اگر خارج از بازه معاملاتی هستیم اما معامله‌ای باز است، 
    // اجازه باز کردن معامله جدید می‌دهیم تا زمانی که همه معاملات بسته شوند
    if(HasAnyOpenPositions())
    {
        Print("Outside trading hours but open positions exist. Allowing new trades until all positions are closed.");
        return true;
    }
    
    // خارج از بازه معاملاتی و هیچ معامله‌ای باز نیست
    return false;
}

//+------------------------------------------------------------------+
//| بررسی اینکه آیا تازه وارد بازه معاملاتی شده‌ایم و پاک کردن فایل |
//+------------------------------------------------------------------+
void CheckAndClearFileOnTradingStart()
{
    datetime currentTime = TimeCurrent();
    
    // اگر هنوز زمانی ثبت نشده یا حداقل 1 دقیقه گذشته
    if(lastCheckedTime == 0 || (currentTime - lastCheckedTime) >= 60)
    {
        // بررسی اینکه آیا الان در بازه معاملاتی خالص هستیم (بدون در نظر گرفتن معاملات باز)
        bool isNowInTradingHours = IsInTimeRangeOnly();
        
        // بررسی اینکه آیا قبلاً در بازه معاملاتی نبودیم
        bool wasInTradingHours = false;
        if(lastCheckedTime > 0)
        {
            // بررسی زمان قبلی
            MqlDateTime prevDt;
            TimeToStruct(lastCheckedTime, prevDt);
            int prevHour = prevDt.hour;
            int prevMinute = prevDt.min;
            int prevTimeInMinutes = prevHour * 60 + prevMinute;
            
            int startTimeInMinutes = startHour * 60 + startMinute;
            int endTimeInMinutes = endHour * 60 + endMinute;
            
            if(startTimeInMinutes < endTimeInMinutes)
            {
                wasInTradingHours = (prevTimeInMinutes >= startTimeInMinutes && prevTimeInMinutes < endTimeInMinutes);
            }
            else if(startTimeInMinutes > endTimeInMinutes)
            {
                wasInTradingHours = (prevTimeInMinutes >= startTimeInMinutes || prevTimeInMinutes < endTimeInMinutes);
            }
            else
            {
                wasInTradingHours = true;
            }
        }
        
        // اگر تازه وارد بازه معاملاتی شده‌ایم (قبلاً خارج بودیم و الان داخل هستیم)
        // فقط زمانی فایل را پاک می‌کنیم که واقعاً وارد بازه معاملاتی شده باشیم
        if(!wasInTradingHours && isNowInTradingHours)
        {
            // پاک کردن فایل orders.txt
            int clear_file_handle = FileOpen(FilePath, FILE_WRITE | FILE_ANSI);
            if (clear_file_handle != INVALID_HANDLE)
            {
                FileWrite(clear_file_handle, "");
                FileClose(clear_file_handle);
                MqlDateTime dt;
                TimeToStruct(currentTime, dt);
                Print("Cleared old signals from file at trading hours start. Time: ", 
                      IntegerToString(dt.hour), ":", IntegerToString(dt.min));
            }
            else
            {
                Print("Error: Failed to clear orders file at trading start.");
            }
        }
        
        // بروزرسانی آخرین زمان بررسی شده
        lastCheckedTime = currentTime;
    }
}

// New helper functions for trade control
int GetOpenBuyTradesCount(string symbol)
{
    int count = 0;
    for(int i = 0; i < ArraySize(trends); i++)
    {
        if(trends[i].symbol == symbol && trends[i].pack == 1 && PositionSelectByTicket(StringToInteger(trends[i].ticket)))
        {
            count++;
        }
    }
    return count;
}

int GetOpenSellTradesCount(string symbol)
{
    int count = 0;
    for(int i = 0; i < ArraySize(trends); i++)
    {
        if(trends[i].symbol == symbol && trends[i].pack == 2 && PositionSelectByTicket(StringToInteger(trends[i].ticket)))
        {
            count++;
        }
    }
    return count;
}

double GetLastSellPrice(string symbol)
{
    double lastPrice = 0;
    for(int i = 0; i < ArraySize(trends); i++)
    {
        // فقط sell های aramesh را در نظر بگیر (نه golden)
        if(trends[i].symbol == symbol && trends[i].pack == 2 && trends[i].source == SOURCE_TYPE_ARAMESH)
        {
            ulong ticket = StringToInteger(trends[i].ticket);
            if(PositionSelectByTicket(ticket))
            {
                double price = PositionGetDouble(POSITION_PRICE_OPEN);
                if(price > lastPrice)
                {
                    lastPrice = price;
                }
            }
        }
    }
    return lastPrice;
}

double GetLastBuyPrice(string symbol)
{
    double lastPrice = DBL_MAX;
    for(int i = 0; i < ArraySize(trends); i++)
    {
        // فقط buy های aramesh را در نظر بگیر (نه golden)
        if(trends[i].symbol == symbol && trends[i].pack == 1 && trends[i].source == SOURCE_TYPE_ARAMESH)
        {
            ulong ticket = StringToInteger(trends[i].ticket);
            if(PositionSelectByTicket(ticket))
            {
                double price = PositionGetDouble(POSITION_PRICE_OPEN);
                if(price < lastPrice)
                {
                    lastPrice = price;
                }
            }
        }
    }
    return lastPrice == DBL_MAX ? 0 : lastPrice;
}

//+------------------------------------------------------------------+
//| Get total volume for a specific pack                             |
//+------------------------------------------------------------------+
double GetTotalVolumeForPack(int pack, int sourceFilter = -1)
{
    double totalVolume = 0.0;
    
    for(int i = 0; i < ArraySize(trends); i++)
    {
        if(trends[i].pack == pack && (sourceFilter == -1 || trends[i].source == sourceFilter))
        {
            ulong ticket = StringToInteger(trends[i].ticket);
            if(PositionSelectByTicket(ticket))
            {
                double volume = PositionGetDouble(POSITION_VOLUME);
                totalVolume += volume;
            }
        }
    }
    
    return totalVolume;
}

bool CanOpenBuyTrade(string symbol)
{
    if (activeSettings.PunishTimeMinutes > 0 && TimeCurrent() < punishCooldownUntil)
        return false; // در بازه تنبیه معامله‌ای باز نشود
    int openBuyTrades = GetOpenBuyTradesCount(symbol);
    
    // If no trades exist, allow opening trades up to MaxBuyTrades
    if(openBuyTrades == 0)
    {
        currentLotBuy = activeSettings.InitialLotBuy; // Reset to initial lot size for new round
        return true;
    }
    
    // Determine which round we're in (1-5)
    int currentRound = 1;
    int totalTradesInPreviousRounds = 0;
    
    // Check each round's max trades
    if(openBuyTrades >= activeSettings.MaxBuyTrades)
    {
        totalTradesInPreviousRounds += activeSettings.MaxBuyTrades;
        currentRound = 2;
        
        if(openBuyTrades >= totalTradesInPreviousRounds + activeSettings.MaxBuyTrades2)
        {
            totalTradesInPreviousRounds += activeSettings.MaxBuyTrades2;
            currentRound = 3;
            
            if(openBuyTrades >= totalTradesInPreviousRounds + activeSettings.MaxBuyTrades3)
            {
                totalTradesInPreviousRounds += activeSettings.MaxBuyTrades3;
                currentRound = 4;
                
                if(openBuyTrades >= totalTradesInPreviousRounds + activeSettings.MaxBuyTrades4)
                {
                    totalTradesInPreviousRounds += activeSettings.MaxBuyTrades4;
                    currentRound = 5;
                }
            }
        }
    }
    
    // Calculate position in current round
    int positionInRound = openBuyTrades - totalTradesInPreviousRounds;
    
    // Get parameters for current round
    int maxTrades;
    double distance;
    double initialLotBuy, stepDownLotBuy, initialLotSell, stepDownLotSell;
    double buyStepDistance, sellStepDistance;
    
    GetLotSizeParameters(currentRound, initialLotBuy, stepDownLotBuy, initialLotSell, stepDownLotSell, buyStepDistance, sellStepDistance, activeSettings);
    
    // Set lot size based on round and position
    if(positionInRound == 0)
    {
        // Start of new round - use initial lot size
        currentLotBuy = initialLotBuy;
    }
    else
    {
        // Within same round - increment by step
        currentLotBuy = initialLotBuy + (positionInRound * stepDownLotBuy);
    }
    
    Print("Current Round: ", currentRound);
    Print("Position in Round: ", positionInRound);
    Print("Current Lot Size: ", currentLotBuy);
    
    switch(currentRound)
    {
        case 1:
            maxTrades = activeSettings.MaxBuyTrades;
            distance = activeSettings.BuyDistance;
            break;
        case 2:
            maxTrades = activeSettings.MaxBuyTrades2;
            distance = (positionInRound == 0) ? activeSettings.BuyDistance : activeSettings.BuyDistance2;
            break;
        case 3:
            maxTrades = activeSettings.MaxBuyTrades3;
            distance = (positionInRound == 0) ? activeSettings.BuyDistance2 : activeSettings.BuyDistance3;
            break;
        case 4:
            maxTrades = activeSettings.MaxBuyTrades4;
            distance = (positionInRound == 0) ? activeSettings.BuyDistance3 : activeSettings.BuyDistance4;
            break;
        case 5:
            maxTrades = activeSettings.MaxBuyTrades5;
            distance = (positionInRound == 0) ? activeSettings.BuyDistance4 : activeSettings.BuyDistance5;
            break;
        default:
            maxTrades = activeSettings.MaxBuyTrades5;
            distance = activeSettings.BuyDistance5;
    }
    
    // If we're at the start of a new round
    if(positionInRound == 0)
    {
        // If distance is 0, don't apply price conditions
        if(distance == 0)
            return true;
            
        double lastBuyPrice = GetLastBuyPrice(symbol);
        double currentPrice = SymbolInfoDouble(symbol, SYMBOL_BID);
        
        Print("Symbol: ", symbol);
        Print("Last Buy Price: ", lastBuyPrice);
        Print("Current Price: ", currentPrice);
        Print("Dollar Distance: ", distance);
        Print("Required Price: ", lastBuyPrice - distance);
        Print("Current Round: ", currentRound);
        
        // Allow new trades if price has moved down by the specified dollar amount
        return currentPrice <= (lastBuyPrice - distance);
    }
    
    // For trades within the same round, check step distance
    double lastBuyPrice = GetLastBuyPrice(symbol);
    double currentPrice = SymbolInfoDouble(symbol, SYMBOL_BID);
    
    // Allow new trades if price has moved down by the step distance
    return currentPrice <= (lastBuyPrice - buyStepDistance);
}

bool CanOpenSellTrade(string symbol)
{
    if (activeSettings.PunishTimeMinutes > 0 && TimeCurrent() < punishCooldownUntil)
        return false; // در بازه تنبیه معامله‌ای باز نشود
    int openSellTrades = GetOpenSellTradesCount(symbol);
    
    // If no trades exist, allow opening trades up to MaxSellTrades
    if(openSellTrades == 0)
    {
        currentLotSell = activeSettings.InitialLotSell; // Reset to initial lot size for new round
        return true;
    }
    
    // Determine which round we're in (1-5)
    int currentRound = 1;
    int totalTradesInPreviousRounds = 0;
    
    // Check each round's max trades
    if(openSellTrades >= activeSettings.MaxSellTrades)
    {
        totalTradesInPreviousRounds += activeSettings.MaxSellTrades;
        currentRound = 2;
        
        if(openSellTrades >= totalTradesInPreviousRounds + activeSettings.MaxSellTrades2)
        {
            totalTradesInPreviousRounds += activeSettings.MaxSellTrades2;
            currentRound = 3;
            
            if(openSellTrades >= totalTradesInPreviousRounds + activeSettings.MaxSellTrades3)
            {
                totalTradesInPreviousRounds += activeSettings.MaxSellTrades3;
                currentRound = 4;
                
                if(openSellTrades >= totalTradesInPreviousRounds + activeSettings.MaxSellTrades4)
                {
                    totalTradesInPreviousRounds += activeSettings.MaxSellTrades4;
                    currentRound = 5;
                }
            }
        }
    }
    
    // Calculate position in current round
    int positionInRound = openSellTrades - totalTradesInPreviousRounds;
    
    // Get parameters for current round
    int maxTrades;
    double distance;
    double initialLotBuy, stepDownLotBuy, initialLotSell, stepDownLotSell;
    double buyStepDistance, sellStepDistance;
    
    GetLotSizeParameters(currentRound, initialLotBuy, stepDownLotBuy, initialLotSell, stepDownLotSell, buyStepDistance, sellStepDistance, activeSettings);
    
    // Set lot size based on round and position
    if(positionInRound == 0)
    {
        // Start of new round - use initial lot size
        currentLotSell = initialLotSell;
    }
    else
    {
        // Within same round - increment by step
        currentLotSell = initialLotSell + (positionInRound * stepDownLotSell);
    }
    
    Print("Current Round: ", currentRound);
    Print("Position in Round: ", positionInRound);
    Print("Current Lot Size: ", currentLotSell);
    
    switch(currentRound)
    {
        case 1:
            maxTrades = activeSettings.MaxSellTrades;
            distance = activeSettings.SellDistance;
            break;
        case 2:
            maxTrades = activeSettings.MaxSellTrades2;
            distance = (positionInRound == 0) ? activeSettings.SellDistance : activeSettings.SellDistance2;
            break;
        case 3:
            maxTrades = activeSettings.MaxSellTrades3;
            distance = (positionInRound == 0) ? activeSettings.SellDistance2 : activeSettings.SellDistance3;
            break;
        case 4:
            maxTrades = activeSettings.MaxSellTrades4;
            distance = (positionInRound == 0) ? activeSettings.SellDistance3 : activeSettings.SellDistance4;
            break;
        case 5:
            maxTrades = activeSettings.MaxSellTrades5;
            distance = (positionInRound == 0) ? activeSettings.SellDistance4 : activeSettings.SellDistance5;
            break;
        default:
            maxTrades = activeSettings.MaxSellTrades5;
            distance = activeSettings.SellDistance5;
    }
    
    // If we're at the start of a new round
    if(positionInRound == 0)
    {
        // If distance is 0, don't apply price conditions
        if(distance == 0)
            return true;
            
        double lastSellPrice = GetLastSellPrice(symbol);
        double currentPrice = SymbolInfoDouble(symbol, SYMBOL_ASK);
        
        Print("Symbol: ", symbol);
        Print("Last Sell Price: ", lastSellPrice);
        Print("Current Price: ", currentPrice);
        Print("Dollar Distance: ", distance);
        Print("Required Price: ", lastSellPrice + distance);
        Print("Current Round: ", currentRound);
        
        // Allow new trades if price has moved up by the specified dollar amount
        return currentPrice >= (lastSellPrice + distance);
    }
    
    // For trades within the same round, check step distance
    double lastSellPrice = GetLastSellPrice(symbol);
    double currentPrice = SymbolInfoDouble(symbol, SYMBOL_ASK);
    
    // Allow new trades if price has moved up by the step distance
    return currentPrice >= (lastSellPrice + sellStepDistance);
}

void CheckSignals()
{
    int signal_handle = FileOpen(SignalFilePath, FILE_READ | FILE_ANSI);
    if(signal_handle != INVALID_HANDLE)
    {
        string signal = FileReadString(signal_handle);
        FileClose(signal_handle);
        
        string signalDetails[];
        StringSplit(signal, ',', signalDetails);
        
        if(ArraySize(signalDetails) >= 2)
        {
            string symbol = signalDetails[0];
            string type = signalDetails[1];
            SignalSourceType signalSource = SOURCE_TYPE_ARAMESH;
            
            // Parse tp and stop values
            double tp_values[];
            double stop_values[];
            
            for(int i = 2; i < ArraySize(signalDetails); i++)
            {
                string part = signalDetails[i];
                if(StringLen(part) == 0)
                    continue;

                if (StringGetCharacter(part, StringLen(part) - 1) == ';')
                    part = StringSubstr(part, 0, StringLen(part) - 1);

                if(StringFind(part, "source:") == 0)
                {
                    string sourceValue = StringSubstr(part, 7);
                    // حذف ; از انتها در صورت وجود
                    if(StringLen(sourceValue) > 0 && StringGetCharacter(sourceValue, StringLen(sourceValue) - 1) == ';')
                        sourceValue = StringSubstr(sourceValue, 0, StringLen(sourceValue) - 1);
                    
                    // تبدیل به lowercase به صورت دستی
                    string lower = "";
                    for(int k = 0; k < StringLen(sourceValue); k++)
                    {
                        ushort ch = StringGetCharacter(sourceValue, k);
                        if(ch >= 'A' && ch <= 'Z')
                            ch = ch + 32; // تبدیل به lowercase
                        lower = lower + ShortToString(ch);
                    }
                    
                    Print("Found source field: '", sourceValue, "' -> lower: '", lower, "'");
                    if(lower == "golden")
                    {
                        signalSource = SOURCE_TYPE_GOLDEN;
                        Print("signalSource set to GOLDEN");
                    }
                    else
                    {
                        signalSource = SOURCE_TYPE_ARAMESH;
                        Print("signalSource set to ARAMESH (lower='", lower, "')");
                    }
                }
                else if(StringFind(part, "tp:") == 0)
                {
                    string tpString = StringSubstr(part, 3);
                    string tpParts[];
                    StringSplit(tpString, ';', tpParts);
                    
                    ArrayResize(tp_values, ArraySize(tpParts));
                    for(int j = 0; j < ArraySize(tpParts); j++)
                    {
                        tp_values[j] = StringToDouble(tpParts[j]);
                    }
                }
                else if(StringFind(part, "stop:") == 0)
                {
                    string stopString = StringSubstr(part, 5);
                    string stopParts[];
                    StringSplit(stopString, ';', stopParts);
                    
                    ArrayResize(stop_values, ArraySize(stopParts));
                    for(int j = 0; j < ArraySize(stopParts); j++)
                    {
                        stop_values[j] = StringToDouble(stopParts[j]);
                    }
                }
            }

            bool allowGoldenSignals = (GoldenSignalRouting == SIGNAL_SOURCE_GOLDEN_ONLY || GoldenSignalRouting == SIGNAL_SOURCE_BOTH);
            bool allowArameshSignals = (GoldenSignalRouting == SIGNAL_SOURCE_ARAMESH_ONLY || GoldenSignalRouting == SIGNAL_SOURCE_BOTH);

            // Debug: نمایش signalSource
            Print("=== SIGNAL SOURCE DEBUG ===");
            Print("signalSource: ", signalSource == SOURCE_TYPE_GOLDEN ? "GOLDEN" : "ARAMESH");
            Print("allowGoldenSignals: ", allowGoldenSignals);
            Print("allowArameshSignals: ", allowArameshSignals);
            Print("Signal string: ", signal);
            Print("===========================");

            if(signalSource == SOURCE_TYPE_GOLDEN && !allowGoldenSignals)
            {
                Print("Rejecting Golden signal - GoldenSignalRouting does not allow it");
                return;
            }
            if(signalSource == SOURCE_TYPE_ARAMESH && !allowArameshSignals)
            {
                Print("Rejecting Aramesh signal - GoldenSignalRouting does not allow it");
                return;
            }
            
            if (StringSubstr(Symbol(), StringLen(Symbol()) - 1, 1) == "."){
                symbol = symbol + ".";
            }
            if (StringFind(Symbol(), symbol) >= 0)
            {
                symbol = Symbol();
                // Always load settings based on incoming signal regardless of useGreenRedSignals
                // اما برای سیگنال‌های بیداری طلایی، تنظیمات از فایل .set بارگذاری نمی‌شود
                if(type == "green" && !HasOpenPositions(symbol, POSITION_TYPE_SELL) && !HasOpenPositions(symbol, POSITION_TYPE_BUY))
                {
                    Print("=== GREEN SIGNAL RECEIVED ===");
                    Print("signalSource check: ", signalSource == SOURCE_TYPE_GOLDEN ? "GOLDEN" : "ARAMESH");
                    // برای سیگنال‌های بیداری طلایی، تنظیمات از فایل .set بارگذاری نمی‌شود
                    if(signalSource == SOURCE_TYPE_GOLDEN)
                    {
                        Print("Golden signal detected - NOT loading buy.set file");
                        Print("Using GoldenFixedBuyLot: ", GoldenFixedBuyLot);
                    }
                    else
                    {
                        Print("Switching from input settings to buy.set file");
                        Print("Loading buy settings from: ", BuySettingsFile);
                        if(LoadSettingsFromFile(BuySettingsFile, currentBuySettings))
                        {
                            activeSettings = currentBuySettings;
                            Print("Active settings successfully switched to BUY settings from ", BuySettingsFile);
                            
                            // Update current lot sizes based on loaded settings
                            currentLotBuy = activeSettings.InitialLotBuy;
                            currentLotSell = activeSettings.InitialLotSell;
                        }
                        else
                        {
                            Print("Failed to load buy settings from ", BuySettingsFile, " - keeping input settings");
                        }
                    }
                }
                else if(type == "red" && !HasOpenPositions(symbol, POSITION_TYPE_BUY) && !HasOpenPositions(symbol, POSITION_TYPE_SELL))
                {
                    Print("=== RED SIGNAL RECEIVED ===");
                    // برای سیگنال‌های بیداری طلایی، تنظیمات از فایل .set بارگذاری نمی‌شود
                    if(signalSource == SOURCE_TYPE_GOLDEN)
                    {
                        Print("Golden signal detected - NOT loading sell.set file");
                        Print("Using GoldenFixedSellLot: ", GoldenFixedSellLot);
                    }
                    else
                    {
                        Print("Switching from input settings to sell.set file");
                        Print("Loading sell settings from: ", SellSettingsFile);
                        if(LoadSettingsFromFile(SellSettingsFile, currentSellSettings))
                        {
                            activeSettings = currentSellSettings;
                            Print("Active settings successfully switched to SELL settings from ", SellSettingsFile);
                            
                            // Update current lot sizes based on loaded settings
                            currentLotBuy = activeSettings.InitialLotBuy;
                            currentLotSell = activeSettings.InitialLotSell;
                        }
                        else
                        {
                            Print("Failed to load sell settings from ", SellSettingsFile, " - keeping input settings");
                        }
                    }
                }
                
                if(useGreenRedSignals)
                {
                    // Only allow one side: green enables buy and disables sell when no sell open
                    if(type == "green" && !HasOpenPositions(symbol, POSITION_TYPE_SELL))
                    {
                        Print("=== BUY SETTINGS LOADED ===");
                        Print("Current Buy Settings for Round 1:");
                        Print("  InitialLotBuy: ", activeSettings.InitialLotBuy);
                        Print("  StepDownLotBuy: ", activeSettings.StepDownLotBuy);
                        Print("  MaxBuyTrades: ", activeSettings.MaxBuyTrades);
                        Print("  BuyStepDistance1: ", activeSettings.BuyStepDistance1);
                        Print("  BuyDistance: ", activeSettings.BuyDistance);
                        Print("================================");
                        
                        canOpenBuy = true;
                        canOpenSell = false;
                        Print("Green signal received - Enabling Buy trades for ", symbol);
                        
                        // برای بیداری طلایی، بررسی‌های CanOpenBuyTrade را نادیده می‌گیریم و مستقیماً معامله را باز می‌کنیم
                        bool canOpen = false;
                        if(signalSource == SOURCE_TYPE_GOLDEN)
                        {
                            if(GoldenMartingale)
                            {
                                // مارتینگل: فقط سمت مخالف نباید باز باشد
                                canOpen = !HasOpenPositions(symbol, POSITION_TYPE_SELL);
                            }
                            else
                            {
                                // بدون مارتینگل: علاوه بر سمت مخالف، نباید بیداری BUY دیگری باز باشد
                                canOpen = !HasOpenPositions(symbol, POSITION_TYPE_SELL) && !HasOpenGoldenPosition(symbol, POSITION_TYPE_BUY);
                                if(HasOpenGoldenPosition(symbol, POSITION_TYPE_BUY))
                                {
                                    Print("Golden buy position already exists - ignoring new golden buy signal");
                                }
                            }
                            Print("Golden signal - canOpen buy (martingale=", GoldenMartingale, ")");
                        }
                        else
                        {
                            canOpen = !HasOpenPositions(symbol, POSITION_TYPE_BUY) && CanOpenBuyTrade(symbol);
                        }
                        
                        if(canOpen)
                        {
                            // اگر سیگنال از بیداری طلایی است، از حجم ثابت استفاده کن
                            double lotSize;
                            if(signalSource == SOURCE_TYPE_GOLDEN)
                            {
                                lotSize = GoldenFixedBuyLot;
                                Print("Using GoldenFixedBuyLot: ", lotSize);
                            }
                            else
                            {
                                lotSize = activeSettings.InitialLotBuy;
                            }
                            Print("Opening initial buy trade with lot size: ", lotSize);
                            if(trade.Buy(lotSize, symbol, 0, 0, 0))
                            {
                                Print("Initial Buy order placed with lot size: ", lotSize);
                                int ticket = trade.ResultOrder();
                                Print("Initial Buy Order Done");
                                
                                // Use the parsed tp and stop values
                            AddTradeToTrend(symbol, "buy", ticket, tp_values, stop_values, signalSource);
                                
                                // برای بیداری طلایی حجم را افزایش نمی‌دهیم
                                if(signalSource != SOURCE_TYPE_GOLDEN)
                                {
                                    currentLotBuy += activeSettings.StepDownLotBuy;
                                    currentLotBuy = NormalizeDouble(currentLotBuy, 2);
                                }
                            }
                            else
                            {
                                Print("Failed to place initial Buy order: ", GetLastError());
                            }
                        }
                        else
                        {
                            Print("Cannot open buy trade - Max trades reached or price conditions not met");
                        }
                    }
                    // Only allow one side: red enables sell and disables buy when no buy open
                    else if(type == "red" && !HasOpenPositions(symbol, POSITION_TYPE_BUY))
                    {
                        Print("=== SELL SETTINGS LOADED ===");
                        Print("Current Sell Settings for Round 1:");
                        Print("  InitialLotSell: ", activeSettings.InitialLotSell);
                        Print("  StepDownLotSell: ", activeSettings.StepDownLotSell);
                        Print("  MaxSellTrades: ", activeSettings.MaxSellTrades);
                        Print("  SellStepDistance1: ", activeSettings.SellStepDistance1);
                        Print("  SellDistance: ", activeSettings.SellDistance);
                        Print("================================");
                        
                        canOpenSell = true;
                        canOpenBuy = false;
                        Print("Red signal received - Enabling Sell trades for ", symbol);
                        
                        // برای بیداری طلایی، بررسی‌های CanOpenSellTrade را نادیده می‌گیریم و مستقیماً معامله را باز می‌کنیم
                        bool canOpen = false;
                        if(signalSource == SOURCE_TYPE_GOLDEN)
                        {
                            if(GoldenMartingale)
                            {
                                // مارتینگل: فقط سمت مخالف نباید باز باشد
                                canOpen = !HasOpenPositions(symbol, POSITION_TYPE_BUY);
                            }
                            else
                            {
                                // بدون مارتینگل: علاوه بر سمت مخالف، نباید بیداری SELL دیگری باز باشد
                                canOpen = !HasOpenPositions(symbol, POSITION_TYPE_BUY) && !HasOpenGoldenPosition(symbol, POSITION_TYPE_SELL);
                                if(HasOpenGoldenPosition(symbol, POSITION_TYPE_SELL))
                                {
                                    Print("Golden sell position already exists - ignoring new golden sell signal");
                                }
                            }
                            Print("Golden signal - canOpen sell (martingale=", GoldenMartingale, ")");
                        }
                        else
                        {
                            canOpen = !HasOpenPositions(symbol, POSITION_TYPE_SELL) && CanOpenSellTrade(symbol);
                        }
                        
                        if(canOpen)
                        {
                            // اگر سیگنال از بیداری طلایی است، از حجم ثابت استفاده کن
                            double lotSize;
                            if(signalSource == SOURCE_TYPE_GOLDEN)
                            {
                                lotSize = GoldenFixedSellLot;
                                Print("Using GoldenFixedSellLot: ", lotSize);
                            }
                            else
                            {
                                lotSize = activeSettings.InitialLotSell;
                            }
                            Print("Opening initial sell trade with lot size: ", lotSize);
                            if(trade.Sell(lotSize, symbol, 0, 0, 0))
                            {
                                Print("Initial Sell order placed with lot size: ", lotSize);
                                int ticket = trade.ResultOrder();
                                Print("Initial Sell Order Done");
                                
                                // Use the parsed tp and stop values
                            AddTradeToTrend(symbol, "sell", ticket, tp_values, stop_values, signalSource);
                                
                                // برای بیداری طلایی حجم را افزایش نمی‌دهیم
                                if(signalSource != SOURCE_TYPE_GOLDEN)
                                {
                                    currentLotSell += activeSettings.StepDownLotSell;
                                    currentLotSell = NormalizeDouble(currentLotSell, 2);
                                }
                            }
                            else
                            {
                                Print("Failed to place initial Sell order: ", GetLastError());
                            }
                        }
                        else
                        {
                            Print("Cannot open sell trade - Max trades reached or price conditions not met");
                        }
                    }
                }
            }
        }
        
        // پاک کردن فایل سیگنال‌ها
        int clear_handle = FileOpen(SignalFilePath, FILE_WRITE | FILE_ANSI);
        if(clear_handle != INVALID_HANDLE)
        {
            FileWrite(clear_handle, "");
            FileClose(clear_handle);
        }
    }
}

//+------------------------------------------------------------------+
//| Check positions for dollar profit targets                         |
//+------------------------------------------------------------------+
void CheckDollarProfitTargets()
{
    // ابتدا اگر حالت TP/SL ثابت برای GOLDEN فعال است، پک‌های GOLDEN را بررسی و در صورت نیاز می‌بندیم
    // --- GOLDEN BUY: TP و SL جدا ---
    if(GoldenTPHandlingBuy == GOLDEN_TPSL_FIXED_DOLLAR)
    {
        double totalBuyProfitGolden  = CalculateTotalProfitForPack(1, SOURCE_TYPE_GOLDEN);
        double totalBuyVolumeGolden  = GetTotalVolumeForPack(1, SOURCE_TYPE_GOLDEN);

        if(totalBuyVolumeGolden > 0)
        {
            if(totalBuyProfitGolden >= GoldenFixedBuyProfit)
            {
                Print("Golden buy pack reached fixed profit target: ", totalBuyProfitGolden, " >= ", GoldenFixedBuyProfit);
                CloseAllPositionsForPack(1, SOURCE_TYPE_GOLDEN);
                return;
            }

            if(totalBuyProfitGolden <= -GoldenFixedBuyLoss)
            {
                Print("Golden buy pack reached fixed loss target: ", totalBuyProfitGolden, " <= -", GoldenFixedBuyLoss);
                CloseAllPositionsForPack(1, SOURCE_TYPE_GOLDEN);
                return;
            }
        }
    }

    if(GoldenSLHandlingBuy == GOLDEN_TPSL_FIXED_DOLLAR)
    {
        double totalBuyProfitGolden  = CalculateTotalProfitForPack(1, SOURCE_TYPE_GOLDEN);
        double totalBuyVolumeGolden  = GetTotalVolumeForPack(1, SOURCE_TYPE_GOLDEN);

        if(totalBuyVolumeGolden > 0)
        {
            if(totalBuyProfitGolden <= -GoldenFixedBuyLoss)
            {
                Print("Golden buy pack reached fixed loss target: ", totalBuyProfitGolden, " <= -", GoldenFixedBuyLoss);
                CloseAllPositionsForPack(1, SOURCE_TYPE_GOLDEN);
                return;
            }
        }
    }

    // --- GOLDEN SELL: TP و SL جدا ---
    if(GoldenTPHandlingSell == GOLDEN_TPSL_FIXED_DOLLAR)
    {
        double totalSellProfitGolden = CalculateTotalProfitForPack(2, SOURCE_TYPE_GOLDEN);
        double totalSellVolumeGolden = GetTotalVolumeForPack(2, SOURCE_TYPE_GOLDEN);

        if(totalSellVolumeGolden > 0)
        {
            if(totalSellProfitGolden >= GoldenFixedSellProfit)
            {
                Print("Golden sell pack reached fixed profit target: ", totalSellProfitGolden, " >= ", GoldenFixedSellProfit);
                CloseAllPositionsForPack(2, SOURCE_TYPE_GOLDEN);
                return;
            }

            if(totalSellProfitGolden <= -GoldenFixedSellLoss)
            {
                Print("Golden sell pack reached fixed loss target: ", totalSellProfitGolden, " <= -", GoldenFixedSellLoss);
                CloseAllPositionsForPack(2, SOURCE_TYPE_GOLDEN);
                return;
            }
        }
    }

    if(GoldenSLHandlingSell == GOLDEN_TPSL_FIXED_DOLLAR)
    {
        double totalSellProfitGolden = CalculateTotalProfitForPack(2, SOURCE_TYPE_GOLDEN);
        double totalSellVolumeGolden = GetTotalVolumeForPack(2, SOURCE_TYPE_GOLDEN);

        if(totalSellVolumeGolden > 0)
        {
            if(totalSellProfitGolden <= -GoldenFixedSellLoss)
            {
                Print("Golden sell pack reached fixed loss target: ", totalSellProfitGolden, " <= -", GoldenFixedSellLoss);
                CloseAllPositionsForPack(2, SOURCE_TYPE_GOLDEN);
                return;
            }
        }
    }

    // سپس منطق پک‌های Aramesh فقط بر اساس معاملات منبع Aramesh (بدون GOLDEN) اعمال می‌شود

    // --- ARAMESH BUY PACK ---
    int buySourceFilter = SOURCE_TYPE_ARAMESH;
    double totalBuyProfitAramesh  = CalculateTotalProfitForPack(1, buySourceFilter);
    double totalBuyVolumeAramesh  = GetTotalVolumeForPack(1, buySourceFilter);
    
    if(totalBuyVolumeAramesh > 0)
    {
        double requiredBuyProfit;
        if(activeSettings.BuyProfitByLot)
        {
            requiredBuyProfit = (totalBuyVolumeAramesh / activeSettings.BuyLot) * activeSettings.BuyDollar;
        }
        else
        {
            requiredBuyProfit = activeSettings.BuyFixedProfit;
        }
        
        double requiredBuyLoss;
        if(activeSettings.BuyLossByLot)
        {
            requiredBuyLoss = -(totalBuyVolumeAramesh / activeSettings.BuyLossLot) * activeSettings.BuyLossDollar;
        }
        else
        {
            requiredBuyLoss = -activeSettings.MaxBuyLoss;
        }
        
        if(totalBuyProfitAramesh >= requiredBuyProfit)
        {
            Print("Aramesh buy pack reached total profit target: ", totalBuyProfitAramesh, " >= ", requiredBuyProfit);
            CloseAllPositionsForPack(1, SOURCE_TYPE_ARAMESH);
            return;
        }
        
        if(totalBuyProfitAramesh <= requiredBuyLoss)
        {
            Print("Aramesh buy pack reached total loss target: ", totalBuyProfitAramesh, " <= ", requiredBuyLoss);
            CloseAllPositionsForPack(1, SOURCE_TYPE_ARAMESH);
            if(!AllowTradingAfterMaxLoss)
                tradingStoppedAfterMaxLoss = true;
            return;
        }
    }
    
    // --- ARAMESH SELL PACK ---
    int sellSourceFilter = SOURCE_TYPE_ARAMESH;
    double totalSellProfitAramesh = CalculateTotalProfitForPack(2, sellSourceFilter);
    double totalSellVolumeAramesh = GetTotalVolumeForPack(2, sellSourceFilter);
    
    if(totalSellVolumeAramesh > 0)
    {
        double requiredSellProfit;
        if(activeSettings.SellProfitByLot)
        {
            requiredSellProfit = (totalSellVolumeAramesh / activeSettings.SellLot) * activeSettings.SellDollar;
        }
        else
        {
            requiredSellProfit = activeSettings.SellFixedProfit;
        }
        
        double requiredSellLoss;
        if(activeSettings.SellLossByLot)
        {
            requiredSellLoss = -(totalSellVolumeAramesh / activeSettings.SellLossLot) * activeSettings.SellLossDollar;
        }
        else
        {
            requiredSellLoss = -activeSettings.MaxSellLoss;
        }
        
        if(totalSellProfitAramesh >= requiredSellProfit)
        {
            Print("Aramesh sell pack reached total profit target: ", totalSellProfitAramesh, " >= ", requiredSellProfit);
            CloseAllPositionsForPack(2, SOURCE_TYPE_ARAMESH);
            return;
        }
        
        if(totalSellProfitAramesh <= requiredSellLoss)
        {
            Print("Aramesh sell pack reached total loss target: ", totalSellProfitAramesh, " <= ", requiredSellLoss);
            CloseAllPositionsForPack(2, SOURCE_TYPE_ARAMESH);
            if(!AllowTradingAfterMaxLoss)
                tradingStoppedAfterMaxLoss = true;
            return;
        }
    }
}
