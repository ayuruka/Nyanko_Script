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
local platTicketOffsets = {-0x128, -0x200, -0x100, -0x150, -0x180, -0x250, -0x300, 0x0, -0x50, -0x80, 0x50, 0x100, 0x150};
local platTicketConds = {1, 3, 5, 6, "1:1", "2:1", "3:1"};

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

local function trySearchPlatTicket(maxVal)
    maxVal = maxVal or 999;
    for _, cond in ipairs(platTicketConds) do
        for _, offs in ipairs(platTicketOffsets) do
            gg.clearResults();
            local searchOk = pcall(function()
                ns.searchValues(cond, base, offs, maxVal);
            end);
            if searchOk and gg.getResultsCount() >= 2 then
                local res = gg.getResults(2);
                local decOk, decVal = pcall(function() return ns.decrypt(res); end);
                if decOk and type(decVal) == "number" and decVal >= 0 and decVal <= maxVal then
                    return res, offs, decVal, cond;
                end
            end
        end
    end
    return nil, nil, nil, nil;
end

--[[全キャラ解放]]
local charOffsets = {
    0x988D24, 0x9A8D24, 0x9C8D24, 0x9E8D24, 0xA08D24,
    0x968D24, 0x948D24, 0xA28D24, 0xA48D24, 0x928D24,
    0x9960C4, 0x9B60C4, 0x9D60C4, 0x9F60C4, 0xA160C4,
    0x988000, 0x9A8000, 0x9C8000, 0x998D24, 0x9B8D24,
};

-- 試すライブラリ名リスト（にゃんこ大戦争はUnity/IL2CPPゲーム）
local libNames = {
    "libnative-lib.so",
    "libil2cpp.so",
    "libunity.so",
    "libnyanko",
    "libcocos2dcpp.so",
    "libgame.so",
    "libmain.so",
    "libponos",
};

-- ライブラリのbssリージョンを取得する共通関数
local function findLibRanges()
    for _, libName in ipairs(libNames) do
        -- :bss 指定を試す
        local ranges = gg.getRangesList(libName..":bss");
        if ranges and #ranges > 0 then
            return ranges, libName..":bss";
        end
        -- 通常取得してCbフィルタ
        ranges = gg.getRangesList(libName);
        if ranges and #ranges > 0 then
            local bssOnly = {};
            for _, r in ipairs(ranges) do
                if r.state == "Cb" then
                    bssOnly[#bssOnly + 1] = r;
                end
            end
            if #bssOnly > 0 then
                return bssOnly, libName.." (Cb)";
            end
            -- bssがなくても返す
            return ranges, libName;
        end
    end
    return nil, nil;
end

-- 50個のDWORDがキャラデータっぽいか検証
local function isCharPattern(vals)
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
    return valid01 >= 35 and ones >= 3 and zeros >= 3;
end

local function findCharData()
    local ranges, libInfo = findLibRanges();

    -- 方法A: ライブラリが見つかった場合、オフセット＋パターン検索
    if ranges and #ranges > 0 then
        local bssStart = ranges[1].start;

        -- 方法1: 既知オフセットを試す
        for _, offs in ipairs(charOffsets) do
            local addr = bssStart + offs;
            local inRange = false;
            for _, r in ipairs(ranges) do
                if addr >= r.start and addr + 200 < r["end"] then
                    inRange = true;
                    break;
                end
            end
            if inRange then
                local check = {};
                for i = 0, 49 do
                    check[#check + 1] = {address = addr + i * 4, flags = gg.TYPE_DWORD};
                end
                local readOk, vals = pcall(function() return gg.getValues(check); end);
                if readOk and vals and isCharPattern(vals) then
                    return addr, nil, hexStr(offs).." ("..libInfo..")";
                end
            end
        end

        -- 方法2: リージョン内でパターン検索（9連続1）
        for _, r in ipairs(ranges) do
            gg.clearResults();
            gg.setRanges(gg.REGION_C_BSS + gg.REGION_C_DATA + gg.REGION_C_ALLOC);
            local searchOk = pcall(function()
                gg.searchNumber("1;1;1;1;1;1;1;1;1::40", gg.TYPE_DWORD, false, gg.SIGN_EQUAL, r.start, r["end"]);
            end);
            if searchOk and gg.getResultsCount() > 0 then
                local results = gg.getResults(50);
                for _, hit in ipairs(results) do
                    local addr = hit.address;
                    local check = {};
                    for i = -5, 54 do
                        check[#check + 1] = {address = addr + i * 4, flags = gg.TYPE_DWORD};
                    end
                    local readOk2, vals = pcall(function() return gg.getValues(check); end);
                    if readOk2 and vals then
                        local v01 = 0; local o1 = 0; local z0 = 0;
                        for _, v in ipairs(vals) do
                            if v.value == 0 or v.value == 1 then v01 = v01 + 1; end
                            if v.value == 1 then o1 = o1 + 1; end
                            if v.value == 0 then z0 = z0 + 1; end
                        end
                        if v01 >= 40 and o1 >= 5 and z0 >= 5 then
                            local startAddr = addr;
                            for back = 1, 200 do
                                local pc = {{address = addr - back * 4, flags = gg.TYPE_DWORD}};
                                local pOk, pVals = pcall(function() return gg.getValues(pc); end);
                                if pOk and pVals and (pVals[1].value == 0 or pVals[1].value == 1) then
                                    startAddr = addr - back * 4;
                                else
                                    startAddr = addr - (back - 1) * 4;
                                    break;
                                end
                            end
                            gg.clearResults();
                            return startAddr, nil, "pattern ("..libInfo..")";
                        end
                    end
                end
            end
            gg.clearResults();
        end
    end

    -- 方法B: ライブラリが見つからない場合、メモリ全域でパターン検索
    -- C_BSS, C_DATA, C_ALLOC, C_HEAP の各領域で連続0/1パターンを探す
    local regionFlags = {
        {flag = 16, name = "C_BSS"},      -- gg.REGION_C_BSS
        {flag = 8,  name = "C_DATA"},     -- gg.REGION_C_DATA
        {flag = 4,  name = "C_ALLOC"},    -- gg.REGION_C_ALLOC
        {flag = 2,  name = "C_HEAP"},     -- gg.REGION_C_HEAP
    };

    local candidates = {};

    for _, rInfo in ipairs(regionFlags) do
        gg.clearResults();
        gg.setRanges(rInfo.flag);
        local searchOk = pcall(function()
            gg.searchNumber("1;1;1;1;1;1;1;1;1::40", gg.TYPE_DWORD);
        end);
        if searchOk and gg.getResultsCount() > 0 then
            local count = math.min(gg.getResultsCount(), 50);
            local results = gg.getResults(count);
            for _, hit in ipairs(results) do
                local addr = hit.address;
                -- 50スロット読んで検証（軽量）
                local check = {};
                for i = 0, 49 do
                    check[#check + 1] = {address = addr + i * 4, flags = gg.TYPE_DWORD};
                end
                local readOk, vals = pcall(function() return gg.getValues(check); end);
                if readOk and vals then
                    local v01 = 0; local o1 = 0; local z0 = 0;
                    for _, v in ipairs(vals) do
                        if v.value == 0 or v.value == 1 then v01 = v01 + 1; end
                        if v.value == 1 then o1 = o1 + 1; end
                        if v.value == 0 then z0 = z0 + 1; end
                    end
                    -- キャラデータ: 50スロット中35以上が0/1、混在あり
                    if v01 >= 35 and o1 >= 3 and z0 >= 3 then
                        -- 配列先頭を探す（最大200スロット遡る）
                        local startAddr = addr;
                        for back = 1, 200 do
                            local pc = {{address = addr - back * 4, flags = gg.TYPE_DWORD}};
                            local pOk, pVals = pcall(function() return gg.getValues(pc); end);
                            if pOk and pVals and (pVals[1].value == 0 or pVals[1].value == 1) then
                                startAddr = addr - back * 4;
                            else
                                break;
                            end
                        end
                        -- 配列の長さを計測（最大800）
                        local arrayLen = 0;
                        for fwd = 0, 800 do
                            local fc = {{address = startAddr + fwd * 4, flags = gg.TYPE_DWORD}};
                            local fOk, fVals = pcall(function() return gg.getValues(fc); end);
                            if fOk and fVals and (fVals[1].value == 0 or fVals[1].value == 1) then
                                arrayLen = fwd + 1;
                            else
                                break;
                            end
                        end
                        -- 重複チェック
                        local isDup = false;
                        for _, c in ipairs(candidates) do
                            if math.abs(startAddr - c.addr) < 400 then
                                isDup = true; break;
                            end
                        end
                        if not isDup and arrayLen >= 20 and #candidates < 10 then
                            -- 先頭20個の値をサンプル
                            local sample = {};
                            for i = 0, 19 do
                                sample[#sample + 1] = {address = startAddr + i * 4, flags = gg.TYPE_DWORD};
                            end
                            local sOk, sVals = pcall(function() return gg.getValues(sample); end);
                            local sampleStr = "";
                            local firstNineOnes = 0;
                            if sOk and sVals then
                                for j, sv in ipairs(sVals) do
                                    sampleStr = sampleStr..sv.value;
                                    if j < #sVals then sampleStr = sampleStr..","; end
                                    if j <= 9 and sv.value == 1 then firstNineOnes = firstNineOnes + 1; end
                                end
                            end
                            candidates[#candidates + 1] = {
                                addr = startAddr,
                                len = arrayLen,
                                ones = o1,
                                zeros = z0,
                                region = rInfo.name,
                                sample = sampleStr,
                                firstNineOnes = firstNineOnes,
                                score = arrayLen + firstNineOnes * 100 + o1,
                            };
                        end
                    end
                end
            end
        end
        gg.clearResults();
    end

    -- スコア順にソート（配列長＋先頭の1の数で評価）
    table.sort(candidates, function(a, b) return a.score > b.score; end);

    if #candidates > 0 then
        return candidates, nil, "scan_multi";
    end

    -- 候補が0の場合、検索ヒット数を返す
    local debugInfo = "キャラデータが見つかりません\n試したライブラリ: "..table.concat(libNames, ", ").."\n\n検索ヒット数:\n";
    for _, rInfo in ipairs(regionFlags) do
        gg.clearResults();
        gg.setRanges(rInfo.flag);
        pcall(function() gg.searchNumber("1;1;1;1;1;1;1;1;1::40", gg.TYPE_DWORD); end);
        debugInfo = debugInfo..rInfo.name..": "..gg.getResultsCount().."件\n";
        gg.clearResults();
    end
    return nil, debugInfo;
end

local function tryUnlockAt(charAddr, offsStr)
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

    -- 先頭20個表示
    local preview = "";
    for i = 1, math.min(20, #allVals) do
        preview = preview..allVals[i].value;
        if i < 20 then preview = preview..","; end
    end

    -- 確認ダイアログ
    local confirm = gg.alert(
        "キャラデータを発見\n\n"..
        "アドレス: "..("0x%X"):format(charAddr & 0xFFFFFFFF).."\n"..
        "方法: "..offsStr.."\n"..
        "解放済み: "..unlocked.." / "..NUM_CATS.."\n"..
        "未解放: "..locked.." / "..NUM_CATS.."\n"..
        "先頭20: ["..preview.."]\n\n"..
        "全キャラを解放しますか？\n"..
        "（バトル中は実行しないでください）",
        "解放する", "キャンセル"
    );
    if confirm ~= 1 then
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
        -- 書き込み後に検証
        local verifyAll = {};
        for i = 0, 9 do
            verifyAll[#verifyAll + 1] = {address = charAddr + i * 4, flags = gg.TYPE_DWORD};
        end
        local vOk, vVals = pcall(function() return gg.getValues(verifyAll); end);
        local verifyStr = "";
        if vOk and vVals then
            for i, vv in ipairs(vVals) do
                verifyStr = verifyStr..vv.value;
                if i < #vVals then verifyStr = verifyStr..","; end
            end
        end
        gg.alert(#setVals.." キャラを解放しました！\n\n"..
            "書き込み後の先頭10: ["..verifyStr.."]\n\n"..
            "※ホーム画面に戻ってから\n　キャラ一覧を確認してください\n"..
            "※バトルに入ると反映されます");
        return true;
    else
        gg.alert("書き込みエラー: "..tostring(writeErr));
        return false;
    end
end

local function unlockAllCats()
    gg.toast("キャラデータを検索中...");
    local result, errMsg, method = findCharData();

    if not result then
        gg.alert("全キャラ解放に失敗しました\n\n"..tostring(errMsg)..
            "\n\n対処法:\n・にゃんこ大戦争のホーム画面で実行\n・ゲームを再起動してから再試行");
        return false;
    end

    -- 方法A/既知オフセットの場合（単一アドレス）
    if type(result) == "number" then
        return tryUnlockAt(result, tostring(method));
    end

    -- 方法B: 複数候補の場合
    if type(result) == "table" and #result > 0 then
        -- 候補一覧を表示
        local listStr = "キャラデータ候補: "..#result.."件\n\n";
        local maxShow = math.min(#result, 5);
        for i = 1, maxShow do
            local c = result[i];
            listStr = listStr..i..") "..("0x%X"):format(c.addr & 0xFFFFFFFF)..
                " 長さ:"..c.len.." ("..c.region..")\n"..
                "   先頭: ["..c.sample.."]\n"..
                "   1数:"..c.ones.." 0数:"..c.zeros.."\n\n";
        end
        listStr = listStr.."候補を順番に試しますか？";

        local tryConfirm = gg.alert(listStr, "試す", "キャンセル");
        if tryConfirm ~= 1 then
            gg.toast("キャンセルしました");
            return false;
        end

        -- 各候補を順番に試す
        for i = 1, maxShow do
            local c = result[i];
            local desc = "候補"..i.."/"..maxShow.." ("..c.region..", len="..c.len..")";
            local ok = tryUnlockAt(c.addr, desc);
            if ok then return true; end
        end
        gg.toast("全候補を試しました");
        return false;
    end

    gg.alert("予期しない結果です");
    return false;
end

--[[キャラ診断モード]]
local function diagnoseChars()
    local log = "=== キャラ解放 診断結果 ===\n\n";

    -- 全ライブラリ名を試す
    local ranges, libInfo = findLibRanges();
    if not ranges or #ranges == 0 then
        log = log.."ライブラリが見つかりません\n試したライブラリ:\n";
        for _, libName in ipairs(libNames) do
            local r = gg.getRangesList(libName);
            log = log.."  "..libName..": "..(r and #r or 0).."件\n";
        end
    else
        log = log.."ライブラリ: "..libInfo.."\nリージョン数: "..#ranges.."\n";
        for i, r in ipairs(ranges) do
            log = log.."  ["..i.."]: "..("0x%X"):format(r.start & 0xFFFFFFFF)..
                " - "..("0x%X"):format(r["end"] & 0xFFFFFFFF)..
                " ("..math.floor((r["end"] - r.start) / 1024).."KB)\n";
        end
    end

    log = log.."\n-- パターン検索結果 --\n";
    local result, errMsg, method = findCharData();

    if not result then
        log = log.."見つかりませんでした\n"..tostring(errMsg).."\n";
        gg.alert(log);
        return;
    end

    -- 方法A: 単一アドレス
    if type(result) == "number" then
        log = log.."方法A: "..tostring(method).."\n";
        log = log.."アドレス: "..("0x%X"):format(result & 0xFFFFFFFF).."\n";
        local check = {};
        for i = 0, 19 do
            check[#check + 1] = {address = result + i * 4, flags = gg.TYPE_DWORD};
        end
        local ok, vals = pcall(function() return gg.getValues(check); end);
        if ok and vals then
            local s = "";
            for j, v in ipairs(vals) do
                s = s..v.value;
                if j < #vals then s = s..","; end
            end
            log = log.."先頭20: ["..s.."]\n";
        end
        gg.alert(log);
        return;
    end

    -- 方法B: 複数候補
    if type(result) == "table" then
        log = log.."方法B: パターンスキャン\n";
        log = log.."候補数: "..#result.."\n\n";

        local maxShow = math.min(#result, 8);
        for i = 1, maxShow do
            local c = result[i];
            log = log..i..") "..("0x%X"):format(c.addr & 0xFFFFFFFF)..
                " ("..c.region..")\n"..
                "   配列長: "..c.len..
                " | 1数: "..c.ones..
                " | 0数: "..c.zeros..
                " | スコア: "..c.score.."\n"..
                "   先頭9=1: "..(c.firstNineOnes and "YES" or "NO").."\n"..
                "   先頭: ["..c.sample.."]\n\n";
        end

        if #result > maxShow then
            log = log.."(他 "..(#result - maxShow).." 件省略)\n";
        end

        gg.alert(log);
        return;
    end

    gg.alert(log.."予期しない結果です");
end

--[[メニュー]]
function Main()
    local mp = gg.multiChoice({
        "ネコ缶 (58000に変更)",
        "XP (2億に変更)",
        "ネコ缶 (カスタム値)",
        "XP (カスタム値)",
        "プラチケ (99枚に変更)",
        "プラチケ (カスタム値)",
        "全キャラ解放",
        "診断モード (ネコ缶/XP/プラチケ)",
        "診断モード (キャラ解放)",
        "終了"
    }, nil, "にゃんこ大戦争 v3.3");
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

    -- プラチケ (99枚に変更)
    if mp[5] then
        gg.toast("プラチケを検索中...");
        local res, offs, curVal, cond = trySearchPlatTicket(999);
        if res then
            local saveOk, saveErr = pcall(function() ns.saveValues(99, res); end);
            if saveOk then
                gg.toast("プラチケ: "..curVal.." → 99 (cond="..tostring(cond)..", offset: "..hexStr(offs)..")");
            else
                gg.toast("書き込みエラー: "..tostring(saveErr));
            end
        else
            gg.alert("プラチケが見つかりません。\n・ホーム画面で実行してください\n・「診断モード」で状況を確認できます\n\n※プラチケのcond値が不明のため\n　複数パターンを試しましたが\n　見つかりませんでした");
        end
    end

    -- プラチケ (カスタム値)
    if mp[6] then
        local input = gg.prompt({"プラチケの枚数を入力 (0~999):"}, {99}, {"number"});
        if input then
            local val = tonumber(input[1]);
            if val and val >= 0 and val <= 999 then
                gg.toast("プラチケを検索中...");
                local res, offs, curVal, cond = trySearchPlatTicket(999);
                if res then
                    local saveOk, saveErr = pcall(function() ns.saveValues(val, res); end);
                    if saveOk then
                        gg.toast("プラチケ: "..curVal.." → "..val);
                    else
                        gg.toast("書き込みエラー: "..tostring(saveErr));
                    end
                else
                    gg.alert("プラチケが見つかりません");
                end
            else
                gg.toast("無効な値です (0~999)");
            end
        end
    end

    -- 全キャラ解放
    if mp[7] then
        unlockAllCats();
    end

    -- 診断モード (ネコ缶/XP/プラチケ)
    if mp[8] then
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

        log = log.."\n--- プラチケ ---\n";
        local ptFound = false;
        for _, cond in ipairs(platTicketConds) do
            for _, offs in ipairs(platTicketOffsets) do
                gg.clearResults();
                local searchOk = pcall(function()
                    ns.searchValues(cond, base, offs, 999);
                end);
                local count = gg.getResultsCount();
                if searchOk and count >= 2 then
                    local res = gg.getResults(2);
                    local decOk, decVal = pcall(function() return ns.decrypt(res); end);
                    if decOk and type(decVal) == "number" then
                        log = log.."  cond="..tostring(cond).." "..hexStr(offs)..": "..count.."件, val="..decVal;
                        if decVal >= 0 and decVal <= 999 then
                            log = log.." [OK]";
                            ptFound = true;
                        end
                        log = log.."\n";
                    end
                end
            end
        end
        if not ptFound then log = log.."  有効な組み合わせなし\n"; end

        gg.alert(log);
    end

    -- 診断モード (キャラ解放)
    if mp[9] then
        diagnoseChars();
    end

    if mp[10] then
        gg.clearResults();
        gg.setVisible(true);
        os.exit();
    end
end

gg.toast("Nyanko_Script v3.3 起動成功！");
gg.setVisible(true);
while true do
    if gg.isVisible() then
        gg.setVisible(false);
        Main();
    end
    gg.sleep(100);
end
