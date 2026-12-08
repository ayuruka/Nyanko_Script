-- タイムゾーン取得 -> baset
local t = os.time();
baset = os.difftime(t, os.time(os.date("!*t", t)));
baset = ("%d"):format(baset);

-- ベース値(Hex)作成 -> basex
local x, x2 = ("%08x"):format(baset & 0xffffffff), {};
for t in x:gmatch("%x%x") do
    table.insert(x2, 1, t);
end
basex = "h "..table.concat(x2, " ");

-- ベースアドレス検索関数
local function tryFindBase(rangeFlag, startAddr, endAddr)
    gg.clearResults();
    gg.setRanges(rangeFlag);
    if startAddr and endAddr then
        gg.searchNumber(basex, 1, false, 536870912, startAddr, endAddr);
    else
        gg.searchNumber(basex, 1, false, 536870912);
    end

    if gg.getResultsCount() == 0 then
        return nil;
    end

    gg.refineNumber(gg.getResults(1)[1].value, 1);
    local res = gg.getResults(gg.getResultsCount());

    for i = 1, #res do
        if not res[i+2] then
            return res[i].address;
        end
        local cash = res[i+2].address - res[i+1].address;
        if cash > 0x3000 and cash < 0x4fff and (function()
            gg.clearResults();
            gg.searchNumber(("-256~255;"):rep(2)..("-257~~256;"):rep(2).."-256~255;-256~255::21", 4, false, 2^29, res[i].address, res[i].address + 0x120);
            return gg.getResultsCount() == 6;
        end)() then
            return res[i].address;
        end
    end
    return nil;
end

-- ベースアドレス取得 -> base (複数領域を順に試行)
-- 1. 元の方法: split_config.arm64_v8a.apk:bss
local fs = gg.getRangesList("split_config.arm64_v8a.apk:bss");
if fs[1] then
    base = tryFindBase(-2080896, fs[1].start, fs[1].start + 0x1ffff);
end

-- 2. C_ALLOC (ゲーム更新でここに移動した場合)
if not base then
    base = tryFindBase(4);
end

-- 3. C_HEAP
if not base then
    base = tryFindBase(2);
end

-- 4. C_DATA
if not base then
    base = tryFindBase(8);
end

-- 5. ANONYMOUS
if not base then
    base = tryFindBase(0x10000);
end

-- 6. 検証なしフォールバック (検証パターンが一致しなかった場合)
if not base then
    local fallbackRanges = {4, 2, 8, 0x10000};
    for _, flag in ipairs(fallbackRanges) do
        gg.clearResults();
        gg.setRanges(flag);
        gg.searchNumber(basex, 1, false, 536870912);
        if gg.getResultsCount() > 0 then
            gg.refineNumber(gg.getResults(1)[1].value, 1);
            local res = gg.getResults(gg.getResultsCount());
            if #res >= 2 then
                base = res[1].address;
                break;
            end
        end
    end
end

if not base then
    gg.alert("数値の初期設定に失敗しました。\n1. にゃんこ大戦争を起動してください\n2. GGでプロセスを選択してください\n3. ホーム画面まで進めてから実行してください\n\nそれでも失敗する場合、ゲームバージョンに\nスクリプトが未対応の可能性があります。");
    return false;
end

return base, baset, basex;
