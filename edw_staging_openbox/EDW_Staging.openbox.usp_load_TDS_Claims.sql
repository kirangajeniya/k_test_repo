-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_TDS_Claims


CREATE PROCEDURE [openbox].[usp_load_TDS_Claims]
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

TRUNCATE TABLE [openbox].[TDS_Claims]

DECLARE @current_partition_start_date DATETIME
SET @current_partition_start_date = (SELECT TOP 1 current_partition_date FROM EDW_PREPROD.dbo.partition_manager)

DROP TABLE IF EXISTS #ClaimTransactions

SELECT RANK() OVER ( PARTITION BY ct.external_key ORDER BY ct.insert_datetime ASC ) AS rnk,
        ct.external_key,
		ct.claim_transaction_key,
        ct.insert_datetime,
        ct.movement_date,
        ct.accounting_period_key,
        ap1.accounting_period_date
INTO #ClaimTransactions
FROM Insight.mapping.claim_transactions ct
JOIN Insight.dbo.accounting_periods ap1 ON ap1.accounting_period_key = ct.accounting_period_key

DELETE FROM #ClaimTransactions
WHERE rnk != 1

-- Indemnity
INSERT INTO [openbox].[TDS_Claims]
SELECT
	'LCL' + CONVERT(VARCHAR(40),CS.lClaimKey) AS CLM_CD,
	'LCLS' + CONVERT(VARCHAR(40),CS.lClaimSectionKey) AS SEC_CD,
    CASE CM.lPaymentTypeKey
		WHEN '20' THEN 'LCP' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- PAYMENT
		WHEN '16' THEN 'LCP' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- SALVAGE RECOVERY
		WHEN '17' THEN 'LCP' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- SUBROGATION RECOVERY
		WHEN '15' THEN 'LCP' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- RECOVERY
		WHEN '10' THEN 'LCR' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- RESERVE AMENDMENT ONLY
		WHEN '18' THEN 'LCR' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- INITIAL RESERVE
    END AS CLM_TRN_HDR_CD,
	SD.PolicyCode AS DIRECT_PLCY_CD,
	SD.SectionCode AS DIRECT_SECT_CD,
	SD.SectionDetailCode AS DIRECT_MSTR_PLCY_CD,
	'LCLM' + CONVERT(VARCHAR(35),CM.lClaimMovementKey) AS INVOICE_NUMBER,
	C.SCCY AS ORIG_CURR,
	CASE CM.lPaymentTypeKey
		WHEN '20' THEN '1' -- PAYMENT
		WHEN '16' THEN '1' -- SALVAGE RECOVERY
		WHEN '17' THEN '1' -- SUBROGATION RECOVERY
		WHEN '15' THEN '1' -- RECOVERY
		WHEN '10' THEN '0' -- RESERVE AMENDMENT ONLY
		WHEN '18' THEN '0' -- INITIAL RESERVE	                
    END AS OUTSNG_PAYMNT,
	CASE CM.lPaymentTypeKey
        WHEN '20' THEN '-9999' -- PAYMENT
        WHEN '16' THEN '-9999' -- SALVAGE RECOVERY
        WHEN '17' THEN '-9999' -- SUBROGATION RECOVERY
        WHEN '15' THEN '-9999' -- RECOVERY
        WHEN '10' THEN '1' --  RESERVE AMENDMENT ONLY
        WHEN '18' THEN '1' --  INITIAL RESERVE	                
    END AS OUTSNG_TYP,
	CASE CM.lPaymentTypeKey
		WHEN '20' THEN 'IND' -- PAYMENT--associated with IND
		WHEN '16' THEN 'SAL' -- SALVAGE RECOVERY
		WHEN '17' THEN 'SUB' -- SUBROGATION RECOVERY
		WHEN '15' THEN 'SUB' -- RECOVERY
		WHEN '10' THEN 'IND' -- RESERVE AMENDMENT ONLY
		WHEN '18' THEN 'IND' -- INITIAL RESERVE	                
	END AS CLM_MVMT_TYP2,
	CASE CM.lPaymentTypeKey
        WHEN '20' THEN 'LCC' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- PAYMENT
        WHEN '16' THEN 'LCC' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- SALVAGE RECOVERY
        WHEN '17' THEN 'LCC' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- SUBROGATION RECOVERY
        WHEN '15' THEN 'LCC' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- RECOVERY
        WHEN '10' THEN NULL --  RESERVE AMENDMENT ONLY
        WHEN '18' THEN NULL --  INITIAL RESERVE	                
	END AS STAT_HDR_SQ,
	CASE CM.lPaymentTypeKey
        WHEN '20' THEN 'LCC' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- PAYMENT
        WHEN '16' THEN 'LCC' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- SALVAGE RECOVERY
        WHEN '17' THEN 'LCC' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- SUBROGATION RECOVERY
        WHEN '15' THEN 'LCC' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- RECOVERY
        WHEN '10' THEN NULL --  RESERVE AMENDMENT ONLY
        WHEN '18' THEN NULL --  INITIAL RESERVE	                
	END AS STAT_SEC_SQ,
	RIGHT(CONVERT(VARCHAR, ICT.accounting_period_date, 101),4) + 'M' + LEFT(CONVERT(VARCHAR, ICT.accounting_period_date, 101), 2) AS Genius_TRANS_DT,
	RIGHT(CONVERT(VARCHAR, CM.dtMovementDate, 101),4) + 'M' + LEFT(CONVERT(VARCHAR, CM.dtMovementDate, 101), 2) + 'D'+ SUBSTRING(CONVERT(VARCHAR, CM.dtMovementDate, 101), 4, 2) AS RPTNG_DT,
	CONVERT(VARCHAR,CM.dtMovementDate,101) AS TRANS_DT,
	CM.sMovementReference AS TRANSACTION_REF,
	CAST((CM.dPaidThisTimeOrigShare) AS DECIMAL(20, 2)) AS TRN_AMT,
	CAST((CM.dTotalReserveMovementOrigShare) AS DECIMAL(20, 2)) AS MVMT_AMT,
    CAST((CASE cm.dSettROE WHEN 1.00 THEN cm.dPaidThisTimeSettShare ELSE cm.dPaidThisTimeOrigShare/CM.dPaidROEOrig END) AS DECIMAL(20, 2)) AS TRAN_AMT_USD,
	CAST(movement_original/dPaidROEOrig AS DECIMAL(38,4)) AS MVMT_AMT_USD, --movement_USD AS MVMT_AMT_USD
	CASE CM.lPaymentTypeKey
        WHEN '20' THEN '-9999' -- PAYMENT
        WHEN '16' THEN '-9999' -- SALVAGE RECOVERY
        WHEN '17' THEN '-9999' -- SUBROGATION RECOVERY
        WHEN '15' THEN '-9999' -- RECOVERY
        WHEN '10' THEN '1' --  RESERVE AMENDMENT ONLY
        WHEN '18' THEN '1' --  INITIAL RESERVE	                
	END AS OS_STS,
	CASE CM.lPayeeContactKey WHEN 0 THEN '-9999' ELSE 'LR'+ CONVERT(VARCHAR, CM.lPayeeContactKey) END AS PAYEE_CD,
	CASE CM.lPaymentTypeKey
		WHEN '20' THEN CONVERT(VARCHAR,CM.dtMovementDate,101) -- PAYMENT
		WHEN '16' THEN CONVERT(VARCHAR,CM.dtMovementDate,101) -- SALVAGE RECOVERY
		WHEN '17' THEN CONVERT(VARCHAR,CM.dtMovementDate,101) -- SUBROGATION RECOVERY
		WHEN '15' THEN CONVERT(VARCHAR,CM.dtMovementDate,101) -- RECOVERY
		WHEN '10' THEN '01/01/1900' --  RESERVE AMENDMENT ONLY
		WHEN '18' THEN '01/01/1900' --  INITIAL RESERVE	                
	END AS CLM_PMT_AUTH_DATE,
	CASE CM.lPaymentTypeKey
        WHEN '20' THEN CAST(CM.dPaidROEOrig AS DECIMAL(38, 15)) -- PAYMENT
        WHEN '16' THEN CAST(CM.dPaidROEOrig AS DECIMAL(38, 15)) -- SALVAGE RECOVERY
        WHEN '17' THEN CAST(CM.dPaidROEOrig AS DECIMAL(38, 15)) -- SUBROGATION RECOVERY
        WHEN '15' THEN CAST(CM.dPaidROEOrig AS DECIMAL(38, 15)) -- RECOVERY
        WHEN '10' THEN CAST(CM.dReserveROEOrig AS DECIMAL(38, 15)) --  RESERVE AMENDMENT ONLY
        WHEN '18' THEN CAST(CM.dReserveROEOrig AS DECIMAL(38, 15)) --  INITIAL RESERVE	                
	END AS ClaimTransactionFXRate,
	--PSAT.sTreatyCode AS REINSDESIGNATIONCODE2,
	RD2Code.RD2Code AS REINSDESIGNATIONCODE2,  -- SD-289825
	1 AS source_key,
	NULL AS hash_byte_audit_number,
	NULL AS concatenated_audit_string,
	'LLC' + CONVERT(VARCHAR(20),ICT.claim_transaction_key) AS audit_number,
	NULL AS edw_audit_number,
	CM.lClaimMovementKey AS lClaimMovementKey
FROM #ClaimTransactions ICT
	JOIN SRC_LLOYDS_DB.dbo.ClaimMovement CM ON cm.lClaimMovementKey	= ICT.external_key
	JOIN SRC_LLOYDS_DB.dbo.ClaimSection CS ON CS.lClaimSectionKey = CM.lClaimSectionKey
	JOIN SRC_LLOYDS_DB.dbo.PolicySection PS ON PS.lPolicySectionKey = CS.lPolicySectionKey -- lPolicySectionKey
	LEFT JOIN SRC_LLOYDS_DB.dbo.Policy PO ON PO.lPolicyKey = PS.lPolicyKey
	JOIN EDW_Staging.openbox.SectionDetail SD ON SD.lOriginalPolicySectionKey = PS.lOriginalPolicySectionKey
	JOIN SRC_LLOYDS_DB.dbo.Currency C ON C.LCURRENCYKEY = CM.lPaidCcyOrigKey
	--LEFT JOIN SRC_LLOYDS_DB.dbo.ApplicableTreaty PSAT ON PS.lApplicableTreatyKey IS NOT NULL AND PSAT.lApplicableTreatyKey = PS.lApplicableTreatyKey
	LEFT JOIN EDW_Staging.openbox.RD2Code RD2Code ON SD.SectionCode = RD2Code.SectionCode  -- SD-289825
WHERE CM.lTransactionTypeKey = 15 AND ICT.accounting_period_date >= @current_partition_start_date

-- FEE
INSERT INTO [openbox].[TDS_Claims]
SELECT
	'LCL' + CONVERT(VARCHAR(40),CS.lClaimKey) AS CLM_CD,
	'LCLS' + CONVERT(VARCHAR(40),CS.lClaimSectionKey) AS SEC_CD,
    CASE CM.lPaymentTypeKey
		WHEN '20' THEN 'LCP' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- PAYMENT
		WHEN '16' THEN 'LCP' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- SALVAGE RECOVERY
		WHEN '17' THEN 'LCP' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- SUBROGATION RECOVERY
		WHEN '15' THEN 'LCP' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- RECOVERY
		WHEN '10' THEN 'LCR' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- RESERVE AMENDMENT ONLY
		WHEN '18' THEN 'LCR' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- INITIAL RESERVE
    END AS CLM_TRN_HDR_CD,
	SD.PolicyCode AS DIRECT_PLCY_CD,
	SD.SectionCode AS DIRECT_SECT_CD,
	SD.SectionDetailCode AS DIRECT_MSTR_PLCY_CD,
	'LCLM' + CONVERT(VARCHAR(35),CM.lClaimMovementKey) AS INVOICE_NUMBER,
	C.SCCY AS ORIG_CURR,
	CASE CM.lPaymentTypeKey
		WHEN '20' THEN '1' -- PAYMENT
		WHEN '16' THEN '1' -- SALVAGE RECOVERY
		WHEN '17' THEN '1' -- SUBROGATION RECOVERY
		WHEN '15' THEN '1' -- RECOVERY
		WHEN '10' THEN '0' -- RESERVE AMENDMENT ONLY
		WHEN '18' THEN '0' -- INITIAL RESERVE	                
    END AS OUTSNG_PAYMNT,
	CASE CM.lPaymentTypeKey
        WHEN '20' THEN '-9999' -- PAYMENT
        WHEN '16' THEN '-9999' -- SALVAGE RECOVERY
        WHEN '17' THEN '-9999' -- SUBROGATION RECOVERY
        WHEN '15' THEN '-9999' -- RECOVERY
        WHEN '10' THEN '1' --  RESERVE AMENDMENT ONLY
        WHEN '18' THEN '1' --  INITIAL RESERVE	                
    END AS OUTSNG_TYP,
	CASE CM.lPaymentTypeKey
        WHEN '20' THEN 'ALA' -- PAYMENT
        WHEN '16' THEN 'SAL' -- SALVAGE RECOVERY
        WHEN '17' THEN 'SUB' -- SUBROGATION RECOVERY
        WHEN '15' THEN 'ALA' -- RECOVERY
        WHEN '10' THEN 'ALA' -- RESERVE AMENDMENT ONLY
        WHEN '18' THEN 'ALA' -- INITIAL RESERVE	                
	END AS CLM_MVMT_TYP2,
	CASE CM.lPaymentTypeKey
        WHEN '20' THEN 'LCC' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- PAYMENT
        WHEN '16' THEN 'LCC' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- SALVAGE RECOVERY
        WHEN '17' THEN 'LCC' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- SUBROGATION RECOVERY
        WHEN '15' THEN 'LCC' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- RECOVERY
        WHEN '10' THEN NULL --  RESERVE AMENDMENT ONLY
        WHEN '18' THEN NULL --  INITIAL RESERVE	                
	END AS STAT_HDR_SQ,
	CASE CM.lPaymentTypeKey
        WHEN '20' THEN 'LCC' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- PAYMENT
        WHEN '16' THEN 'LCC' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- SALVAGE RECOVERY
        WHEN '17' THEN 'LCC' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- SUBROGATION RECOVERY
        WHEN '15' THEN 'LCC' + CONVERT(VARCHAR, CM.lClaimMovementKey) -- RECOVERY
        WHEN '10' THEN NULL --  RESERVE AMENDMENT ONLY
        WHEN '18' THEN NULL --  INITIAL RESERVE	                
	END AS STAT_SEC_SQ,
	RIGHT(CONVERT(VARCHAR, ICT.accounting_period_date, 101),4) + 'M' + LEFT(CONVERT(VARCHAR, ICT.accounting_period_date, 101), 2) AS Genius_TRANS_DT,
	RIGHT(CONVERT(VARCHAR, CM.dtMovementDate, 101),4) + 'M' + LEFT(CONVERT(VARCHAR, CM.dtMovementDate, 101), 2) + 'D'+ SUBSTRING(CONVERT(VARCHAR, CM.dtMovementDate, 101), 4, 2) AS RPTNG_DT,
	CONVERT(VARCHAR,CM.dtMovementDate,101) AS TRANS_DT,
	CM.sMovementReference AS TRANSACTION_REF,
	CAST((CM.dPaidThisTimeOrigShare) AS DECIMAL(20, 2)) AS TRN_AMT,
	CAST((CM.dTotalReserveMovementOrigShare) AS DECIMAL(20, 2)) AS MVMT_AMT,
    CAST((CASE cm.dSettROE WHEN 1.00 THEN cm.dPaidThisTimeSettShare ELSE cm.dPaidThisTimeOrigShare/CM.dPaidROEOrig END) AS DECIMAL(20, 2)) AS TRAN_AMT_USD,
	CAST(movement_original/dPaidROEOrig AS DECIMAL(38,4)) AS MVMT_AMT_USD, --movement_USD AS MVMT_AMT_USD
	CASE CM.lPaymentTypeKey
        WHEN '20' THEN '-9999' -- PAYMENT
        WHEN '16' THEN '-9999' -- SALVAGE RECOVERY
        WHEN '17' THEN '-9999' -- SUBROGATION RECOVERY
        WHEN '15' THEN '-9999' -- RECOVERY
        WHEN '10' THEN '1' --  RESERVE AMENDMENT ONLY
        WHEN '18' THEN '1' --  INITIAL RESERVE	                
	END AS OS_STS,
	CASE CM.lPayeeContactKey WHEN 0 THEN '-9999' ELSE 'LR'+ CONVERT(VARCHAR, CM.lPayeeContactKey) END AS PAYEE_CD,
	CASE CM.lPaymentTypeKey
		WHEN '20' THEN CONVERT(VARCHAR,CM.dtMovementDate,101) -- PAYMENT
		WHEN '16' THEN CONVERT(VARCHAR,CM.dtMovementDate,101) -- SALVAGE RECOVERY
		WHEN '17' THEN CONVERT(VARCHAR,CM.dtMovementDate,101) -- SUBROGATION RECOVERY
		WHEN '15' THEN CONVERT(VARCHAR,CM.dtMovementDate,101) -- RECOVERY
		WHEN '10' THEN '01/01/1900' --  RESERVE AMENDMENT ONLY
		WHEN '18' THEN '01/01/1900' --  INITIAL RESERVE	                
	END AS CLM_PMT_AUTH_DATE,
	CASE CM.lPaymentTypeKey
        WHEN '20' THEN CAST(CM.dPaidROEOrig AS DECIMAL(38, 15)) -- PAYMENT
        WHEN '16' THEN CAST(CM.dPaidROEOrig AS DECIMAL(38, 15)) -- SALVAGE RECOVERY
        WHEN '17' THEN CAST(CM.dPaidROEOrig AS DECIMAL(38, 15)) -- SUBROGATION RECOVERY
        WHEN '15' THEN CAST(CM.dPaidROEOrig AS DECIMAL(38, 15)) -- RECOVERY
        WHEN '10' THEN CAST(CM.dReserveROEOrig AS DECIMAL(38, 15)) --  RESERVE AMENDMENT ONLY
        WHEN '18' THEN CAST(CM.dReserveROEOrig AS DECIMAL(38, 15)) --  INITIAL RESERVE	                
	END AS ClaimTransactionFXRate,
	--PSAT.sTreatyCode AS REINSDESIGNATIONCODE2,
	RD2Code.RD2Code AS REINSDESIGNATIONCODE2,  -- SD-289825
	1 AS source_key,
	NULL AS hash_byte_audit_number,
	NULL AS concatenated_audit_string,
	'LLC' + CONVERT(VARCHAR(20),ICT.claim_transaction_key) AS audit_number,
	NULL AS edw_audit_number,
	CM.lClaimMovementKey AS lClaimMovementKey
FROM #ClaimTransactions ICT
	JOIN SRC_LLOYDS_DB.dbo.ClaimMovement CM ON cm.lClaimMovementKey	= ICT.external_key
	JOIN SRC_LLOYDS_DB.dbo.ClaimSection CS ON CS.lClaimSectionKey = CM.lClaimSectionKey
	JOIN SRC_LLOYDS_DB.dbo.PolicySection PS ON PS.lPolicySectionKey = CS.lPolicySectionKey -- lPolicySectionKey
	LEFT JOIN SRC_LLOYDS_DB.dbo.Policy PO ON PO.lPolicyKey = PS.lPolicyKey
	JOIN EDW_Staging.openbox.SectionDetail SD ON SD.lOriginalPolicySectionKey = PS.lOriginalPolicySectionKey
	JOIN SRC_LLOYDS_DB.dbo.Currency C ON C.LCURRENCYKEY = CM.lPaidCcyOrigKey
	--LEFT JOIN SRC_LLOYDS_DB.dbo.ApplicableTreaty PSAT ON PS.lApplicableTreatyKey IS NOT NULL AND PSAT.lApplicableTreatyKey = PS.lApplicableTreatyKey
	LEFT JOIN EDW_Staging.openbox.RD2Code RD2Code ON SD.SectionCode = RD2Code.SectionCode  -- SD-289825
WHERE CM.lTransactionTypeKey = 16 AND ICT.accounting_period_date >= @current_partition_start_date

DROP TABLE IF EXISTS #ClaimTransactions

UPDATE C
 SET 
	MVMT_AMT = 0.00,
	MVMT_AMT_USD = 0.00,
	CLM_MVMT_TYP2 = 'LLF',
	TRANSACTION_REF = TRANSACTION_REF + '-PS'
FROM EDW_Staging.openbox.TDS_Claims C
	JOIN SRC_LLOYDS_DB.dbo.ClaimMovement CM	ON c.lClaimMovementKey = CM.lClaimMovementKey
	INNER JOIN SRC_LLOYDS_DB.dbo.ClaimBureauLloyds CBL ON CBL.lClaimKey = CM.lClaimKey
	LEFT JOIN SRC_LLOYDS_DB.dbo.TypeOfFILCode4 TFIL4 ON TFIL4.lTypeOfFILCode4Key = CBL.lLatestTypeOfFILCode4Key
WHERE C.CLM_MVMT_TYP2 != 'LLF' AND TFIL4.sFILCode4 LIKE 'LF%' AND CAST(c.TRANS_AMT AS DECIMAL(38,15)) != 0

UPDATE	EDW_Staging.openbox.TDS_Claims
SET
	hash_byte_audit_number = CAST(HASHBYTES('MD5',CONCAT(
		audit_number,
		CLM_TRN_HDR_CD,
		CLM_MVMT_TYP2,
		RPTNG_DT,
		TRANSACTION_REF,
		CAST(TRANS_AMT AS MONEY),
		CAST(MVMT_AMT AS MONEY)
	)) AS VARCHAR(32)),
	concatenated_audit_string = CONCAT(
		audit_number,'_',
		CLM_TRN_HDR_CD,'_',
		CLM_MVMT_TYP2,'_',
		RPTNG_DT,'_',
		TRANSACTION_REF,'_',
		CAST(TRANS_AMT AS MONEY),'_',
		CAST(MVMT_AMT AS MONEY)
	)

-- end main processing

-- Gather info for etl_controller logging
SELECT @vn_rows_processed = COUNT(*) FROM [openbox].[TDS_Claims];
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
