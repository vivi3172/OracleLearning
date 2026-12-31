# 名詞快問快答

模擬課堂聽到英文時的反應速度。遮住右欄，每題 5 秒內說出意思。連續兩天都答對才算熟。

| # | 聽到 | 意思 |
|---|---|---|
| 1 | instance | 記憶體與背景程序 |
| 2 | dirty buffer | 已修改、尚未寫回 datafile 的 block |
| 3 | log switch | 換到下一組 redo log |
| 4 | checkpoint | 把記憶體變更寫入檔案 |
| 5 | SCN | Oracle 的內部時鐘 |
| 6 | spfile | 二進位參數檔，用 ALTER SYSTEM 修改 |
| 7 | nomount | 只有 instance，還沒讀 control file |
| 8 | root container | CDB$ROOT，存放中繼資料 |
| 9 | seed | 建立 PDB 的唯讀範本 |
| 10 | unplug | 把 PDB 拔出成獨立檔案 |
| 11 | extent | 一段連續的 block |
| 12 | high water mark | 曾使用過的最高位置 |
| 13 | snapshot too old | 查詢需要的 undo 已被覆蓋，ORA-01555 |
| 14 | service register 上來 | Listener 已知道這個服務 |
| 15 | tnsnames 沒解析到 | ORA-12154，用戶端別名問題 |
| 16 | dispatcher | Shared server 架構中接請求的程序 |
| 17 | quota | 使用者在 tablespace 的空間上限 |
| 18 | grantee | 被授權的人 |
| 19 | unified audit | 統一稽核 |
| 20 | direct path | 直接寫入 datafile 的載入方式 |
| 21 | bad file | SQL\*Loader 的錯誤資料檔 |
| 22 | remap schema | 匯入到不同擁有者 |
| 23 | maintenance window | 自動維護工作的執行時段 |
| 24 | stale statistics | 過期的統計資訊 |
| 25 | wait event | Session 正在等待的事情 |
| 26 | buffer gets | 讀記憶體 block 的次數 |
| 27 | full table scan | 讀完整張表 |
| 28 | restore | 把備份檔放回來 |
| 29 | recover | 套用 redo |
| 30 | open resetlogs | 不完整復原後開啟資料庫 |

## 整句練習

把下列課堂用語翻成自己的話，再對照。

- 「Commit 之後 LGWR 會 flush log buffer，DBWR 不一定馬上寫。」
  <details><summary>意思</summary>提交時先確保 redo 寫到磁碟，資料 block 之後再寫。</details>
- 「這個 PDB unplug 之後，plug 到另一個 CDB，要先 check compatibility。」
  <details><summary>意思</summary>把 PDB 搬到另一個容器前，先檢查版本、字元集與選項是否相容。</details>
- 「Listener 有起來，但 service 沒 register，所以 12514。」
  <details><summary>意思</summary>監聽程式正常，但資料庫尚未向它登記服務。</details>
- 「Statistics stale 了，E-Rows 跟 A-Rows 差一百倍。」
  <details><summary>意思</summary>統計過期，預估與實際列數差很多，執行計畫可能選錯。</details>
- 「先 startup mount，再 alter database archivelog。」
  <details><summary>意思</summary>切換歸檔模式要在資料庫掛載但未開啟時進行。</details>

更多名詞見[字典](../13-Glossary/DBA-Glossary.md)。
