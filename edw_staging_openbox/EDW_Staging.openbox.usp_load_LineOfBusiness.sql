-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_LineOfBusiness


CREATE PROCEDURE [openbox].[usp_load_LineOfBusiness]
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
TRUNCATE TABLE [openbox].[LineOfBusiness]

SELECT [LineOfBusinessCode],[LineOfBusinessName],[lTypeOfSectionKey] INTO #opbTemp FROM (
SELECT
	row_number() over (partition by sCode order by sCode) as [dupIndex],
	CASE 
		WHEN sCode = 'HULL' THEN 'AVHL' 
		WHEN sCode = 'LIABILITY' THEN 'AVLB' 
		WHEN sCode = 'AVN52' THEN 'AV52' 
	ELSE 
		CONVERT(VARCHAR(40), sCode)
	END AS LineOfBusinessCode,
	CASE
		WHEN sCode = 'C1M' THEN 'Miscellaneous'
		WHEN sCode = 'C2W' THEN 'Blended-Other'
		WHEN sCode = 'C41' THEN 'Sellers Side Warranty & Indmty'
		WHEN sCode = 'C4A' THEN 'D&O'
		WHEN sCode = 'C4B' THEN 'E&O'
		WHEN sCode = 'C4C' THEN 'BBB/CC'
		WHEN sCode = 'C4E' THEN 'POSI'
		WHEN sCode = 'C4I' THEN 'D&O Side A DIC'
		WHEN sCode = 'C4K' THEN 'Buyers Side Warnty & Indemnity'
		WHEN sCode = 'C4L' THEN 'X/S (GENERAL)'
		WHEN sCode = 'C4N' THEN 'D&O/E&O'
		WHEN sCode = 'C4U' THEN 'E&O/BBB/CU'
		WHEN sCode = 'C6J' THEN 'D&O/Bond/Fiduciary/EPL'
		WHEN sCode = 'C6K' THEN 'D&O/E&O/Bond/FID/EPL/Cyber'
		WHEN sCode = 'C6Q' THEN 'D&O/E&O/Fiduciary/EPL'
		WHEN sCode = 'OTML' THEN 'Other Marine Liab'
		WHEN sCode = 'PTOL' THEN 'Port and/or Terminal Liab'
		WHEN sCode = 'SBRL' THEN 'Ship Builders&Repairers Liab'
	ELSE 
		CONVERT(VARCHAR(200),COALESCE(NULLIF(TRIM(sTypeOfSection),''),'Uncoded'))
	END AS LineOfBusinessName,
	lTypeOfSectionKey
FROM SRC_LLOYDS_DB.dbo.TypeOfSection
WHERE NULLIF(TRIM(sCode),'') IS NOT NULL AND ISNUMERIC(sCode)=0
) theTable WHERE theTable.dupIndex = 1

INSERT INTO [openbox].[LineOfBusiness]
SELECT
	#opbTemp.[LineOfBusinessCode],
	COALESCE(gen.[LineOfBusinessName], #opbTemp.[LineOfBusinessName], '') AS [LineOfBusinessName],
	#opbTemp.[lTypeOfSectionKey]
FROM #opbTemp
	LEFT JOIN EDW_Staging.genius.[LineOfBusiness] gen ON #opbTemp.[LineOfBusinessCode] = gen.[LineOfBusinessCode]

DROP TABLE IF EXISTS #opbTemp


-- end main processing

-- Gather info for etl_controller logging
SELECT @vn_rows_processed = COUNT(*) FROM [openbox].[LineOfBusiness];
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
