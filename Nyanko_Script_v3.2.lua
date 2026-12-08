--[[Nyanko_Script v3.2 (GitHub only - No auth server)]]
local REPO = "https://github.com/ayuruka/Nyanko_Script/raw/refs/heads/main/funcs/";

local function fetch(name)
    local req = gg.makeRequest(REPO..name);
    if not req or req.code ~= 200 then
        gg.alert("ダウンロード失敗: "..name.."\nコード: "..(req and req.code or "nil").."\nインターネット接続を確認してください");
        return nil;
    end
    return req.content;
end

--[[load modules]]
local secData = fetch("security.lua");
if not secData then return false; end
gg.setVisible(false);

local ok, err = pcall(function()
    exe = load(secData)();
end);
if not ok then
    gg.alert("security.luaの読み込みに失敗しました\n"..tostring(err));
    gg.setVisible(true);
    return false;
end

local setupData = fetch("setup.lua");
if not setupData then gg.setVisible(true); return false; end
local ok2, err2 = pcall(function()
    exe(setupData);
end);
if not ok2 then
    gg.alert("setup.luaの実行に失敗しました\n"..tostring(err2).."\n\nにゃんこ大戦争を起動してからプロセスを選択してください");
    gg.setVisible(true);
    return false;
end

local libData = fetch("library.lua");
if not libData then gg.setVisible(true); return false; end
local ok3, err3 = pcall(function()
    exe(libData);
end);
if not ok3 then
    gg.alert("library.luaの読み込みに失敗しました\n"..tostring(err3));
    gg.setVisible(true);
    return false;
end

--[[variable check]]
if not base or not ns then
    gg.alert("にゃんこ大戦争を起動してください。\nGGでプロセスを選択してから実行してください。");
    gg.setVisible(true);
    os.exit();
end

--[[オフセット探索でネコ缶/XPを検索する関数]]
local catcanOffsets = {-0x128, -0x200, -0x300, -0x100, -0x150, -0x180, -0x250, -0x280, -0x350, -0x400, -0x80, -0x50, 0x0};
local xpOffsets = {0x54, 0x200, 0x100, 0x150, 0x250, 0x300, 0x50, 0x0, -0x50, -0x100};

local function hexStr(val)
    if val < 0 then
        return "-0x"..("%X"):format(-val);
    end
    return "0x"..("%X"):format(val);
end

local function trySearchCatcan(maxVal)
    maxVal = maxVal or 58999;
    for _, offs in ipairs(catcanOffsets) do
        gg.clearResults();
        local searchOk = pcall(function()
            ns.searchValues(2, base, offs, maxVal);
        end);
        if searchOk and gg.getResultsCount() >= 2 then
            local res = gg.getResults(2);
            local decOk, decVal = pcall(function() return ns.decrypt(res); end);
            if decOk and type(decVal) == "number" and decVal >= 0 and decVal <= maxVal then
                return res, offs, decVal;
            end
        end
    end
    return nil, nil, nil;
end

local function trySearchXP(maxVal)
    maxVal = maxVal or 999999999;
    for _, offs in ipairs(xpOffsets) do
        gg.clearResults();
        local searchOk = pcall(function()
            ns.searchValues(4, base, offs, maxVal);
        end);
        if searchOk and gg.getResultsCount() >= 2 then
            local res = gg.getResults(2);
            local decOk, decVal = pcall(function() return ns.decrypt(res); end);
            if decOk and type(decVal) == "number" and decVal >= 0 and decVal <= maxVal then
                return res, offs, decVal;
            end
        end
    end
    return nil, nil, nil;
end

--[[全キャラ解放]]
local charOffsets = {
    0x988D24, 0x9A8D24, 0x9C8D24, 0x9E8D24, 0xA08D24,
    0x968D24, 0x948D24, 0xA28D24, 0xA48D24, 0x928D24,
    0x9960C4, 0x9B60C4, 0x9D60C4, 0x9F60C4, 0xA160C4,
    0x988000, 0x9A8000, 0x9C8000, 0x998D24, 0x9B8D24,
};

local function findCharData()
    -- libnative-lib.so の bss リージョンを取得
    local ranges = gg.getRangesList("libnative-lib.so:bss");
    if not ranges or #ranges == 0 then
        -- bss指定なしでリトライ
        ranges = gg.getRangesList("libnative-lib.so");
        if not ranges or #ranges == 0 then
            return nil, "libnative-lib.so が見つかりません";
        end
        -- Cb (bss) リージョンのみフィルタ
        local bssOnly = {};
        for _, r in ipairs(ranges) do
            if r.state == "Cb" then
                bssOnly[#bssOnly + 1] = r;
            end
        end
        if #bssOnly > 0 then
            ranges = bssOnly;
        end
    end

    local bssStart = ranges[1].start;

    -- 方法1: 既知オフセットを試す
    for _, offs in ipairs(charOffsets) do
        local addr = bssStart + offs;
        -- アドレスがリージョン範囲内か確認
        local inRange = false;
        for _, r in ipairs(ranges) do
            if addr >= r.start and addr + 100 < r["end"] then
                inRange = true;
                break;
            end
        end
        if inRange then
            -- 50個のDWORDを読む
            local check = {};
            for i = 0, 49 do
                check[#check + 1] = {address = addr + i * 4, flags = gg.TYPE_DWORD};
            end
            local readOk, vals = pcall(function() return gg.getValues(check); end);
            if readOk and vals then
                local valid01 = 0;
                local ones = 0;
                local zeros = 0;
                for _, v in ipairs(vals) do
                    if v.value == 0 or v.value == 1 then
                        valid01 = valid01 + 1;
                    end
                    if v.value == 1 then ones = ones + 1; end
                    if v.value == 0 then zeros = zeros + 1; end
                end
                -- キャラデータの特徴: ほぼ0か1で、いくつかは1（基本キャラ）、いくつかは0（未解放）
                if valid01 >= 35 and ones >= 3 and zeros >= 3 then
                    return addr, nil, offs;
                end
            end
        end
    end

    -- 方法2: bssリージョン内でパターン検索
    -- 基本キャラ9体（ネコ～ネコムート相当）が連続して1のパターンを探す
    for _, r in ipairs(ranges) do
        gg.clearResults();
        gg.setRanges(gg.REGION_C_BSS);
        local searchOk = pcall(function()
            gg.searchNumber("1;1;1;1;1;1;1;1;1::40", gg.TYPE_DWORD, false, gg.SIGN_EQUAL, r.start, r["end"]);
        end);
        if searchOk and gg.getResultsCount() > 0 then
            local results = gg.getResults(50);
            for _, hit in ipairs(results) do
                local addr = hit.address;
                -- この位置から前後を確認
                local check = {};
                for i = -5, 54 do
                    check[#check + 1] = {address = addr + i * 4, flags = gg.TYPE_DWORD};
                end
                local readOk2, vals = pcall(function() return gg.getValues(check); end);
                if readOk2 and vals then
                    local valid01 = 0;
                    local ones = 0;
                    local zeros = 0;
                    for _, v in ipairs(vals) do
                        if v.value == 0 or v.value == 1 then
                            valid01 = valid01 + 1;
                        end
                        if v.value == 1 then ones = ones + 1; end
                        if v.value == 0 then zeros = zeros + 1; end
                    end
                    if valid01 >= 40 and ones >= 5 and zeros >= 5 then
                        -- 配列の先頭を探す（前方に0/1でない値が来るまで戻る）
                        local startAddr = addr;
                        for back = 1, 200 do
                            local prevCheck = {};
                            prevCheck[1] = {address = addr - back * 4, flags = gg.TYPE_DWORD};
                            local prevOk, prevVals = pcall(function() return gg.getValues(prevCheck); end);
                            if prevOk and prevVals then
                                local pv = prevVals[1].value;
                                if pv ~= 0 and pv ~= 1 then
                                    startAddr = addr - (back - 1) * 4;
                                    break;
                                end
                                startAddr = addr - back * 4;
                            else
                                startAddr = addr - (back - 1) * 4;
                                break;
                            end
                        end
                        gg.clearResults();
                        return startAddr, nil, "pattern";
                    end
                end
            end
        end
        gg.clearResults();
    end

    return nil, "キャラデータが見つかりません";
end

local function unlockAllCats()
    gg.toast("キャラデータを検索中...");
    local charAddr, errMsg, foundOffs = findCharData();
    if not charAddr then
        gg.alert("全キャラ解放に失敗しました\n\n"..tostring(errMsg)..
            "\n\n対処法:\n・にゃんこ大戦争のホーム画面で実行\n・ゲームを再起動してから再試行");
        return false;
    end

    local offsStr = type(foundOffs) == "number" and hexStr(foundOffs) or tostring(foundOffs);

    -- キャラ数 (にゃんこ大戦争は約750キャラ)
    local NUM_CATS = 750;

    -- 全スロットを読み取り
    local readAll = {};
    for i = 0, NUM_CATS - 1 do
        readAll[#readAll + 1] = {address = charAddr + i * 4, flags = gg.TYPE_DWORD};
    end
    local readOk, allVals = pcall(function() return gg.getValues(readAll); end);
    if not readOk or not allVals then
        gg.alert("キャラデータの読み取りに失敗しました");
        return false;
    end

    local locked = 0;
    local unlocked = 0;
    for _, v in ipairs(allVals) do
        if v.value == 0 then locked = locked + 1; end
        if v.value >= 1 then unlocked = unlocked + 1; end
    end

    -- 確認ダイアログ
    local confirm = gg.alert(
        "キャラデータを発見\n\n"..
        "アドレス: "..("0x%X"):format(charAddr & 0xFFFFFFFF).."\n"..
        "方法: "..offsStr.."\n"..
        "解放済み: "..unlocked.." / "..NUM_CATS.."\n"..
        "未解放: "..locked.." / "..NUM_CATS.."\n\n"..
        "全キャラを解放しますか？\n"..
        "（バトル中は実行しないでください）",
        "解放する", "キャンセル"
    );
    if confirm ~= 1 then
        gg.toast("キャンセルしました");
        return false;
    end

    -- 未解放キャラを解放 (0 → 1)
    local setVals = {};
    for i = 0, NUM_CATS - 1 do
        if allVals[i + 1].value == 0 then
            setVals[#setVals + 1] = {
                address = charAddr + i * 4,
                flags = gg.TYPE_DWORD,
                value = 1
            };
        end
    end

    if #setVals == 0 then
        gg.alert("全キャラが既に解放されています！");
        return true;
    end

    local writeOk, writeErr = pcall(function() gg.setValues(setVals); end);
    if writeOk then
        gg.alert(#setVals.." キャラを解放しました！\n\n"..
            "※ホーム画面に戻ってから\n　キャラ一覧を確認してください\n"..
            "※バトルに入ると反映されます");
        return true;
    else
        gg.alert("書き込みエラー: "..tostring(writeErr));
        return false;
    end
end

--[[キャラ診断モード]]
local function diagnoseChars()
    local log = "=== キャラ解放 診断結果 ===\n\n";

    -- libnative-lib.so リージョン情報
    local ranges = gg.getRangesList("libnative-lib.so");
    if not ranges or #ranges == 0 then
        gg.alert("libnative-lib.so が見つかりません\nにゃんこ大戦争が起動していることを確認してください");
        return;
    end
    log = log.."libnative-lib.so リージョン数: "..#ranges.."\n";
    local bssCount = 0;
    for _, r in ipairs(ranges) do
        if r.state == "Cb" then
            bssCount = bssCount + 1;
            log = log.."  bss["..bssCount.."]: "..("0x%X"):format(r.start & 0xFFFFFFFF)..
                " - "..("0x%X"):format(r["end"] & 0xFFFFFFFF)..
                " ("..math.floor((r["end"] - r.start) / 1024).."KB)\n";
        end
    end
    log = log.."\n";

    -- 各オフセットをテスト
    local bssRanges = gg.getRangesList("libnative-lib.so:bss");
    if bssRanges and #bssRanges > 0 then
        local bssStart = bssRanges[1].start;
        log = log.."bss先頭: "..("0x%X"):format(bssStart & 0xFFFFFFFF).."\n\n";
        log = log.."--- オフセットテスト ---\n";
        for _, offs in ipairs(charOffsets) do
            local addr = bssStart + offs;
            local check = {};
            for i = 0, 19 do
                check[#check + 1] = {address = addr + i * 4, flags = gg.TYPE_DWORD};
            end
            local readOk, vals = pcall(function() return gg.getValues(check); end);
            if readOk and vals then
                local valid01 = 0;
                local ones = 0;
                local sample = "";
                for j, v in ipairs(vals) do
                    if v.value == 0 or v.value == 1 then valid01 = valid01 + 1; end
                    if v.value == 1 then ones = ones + 1; end
                    if j <= 10 then
                        sample = sample..v.value..",";
                    end
                end
                local status = "";
                if valid01 >= 14 and ones >= 2 then
                    status = " [候補]";
                end
                log = log..hexStr(offs)..": 0/1率="..valid01.."/20"..
                    " 1数="..ones..status.."\n  ["..sample.."...]\n";
            end
        end
    else
        log = log.."bssリージョン取得失敗（:bss指定）\n";
    end

    gg.alert(log);
end

--[[メニュー]]
function Main()
    local mp = gg.multiChoice({
        "ネコ缶 (58000に変更)",
        "XP (2億に変更)",
        "ネコ缶 (カスタム値)",
        "XP (カスタム値)",
        "全キャラ解放",
        "診断モード (ネコ缶/XP)",
        "診断モード (キャラ解放)",
        "終了"
    }, nil, "にゃんこ大戦争 v3.2");
    if not mp then return false; end

    if mp[1] then
        local res, offs, curVal = trySearchCatcan(58999);
        if res then
            local saveOk, saveErr = pcall(function() ns.saveValues(58000, res); end);
            if saveOk then
                gg.toast("ネコ缶: "..curVal.." → 58000 (offset: "..hexStr(offs)..")");
            else
                gg.toast("書き込みエラー: "..tostring(saveErr));
            end
        else
            gg.alert("ネコ缶が見つかりません。\n・ホーム画面で実行してください\n・「診断モード」で状況を確認できます");
        end
    end

    if mp[2] then
        local res, offs, curVal = trySearchXP(999999999);
        if res then
            local saveOk, saveErr = pcall(function() ns.saveValues(200000000, res); end);
            if saveOk then
                gg.toast("XP: "..curVal.." → 200000000 (offset: "..hexStr(offs)..")");
            else
                gg.toast("書き込みエラー: "..tostring(saveErr));
            end
        else
            gg.alert("XPが見つかりません。\n・ホーム画面で実行してください\n・「診断モード」で状況を確認できます");
        end
    end

    if mp[3] then
        local input = gg.prompt({"ネコ缶の値を入力 (0~58999):"}, {58000}, {"number"});
        if input then
            local val = tonumber(input[1]);
            if val and val >= 0 and val <= 58999 then
                local res, offs, curVal = trySearchCatcan(58999);
                if res then
                    local saveOk, saveErr = pcall(function() ns.saveValues(val, res); end);
                    if saveOk then
                        gg.toast("ネコ缶: "..curVal.." → "..val);
                    else
                        gg.toast("書き込みエラー: "..tostring(saveErr));
                    end
                else
                    gg.alert("ネコ缶が見つかりません");
                end
            else
                gg.toast("無効な値です (0~58999)");
            end
        end
    end

    if mp[4] then
        local input = gg.prompt({"XPの値を入力 (0~999999999):"}, {200000000}, {"number"});
        if input then
            local val = tonumber(input[1]);
            if val and val >= 0 and val <= 999999999 then
                local res, offs, curVal = trySearchXP(999999999);
                if res then
                    local saveOk, saveErr = pcall(function() ns.saveValues(val, res); end);
                    if saveOk then
                        gg.toast("XP: "..curVal.." → "..val);
                    else
                        gg.toast("書き込みエラー: "..tostring(saveErr));
                    end
                else
                    gg.alert("XPが見つかりません");
                end
            else
                gg.toast("無効な値です (0~999999999)");
            end
        end
    end

    -- 全キャラ解放
    if mp[5] then
        unlockAllCats();
    end

    -- 診断モード (ネコ缶/XP)
    if mp[6] then
        local log = "=== 診断結果 ===\n";
        log = log.."Base: "..("0x%08X"):format(base & 0xFFFFFFFF).."\n";
        log = log.."Value: "..baset.." ("..basex..")\n\n";

        log = log.."--- ネコ缶 (cond=2) ---\n";
        local catFound = false;
        for _, offs in ipairs(catcanOffsets) do
            gg.clearResults();
            local searchOk, searchErr = pcall(function()
                ns.searchValues(2, base, offs, 58999);
            end);
            local count = gg.getResultsCount();
            if searchOk and count >= 2 then
                local res = gg.getResults(2);
                local decOk, decVal = pcall(function() return ns.decrypt(res); end);
                if decOk and type(decVal) == "number" then
                    log = log.."  "..hexStr(offs)..": "..count.."件, val="..decVal;
                    if decVal >= 0 and decVal <= 58999 then
                        log = log.." [OK]";
                        catFound = true;
                    end
                    log = log.."\n";
                end
            end
        end
        if not catFound then log = log.."  有効なオフセットなし\n"; end

        log = log.."\n--- XP (cond=4) ---\n";
        local xpFound = false;
        for _, offs in ipairs(xpOffsets) do
            gg.clearResults();
            local searchOk = pcall(function()
                ns.searchValues(4, base, offs, 999999999);
            end);
            local count = gg.getResultsCount();
            if searchOk and count >= 2 then
                local res = gg.getResults(2);
                local decOk, decVal = pcall(function() return ns.decrypt(res); end);
                if decOk and type(decVal) == "number" then
                    log = log.."  "..hexStr(offs)..": "..count.."件, val="..decVal;
                    if decVal >= 0 and decVal <= 999999999 then
                        log = log.." [OK]";
                        xpFound = true;
                    end
                    log = log.."\n";
                end
            end
        end
        if not xpFound then log = log.."  有効なオフセットなし\n"; end

        gg.alert(log);
    end

    -- 診断モード (キャラ解放)
    if mp[7] then
        diagnoseChars();
    end

    if mp[8] then
        gg.clearResults();
        gg.setVisible(true);
        os.exit();
    end
end

gg.toast("Nyanko_Script v3.2 起動成功！");
gg.setVisible(true);
while true do
    if gg.isVisible() then
        gg.setVisible(false);
        Main();
    end
    gg.sleep(100);
end
