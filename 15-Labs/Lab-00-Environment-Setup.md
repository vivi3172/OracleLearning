# Lab 00：建立練習環境

**目標**：在自己的電腦建立一套可以放心破壞的 Oracle AI Database 26ai Free。
**時間**：60 分鐘（不含下載）｜**層級**：P0

> **安全規則**：所有實驗只在這個環境執行。不要在公司任何共用、測試或正式環境練習，也不要把公司的主機、帳號或資料放進這個知識庫。

## 1. 選擇方式

| 方式 | 優點 | 缺點 | 適合 |
|---|---|---|---|
| A. 容器 | 最快，可隨時重建 | 練不到安裝與 systemd | SQL、管理指令、備份 |
| B. 虛擬機 + RPM | 最接近真實主機 | 設定較久 | 順便練 Linux |

時間不夠先用 A。課程本身會提供實作環境，請以恆逸說明為準。

Free 版限制：每台環境一個 instance、2 CPU threads、2 GB 記憶體、12 GB 使用者資料。不支援 Data Guard、RAC 與 online datafile move。

## 2. 方式 A：容器

Windows 請先安裝 WSL 2 加 Docker Desktop 或 Podman。以下在 Linux 或 WSL 的 shell 執行；公司電腦請先確認 Docker Desktop 的授權規定。

> **[環境異動]** 未在實驗環境執行，請依你的環境調整

```bash
# 第一次會下載數 GB。密碼僅供本機練習，請自訂
docker run -d --name oralab --hostname oralab \
  -p 127.0.0.1:1521:1521 \
  -e ORACLE_PWD=Lab_Only_1234 \
  -v oralab-data:/opt/oracle/oradata \
  container-registry.oracle.com/database/free:latest
docker logs -f oralab      # 看到 DATABASE IS READY TO USE! 後按 Ctrl+C
docker exec -it oralab bash
```

`-p 127.0.0.1:1521:1521` 只允許本機連線，避免練習用的弱密碼暴露在網路上。

| 之後的操作 | 指令 |
|---|---|
| 停止 | `docker stop -t 120 oralab` |
| 啟動 | `docker start oralab` |
| 重新開始 | `docker rm -f oralab && docker volume rm oralab-data`（**刪除所有練習資料**） |

## 3. 方式 B：虛擬機

1. 用 VirtualBox 或 Hyper-V 安裝 Oracle Linux 9，配置 2 CPU、4 GB 以上記憶體、40 GB 磁碟。
2. 從 Oracle 官網下載 Free 的 preinstall 與 database RPM。
3. 以 root 執行：

> **[環境異動]** 未在實驗環境執行，請依你的環境調整

```bash
dnf install -y ./oracle-ai-database-preinstall-*.rpm ./oracle-ai-database-free-*.rpm
/etc/init.d/oracle-free-26ai configure      # 建立 CDB FREE 與 PDB FREEPDB1
```

套件與 script 檔名會隨版本改變，請以 [Free 安裝指南](https://docs.oracle.com/en/database/oracle/oracle-database/26/xeinl/index.html)為準（**待確認**：上列檔名未在本教材的實驗環境驗證）。

## 4. 確認環境

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
echo "SID=$ORACLE_SID"; echo "HOME=$ORACLE_HOME"
sqlplus -s / as sysdba <<'EOF'
SELECT version_full, status FROM v$instance;
SHOW PDBS
EOF
```

執行結果（實測）：

```text
SID=FREE
HOME=/opt/oracle/product/26ai/dbhomeFree

VERSION_FULL      STATUS
----------------- ------------
23.26.4.0.0       OPEN

    CON_ID CON_NAME                       OPEN MODE  RESTRICTED
---------- ------------------------------ ---------- ----------
         2 PDB$SEED                       READ ONLY  NO
         3 FREEPDB1                       READ WRITE NO
```

看到 `OPEN` 與 `FREEPDB1 READ WRITE` 就成功了。

## 5. 建立練習用 schema

把 [00_create_lab_schema.sql](scripts/00_create_lab_schema.sql) 複製進容器後執行。

> **[環境異動]** 未在實驗環境執行，請依你的環境調整

```bash
docker cp 15-Labs/scripts/00_create_lab_schema.sql oralab:/tmp/
docker exec -it oralab bash
sqlplus / as sysdba
```

```text
SQL> ALTER SESSION SET CONTAINER = FREEPDB1;
SQL> @/tmp/00_create_lab_schema.sql
SQL> CONNECT lab/Lab_Only_1234@//localhost/FREEPDB1
```

| 表格 | 筆數 | 用途 |
|---|---|---|
| `DEPARTMENTS`、`EMPLOYEES` | 4、6 | JOIN、約束、NULL |
| `ACCOUNTS` | 2 | 交易與 lock |
| `ORDERS` | 100,000 | 索引與執行計畫 |

資料弄亂時，重新執行同一支腳本即可還原。它會**刪除並重建 LAB 使用者**。

## 6. 開啟 ARCHIVELOG 與 FRA

備份章節需要。會重啟資料庫，屬高風險操作，只在自己的環境執行。

> **[高風險操作]** 未在實驗環境執行，請依你的環境調整

```sql
-- 先建立目錄：mkdir -p /opt/oracle/fra（容器內以 oracle 執行）
ALTER SYSTEM SET db_recovery_file_dest_size = 10G;
ALTER SYSTEM SET db_recovery_file_dest = '/opt/oracle/fra';
SHUTDOWN IMMEDIATE
STARTUP MOUNT
ALTER DATABASE ARCHIVELOG;
ALTER DATABASE OPEN;
ALTER PLUGGABLE DATABASE ALL OPEN;
ARCHIVE LOG LIST
```

容器內 `/opt/oracle/fra` 沒有掛載 volume，刪除容器時會一併消失。

## 7. 常見問題

| 現象 | 處理 |
|---|---|
| 容器啟動後就結束 | `docker logs oralab`，多半是記憶體不足或密碼不符規則 |
| ORA-12514 | 還在啟動，或 `FREEPDB1` 尚未開啟 |
| 終端機中文亂碼 | `export NLS_LANG=AMERICAN_AMERICA.AL32UTF8`，並確認終端機使用 UTF-8 |

完成後前往 [Lab 01](Lab-01-Explore-Architecture.md)。
