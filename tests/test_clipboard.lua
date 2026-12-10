package.path = "./?.lua;" .. package.path
local C = require("clipboard_tidy")

local fail = 0
local function check(name, got, want)
  local ok = got == want
  if not ok then fail = fail + 1 end
  print((ok and "OK    " or "FAIL  ") .. name)
  if not ok then
    print("  實際：" .. got)
    print("  預期：" .. want)
  end
end

print("== 連結去追蹤碼")
check("fbclid",
  C.cleanUrl("https://example.com/news/123?fbclid=IwAR0abc"),
  "https://example.com/news/123")
check("utm 多個，保留正常參數",
  C.cleanUrl("https://shop.tw/item?id=42&utm_source=fb&utm_medium=social&color=red"),
  "https://shop.tw/item?id=42&color=red")
check("YouTube si",
  C.cleanUrl("https://youtu.be/dQw4w9WgXcQ?si=AbCdEf123"),
  "https://youtu.be/dQw4w9WgXcQ")
check("YouTube 保留時間 t",
  C.cleanUrl("https://www.youtube.com/watch?v=abc&t=42s&si=xyz&pp=ygU"),
  "https://www.youtube.com/watch?v=abc&t=42s")
check("別的網站的 si 不動",
  C.cleanUrl("https://example.com/page?si=keep"),
  "https://example.com/page?si=keep")
check("X 的 s、t",
  C.cleanUrl("https://x.com/user/status/123?s=46&t=AbC"),
  "https://x.com/user/status/123")
check("Threads 的 xmt",
  C.cleanUrl("https://www.threads.com/@oversightstudio/post/DgsJ2TXCCPZ?xmt=AQF0abc&slof=1"),
  "https://www.threads.com/@oversightstudio/post/DgsJ2TXCCPZ")
check("Instagram igsh",
  C.cleanUrl("https://www.instagram.com/p/ABC123/?igsh=MTc4MmM1YmI2Ng=="),
  "https://www.instagram.com/p/ABC123/")
check("保留 # 錨點",
  C.cleanUrl("https://docs.site/guide?utm_campaign=x#install"),
  "https://docs.site/guide#install")
check("Facebook 轉址還原",
  C.cleanUrl("https://l.facebook.com/l.php?u=https%3A%2F%2Fwww.ntu.edu.tw%2Fnews%3Ffbclid%3DIwAR1&h=AT0xyz"),
  "https://www.ntu.edu.tw/news")
check("Google 轉址還原",
  C.cleanUrl("https://www.google.com/url?sa=t&q=https%3A%2F%2Fexample.org%2Fa%3Fid%3D1%26utm_source%3Dg&ved=0"),
  "https://example.org/a?id=1")
check("沒有追蹤碼不動",
  C.cleanUrl("https://github.com/Yuhao-p/zhuyin-guard"),
  "https://github.com/Yuhao-p/zhuyin-guard")
check("文字裡的網址，結尾句號保留",
  C.cleanLinksInText("看這篇 https://a.com/x?fbclid=1. 很讚"),
  "看這篇 https://a.com/x. 很讚")
check("中文緊接網址",
  C.cleanLinksInText("連結：https://a.com/x?utm_source=line。謝謝"),
  "連結：https://a.com/x。謝謝")

print("\n== PDF 文字整理")
check("中文斷行接回",
  C.cleanPdfText("運輸貧窮是指個人因為缺乏\n可負擔的交通工具，而難以\n參與社會活動。"),
  "運輸貧窮是指個人因為缺乏可負擔的交通工具，而難以參與社會活動。")
check("英文斷行補空格",
  C.cleanPdfText("Transport poverty refers to\nthe lack of affordable\ntransport options."),
  "Transport poverty refers to the lack of affordable transport options.")
check("英文連字號斷字接回",
  C.cleanPdfText("This creates signif-\nicant barriers for older\nadults."),
  "This creates significant barriers for older adults.")
check("保留段落（空行）",
  C.cleanPdfText("第一段第一行\n第一段第二行\n\n第二段第一行\n第二段第二行"),
  "第一段第一行第一段第二行\n\n第二段第一行第二段第二行")
check("刪掉中文字之間的空格",
  C.cleanPdfText("運 輸 貧 窮 的 定 義"),
  "運輸貧窮的定義")
check("中英文之間不留空格",
  C.cleanPdfText("以 GIS 分析\n可及性 (accessibility) 的差異"),
  "以GIS分析可及性 (accessibility) 的差異")
check("連字合字 ﬁ",
  C.cleanPdfText("the ﬁrst ﬂoor"),
  "the first floor")
check("中文行尾接英文行首",
  C.cleanPdfText("根據 Lucas\n(2012) 的研究"),
  "根據Lucas (2012) 的研究")
check("Windows 換行",
  C.cleanPdfText("line one\r\nline two"),
  "line one line two")

print("\n== 判斷是否已有結構（自動模式才會用到）")
check("Zotero 參考文獻不整理",
  tostring(C.looksStructured("Lucas, K. (2012). Transport and social exclusion. Transport Policy, 20, 105–113. https://doi.org/10.1016/j.tranpol.2012.01.013\nMartens, K. (2017). Transport justice. Routledge.")),
  "true")
check("PDF 斷行段落要整理",
  tostring(C.looksStructured("Transport poverty refers to\nthe lack of affordable\ntransport options.")),
  "false")
check("中文斷行段落要整理",
  tostring(C.looksStructured("運輸貧窮是指個人因為缺乏\n可負擔的交通工具，而難以\n參與社會活動。")),
  "false")
check("網址裡的加號解碼",
  C.cleanUrl("https://www.google.com/url?q=https%3A%2F%2Fa.com%2Fs%3Fk%3Da%2Bb%26fbclid%3D1"),
  "https://a.com/s?k=a+b")

print(fail == 0 and "\n全部通過" or ("\n" .. fail .. " 個失敗"))
