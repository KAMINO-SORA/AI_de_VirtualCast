-- Day07Xylophone（ぽこぽこ木琴）
-- バチ（Mallet1・Mallet2）の頭が板（Bar1〜Bar8）に入ると、その板の音を鳴らす。
-- 音は _ALL_Play で、同じ空間のみんなに聞こえるようにする。
-- 当たったことがわかるのはバチの持ち主のパソコンだけ（onTriggerEnter）。

local HIT_GAP = 0.12 -- 同じ板が続けて鳴りすぎないための間（秒）
local VOLUME = 0.6

local sources = {}
for i = 1, 8 do
    local s = vci.assets.GetTransform("Bar" .. i).GetAudioSources()
    if s ~= nil and s[1] ~= nil then sources[i] = s[1] end
end

local lastHit = {}

function onTriggerEnter(item, other)
    if string.find(tostring(item), "Mallet", 1, true) == nil then return end
    local n = tonumber(string.match(tostring(other), "^Bar(%d)$"))
    if n == nil or sources[n] == nil then return end
    local now = os.clock()
    if now - (lastHit[n] or 0) < HIT_GAP then return end
    lastHit[n] = now
    sources[n]._ALL_Play(VOLUME, false)
end
