-- Database: EDW_Staging
-- Schema: openbox
-- Procedure: usp_load_Binder


--SELECT * FROM etl.dbo.etl_controller WHERE process_name LIKE '%usp_load_Binder%'  --

CREATE PROCEDURE openbox.usp_load_Binder
AS
    SET NOCOUNT ON;
	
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
        @vs_object_name VARCHAR(50);

    SET @vn_error = 0;
    SET @vs_process_name = OBJECT_SCHEMA_NAME(@@PROCID) + '.'
        + OBJECT_NAME(@@PROCID);
    SET @vn_rows_processed = 0;
    SET @vdt_process_start_datetime = CURRENT_TIMESTAMP;

    BEGIN TRY 

        BEGIN TRANSACTION; 

        TRUNCATE TABLE EDW_PREPROD.dbo.LOOKUP_BINDER_OB;

        INSERT  INTO EDW_PREPROD.dbo.LOOKUP_BINDER_OB
                SELECT DISTINCT
                        CONVERT(VARCHAR(50), pol.sPolicyReference) COLLATE Latin1_General_CI_AI AS PolicyNumber ,
                        CONVERT(VARCHAR(50), tmpol.sTypeOfMasterPolicy) COLLATE Latin1_General_CI_AI PolicyType ,
                        CONVERT(VARCHAR(50), ISNULL(masterpol.sPolicyReference,
                                                    '')) COLLATE Latin1_General_CI_AI MasterPolicy ,
                        CONVERT(VARCHAR(50), pol.nYearOfAccount) COLLATE Latin1_General_CI_AI AS YOA ,
                        CONVERT(VARCHAR(50), ISNULL(bf.sBordereauFrequency, '')) COLLATE Latin1_General_CI_AI AS BordereauFrequency ,
                        MAX(ISNULL(CONVERT(DECIMAL(13, 2), ps.dMasterEPI), 0)) MasterEPI , -- Added MAX to resolve dupe issue a get the build running
                        c.SCCY AS EPI_CCY
                FROM    SRC_LLOYDS_DB.dbo.Policy pol
                        INNER JOIN SRC_LLOYDS_DB.dbo.PolicyFolder pf ON pf.lPolicyFolderKey = pol.lPolicyFolderKey
                        INNER JOIN SRC_LLOYDS_DB.dbo.TypeOfMasterPolicy tmpol ON tmpol.lTypeOfMasterPolicyKey = pol.lTypeofMasterPolicyKey      -- changed here to join to pol
                        LEFT OUTER JOIN SRC_LLOYDS_DB.dbo.Policy masterpol ON pol.lMasterPolicyKey = masterpol.lPolicyKey
                        LEFT OUTER JOIN SRC_LLOYDS_DB.dbo.BordereauFrequency bf ON bf.lBordereauFrequencyKey = pf.lBordereauFrequencyKey
                        LEFT OUTER JOIN SRC_LLOYDS_DB.dbo.PolicySection ps ON ps.lPolicyActivityKey = pol.lActivePolicyActivityKey -- current version
                        LEFT JOIN SRC_LLOYDS_DB.dbo.EntityInstanceStates EIS ON EIS.lInstanceKey = ps.lPolicySectionKey
                        LEFT JOIN SRC_LLOYDS_DB.dbo.EntitystateMembers ESM ON ESM.lEntityStateMemberKey = EIS.lEntityStateMemberKey
                        LEFT JOIN SRC_LLOYDS_DB.dbo.Currency c ON pf.lFolderCurrencyKey = c.LCURRENCYKEY
                WHERE   tmpol.lTypeOfMasterPolicyKey <> 1 -- not open market                     -- & potentially change to pol here if you want to exclude these OPM policies within Master folders.
				-- AND  pol.sPolicyReference = 'P09720L15B' -- PolNumbercausing dupes in PRD after Xuber fix
                GROUP BY pol.sPolicyReference ,
                        tmpol.sTypeOfMasterPolicy ,
                        masterpol.sPolicyReference ,
                        pol.nYearOfAccount ,
                        bf.sBordereauFrequency ,
                        c.SCCY;

		/*Gather info for etl_controller*/
			
        SET @vn_rows_processed = ROWCOUNT_BIG();
        SET @vn_last_processed_event_id = SCOPE_IDENTITY();
        SET @vdt_process_end_datetime = CURRENT_TIMESTAMP;
        SELECT  @vn_max_event_id = ISNULL(@vn_last_processed_event_id,
                                          @vn_max_event_id);
                                         
        SELECT  @vdt_data_datetime = ( SELECT   sql_date
                                       FROM     ETL.dbo.day
                                       WHERE    today = 1
                                     );    

		/*Update etl_controller:*/
                       
        EXEC ETL.dbo.update_etl_controller @ps_process_name = @vs_process_name,
            @pn_rows_processed = @vn_rows_processed,
            @pdt_data_datetime = @vdt_data_datetime,
            @pdt_process_start_datetime = @vdt_process_start_datetime,
            @pdt_process_end_datetime = @vdt_process_end_datetime,
            @pn_error_number = @vn_error, @ps_comment = NULL,
            @pn_max_processed_event_id = @vn_max_event_id;						
						
        COMMIT TRANSACTION; 

    END TRY

    BEGIN CATCH
        
        IF @@TRANCOUNT > 0
            BEGIN
                ROLLBACK TRANSACTION;
            END;

        SET @vdt_process_end_datetime = CURRENT_TIMESTAMP;

        SET @vs_user_message = 'Error: Loading table_name between '
            + CAST(@vn_last_processed_event_id + 1 AS VARCHAR) + ' and '
            + CAST(@vn_max_event_id AS VARCHAR) + '.';

		/*Update etl_controller:*/

        EXEC ETL.dbo.update_etl_controller @ps_process_name = @vs_process_name,
            @pn_rows_processed = @vn_rows_processed,
            @pdt_process_start_datetime = @vdt_process_start_datetime,
            @pdt_data_datetime = @vdt_data_datetime,
            @pdt_process_end_datetime = @vdt_process_end_datetime,
            @pn_error_number = @vn_error, @ps_comment = @vs_user_message,
            @pn_max_processed_event_id = @vn_max_event_id;
            
		/*Log error in error_log table */

        EXEC ETL.dbo.insert_error_log @process_name = @vs_process_name,
            @object_name = @vs_object_name, @user_message = @vs_user_message,
            @status = 0, @remedy = 'Contact EDW team';

		/*Raise error to SQL Agent*/

        SET @vs_user_message = ERROR_MESSAGE();
        SET @vn_error_severity = ERROR_SEVERITY();
        SET @vn_error_state = ERROR_STATE();

        RAISERROR ( @vs_user_message, @vn_error_severity, @vn_error_state );

    END CATCH;	


