# Lab 06：上課前總驗收

**目標**：不看教材，從零完成一套小型系統的準備與維運。
**時間**：120 分鐘｜**層級**：P0＋P1

## 任務

| # | 任務 | 對應課程單元 | 完成 |
|---|---|---|---|
| 1 | 建立 PDB `capstone`，設定重啟後自動開啟 | 11、13 | [ ] |
| 2 | 撰寫 `tnsnames.ora` 別名 `CAP` 並測試 | 8 | [ ] |
| 3 | 建立 tablespace、擁有者與應用程式帳號 | 15、18、19 | [ ] |
| 4 | 建立 profile：5 次失敗鎖定、每人最多 3 個 session | 20 | [ ] |
| 5 | 用 external table 或 SQL\*Loader 載入自製 CSV 100 筆，含 3 筆錯誤資料，並說明錯誤原因 | 22、23、25 | [ ] |
| 6 | 建立 unified audit policy，記錄擁有者以外的人刪除資料 | 21 | [ ] |
| 7 | 用 Data Pump 匯出，再匯入成另一個 schema | 24 | [ ] |
| 8 | 找出一支查詢的實際執行計畫，加索引後比較 `Buffers` | 30 | [ ] |
| 9 | 製造 lock，找出 blocker | 28、29 | [ ] |
| 10 | 備份此 PDB，誤刪一張表（加 `PURGE`），再用 PITR 救回 | 目標中的備份復原 | [ ] |
| 11 | 執行[健康檢查](scripts/healthcheck.sql)，解釋每一段輸出 | 28 | [ ] |
| 12 | 刪除 `capstone` | 13 | [ ] |

## 評分

| 獨立完成數 | 建議 |
|---|---|
| 11～12 | 已準備好，上課專注在原理與經驗分享 |
| 8～10 | 針對未完成項目重讀章節 |
| 7 以下 | 回到 [P0 章節](../00-Learning-Roadmap/Learning-Checklist.md) |

## 口頭驗收

錄音或說給同事聽，每題 1 分鐘：

1. `COMMIT` 後 Oracle 做了什麼？為什麼不用等資料寫入 datafile？
2. NOMOUNT、MOUNT、OPEN 各開啟什麼檔案？
3. 使用者連不上資料庫，你的檢查順序？
4. Undo 與 redo 為什麼兩者都需要？
5. Restore 與 recover 差在哪？
