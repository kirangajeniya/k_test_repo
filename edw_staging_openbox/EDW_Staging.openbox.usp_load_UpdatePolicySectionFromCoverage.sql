-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_UpdatePolicySectionFromCoverage


CREATE PROCEDURE [openbox].[usp_load_UpdatePolicySectionFromCoverage]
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

DROP TABLE IF EXISTS #LimitsSectionAggOcc

;WITH CTE_LimitsSectionAggOcc
AS
(
SELECT
  lPolicySectionKey,
  LimitAmount,
  LimitAmountUSD,
  ExposureAmount,
  ExposureAmountUSD,
  ExcessAmount,
  ExcessAmountUSD,
  Deductible,
  DeductibleUSD,
  bIsAggregateLimit,
  ExchangeRate
FROM
  (
    SELECT
      lPolicySectionKey				= lPolicySectionKey,
      LimitAmount						= LimitAmount,
      LimitAmountUSD					= LimitAmountUSD,
      ExposureAmount					= ExposureAmount,
      ExposureAmountUSD				= ExposureAmountUSD,
      ExcessAmount					= ExcessAmount,
      ExcessAmountUSD					= ExcessAmountUSD,
      Deductible						= Deductible1,
      DeductibleUSD					= Deductible1USD,
      bExposureIncluded				= bExposureIncluded,
      bIsAggregateLimit				= bIsAggregateLimit,
      ExchangeRate					= ExchangeRate,
      RowNum							= ROW_NUMBER() OVER (PARTITION BY lPolicySectionKey,bIsAggregateLimit ORDER BY bExposureIncluded)
    FROM
      EDW_Staging.openbox.Coverage
  ) v
WHERE RowNum = 1
)
SELECT * INTO #LimitsSectionAggOcc FROM CTE_LimitsSectionAggOcc

UPDATE SD
SET 
  Occurrence_Attachment = ExcessAmount,
  Occurrence_PartOf = LimitAmount,
  Occurrence_Limit = ExposureAmount,
  Occurrence_ExchangeRate = ExchangeRate
FROM EDW_Staging.openbox.SectionDetail SD
  JOIN #LimitsSectionAggOcc COV ON COV.lPolicySectionKey = SD.lPolicySectionKey   
WHERE
  bisAggregateLimit = 0 

UPDATE SD
SET 
  Aggregate_Liability_Limit  = ExposureAmount,
  Aggregate_Liability_Attach = ExcessAmount,
  Aggregate_Liability_PartOf = LimitAmount, 
  Aggregate_Liability_ExchangeRate = ExchangeRate
FROM EDW_Staging.openbox.SectionDetail SD
  JOIN EDW_Staging.openbox.Coverage COV ON COV.lPolicySectionKey = SD. lPolicySectionKey   
WHERE
  bisAggregateLimit=1 

DROP TABLE IF EXISTS #LimitsSectionAggOcc

UPDATE SD
SET 
  Acct_Values_Orig = ExposureAmount,
  Rate_Change  = COV_NARTVE
FROM EDW_Staging.openbox.SectionDetail SD
  JOIN EDW_Staging.openbox.Coverage COV ON COV.lPolicySectionKey = SD.lPolicySectionKey   
WHERE
  COV.CoverageType = 'Business Interruption'

UPDATE SD
SET 
  BII_Limit = ExposureAmount,
  BII_Min = LimitAmount,
  BII_Max = ExcessAmount,
  BII_ExchangeRate = ExchangeRate
FROM EDW_Staging.openbox.SectionDetail SD
  JOIN EDW_Staging.openbox.Coverage COV ON COV.lPolicySectionKey = SD.lPolicySectionKey   
WHERE
  COV.CoverageType = 'BII'

UPDATE SD
SET 
  Buildings_Limit = ExposureAmount,
  Buildings_Min = LimitAmount,
  Buildings_Max = ExcessAmount,
  Buildings_ExchangeRate = ExchangeRate
FROM EDW_Staging.openbox.SectionDetail SD
  JOIN EDW_Staging.openbox.Coverage COV ON COV.lPolicySectionKey = SD.lPolicySectionKey   
WHERE
  COV.CoverageType = 'Buildings'

UPDATE SD
SET 
  CA_EQ_Acct_Values_Orig = ExposureAmount,
  Reason_I_exposed_AWAC_capital = COV_Nartve
FROM EDW_Staging.openbox.SectionDetail SD
  JOIN EDW_Staging.openbox.Coverage COV ON COV.lPolicySectionKey = SD.lPolicySectionKey   
WHERE
  COV.CoverageType = 'California Earthquake'

UPDATE SD
SET 
  Contents_Limit = ExposureAmount,
  Contents_Min = LimitAmount,
  Contents_Max = ExcessAmount,
  Contents_ExchangeRate = ExchangeRate,
  Loss_Record_5_year = COV_Nartve
FROM EDW_Staging.openbox.SectionDetail SD
  JOIN EDW_Staging.openbox.Coverage COV ON COV.lPolicySectionKey = SD.lPolicySectionKey   
WHERE
  COV.CoverageType = 'Contents'

UPDATE SD
SET 
  FL_TX_Acct_Values_Orig = ExposureAmount,
  AAL = Cov_Nartve,
  FL_TX_ExchangeRate = ExchangeRate
FROM EDW_Staging.openbox.SectionDetail SD
  JOIN EDW_Staging.openbox.Coverage COV ON COV.lPolicySectionKey = SD.lPolicySectionKey   
WHERE
  COV.CoverageType = 'Florida & Texas Wind'

UPDATE SD
SET 
  Informational = ExposureAmount,
  Informational_ExchangeRate = ExchangeRate
FROM EDW_Staging.openbox.SectionDetail SD
  JOIN EDW_Staging.openbox.Coverage COV ON COV.lPolicySectionKey = SD.lPolicySectionKey   
WHERE
  COV.CoverageType = 'Informational'

UPDATE SD
SET 
  Deductible_Limit = ExposureAmount,
  Deductible_Min = LimitAmount,
  Deductible_Max = ExcessAmount,
  Deductible_ExchangeRate = ExchangeRate
FROM EDW_Staging.openbox.SectionDetail SD
  JOIN EDW_Staging.openbox.Coverage COV ON COV.lPolicySectionKey = SD.lPolicySectionKey   
WHERE
  COV.CoverageType = 'Deductible'

UPDATE SD
SET
  Property_Damage_Acct_Values_Orig = ExposureAmount,
  Average_Rates = cov_Nartve,
  Property_Damage_ExchangeRate = ExchangeRate
FROM EDW_Staging.openbox.SectionDetail SD
  JOIN EDW_Staging.openbox.Coverage COV ON COV.lPolicySectionKey = SD.lPolicySectionKey   
WHERE
  COV.CoverageType = 'Property Damage'

UPDATE SD
SET 
  Reinsurance_Limit = ExposureAmount,
  Reinsurance_Deductible = LimitAmount, 
  Reinsurance_ExchangeRate = ExchangeRate
FROM EDW_Staging.openbox.SectionDetail SD
  JOIN EDW_Staging.openbox.Coverage COV ON COV.lPolicySectionKey = SD.lPolicySectionKey   
WHERE
  COV.CoverageType = 'Reinsurance'

UPDATE SD
SET
  Non_Terrorism_Premium_100 = ExposureAmount,
  AWAC_non_Terrorism_Premium = LimitAmount,
  Terr_Prem_100 = ExcessAmount,
  Terr_ExchangeRate = ExchangeRate,
  AWAC_Terr_Prem = Premium
FROM EDW_Staging.openbox.SectionDetail SD
  JOIN EDW_Staging.openbox.Coverage COV ON COV.lPolicySectionKey = SD.lPolicySectionKey   
WHERE
  COV.CoverageType = 'Terrorism'

UPDATE SD
SET 
  TIV = ExposureAmount,
  TIV_ExchangeRate = ExchangeRate,
  Account_Description = cov_Nartve
FROM EDW_Staging.openbox.SectionDetail SD
  JOIN EDW_Staging.openbox.Coverage COV ON COV.lPolicySectionKey = SD.lPolicySectionKey   
WHERE
  COV.CoverageType = 'Total Ins Value (Info Only)'

UPDATE SD
SET
  Total_AWAC_G_Lim = LimitAmount,
  Total_100_prem = ExcessAmount,
  Gross_Limit_USD = COV_EXT_NBR_1,
  Total_100_Prem_USD = COV_EXT_NBR_2,
  Total_AWAC_Prem_Orig = COV_EXT_NBR_3,
  Total_AWAC_Prem_USD = COV_EXT_NBR_4,
  Total_No_of_layers = COV_EXT_NBR_5,
  AWAC_Per_Total = COV_EXT_NBR_6
FROM EDW_Staging.openbox.SectionDetail SD
  JOIN EDW_Staging.openbox.Coverage COV ON COV.lPolicySectionKey = SD.lPolicySectionKey   
WHERE
  COV.CoverageType = 'Total Sum Insured'

UPDATE SD
SET
  AWAC_Per_Total = ISNULL(Non_Terrorism_Premium_100, CASE WHEN TRY_CONVERT(DECIMAL(22,2), Total_100_Prem_USD) = 0 THEN '0' ELSE 
				 TRY_CONVERT(VARCHAR(20), TRY_CONVERT(INT, (TRY_CONVERT(DECIMAL(22,2), Total_AWAC_Prem_USD) / TRY_CONVERT(DECIMAL(22,2), Total_100_Prem_USD)) * 100)) END)
FROM EDW_Staging.openbox.SectionDetail SD
WHERE
  AWAC_Per_Total IS NULL

UPDATE SD
SET 
  ExtraExpense = ExposureAmount,
  ExtraExpense_ExchangeRate = ExchangeRate 
FROM EDW_Staging.openbox.SectionDetail SD
  JOIN EDW_Staging.openbox.Coverage COV ON COV.lPolicySectionKey = SD.lPolicySectionKey   
WHERE
  COV.CoverageType = 'Extra Expense'

-- end main processing

-- Gather info for etl_controller logging
SELECT @vn_rows_processed = COUNT(*) FROM [openbox].[SectionDetail];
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
