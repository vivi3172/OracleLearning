# Lab 05：備份與復原演練

**目標**：在計時壓力下選對復原方法並驗證結果。
**時間**：90 分鐘｜**層級**：P1｜**先備**：[RMAN 備份](../11-Backup-Recovery-HA/01-RMAN-Backup.md)、[復原與 Flashback](../11-Backup-Recovery-HA/02-Recovery-and-Flashback.md)、已完成 [Lab 00](Lab-00-Environment-Setup.md) 第 6 節

> 全部為**高風險操作**，只能在自己的練習環境執行。

## 準備

> **[環境異動]** 未在實驗環境執行，請依你的環境調整

```bash
rman target / <<'EOF'
BACKUP DATABASE PLUS ARCHIVELOG;
EOF
```

確認沒有錯誤後才開始。

## 情境卡

對每張卡片：先寫下**影響範圍、選擇的方法、預估資料遺失**，再動手，並記錄耗時。

| 卡片 | 情境 | 製造方法 |
|---|---|---|
| A | 使用者刪除並提交了 `EMPLOYEES` 全部資料 | `DELETE FROM lab.employees; COMMIT;` |
| B | 開發人員執行 `DROP TABLE lab.accounts;` | 同左 |
| C | `users01.dbf` 被誤刪 | 在 OS 刪除檔案後執行 `ALTER SYSTEM CHECKPOINT;` |
| D | 部署腳本破壞多張表，需要整個 PDB 回到部署前 | 先記下 SCN，再更新多張表 |
| E | 主機突然斷電 | `SHUTDOWN ABORT` |

<details><summary>參考解法</summary>

| 卡片 | 方法 | 資料遺失 | 重點 |
|---|---|---|---|
| A | `INSERT INTO lab.employees SELECT * FROM lab.employees AS OF TIMESTAMP ...` 或 Flashback Table | 無 | 受 undo 保留時間限制，越快越好 |
| B | `FLASHBACK TABLE lab.accounts TO BEFORE DROP;` | 無 | 用 `PURGE` 刪除就不行 |
| C | `RESTORE` 再 `RECOVER` 該 datafile | 無 | 先看 `V$RECOVER_FILE` 確認範圍 |
| D | PDB point-in-time recovery 或 Flashback PDB | 部署後的所有變更 | 必須告知業務端 |
| E | `STARTUP`，不需還原 | 未提交的交易 | 自動 instance recovery |

</details>

## 驗收

- [ ] 每張卡都有驗證步驟，例如筆數或總額。
- [ ] 算出你實測的 RTO。
- [ ] 能說明為什麼 A 不需要動用 RMAN。
- [ ] 完成後重新做一次完整備份。
