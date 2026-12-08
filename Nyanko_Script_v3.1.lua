--[[Nyanko_Script v3.1 (GitHub only - No auth server)]]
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

--[[メニュー (組み込み版)]]
function Main()
    local mp = gg.multiChoice({
        "ネコ缶 (58000に変更)",
        "XP (2億に変更)",
        "ネコ缶 (カスタム値)",
        "XP (カスタム値)",
        "終了"
    }, nil, "にゃんこ大戦争 v3.1");
    if not mp then return false; end

    -- ネコ缶 (固定値)
    if mp[1] then
        gg.clearResults();
        local ok, err = pcall(function()
            ns.searchValues(2, base, -0x128, 58999);
            local res = gg.getResults(2);
            if #res < 2 then
                gg.toast("ネコ缶が見つかりません。ホーム画面で実行してください");
                return;
            end
            ns.saveValues(58000, res);
            gg.toast("ネコ缶 → 58000 成功");
        end);
        if not ok then gg.toast("ネコ缶エラー: "..tostring(err)); end
    end

    -- XP (固定値)
    if mp[2] then
        gg.clearResults();
        local ok, err = pcall(function()
            ns.searchValues(4, base, 0x54, 999999999);
            local res = gg.getResults(2);
            if #res < 2 then
                gg.toast("XPが見つかりません。ホーム画面で実行してください");
                return;
            end
            ns.saveValues(200000000, res);
            gg.toast("XP → 200000000 成功");
        end);
        if not ok then gg.toast("XPエラー: "..tostring(err)); end
    end

    -- ネコ缶 (カスタム値)
    if mp[3] then
        local input = gg.prompt({"ネコ缶の値を入力 (0~58999):"}, {58000}, {"number"});
        if input then
            local val = tonumber(input[1]);
            if val and val >= 0 and val <= 58999 then
                gg.clearResults();
                local ok, err = pcall(function()
                    ns.searchValues(2, base, -0x128, 58999);
                    local res = gg.getResults(2);
                    if #res < 2 then
                        gg.toast("ネコ缶が見つかりません");
                        return;
                    end
                    ns.saveValues(val, res);
                    gg.toast("ネコ缶 → "..val.." 成功");
                end);
                if not ok then gg.toast("ネコ缶エラー: "..tostring(err)); end
            else
                gg.toast("無効な値です (0~58999)");
            end
        end
    end

    -- XP (カスタム値)
    if mp[4] then
        local input = gg.prompt({"XPの値を入力 (0~999999999):"}, {200000000}, {"number"});
        if input then
            local val = tonumber(input[1]);
            if val and val >= 0 and val <= 999999999 then
                gg.clearResults();
                local ok, err = pcall(function()
                    ns.searchValues(4, base, 0x54, 999999999);
                    local res = gg.getResults(2);
                    if #res < 2 then
                        gg.toast("XPが見つかりません");
                        return;
                    end
                    ns.saveValues(val, res);
                    gg.toast("XP → "..val.." 成功");
                end);
                if not ok then gg.toast("XPエラー: "..tostring(err)); end
            else
                gg.toast("無効な値です (0~999999999)");
            end
        end
    end

    -- 終了
    if mp[5] then
        gg.clearResults();
        gg.setVisible(true);
        os.exit();
    end
end

gg.toast("Nyanko_Script v3.1 起動成功！");
gg.setVisible(true);
while true do
    if gg.isVisible() then
        gg.setVisible(false);
        Main();
    end
    gg.sleep(100);
end
