-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_ProductGroup


CREATE PROCEDURE [openbox].[usp_load_ProductGroup]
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
TRUNCATE TABLE [openbox].[ProductGroup]

SELECT DISTINCT
	UPPER(TRIM(pg.scode)) AS ProductGroupCode,
	UPPER(TRIM(pg.sProductGroup)) AS ProductGroupName,
	UPPER(TRIM(s.scode)) AS ProductDepartmentCode,
	UPPER(TRIM(s.sSubDivision)) AS ProductDepartmentName,
	UPPER(TRIM(s.scode) + TRIM(tos.scode)) AS SectionCode,
	UPPER(TRIM(tos.sTypeOfSection)) AS SectionName,
	pg.lTypeOfProductGroupKey AS lTypeOfProductGroupKey,
	s.lSubDivisionKey AS lSubDivisionKey,
	tos.lTypeOfSectionKey AS lTypeOfSectionKey
	INTO #opbTemp
FROM 
	SRC_LLOYDS_DB.dbo.ReportingLayerSubDivisionLink rl
	INNER JOIN SRC_LLOYDS_DB.dbo.Typeofreportinglayer tor ON tor.lTypeofreportinglayerkey=rl.lTypeofreportinglayerkey
	INNER JOIN SRC_LLOYDS_DB.dbo.SubDivision s ON s.lsubdivisionkey=rl.lsubdivisionkey
	INNER JOIN SRC_LLOYDS_DB.dbo.TypeOfProductgroup pg ON pg.ltypeofproductgroupkey=tor.ltypeofproductgroupkey
	INNER JOIN SRC_LLOYDS_DB.dbo.SubDivisionSectionLink sl ON sl.lsubdivisionkey=rl.lsubdivisionkey
	INNER JOIN SRC_LLOYDS_DB.dbo.TypeOfSection tos ON tos.lTypeOfSectionKey=sl.lTypeOfSectionKey

WHERE 
	pg.scode NOT IN ( 'RI', 'SPE') -- exclude Reinsurance/Specialty

	UNION

	SELECT
	'ALL' AS ProductGroupCode,
	'ALL' AS ProductGroupName,
	'ALL' AS  ProductDepartmentCode,
	'ALL' AS ProductDepartmentName,
	'ALL' AS SectionCode,
	'ALL' AS SectionName,
	1,
	1,
	1


INSERT INTO [openbox].[ProductGroup]
SELECT
	#opbTemp.[ProductGroupCode],
	COALESCE(gen.[ProductGroupName], #opbTemp.[ProductGroupName], '') AS [ProductGroupName],
	#opbTemp.[ProductDepartmentCode],
	COALESCE(gen.[ProductDepartmentName], #opbTemp.[ProductDepartmentName], '') AS [ProductDepartmentName],
	#opbTemp.[SectionCode],
	COALESCE(gen.[SectionName], #opbTemp.[SectionName], '') AS [SectionName],
	#opbTemp.[lTypeOfProductGroupKey],
	#opbTemp.[lSubDivisionKey],
	#opbTemp.[lTypeOfSectionKey]
FROM #opbTemp
	LEFT JOIN EDW_Staging.genius.[ProductGroup] gen ON #opbTemp.[ProductGroupCode] = gen.[ProductGroupCode]
		AND #opbTemp.[ProductDepartmentCode] = gen.[ProductDepartmentCode]
		AND #opbTemp.[SectionCode] = gen.[SectionCode]

DROP TABLE IF EXISTS #opbTemp


-- end main processing

-- Gather info for etl_controller logging
SELECT @vn_rows_processed = COUNT(*) FROM [openbox].[ProductGroup];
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
