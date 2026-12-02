-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_Underwriter


--

CREATE PROCEDURE [openbox].[usp_load_Underwriter]
AS

/*************************************************************************************************
**
** 2023/Q4 Openbox DevTeam - Brent Dej, Robert McGonigle, Vladimir Savchuk, Vsevolod Posviatenko
--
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
TRUNCATE TABLE [openbox].[Underwriter]

SELECT [UnderwriterCode],[UnderwriterName],[FirstName],[LastName],[lContactKey] INTO #opbTemp FROM (
SELECT
	row_number() over (partition by Contact.lContactKey order by Contact.lContactKey) as [dupIndex],
	'LR' + CONVERT(VARCHAR(200),Contact.lContactKey) AS UnderwriterCode,
	COALESCE(NULLIF(TRIM(CASE lTypeOfContactKey WHEN 2 THEN sCompanyName ELSE sContactReference END),''), 'Uncoded') AS UnderwriterName,
	COALESCE(NULLIF(TRIM(sForeName),''), 'Uncoded') AS FirstName,
	COALESCE(NULLIF(TRIM(sSurName),''), 'Uncoded') AS LastName,
	Contact.lContactKey AS lContactKey
FROM 
	SRC_LLOYDS_DB.dbo.Contact Contact
	LEFT JOIN SRC_LLOYDS_DB.dbo.ContactRole ContactRole ON ContactRole.lContactKey = Contact.lContactKey
	LEFT JOIN SRC_LLOYDS_DB.dbo.TypeOfRole TypeRole ON ContactRole.lTypeofRoleKey = TypeRole.lTypeOfRoleKey

WHERE TypeRole.sRoleCode = 'UWR'
) theTable WHERE theTable.dupIndex = 1

INSERT INTO [openbox].[Underwriter]
SELECT * FROM #opbTemp

DROP TABLE IF EXISTS #opbTemp

UPDATE EDW_Staging.openbox.Underwriter SET
	UnderwriterName = EDW_Staging.dbo.udf_TitleCase(FirstName) + ' ' + EDW_Staging.dbo.udf_TitleCase(LastName)
WHERE LastName NOT IN ('Uncoded','USM SIGNING PROCESSING ENTRY')

UPDATE EDW_Staging.openbox.Underwriter SET
	UnderwriterName = LastName
WHERE LastName = 'USM SIGNING PROCESSING ENTRY'


-- end main processing

-- Gather info for etl_controller logging
SELECT @vn_rows_processed = COUNT(*) FROM [openbox].[Underwriter];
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
