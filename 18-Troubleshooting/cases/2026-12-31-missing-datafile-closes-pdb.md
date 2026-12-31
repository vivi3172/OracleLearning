# 案例：datafile 遺失導致 PDB 關閉

> 練習環境範例，示範如何填寫[異常案例模板](../../Templates/Incident-Case-Template.md)。

| 項目 | 內容 |
|---|---|
| 日期 | 2026-12-31 |
| 環境 | 獨立容器，26ai Free 23.26.4，ARCHIVELOG |
| 影響 | `FREEPDB1` 全部無法使用，CDB 正常 |

## 現象

連線中的 session 得到 ORA-01089 與 ORA-03114，之後查詢得到 ORA-01219。`SHOW PDBS` 顯示 `MOUNTED`。

## 判斷過程

1. CDB root 可以查詢，排除主機與 instance 故障。
2. PDB 是 `MOUNTED`，不是有人手動關閉（alert log 有 CKPT 的錯誤）。
3. `V$RECOVER_FILE` 指出一個檔案為 `FILE NOT FOUND`。

## 根因

Datafile 在 OS 層被刪除。Checkpoint 時 CKPT 找不到檔案，資料庫為保護一致性關閉整個 PDB。

## 處理

在 RMAN 執行 `RESTORE TABLESPACE freepdb1:rec_ts;`、`RECOVER TABLESPACE freepdb1:rec_ts;`，再開啟 PDB。因 archived log 完整，備份後寫入的資料也恢復，零遺失。

## 預防

- 限制可用 `oracle` 帳號登入的人員。
- 監控 PDB 狀態，而不只監控 CDB 是否存活。
- 定期演練，確認備份可用。
