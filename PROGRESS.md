# 建置進度與待查證清單

最後更新：2026-12-31

## 已完成

| 項目 | 狀態 |
|---|---|
| 官方課程大綱（30 單元）與對照表 | 完成 |
| 7、14、30 天計畫，學習檢查表 | 完成 |
| 教材 36 章，各 16 節 | 完成 |
| 字典、縮寫、易混淆概念 | 完成 |
| 速查表 3 份 | 完成 |
| Lab 7 份、腳本 2 支 | 完成 |
| 測驗 3 份 | 完成 |
| 排錯手冊、模板、官方文件清單、維護規範 | 完成 |

## 驗證範圍

- **已實測**：標示「實測」的指令，在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）執行。
- **未實測**：標示「未在實驗環境執行」或「示意」的內容，包括安裝軟體、DBCA 建庫、`CREATE DATABASE`、OPatch 套用、ASM、Data Guard、RAC、GoldenGate。Free 版或單一容器無法驗證。
- **19c 行為**：依官方文件撰寫，**沒有在 19c 環境執行**。你手邊有 19c 測試環境，練習時請比對並記錄差異。

## 待查證

| # | 內容 | 位置 | 如何確認 |
|---|---|---|---|
| 1 | 19c、26ai 的支援期限日期 | [版本差異](12-Oracle-23ai-26ai/01-Version-Comparison.md) | My Oracle Support Doc ID 742060.1（需登入） |
| 2 | Free 版 RPM 檔名與設定 script 名稱 | [Lab 00](15-Labs/Lab-00-Environment-Setup.md) | 依下載頁與安裝指南 |
| 3 | `PROCESSES` 參數：文件寫不可修改，`V$PARAMETER` 卻顯示 `IMMEDIATE`，實測得到 ORA-02095 | [參數檔](04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md) | 後續 RU 或 Oracle Support |
| 4 | AI Vector Search 在 SE2 的授權：授權文件未見列為付費選項，但也沒有逐一列出 | [版本差異](12-Oracle-23ai-26ai/01-Version-Comparison.md) | Oracle 業務或授權文件更新 |
| 5 | `livesql.oracle.com`、`gnu.org` Bash 手冊兩個外部連結，建置環境無法連線，未能確認是否有效 | 延伸閱讀 | 用瀏覽器開啟 |
| 6 | 課堂實作環境的版本與登入方式 | [課程大綱](00-Learning-Roadmap/Course-Outline.md) | 恆逸報到通知 |

## 待完成（需要你參與）

- [ ] 用 19c 測試環境驗證版本差異
- [ ] 課堂筆記 Day 1～4
- [ ] 課後依實際授課內容調整 P0、P1、P2

## 變更紀錄

| 日期 | 內容 |
|---|---|
| 2026-12-31 | 建立第一版 |
