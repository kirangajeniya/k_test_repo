-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_Coverage


CREATE PROCEDURE [openbox].[usp_load_Coverage]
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

DROP TABLE IF EXISTS #opbTemp
TRUNCATE TABLE [openbox].[Coverage]

SELECT 
	SD.PolicyCode AS PolicyCode,
	SD.SectionCode AS SectionCode,
	SD.SectionDetailCode AS SectionDetailCode,
	'LC' + CONVERT(VARCHAR(200),PSL.lPolicySectionLimitKey) AS CoverageCode,
	SD.SectionDetailEndorsementNumber AS CoverageEndorsementNumber,
	COALESCE(CT.PolicyCoverageTypeName, 'Uncoded') AS CoverageName,
	'INT' AS CoverageCategory,
	COALESCE(CT.PolicyCoverageTypeName, '-9999') AS CoverageType,
	SD.SectionDetailEndorsementStartDate AS CoverageEndorsementStartDate,
	SD.SectionDetailEndorsementEndDate AS CoverageEndorsementEndDate,
	SD.Kalido_TransactionDateTime AS Kalido_TransactionDateTime,
	COALESCE(CUR.OrigCurrencyCode, '-9999') AS CoverageOrigCurrency,
	COALESCE(CUR.OrigCurrencyCode, '-9999') AS Deductible1Currency,
	'-9999' AS Deductible2Currency,
	'0' AS PremiumRate,
	'0' AS Premium,
	'0' AS PremiumUSD,
	CASE WHEN PSL.dLimitROE != Cast (0 as  Decimal(18,2)) THEN CONVERT(VARCHAR,CAST(1/PSL.dLimitROE AS DECIMAL(18,7))) ELSE CONVERT(VARCHAR,CAST(0 AS DECIMAL(18,7))) END AS ExchangeRate,
	'0' AS RatingBasisAmount,
	COALESCE(CONVERT(VARCHAR,CAST(PSL.dLimit AS Decimal(18,2))),'0') AS LimitAmount,
	CASE WHEN PSL.dLimitROE != Cast (0 as  Decimal(18,2))  THEN COALESCE(CONVERT(VARCHAR,CAST((PSL.dLimit/PSL.dLimitROE) AS Decimal(18,2))),'0') ELSE CONVERT(VARCHAR,CAST(0 AS DECIMAL(18,7))) END AS LimitAmountUSD,
	COALESCE(CONVERT(VARCHAR,CAST(PSL.dDeductible AS Decimal(18,2))),'0') AS Deductible1,
	CASE WHEN PSL.dLimitROE != Cast (0 as  Decimal(18,2)) THEN COALESCE(CONVERT(VARCHAR,CAST((PSL.dDeductible/PSL.dLimitROE) AS Decimal(18,2))),'0') ELSE CONVERT(VARCHAR,CAST(0 AS DECIMAL(18,7))) END AS Deductible1USD,
	'0' AS Deductible2,
	'0' AS Deductible2USD,
	NULL AS COV_FLG_1,
	NULL AS COV_FLG_2,
	NULL AS COV_FLG_3,
	NULL AS COV_NBR_1,
	'Uncoded' AS COV_EXT_CD_1,
	'Uncoded' AS COV_EXT_CD_2,
	P.DateRecieved AS COV_EXT_DT_1,
	CONVERT(VARCHAR,COALESCE(PS.dtEntered, '01/01/1900'),101) AS COV_EXT_DT_2,
	CONVERT(VARCHAR,COALESCE(PS.dtQuoteIssued, '01/01/1900'),101) AS COV_EXT_DT_3,
	'01/01/1900' AS COV_EXT_DT_4,
	NULL AS COV_EXT_NBR_1,
	NULL AS COV_EXT_NBR_2,
	NULL AS COV_EXT_NBR_3,
	NULL AS COV_EXT_NBR_4,
	NULL AS COV_EXT_NBR_5,
	NULL AS COV_EXT_NBR_6,
	'Uncoded' AS COV_NARTVE,
	NULL AS COV_EXT_REF_1,
	NULL AS COV_EXT_REF_2,
	SD.ProductCode AS COV_ProductCode,
	NULL AS COV_POLL_CD,
	NULL AS COV_IND_CLASS,
	NULL AS NJ_SURPLUS,
	NULL AS AUDITABLE,
	'Uncoded' AS ADMITTED,
	NULL AS EXEMPT,
	'0' AS SUB_PROD_COMM_PCT,
	1 AS source_key,
	COALESCE(CONVERT(VARCHAR,CAST(PSL.dExposureT AS Decimal(18,2))),'0') AS ExposureAmount,
	CASE WHEN PSL.dLimitROE != CAST(0 as  Decimal(18,2)) THEN COALESCE(CONVERT(VARCHAR,CAST((PSL.dExposureT/PSL.dLimitROE) AS Decimal(18,2))),'0') ELSE CONVERT(VARCHAR,CAST(0 AS DECIMAL(18,7))) END AS ExposureAmountUSD,
	COALESCE(CONVERT(VARCHAR,CAST(PSL.dExcessOf AS Decimal(18,2))),'0') AS ExcessAmount,
	CASE WHEN PSL.dLimitROE != CAST(0 as  Decimal(18,2)) THEN COALESCE(CONVERT(VARCHAR,CAST((PSL.dExcessOf/PSL.dLimitROE) AS Decimal(18,2))),'0')  ELSE CONVERT(VARCHAR,CAST(0 AS DECIMAL(18,7))) END AS ExcessAmountUSD,
	PSL.lPolicySectionLimitKey AS lPolicySectionLimitKey,
	SD.lPolicySectionKey AS lPolicySectionKey,
	TOL.scode AS LimitBasisCode,
	TOL.sTypeOfLimitBasis AS LimitBasisDesc,
	CASE WHEN TOL.sTypeOfLimitBasis LIKE '%Aggregate%' THEN 1 ELSE 0 END AS bIsAggregateLimit,
	PSL.bExposureIncluded AS bExposureIncluded
	INTO #opbTemp
FROM 
	EDW_Staging.openbox.Policy P
	JOIN EDW_Staging.openbox.SectionDetail SD ON P.lPolicyKey=SD.lPolicyKey
	JOIN SRC_LLOYDS_DB.dbo.PolicySection PS ON PS.lPolicySectionKey=SD.lPolicySectionKey
	JOIN SRC_LLOYDS_DB.dbo.PolicySectionLimit PSL ON PS.lPolicySectionKey=PSL.lPolicySectionKey
	LEFT JOIN EDW_Staging.openbox.PolicyCoverageType CT ON PSL.lTypeOfCoverageKey=CT.lTypeOfCoverageKey
	LEFT JOIN EDW_Staging.openbox.OriginalCurrency CUR ON PSL.lSLLimitCcyKey=CUR.lcurrencykey
	LEFT JOIN SRC_Lloyds_DB.dbo.TypeOfLimitBasis TOL ON PSL.lSLTypeOfLimitBasisKey=TOL.lTypeOfLimitBasisKey
WHERE 
	PSL.lPolicySectionLimitKey != 15479

INSERT INTO [openbox].[Coverage]
SELECT * FROM #opbTemp

DROP TABLE IF EXISTS #opbTemp


-- end main processing

-- Gather info for etl_controller logging
SELECT @vn_rows_processed = COUNT(*) FROM [openbox].[Coverage];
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
