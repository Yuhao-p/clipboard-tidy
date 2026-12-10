# 剪貼簿整理（clipboard-tidy）

兩個在背景默默幫你整理剪貼簿的Mac小功能：

- **連結去追蹤碼**：複製網址時，自動拿掉`fbclid`、`utm_source`這類追蹤參數，分享出去的連結乾淨又短
- **PDF文字整理**：從PDF複製文字時，自動把斷行接回段落、刪掉中文字之間多餘的空格、接回被連字號拆開的英文單字

它是一個[Hammerspoon](https://www.hammerspoon.org)腳本，免費、開源，整個程式就是一個Lua檔案。

## 效果

**連結去追蹤碼**

| 你複製的 | 剪貼簿裡變成 |
|---|---|
| `https://example.com/news/123?fbclid=IwAR0abc` | `https://example.com/news/123` |
| `https://youtu.be/dQw4w9WgXcQ?si=AbCdEf123` | `https://youtu.be/dQw4w9WgXcQ` |
| `https://www.youtube.com/watch?v=abc&t=42s&si=xyz` | `https://www.youtube.com/watch?v=abc&t=42s` |
| `https://l.facebook.com/l.php?u=https%3A%2F%2Fwww.ntu.edu.tw%2F...` | `https://www.ntu.edu.tw/...` |

影片時間點、商品編號這類正常參數會保留，Facebook和Google的轉址連結會還原成真正的網址。

**PDF文字整理**

從PDF複製出來是這樣：

```
運輸貧窮是指個人因為缺乏
可負擔的交通工具，而難以
參與社會活動。
```

貼上時變成：

```
運輸貧窮是指個人因為缺乏可負擔的交通工具，而難以參與社會活動。
```

英文也一樣，`signif-`和下一行的`icant`會接回`significant`，`ﬁ`這類連字會換回一般的`fi`。空行分開的段落會保留。

## 安裝

**1. 安裝Hammerspoon**

到[Hammerspoon的下載頁](https://github.com/Hammerspoon/hammerspoon/releases/latest)下載zip檔，解壓縮後把Hammerspoon拖進「應用程式」資料夾。有Homebrew的話，也可以在終端機輸入：

```bash
brew install --cask hammerspoon
```

**2. 打開Hammerspoon並給權限**

第一次打開時，依提示到「系統設定 > 隱私權與安全性 > 輔助使用」把Hammerspoon打開。成功後選單列會出現一個槌子圖示。

**3. 放入腳本**

把這個專案的`clipboard_tidy.lua`下載下來，放進`~/.hammerspoon/`資料夾。用終端機的話：

```bash
curl -o ~/.hammerspoon/clipboard_tidy.lua https://raw.githubusercontent.com/Yuhao-p/clipboard-tidy/main/clipboard_tidy.lua
```

**4. 載入腳本**

在`~/.hammerspoon/init.lua`裡加上這一行（檔案不存在就自己建一個）：

```lua
require("clipboard_tidy")
```

**5. 重新載入**

點選單列的槌子圖示，選「Reload Config」。

## 使用方式

裝好後照平常複製貼上就好。

- **連結去追蹤碼**：在任何App裡複製網址都有效，整理後畫面會短暫顯示「已清除連結追蹤碼」
- **PDF文字整理**：在預覽程式、Zotero、Acrobat、Adobe Reader、Skim、PDF Expert裡複製文字時自動整理，畫面會顯示「已整理PDF文字」
- **手動整理並貼上**：在瀏覽器裡看的PDF偵測不到，複製後按**Control＋Option＋Command＋V**，就會整理好再貼上

如果複製的內容每行大多以句號、問號或網址結尾，例如從Zotero複製的參考文獻或條列清單，會判定成本來就有結構，不會接成一段。

## 設定

設定都在`clipboard_tidy.lua`開頭的`M.config`裡：

| 設定 | 預設值 | 說明 |
|---|---|---|
| `cleanLinks` | `true` | 是否啟用連結去追蹤碼 |
| `cleanPdf` | `true` | 是否啟用PDF文字整理 |
| `showAlert` | `true` | 整理後是否在畫面上提示 |
| `pdfApps` | 常見PDF閱讀器 | 在這些App裡複製時自動做PDF文字整理 |
| `removeCjkLatinSpace` | `true` | 中文和英文、數字之間不留空格，習慣留空格的話改成`false` |
| `pasteCleanHotkey` | Control＋Option＋Command＋V | 手動整理並貼上的快捷鍵 |

想把其他PDF閱讀器加進清單，先切到那個App，再到Hammerspoon主控台（點槌子選「Console」）輸入下面這行，就能看到它的ID：

```lua
hs.application.frontmostApplication():bundleID()
```

追蹤參數的清單在程式裡的`TRACKING_KEYS`、`TRACKING_PREFIXES`和`SITE_KEYS`。有些參數名稱（例如`si`、`t`）在不同網站意義不同，所以只在特定網站拿掉。

## 已知限制

- **整理後會變成純文字**：只有內容真的被改動時才會換掉剪貼簿，但換掉後原本的粗體、超連結等格式會消失
- **連字號斷字可能誤接**：像`well-`和下一行的`known`會接成`wellknown`，因為從PDF看不出原本是不是複合字
- **沒有空行的PDF會接成一整段**：很多PDF複製出來段落之間沒有空行，這時整段會接在一起
- **瀏覽器裡的PDF不會自動整理**：請改用手動快捷鍵

## 測試

整理規則都有測試，用一般的Lua就能跑，不需要Hammerspoon：

```bash
lua tests/test_clipboard.lua
```

## 相關專案

- [注音防呆（zhuyin-guard）](https://github.com/Yuhao-p/zhuyin-guard)：忘記切換輸入法打出注音亂碼時，自動轉回中文

## 授權

[MIT License](LICENSE)
