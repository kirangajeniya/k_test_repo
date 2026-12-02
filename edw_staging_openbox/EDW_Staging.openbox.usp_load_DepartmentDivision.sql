-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_DepartmentDivision


--SELECT * FROM [EDW_Staging].[openbox].[DepartmentDivision]

CREATE PROCEDURE [openbox].[usp_load_DepartmentDivision]
AS

SET NOCOUNT ON;

DECLARE @vs_process_name VARCHAR(100),
        @vn_last_processed_event_id BIGINT,
        @vn_max_event_id BIGINT,
        @vdt_process_start_datetime DATETIME,
        @vdt_process_end_datetime DATETIME,
        @vn_rows_processed BIGINT,
        @vdt_data_datetime DATETIME,
        @vs_user_message VARCHAR(8000),
        @vn_error INT,
        @vn_error_severity INT,
        @vn_error_state INT,
        @vs_object_name VARCHAR(50);

SET @vn_error = 0;
SET @vs_process_name = OBJECT_SCHEMA_NAME(@@PROCID) + '.' + OBJECT_NAME(@@PROCID);
SET @vn_rows_processed = 0;
SET @vdt_process_start_datetime = CURRENT_TIMESTAMP;

BEGIN TRY

    BEGIN TRANSACTION;

        DECLARE @source_key TINYINT;
        SELECT  @source_key = source_key
        FROM    Insight.dbo.sources
        WHERE   source_name = 'OPENBOX';

		Declare @NumberOfdays int
		Set @NumberOfDays=(SELECT	control_value_int 
							FROM	EDW_PREPROD.EDW2.BUILD_CONTROL
							WHERE	control_name='edw2_openbox_days_to_stage');

    SET ANSI_WARNINGS OFF;

    DECLARE @vn_rows_processed_temp BIGINT;
    SET @vn_rows_processed_temp = 0;

    TRUNCATE TABLE [openbox].[DepartmentDivision]

    INSERT INTO [openbox].[DepartmentDivision]
               (DEPT_CD
               ,DEPT_NAME
			   ,DIV_CD
			   ,lSubDivisionKey
			   ,lTypeOfReportingLayerKey
    )
	SELECT DISTINCT
	--CONVERT(VARCHAR(200),UPPER(LTRIM(RTRIM(d.sCode)))) AS DEPT_CD,
	CONVERT(VARCHAR,('LR' +CONVERT(VARCHAR,tr.lTypeOfReportingLayerKey) +  CONVERT(VARCHAR,d.lSubDivisionKey) )) AS DEPT_CD,
	CONVERT(VARCHAR(200),COALESCE(NULLIF(LTRIM(RTRIM(sSubDivision)),''),'Uncoded')) AS DEPT_NAME,
	CONVERT(VARCHAR,('LR' + CONVERT(VARCHAR,tr.lTypeOfReportingLayerKey))) AS DIV_CD,
	d.lSubDivisionKey,
	tr.lTypeOfReportingLayerKey
	FROM
	SRC_LLOYDS_DB.dbo.SubDivision d
	LEFT JOIN SRC_LLOYDS_DB.dbo.ReportingLayerSubDivisionLink dl
	ON d.lSubDivisionKey=dl.lSubDivisionKey
	JOIN SRC_LLOYDS_DB.dbo.TypeOfReportingLayer tr
	ON dl.lTypeOfReportingLayerKey=tr.lTypeOfReportingLayerKey
	WHERE tr.lTypeOfProductGroupKey=3

    /*Gather info for etl_controller*/

    SET @vn_last_processed_event_id = SCOPE_IDENTITY();
    SET @vdt_process_end_datetime = CURRENT_TIMESTAMP;
    SELECT @vn_max_event_id = ISNULL(@vn_last_processed_event_id, @vn_max_event_id);

    SELECT @vdt_data_datetime =
    (
        SELECT sql_date FROM ETL.dbo.day WHERE today = 1
    );

    /*Update etl_controller:*/

    EXEC ETL.dbo.update_etl_controller @ps_process_name = @vs_process_name,
                                       @pn_rows_processed = @vn_rows_processed,
                                       @pdt_data_datetime = @vdt_data_datetime,
                                       @pdt_process_start_datetime = @vdt_process_start_datetime,
                                       @pdt_process_end_datetime = @vdt_process_end_datetime,
                                       @pn_error_number = @vn_error,
                                       @ps_comment = NULL,
                                       @pn_max_processed_event_id = @vn_max_event_id;

    COMMIT TRANSACTION;

END TRY
BEGIN CATCH

    IF @@TRANCOUNT > 0
    BEGIN
        ROLLBACK TRANSACTION;
    END;

    SET @vdt_process_end_datetime = CURRENT_TIMESTAMP;

    SET @vs_user_message
        = 'Error: Loading table_name between ' + CAST(@vn_last_processed_event_id + 1 AS VARCHAR) + ' and '
          + CAST(@vn_max_event_id AS VARCHAR) + '.';

    /*Update etl_controller:*/

    EXEC ETL.dbo.update_etl_controller @ps_process_name = @vs_process_name,
                                       @pn_rows_processed = @vn_rows_processed,
                                       @pdt_process_start_datetime = @vdt_process_start_datetime,
                                       @pdt_data_datetime = @vdt_data_datetime,
                                       @pdt_process_end_datetime = @vdt_process_end_datetime,
                                       @pn_error_number = @vn_error,
                                       @ps_comment = @vs_user_message,
                                       @pn_max_processed_event_id = @vn_max_event_id;

    /*Log error in error_log table */

    EXEC ETL.dbo.insert_error_log @process_name = @vs_process_name,
                                  @object_name = @vs_object_name,
                                  @user_message = @vs_user_message,
                                  @status = 0,
                                  @remedy = 'Contact EDW team';

    /*Raise error to SQL Agent*/

    SET @vs_user_message = ERROR_MESSAGE();
    SET @vn_error_severity = ERROR_SEVERITY();
    SET @vn_error_state = ERROR_STATE();

    RAISERROR(@vs_user_message, @vn_error_severity, @vn_error_state);

END CATCH;
