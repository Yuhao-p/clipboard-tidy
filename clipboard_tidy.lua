-- 剪貼簿整理（clipboard_tidy）
-- https://github.com/Yuhao-p/clipboard-tidy
-- 1. 連結去追蹤碼：複製網址時自動拿掉 fbclid、utm_ 之類的追蹤參數，
--    Facebook、Google 的轉址連結也會還原成真正的網址
-- 2. PDF 文字整理：在 PDF 閱讀器（預覽程式、Zotero、Acrobat 等）複製文字時，
--    自動把斷行接回段落、刪掉中文字之間多餘的空格、接回被連字號拆開的英文單字
--    在瀏覽器裡看的 PDF 偵測不到，可以按 Control + Option + Command + V 手動整理並貼上
--
-- 安裝：把這個檔案放進 ~/.hammerspoon/，並在 ~/.hammerspoon/init.lua 加上一行
--   require("clipboard_tidy")

local M = {}

----------------------------------------------------------------------
-- 設定
----------------------------------------------------------------------
M.config = {
  cleanLinks = true,       -- 連結去追蹤碼
  cleanPdf = true,         -- PDF 文字整理
  showAlert = true,        -- 整理後在畫面上提示

  -- 在這些 App 裡複製文字時，自動做 PDF 文字整理
  pdfApps = {
    ["com.apple.Preview"] = true,
    ["org.zotero.zotero"] = true,
    ["com.adobe.Acrobat.Pro"] = true,
    ["com.adobe.Reader"] = true,
    ["net.sourceforge.skim-app.skim"] = true,
    ["com.readdle.PDFExpert-Mac"] = true,
    ["com.readdle.PDFExpert-Mac-Setapp"] = true,
  },

  -- 中文和英文、數字之間不留空格（例如「Uber與」而不是「Uber 與」）
  removeCjkLatinSpace = true,

  -- 手動整理剪貼簿並貼上的快捷鍵
  pasteCleanHotkey = { mods = { "ctrl", "alt", "cmd" }, key = "v" },
}

----------------------------------------------------------------------
-- 連結去追蹤碼（純邏輯，方便測試）
----------------------------------------------------------------------
-- 任何網站都拿掉的參數
local TRACKING_KEYS = {
  fbclid = true, gclid = true, dclid = true, gbraid = true, wbraid = true,
  msclkid = true, yclid = true, twclid = true, ttclid = true, li_fat_id = true,
  igshid = true, igsh = true, mc_cid = true, mc_eid = true, mibextid = true,
  _hsenc = true, _hsmi = true, mkt_tok = true, vero_id = true, rb_clickid = true,
  oly_anon_id = true, oly_enc_id = true, s_cid = true, ref_src = true,
  __tn__ = true, wt_mc = true, spm = true,
}
-- 開頭符合就拿掉的參數
local TRACKING_PREFIXES = { "utm_", "__cft__", "pk_", "hsa_" }
-- 只在特定網站拿掉的參數（這些參數名稱在別的網站可能有正常用途）
local SITE_KEYS = {
  { hosts = { "youtube.com", "youtu.be" }, keys = { si = true, pp = true, feature = true } },
  { hosts = { "spotify.com" }, keys = { si = true } },
  { hosts = { "x.com", "twitter.com" }, keys = { s = true, t = true } },
  { hosts = { "threads.net", "threads.com" }, keys = { xmt = true, slof = true } },
  { hosts = { "instagram.com" }, keys = { img_index = true } },
  { hosts = { "tiktok.com" }, keys = { _r = true, _t = true, is_from_webapp = true,
    sender_device = true, is_copy_url = true, share_app_id = true } },
  { hosts = { "facebook.com" }, keys = { rdid = true, share_url = true, sfnsn = true } },
}
-- 轉址連結：網址在哪個參數裡
local REDIRECTS = {
  { host = "l.facebook.com", path = "/l.php", key = "u" },
  { host = "lm.facebook.com", path = "/l.php", key = "u" },
  { host = "l.instagram.com", path = "/", key = "u" },
  { host = "www.google.com", path = "/url", key = "q" },
  { host = "www.google.com.tw", path = "/url", key = "q" },
  { host = "www.google.com", path = "/url", key = "url" },
}

local function urlDecode(s)
  return (s:gsub("%+", " "):gsub("%%(%x%x)", function(h) return string.char(tonumber(h, 16)) end))
end

local function hostMatches(host, domain)
  return host == domain or host:sub(-(#domain + 1)) == "." .. domain
end

local function isTracking(key, host)
  local k = key:lower()
  if TRACKING_KEYS[k] then return true end
  for _, p in ipairs(TRACKING_PREFIXES) do
    if k:sub(1, #p) == p then return true end
  end
  for _, rule in ipairs(SITE_KEYS) do
    for _, d in ipairs(rule.hosts) do
      if hostMatches(host, d) and rule.keys[k] then return true end
    end
  end
  return false
end

-- 清理單一網址，回傳清理後的網址
function M.cleanUrl(url, depth)
  depth = depth or 0
  local scheme, host, path, query, frag =
    url:match("^(https?://)([^/%?#]+)([^%?#]*)%??([^#]*)(#?.*)$")
  if not scheme then return url end
  local lhost = host:lower()

  -- 轉址連結還原
  if depth < 3 and query ~= "" then
    for _, r in ipairs(REDIRECTS) do
      if lhost == r.host and (path == r.path or (r.path == "/" and path == "")) then
        for pair in query:gmatch("[^&]+") do
          local k, v = pair:match("^([^=]+)=(.*)$")
          if k == r.key and v then
            local target = urlDecode(v)
            if target:match("^https?://") then return M.cleanUrl(target, depth + 1) end
          end
        end
      end
    end
  end

  if query == "" then return url end
  local kept = {}
  for pair in query:gmatch("[^&]+") do
    local key = pair:match("^([^=]*)") or pair
    local decodedKey = urlDecode(key)
    if not isTracking(decodedKey, lhost) then kept[#kept + 1] = pair end
  end
  local newQuery = table.concat(kept, "&")
  return scheme .. host .. path .. (newQuery ~= "" and ("?" .. newQuery) or "") .. frag
end

-- 清理一段文字裡的所有網址
function M.cleanLinksInText(text)
  return (text:gsub("https?://[%w%-%._~:/%?#%[%]@!%$&'%*%+,;=%%]+", function(url)
    -- 網址結尾的句號、逗號等標點不算網址的一部分
    local trail = url:match("[%.,;:!%?']+$") or ""
    local core = url:sub(1, #url - #trail)
    return M.cleanUrl(core) .. trail
  end))
end

----------------------------------------------------------------------
-- PDF 文字整理（純邏輯，方便測試）
----------------------------------------------------------------------
local function isCJK(cp)
  if not cp then return false end
  return (cp >= 0x4E00 and cp <= 0x9FFF) or (cp >= 0x3400 and cp <= 0x4DBF)
      or (cp >= 0x3000 and cp <= 0x303F) or (cp >= 0xFF00 and cp <= 0xFFEF)
      or (cp >= 0x3100 and cp <= 0x312F) or (cp >= 0x2E80 and cp <= 0x2FDF)
      or (cp >= 0xF900 and cp <= 0xFAFF) or (cp >= 0x20000 and cp <= 0x2FFFF)
      or cp == 0x2014 or cp == 0x2026 or cp == 0x201C or cp == 0x201D
end

local function lastCodepoint(s)
  local last
  for _, c in utf8.codes(s) do last = c end
  return last
end

local function firstCodepoint(s)
  for _, c in utf8.codes(s) do return c end
end

local function isLatinWordChar(cp)
  return cp and ((cp >= 0x41 and cp <= 0x5A) or (cp >= 0x61 and cp <= 0x7A)
      or (cp >= 0x30 and cp <= 0x39))
end

-- 刪掉中文字之間（以及中英文之間）的空格
local function tidySpaces(s, removeCjkLatin)
  local out, prevNonSpace, pendingSpace = {}, nil, false
  for _, c in utf8.codes(s) do
    if c == 0x20 or c == 0x09 or c == 0x3000 then
      pendingSpace = true
    else
      if pendingSpace and prevNonSpace then
        local keep = true
        if isCJK(prevNonSpace) and isCJK(c) then keep = false end
        if removeCjkLatin and ((isCJK(prevNonSpace) and isLatinWordChar(c))
            or (isLatinWordChar(prevNonSpace) and isCJK(c))) then keep = false end
        if keep then out[#out + 1] = " " end
      end
      pendingSpace = false
      out[#out + 1] = utf8.char(c)
      prevNonSpace = c
    end
  end
  return table.concat(out)
end

local LIGATURES = { ["ﬁ"] = "fi", ["ﬂ"] = "fl", ["ﬀ"] = "ff", ["ﬃ"] = "ffi", ["ﬄ"] = "ffl" }

-- 看起來已經有結構的文字（例如從Zotero複製的參考文獻、條列清單）：
-- 大部分行尾都是句號、問號或網址，就不要接成一段
function M.looksStructured(text)
  local n, ended = 0, 0
  for line in (text:gsub("\r\n?", "\n") .. "\n"):gmatch("(.-)\n") do
    line = line:gsub("%s+$", "")
    if line ~= "" then
      n = n + 1
      if line:match("[%.!%?\"]$") or line:match("https?://%S+$")
          or line:match("。$") or line:match("！$") or line:match("？$") or line:match("」$") then
        ended = ended + 1
      end
    end
  end
  return n >= 2 and ended / n >= 0.6
end

function M.cleanPdfText(text, removeCjkLatin)
  if removeCjkLatin == nil then removeCjkLatin = true end
  text = text:gsub("\r\n?", "\n")
  for k, v in pairs(LIGATURES) do text = text:gsub(k, v) end

  local paragraphs = {}
  -- 空行代表段落，保留下來
  for para in (text .. "\n\n"):gmatch("(.-)\n[ \t]*\n+") do
    local joined = nil
    for line in (para .. "\n"):gmatch("(.-)\n") do
      line = line:gsub("^%s+", ""):gsub("%s+$", "")
      if line ~= "" then
        if not joined then
          joined = line
        else
          local a = lastCodepoint(joined)
          local b = firstCodepoint(line)
          local beforeHyphen = utf8.len(joined) and joined:sub(-2, -2) or ""
          if a == 0x2D and beforeHyphen:match("%a") and b and b >= 0x61 and b <= 0x7A then
            -- 被連字號拆開的英文單字：infor-\nmation → information
            joined = joined:sub(1, -2) .. line
          elseif isCJK(a) or isCJK(b) then
            joined = joined .. line
          else
            joined = joined .. " " .. line
          end
        end
      end
    end
    if joined then paragraphs[#paragraphs + 1] = tidySpaces(joined, removeCjkLatin) end
  end
  return table.concat(paragraphs, "\n\n")
end

----------------------------------------------------------------------
-- Hammerspoon 部分
----------------------------------------------------------------------
function M.start()
  local cfg = M.config
  local lastWritten = nil

  local function frontBundle()
    local app = hs.application.frontmostApplication()
    return app and app:bundleID() or nil
  end

  local function write(text, message)
    lastWritten = text
    hs.pasteboard.setContents(text)
    if cfg.showAlert then hs.alert.show(message, 0.8) end
  end

  local function onChange()
    local text = hs.pasteboard.getContents()
    if not text or text == "" or text == lastWritten then return end
    if #text > 200000 then return end -- 太長的內容不處理

    local result, messages = text, {}
    if cfg.cleanPdf and cfg.pdfApps[frontBundle() or ""] and text:find("\n")
        and not M.looksStructured(text) then
      local cleaned = M.cleanPdfText(result, cfg.removeCjkLatinSpace)
      if cleaned ~= result then
        result = cleaned
        messages[#messages + 1] = "已整理PDF文字"
      end
    end
    if cfg.cleanLinks and result:find("https?://") then
      local cleaned = M.cleanLinksInText(result)
      if cleaned ~= result then
        result = cleaned
        messages[#messages + 1] = "已清除連結追蹤碼"
      end
    end
    if result ~= text then write(result, table.concat(messages, "、")) end
  end

  -- 監看剪貼簿：有 watcher 就用，沒有就每 0.3 秒檢查一次
  if hs.pasteboard.watcher then
    M.watcher = hs.pasteboard.watcher.new(function() onChange() end)
    M.watcher:start()
  else
    local lastCount = hs.pasteboard.changeCount()
    M.poller = hs.timer.doEvery(0.3, function()
      local c = hs.pasteboard.changeCount()
      if c ~= lastCount then lastCount = c; onChange() end
    end)
  end

  -- 手動：整理剪貼簿的文字（PDF 規則＋去追蹤碼）並貼上
  M.hotkey = hs.hotkey.bind(cfg.pasteCleanHotkey.mods, cfg.pasteCleanHotkey.key, function()
    local text = hs.pasteboard.getContents()
    if not text or text == "" then return end
    local cleaned = M.cleanLinksInText(M.cleanPdfText(text, cfg.removeCjkLatinSpace))
    lastWritten = cleaned
    hs.pasteboard.setContents(cleaned)
    hs.timer.doAfter(0.05, function() hs.eventtap.keyStroke({ "cmd" }, "v", 0) end)
  end)
end

if hs then M.start() end

return M
