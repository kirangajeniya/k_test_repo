-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_TDS_Account

-- EXEC EDW_Staging.[openbox].[usp_load_TDS_Account]

CREATE PROCEDURE [openbox].[usp_load_TDS_Account]
AS

/*************************************************************************************************
**
** 2023/Q4 Openbox DevTeam - Brent Dej, Robert McGonigle, Vladimir Savchuk, Vsevolod Posviatenko
**
*************************************************************************************************/

SET NOCOUNT ON
SET ANSI_WARNINGS OFF
SET XACT_ABORT ON

-- variable declarations for ETL Controller logging
DECLARE @vs_process_name VARCHAR(100) ,
@vn_last_processed_event_id BIGINT ,
@vn_max_event_id BIGINT ,
@vdt_process_start_datetime DATETIME ,
@vdt_process_end_datetime DATETIME ,
@vn_rows_processed BIGINT ,
@vdt_data_datetime DATETIME ,
@vs_user_message VARCHAR(8000) ,
@vn_error INT ,
@vn_error_severity INT ,
@vn_error_state INT ,
@vs_object_name VARCHAR(50)

SET @vn_error                   = 0
SET @vs_process_name            = OBJECT_SCHEMA_NAME(@@PROCID)+'.'+OBJECT_NAME(@@PROCID)
SET @vn_rows_processed          = 0
SET @vdt_process_start_datetime = CURRENT_TIMESTAMP

BEGIN TRY
BEGIN TRANSACTION

-- main processing logic

TRUNCATE TABLE [openbox].[TDS_Account]

DECLARE @current_partition_start_date DATETIME
SET @current_partition_start_date = (SELECT TOP 1 current_partition_date FROM EDW_PREPROD.dbo.partition_manager)

INSERT INTO [openbox].[TDS_Account]
SELECT
	SD.SectionDetailCode AS PolicySectionDetailCode,
	'-9999' AS RIPolicySectionDetailCode,
	CONVERT(VARCHAR,PSL.dtActualPaymentDate,101) + ' 00:00:00.000' AS Time_TransactionDate,
	RIGHT(CONVERT(VARCHAR,PSL.dtActualPaymentDate,101),4) + 'M' + LEFT(CONVERT(VARCHAR,PSL.dtActualPaymentDate,101),2)  + 'D' + '01' AS Time_AccountingDate,
	RIGHT(CONVERT(VARCHAR,PSL.dtSigningDate,101),4) + 'M' + LEFT(CONVERT(VARCHAR,PSL.dtSigningDate,101),2) + 'D' + SUBSTRING(CONVERT(VARCHAR,PSL.dtSigningDate,101),4,2) AS Time_ReportingDate,
	RIGHT(CONVERT(VARCHAR,PSL.dtActualPaymentDate,101),4) + 'M' + LEFT(CONVERT(VARCHAR,PSL.dtActualPaymentDate,101),2) + 'D' + SUBSTRING(CONVERT(VARCHAR,PSL.dtActualPaymentDate,101),4,2) AS Time_EntryDate,
	RIGHT(CONVERT(VARCHAR,PSL.AccountedFromDate,101),4) + 'M' + LEFT(CONVERT(VARCHAR,PSL.AccountedFromDate,101),2) + 'D' + SUBSTRING(CONVERT(VARCHAR,PSL.AccountedFromDate,101),4,2) AS Time_AccountedFromDate,
	RIGHT(CONVERT(VARCHAR,PSL.AccountedToDate,101),4) + 'M' + LEFT(CONVERT(VARCHAR,PSL.AccountedToDate,101),2) + 'D' + SUBSTRING(CONVERT(VARCHAR,PSL.AccountedToDate,101),4,2) AS Time_AccountedToDate,
	RIGHT(CONVERT(VARCHAR,PSL.dtActualPaymentDate,101),4) + 'M' + LEFT(CONVERT(VARCHAR,PSL.dtActualPaymentDate,101),2) AS Time_AccountingPeriod,
	RIGHT(CONVERT(VARCHAR,PSL.dtActualPaymentDate,101),4) + 'M' + LEFT(CONVERT(VARCHAR,PSL.dtActualPaymentDate,101),2) + 'D' + SUBSTRING(CONVERT(VARCHAR,PSL.dtActualPaymentDate,101),4,2) AS Time_GeniusTransactionDate,
	'-9999' AS Participant_MinorParticipantCode,
	'1' AS JournalTypeCode,
	transactiontype.TransactionTypeCode AS TransactionTypeCode,
	PSL.OriginalCurrencyCode AS OrigCurrencyCode,
	'1' AS GrossRICode,
	'LLA' + CONVERT(VARCHAR(20),PSL.lPolicySigningKey) AS AuditNumber,
	'LT' + CONVERT(VARCHAR(20),PSL.lPolicySigningKey) AS StatsLedgerSeq,
	'LT' + CONVERT(VARCHAR(20),PSL.lPolicySigningKey) AS StatsHeaderSeq,
	'0' AS StatsPostingSeq,
	CONVERT(VARCHAR(20),PSL.lTypeOfDeductionKey) AS StatsSectionSeq,
	0 AS Participant_ShareOfWhole,
	'LR' + CONVERT(VARCHAR(30),PSL.lBrokerContactKey) AS AccountMaster,
	PSL.dExchangeRateDiffAmtUSD AS SettlementExchangeDifferenceUSD,
	COALESCE(PSL.SettlementCurrencyCode, '-9999') AS WriteOffSettlementCurrency,
	0 AS WriteOffAmountSettlement,
	0 AS WriteOffAmountOrig,
	0 AS WriteOffAmountUSD,
	PSL.dAmountNetUSD AS ClosedAmountUSD,
	PSL.dAmountNetUSD AS TotAllocAmtUSD,
	PSL.dAmountNetOrig AS ClosedAmountOrig,
	PSL.dAmountNetOrig AS TotAllocAmtOrig,
	PSL.dAmountShare AS ClosedAmountSettlement,
	PSL.dExchangeRateDiffAmtSettCcy AS SettlementExchangeDifferenceSettlement,
	CONVERT(VARCHAR,dtSettlementDueDate,101) AS SettlementDueDate,
	'Q' AS Trans_Origin,
	COALESCE(brkr.CompanyCode, '-9999') AS PayeeCode,
	COALESCE(transactiontype.TransactionTypeName, 'Uncoded') AS TransDesc,
	'2' AS AllocationStatus,
	COALESCE(P.BranchCode, '-9999') AS TransactionBranchCode,
	'-9999' AS TransactionBrokerCode,
	COALESCE(P.Company_InsuredCode, '-9999') AS TransactionInsurerCode,
	COALESCE(P.Company_AssuredCode, '-9999') AS TransactionAssuredCode,
	'-9999' AS NarrativeGroupCode,
	CONVERT(VARCHAR(30),PSL.sSectionReference) AS TransactionRef1,
	CONVERT(VARCHAR(30),PSL.nSigningNo) AS TransactionRef2,
	'-9999' AS PreAllocationGroup,
	SD.lobcode AS TransactionLineOfBusinessCode,
	'-9999' AS TransactionASLOB,
	PSL.BankAccountDesc AS BankAccountDesc,
	1 AS source_key,
	NULL AS EDW_Audit_Number,
	NULL AS CONCATENATED_AUDIT_STRING,
	NULL AS HASH_BYTE_AUDIT_NUMBER
FROM SRC_LLOYDS_DB.dbo.PolicySigningCash PSL 
	INNER JOIN EDW_Staging.openbox.SectionDetail SD ON SD.lOriginalPolicySectionKey = PSL.lOriginalPolicySectionKey
	INNER JOIN EDW_Staging.openbox.Policy P ON PSL.lPolicyKey = P.lPolicyKey
	LEFT JOIN EDW_Staging.openbox.TransactionType transactiontype ON PSL.lTypeOfTransactionKey = transactiontype.lTypeOfTransactionKey AND transactiontype.TransactionTypeCode NOT LIKE 'LRD%'
	LEFT JOIN EDW_Staging.openbox.Company brkr ON PSL.lBrokerContactKey = brkr.lContactKey
	LEFT JOIN EDW_Staging.openbox.Department DEPT ON DEPT.DEPT_CD = P.DEPT_CD
WHERE 
	PSL.dtActualPaymentDate IS NOT NULL AND
	PSL.AccountedFromDate IS NOT NULL AND
	PSL.AccountedToDate IS NOT NULL AND 
	PSL.dtActualPaymentDate >= (@current_partition_start_date - 31)

UPDATE  EDW_Staging.openbox.TDS_Account
    SET HASH_BYTE_AUDIT_NUMBER = CAST(HASHBYTES('MD5',CONCAT(
			PolicySectionDetailCode,
			TRIM(TransactionRef1),
			TransactionTypeCode,
			AuditNumber,
			StatsLedgerSeq,
			CAST(Time_TransactionDate AS DATE),
			ClosedAmountOrig)) AS VARCHAR(20)),
		CONCATENATED_AUDIT_STRING = CAST(CONCAT(PolicySectionDetailCode,'_',
			TRIM(TransactionRef1),'_',
			TransactionTypeCode,'_',
			AuditNumber,'_',
			StatsLedgerSeq,'_',
			CAST(Time_TransactionDate AS DATE),
			ClosedAmountOrig) AS VARCHAR(200))
				

-- end main processing

-- Gather info for etl_controller logging
SELECT @vn_rows_processed = COUNT(*) FROM [openbox].[TDS_Account];
SET @vn_last_processed_event_id = SCOPE_IDENTITY()
SET @vdt_process_end_datetime   = CURRENT_TIMESTAMP
SET @vn_max_event_id            = ISNULL(@vn_last_processed_event_id, @vn_max_event_id)
SELECT  @vdt_data_datetime = (SELECT sql_date FROM ETL.dbo.day WHERE today = 1);

-- Update etl_controller, flag SUCCESS
EXEC etl.dbo.update_etl_controller @ps_process_name            = @vs_process_name,
@pn_rows_processed          = @vn_rows_processed,
@pdt_data_datetime          = @vdt_data_datetime,
@pdt_process_start_datetime = @vdt_process_start_datetime,
@pdt_process_end_datetime   = @vdt_process_end_datetime,
@pn_error_number            = @vn_error,
@ps_comment                 = NULL,
@pn_max_processed_event_id  = @vn_max_event_id

COMMIT TRANSACTION;
END TRY

BEGIN CATCH

IF @@TRANCOUNT > 0
BEGIN
ROLLBACK TRANSACTION;
END

-- Gather info for etl_controller logging
SET @vn_error                 = ERROR_NUMBER()
SET @vdt_process_end_datetime = CURRENT_TIMESTAMP
SET @vs_user_message          = ERROR_MESSAGE()

-- Update etl_controller, flag FAILURE
EXEC etl.dbo.update_etl_controller @ps_process_name            = @vs_process_name,
@pn_rows_processed          = @vn_rows_processed,
@pdt_process_start_datetime = @vdt_process_start_datetime,
@pdt_data_datetime          = @vdt_data_datetime,
@pdt_process_end_datetime   = @vdt_process_end_datetime,
@pn_error_number            = @vn_error,
@ps_comment                 = @vs_user_message,
@pn_max_processed_event_id  = @vn_max_event_id

-- Log FAILURE in error_log table
EXEC etl.dbo.insert_error_log @process_name = @vs_process_name,
@object_name  = @vs_object_name,
@user_message = @vs_user_message,
@status       = 0,
@remedy       = 'Contact EDW2 team'

-- Raise error to SQL Agent
SET @vn_error_severity = ERROR_SEVERITY()
SET @vn_error_state = ERROR_STATE()
RAISERROR ( @vs_user_message, @vn_error_severity, @vn_error_state )

END CATCH
