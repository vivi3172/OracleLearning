# 安裝、DBCA 與手動建庫

| 學習層級 | 預估時間 | 對應課程單元 | 是否實作 |
|---|---|---|---|
| **P1** | 75 分鐘 | 2、3、4 | 選做 |

**先備章節**：[參數檔、啟動與關閉](../04-Oracle-Architecture/03-Parameters-Startup-Shutdown.md)、[Multitenant 架構：CDB 與 PDB](../05-Multitenant/01-CDB-PDB-Architecture.md)

> 結果標示：「實測」＝在獨立容器的 Oracle AI Database 26ai Free 23.26.4（Oracle Linux 9）實際執行；「示意」＝依文件撰寫、未經執行。指令分類與安全規則見 [README](../README.md#指令安全分類)。
## 1. 學習目標

- 分清「安裝軟體」與「建立資料庫」是兩件事。
- 說明 `runInstaller`、DBCA、NETCA、Oracle Inventory 的用途。
- 看懂手動 `CREATE DATABASE` 的每個步驟與原因。
- 對應課程單元「使用 DBCA 建立資料庫」「使用 SQL 指令建立資料庫」「存取 Oracle 資料庫」。

## 2. 專有名詞

| 英文 | 中文 | 白話解釋 |
|---|---|---|
| Oracle Software | Oracle 軟體 | 安裝在 `ORACLE_HOME` 的程式 |
| OUI | Oracle Universal Installer | 安裝程式，啟動指令是 `runInstaller` |
| Oracle Inventory | 安裝清冊 | 記錄本機裝了哪些 Oracle Home |
| DBCA | Database Configuration Assistant | 建立、設定、刪除資料庫的工具 |
| NETCA | Oracle Net Configuration Assistant | 設定 listener 與命名 |
| Response file | 回應檔 | 靜默安裝用的答案檔 |
| Silent mode | 靜默模式 | 不顯示圖形介面，適合自動化 |
| Template | 範本 | DBCA 的預設配置，seed template 含現成 datafile |
| Preinstallation RPM | 安裝前置套件 | 自動設定核心參數與使用者 |
| Read-only Oracle Home | 唯讀 Oracle Home | 把設定檔移出 Oracle Home 的架構 |

## 3. 基本觀念

MSSQL 安裝程式一次完成軟體與 instance。Oracle 分成三步：

| 步驟 | 工具 | 產物 |
|---|---|---|
| 1. 安裝軟體 | `runInstaller` | `ORACLE_HOME`，只有程式，沒有資料庫 |
| 2. 建立 listener | NETCA | `listener.ora` |
| 3. 建立資料庫 | DBCA 或 `CREATE DATABASE` | Datafile、control file、redo log、SPFILE |

好處是同一套軟體可以建立多個資料庫，patch 也可以先裝好新的 Home，再切換資料庫過去。

## 4. 運作原理

### 安裝軟體（18c 起為 image-based）

1. 以 root 安裝 preinstall RPM，設定 `oracle` 使用者、群組與核心參數。
2. 以 `oracle` 把 zip **直接解壓縮到最終的 `ORACLE_HOME`**。
3. 在該目錄執行 `./runInstaller`。
4. 以 root 執行 `orainstRoot.sh`（首次）與 `root.sh`。

`root.sh` 需要 root，因為要設定部分執行檔的 setuid 權限並建立 `/etc/oratab`。

### 手動建立資料庫的邏輯

1. 建立 PFILE 或 SPFILE。
2. 建立密碼檔。
3. `STARTUP NOMOUNT`：此時只有記憶體，沒有檔案。
4. `CREATE DATABASE ... ENABLE PLUGGABLE DATABASE`：產生 control file、redo log、SYSTEM 等檔案。
5. 執行 `catcdb.sql`（或 `catalog.sql`、`catproc.sql`、`utlrp.sql`）：建立字典 view 與內建套件。
6. 建立 PDB、SPFILE，開啟 ARCHIVELOG，做第一次備份。

DBCA 做的是同樣的事，只是自動化。課程教手動方法，是為了讓你理解 DBCA 背後的動作。

## 5. 流程圖

```mermaid
flowchart LR
    A["Preinstall RPM<br/>root"] --> B["解壓縮到 ORACLE_HOME"]
    B --> C["runInstaller"]
    C --> D["root.sh<br/>root"]
    D --> E["NETCA<br/>listener"]
    E --> F{"建立資料庫"}
    F --> G["DBCA"]
    F --> H["CREATE DATABASE<br/>手動"]
    G --> I["檢查與備份"]
    H --> I
```

## 6. 實際操作

### 6-1 查詢已安裝的 Oracle Home

> **[唯讀查詢]** 執行身分：`OS 使用者 oracle`

```bash
cat /etc/oraInst.loc
cat $(grep inventory_loc /etc/oraInst.loc | cut -d= -f2)/ContentsXML/inventory.xml | grep '<HOME '
$ORACLE_HOME/bin/oraversion -compositeVersion
```

執行結果（實測）：

```text
inventory_loc=/opt/oracle/oraInventory
inst_group=oinstall
<HOME NAME="OraDBHome26aiFree" LOC="/opt/oracle/product/26ai/dbhomeFree" TYPE="O" IDX="1"/>
23.26.4.0.0
```

### 6-2 資料庫包含哪些元件

> **[唯讀查詢]** 執行身分：`SYSDBA @ CDB$ROOT`

```sql
COL comp_name FORMAT a40
COL version_full FORMAT a14
SELECT comp_id, comp_name, version_full, status FROM dba_registry ORDER BY 1;
```

執行結果（實測）：

```text
COMP_ID                        COMP_NAME                                VERSION_FULL   STATUS
------------------------------ ---------------------------------------- -------------- -----------
APS                            OLAP Analytic Workspace                  23.26.4.0.0    VALID
CATALOG                        Oracle Database Catalog Views            23.26.4.0.0    VALID
CATJAVA                        Oracle Database Java Packages            23.26.4.0.0    VALID
CATPROC                        Oracle Database Packages and Types       23.26.4.0.0    VALID
CONTEXT                        Oracle Text                              23.26.4.0.0    VALID
DV                             Oracle Database Vault                    23.26.4.0.0    VALID
JAVAVM                         JServer JAVA Virtual Machine             23.26.4.0.0    VALID
OLS                            Oracle Label Security                    23.26.4.0.0    VALID
OWM                            Oracle Workspace Manager                 23.26.4.0.0    VALID
RAC                            Oracle Real Application Clusters         23.26.4.0.0    OPTION OFF
SDO                            Spatial                                  23.26.4.0.0    VALID
XDB                            Oracle XML Database                      23.26.4.0.0    VALID
XML                            Oracle XDK                               23.26.4.0.0    VALID
XOQ                            Oracle OLAP API                          23.26.4.0.0    VALID

14 rows selected.
```

### 6-3 DBCA 靜默模式

> **[環境異動]** 未在實驗環境執行，請依你的環境調整

```bash
# 19c 或 26ai EE 環境範例；密碼由互動輸入，不寫在指令列
dbca -silent -createDatabase \
  -templateName General_Purpose.dbc \
  -gdbName ORCL -sid ORCL \
  -createAsContainerDatabase true -numberOfPDBs 1 -pdbName PDB1 \
  -characterSet AL32UTF8 -nationalCharacterSet AL16UTF16 \
  -storageType FS -datafileDestination /u02/oradata \
  -recoveryAreaDestination /u03/fra -recoveryAreaSize 20480 \
  -totalMemory 4096 -enableArchive true
```

### 6-4 手動建立資料庫

> **[環境異動]** 未在實驗環境執行，請依你的環境調整

```bash
export ORACLE_SID=TESTDB
mkdir -p /u02/oradata/TESTDB/pdbseed /u03/fra
orapwd file=$ORACLE_HOME/dbs/orapwTESTDB format=12.2   # 會提示輸入密碼
cat > $ORACLE_HOME/dbs/initTESTDB.ora <<'EOF'
db_name=TESTDB
enable_pluggable_database=true
control_files=('/u02/oradata/TESTDB/control01.ctl','/u03/fra/control02.ctl')
sga_target=2G
pga_aggregate_target=512M
undo_tablespace=UNDOTBS1
EOF
```

> **[高風險操作]** 未在實驗環境執行，請依你的環境調整

```sql
CREATE SPFILE FROM PFILE;
STARTUP NOMOUNT
CREATE DATABASE TESTDB
  USER SYS IDENTIFIED BY "請自訂" USER SYSTEM IDENTIFIED BY "請自訂"
  LOGFILE GROUP 1 ('/u02/oradata/TESTDB/redo01.log') SIZE 200M,
          GROUP 2 ('/u02/oradata/TESTDB/redo02.log') SIZE 200M,
          GROUP 3 ('/u02/oradata/TESTDB/redo03.log') SIZE 200M
  CHARACTER SET AL32UTF8 NATIONAL CHARACTER SET AL16UTF16
  EXTENT MANAGEMENT LOCAL
  DATAFILE '/u02/oradata/TESTDB/system01.dbf' SIZE 1G AUTOEXTEND ON
  SYSAUX DATAFILE '/u02/oradata/TESTDB/sysaux01.dbf' SIZE 800M AUTOEXTEND ON
  DEFAULT TEMPORARY TABLESPACE temp TEMPFILE '/u02/oradata/TESTDB/temp01.dbf' SIZE 200M
  UNDO TABLESPACE UNDOTBS1 DATAFILE '/u02/oradata/TESTDB/undotbs01.dbf' SIZE 500M AUTOEXTEND ON
  ENABLE PLUGGABLE DATABASE
    SEED FILE_NAME_CONVERT = ('/u02/oradata/TESTDB/', '/u02/oradata/TESTDB/pdbseed/')
  LOCAL UNDO ON;
-- 建立資料字典；參數與輸出檔位置請依官方 CREATE DATABASE 章節確認
@?/rdbms/admin/catcdb.sql
```

> 以上 6-3、6-4 未在本實驗環境執行。Free 版只允許一個 instance，請以官方文件為準。

### 6-5 存取資料庫的工具

| 工具 | 性質 | 特點 |
|---|---|---|
| SQL\*Plus | 命令列 | 每台伺服器都有，課程主要工具 |
| SQLcl | 命令列 | 有歷程、自動完成、多種輸出格式 |
| SQL Developer | 圖形介面 | 免費 |
| Enterprise Manager Cloud Control | 集中監控 | 部分功能需要管理套件授權 |
| Toad | 第三方圖形介面 | 你已經使用過 |

## 7. 指令解析

| 項目 | 說明 |
|---|---|
| `-gdbName` / `-sid` | 全域資料庫名稱／instance 名稱 |
| `-characterSet` | **建立後很難變更**，新資料庫建議 `AL32UTF8` |
| `ENABLE PLUGGABLE DATABASE` | 建立為 CDB |
| `SEED FILE_NAME_CONVERT` | 指定 `PDB$SEED` 檔案位置 |
| `orapwd` | 建立密碼檔 |

## 8. 執行結果判讀

- **6-1**：Inventory 是 OPatch 判斷 Home 是否存在的依據。遺失時可用 `attachHome` 重新登錄。
- **6-2**：每個元件應為 `VALID`。`RAC` 顯示 `OPTION OFF` 是正常的，表示未啟用該選項。出現 `INVALID` 要在升級或 patch 後處理。

## 9. 實務應用

- 標準化建庫：用回應檔或 DBCA 靜默模式，確保每套環境設定一致。
- 新建完成檢查：字元集、ARCHIVELOG、FRA、redo log 大小與多重備援、備份、監控帳號。

## 10. 常見錯誤與迷思

| 迷思 | 正確觀念 |
|---|---|
| 裝好軟體就有資料庫 | 還要 DBCA 或手動建立 |
| 解壓縮後可以把目錄搬到別處 | 18c 起解壓位置就是最終的 `ORACLE_HOME` |
| `root.sh` 可以略過 | 會導致權限不正確 |
| 字元集之後再改就好 | 需要額外遷移工具與驗證，成本很高 |

## 11. 風險與注意事項

- DBCA 的 `-deleteDatabase` 會移除檔案，屬高風險操作。
- 26ai 文件指出，以 DBCA 直接註冊 listener 的部分用法已 deprecated，請依該版安裝文件操作。
- 正式環境 EE、Options、Management Packs 都有授權成本，安裝選項不等於授權。

## 12. 課堂常見用語

| 老師可能說 | 意思 |
|---|---|
| 「先裝 software only」 | 只安裝軟體，不建立資料庫 |
| 「用 general purpose template」 | 使用含現成檔案的範本，速度較快 |
| 「silent 裝」 | 不使用圖形介面 |

## 13. 重點摘要

- 軟體、listener、資料庫是三個獨立步驟。
- `CREATE DATABASE` 在 NOMOUNT 執行。
- 字元集與 block size 要在建立時決定。

## 14. 實作練習

1. 執行 `dbca -help`，找出刪除資料庫與新增 PDB 的子指令。
2. 不看教材，寫出手動建庫的六個步驟及原因。

## 15. 自我測驗

1. （觀念）為什麼 `CREATE DATABASE` 後還要執行字典腳本？
2. （情境）新主機安裝完 19c 軟體，`sqlplus / as sysdba` 顯示 idle instance，是否安裝失敗？

<details><summary>答案與解析</summary>

1. `CREATE DATABASE` 只建立底層表，`DBA_` view 與 `DBMS_` 套件由腳本建立。
2. 不是。軟體已可用，只是還沒有資料庫。

</details>

## 16. 延伸閱讀

- [Database Installation Guide for Linux (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/ladbi/index.html)
- [Oracle AI Database Free Installation Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/xeinl/index.html)
- [Database Administrator's Guide (26ai)](https://docs.oracle.com/en/database/oracle/oracle-database/26/admin/index.html)：Creating and Configuring an Oracle Database

---

上一章：[資料字典與動態效能視圖](../09-Database-Objects/02-Data-Dictionary.md) ｜ [回首頁](../README.md) ｜ 下一章：[OPatch、RU 與 datapatch](02-Patching.md)
